using System.IO;
using System.Net.WebSockets;
using System.Text.Json;
using System.Buffers.Binary;
using NAudio.Wave;

namespace Proactiview;

internal static class OpenAiVoiceSample
{
    public static async Task<byte[]> DownloadAsync(string key, string voice, string text, CancellationToken cancellation)
    {
        using var request = CancellationTokenSource.CreateLinkedTokenSource(cancellation);
        request.CancelAfter(TimeSpan.FromSeconds(18));
        using var socket = new ClientWebSocket();
        socket.Options.SetRequestHeader("Authorization", "Bearer " + key);
        await socket.ConnectAsync(new Uri("wss://api.openai.com/v1/live/sessions"), request.Token);
        await SendAsync(OpenAiLiveProtocol.PreviewSession(voice, text), request.Token);
        const int maxPcm = 8 * 24_000 * 2;
        using var pcm = new MemoryStream();
        var buffer = new byte[8192];
        using var message = new MemoryStream();
        var closed = false;
        using var silence = CancellationTokenSource.CreateLinkedTokenSource(request.Token);
        Task? keepAlive = null;
        try
        {
            while (pcm.Length < maxPcm)
            {
                var part = await socket.ReceiveAsync(buffer.AsMemory(), request.Token);
                if (part.MessageType == WebSocketMessageType.Close) break;
                if (part.MessageType != WebSocketMessageType.Text || message.Length + part.Count > 256_000)
                    throw new InvalidDataException();
                message.Write(buffer, 0, part.Count);
                if (!part.EndOfMessage) continue;
                using var document = JsonDocument.Parse(message.GetBuffer().AsMemory(0, (int)message.Length));
                message.SetLength(0);
                var item = document.RootElement;
                if (item.Text("type") == "session.started")
                {
                    await SendAsync(new
                    {
                        type = "session.instructions.append", event_id = Guid.NewGuid().ToString("N"),
                        delegation_id = (string?)null, content = "Say this aloud now, exactly once: " + text
                    }, request.Token);
                    keepAlive = SendSilenceAsync();
                    continue;
                }
                if (item.Text("type") == "session.closed")
                {
                    closed = true;
                    break;
                }
                if (item.Text("type") == "error") throw new InvalidDataException();
                if (item.Text("type") != "session.output_audio.delta") continue;
                var bytes = Convert.FromBase64String(item.Text("delta"));
                if (pcm.Length == 0 && !ContainsSpeech(bytes)) continue;
                var count = Math.Min(bytes.Length, maxPcm - (int)pcm.Length);
                pcm.Write(bytes, 0, count - count % 2);
                request.CancelAfter(TimeSpan.FromMilliseconds(1500));
            }
        }
        catch (OperationCanceledException) when (pcm.Length != 0 && !cancellation.IsCancellationRequested) { }
        finally
        {
            silence.Cancel();
            if (keepAlive is not null)
            {
                try { await keepAlive; }
                catch (Exception ex) when (ex is WebSocketException or OperationCanceledException) { }
            }
        }
        cancellation.ThrowIfCancellationRequested();
        if (!closed && socket.State == WebSocketState.Open)
        {
            using var finish = new CancellationTokenSource(TimeSpan.FromMilliseconds(500));
            try { await SendAsync(OpenAiLiveProtocol.Event("session.close"), finish.Token); }
            catch (Exception ex) when (ex is WebSocketException or OperationCanceledException) { }
        }
        if (pcm.Length == 0) throw new InvalidDataException();
        using var wav = new MemoryStream();
        using (var writer = new WaveFileWriter(wav, new WaveFormat(24000, 16, 1)))
            writer.Write(pcm.GetBuffer(), 0, (int)pcm.Length);
        return wav.ToArray();

        Task SendAsync(object value, CancellationToken token) =>
            socket.SendAsync(new ArraySegment<byte>(JsonSerializer.SerializeToUtf8Bytes(value)),
                WebSocketMessageType.Text, true, token);

        async Task SendSilenceAsync()
        {
            var audio = Convert.ToBase64String(new byte[2400]);
            while (!silence.IsCancellationRequested)
            {
                await SendAsync(new { type = "session.input_audio.append", audio }, silence.Token);
                await Task.Delay(50, silence.Token);
            }
        }
    }

    private static bool ContainsSpeech(byte[] bytes)
    {
        for (var index = 0; index + 1 < bytes.Length; index += 2)
            if (Math.Abs((int)BinaryPrimitives.ReadInt16LittleEndian(bytes.AsSpan(index, 2))) > 25) return true;
        return false;
    }
}

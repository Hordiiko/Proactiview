using System.IO;
using System.Net.Http;
using System.Net.WebSockets;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Buffers.Binary;
using NAudio.Wave;

namespace Proactiview;

internal static class OpenAiVoiceSample
{
    private const int FrameSize = 2400;
    private static readonly HttpClient Http = new() { Timeout = TimeSpan.FromSeconds(8) };
    private static readonly Lazy<byte[]> SpokenCue = new(CreateSpokenCue);

    // These are OpenAI's own recordings of the corresponding GPT-Live voices.
    public static bool HasDemo(string voice) => voice is "vesper" or "ripple" or "willow" or "brise" or "nira" or "harema";

    public static async Task<byte[]> DownloadDemoAsync(string voice, CancellationToken cancellation)
    {
        if (!HasDemo(voice)) throw new ArgumentOutOfRangeException(nameof(voice));
        var uri = $"https://developers.openai.com/audio/training/gpt-live/customization/{voice}-preview.mp3";
        var bytes = await Http.GetByteArrayAsync(uri, cancellation).ConfigureAwait(false);
        using var source = new MemoryStream(bytes, writable: false);
        using var mp3 = new Mp3FileReaderBase(source, format => new AcmMp3FrameDecompressor(format));
        using var wave = new MemoryStream();
        WaveFileWriter.WriteWavFileToStream(wave, mp3);
        return wave.ToArray();
    }

    public static async Task<byte[]> DownloadAsync(string key, string voice, string text, CancellationToken cancellation,
        Uri? endpoint = null)
    {
        using var request = CancellationTokenSource.CreateLinkedTokenSource(cancellation);
        request.CancelAfter(TimeSpan.FromSeconds(18));
        using var socket = new ClientWebSocket();
        socket.Options.SetRequestHeader("Authorization", "Bearer " + key);
        await socket.ConnectAsync(endpoint ?? new Uri("wss://api.openai.com/v1/live/sessions"), request.Token);
        await SendAsync(OpenAiLiveProtocol.PreviewSession(voice, text), request.Token);
        const int maxPcm = 8 * 24_000 * 2;
        using var pcm = new MemoryStream();
        var buffer = new byte[8192];
        using var message = new MemoryStream();
        var closed = false;
        var heardSpeech = 0;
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
                if (item.Text("type") == "session.started" && keepAlive is null)
                {
                    keepAlive = SendPreviewAudioAsync();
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
                var speech = ContainsSpeech(bytes);
                if (speech)
                {
                    Volatile.Write(ref heardSpeech, 1);
                    request.CancelAfter(TimeSpan.FromMilliseconds(1800));
                }
                if (pcm.Length == 0 && !speech) continue;
                var count = Math.Min(bytes.Length, maxPcm - (int)pcm.Length);
                pcm.Write(bytes, 0, count - count % 2);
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
        return PreviewWave.FromPcm(pcm.ToArray());

        Task SendAsync(object value, CancellationToken token) =>
            socket.SendAsync(new ArraySegment<byte>(JsonSerializer.SerializeToUtf8Bytes(value)),
                WebSocketMessageType.Text, true, token);

        async Task SendPreviewAudioAsync()
        {
            var quiet = Convert.ToBase64String(new byte[FrameSize]);
            var cue = await Task.Run(() => SpokenCue.Value, silence.Token).ConfigureAwait(false);
            var frame = 0;
            var offset = 0;
            while (!silence.IsCancellationRequested)
            {
                var audio = quiet;
                // Give the startup message time to work. A short synthetic spoken request
                // also gives the model a real turn if it waits for someone to speak.
                if (frame++ >= 16 && offset < cue.Length && Volatile.Read(ref heardSpeech) == 0)
                {
                    var count = Math.Min(FrameSize, cue.Length - offset);
                    audio = Convert.ToBase64String(cue, offset, count);
                    offset += count;
                }
                await SendAsync(new { type = "session.input_audio.append", audio }, silence.Token);
                await Task.Delay(50, silence.Token);
            }
        }
    }

    private static byte[] CreateSpokenCue()
    {
        object? synthesizer = null, stream = null, format = null;
        try
        {
            var voiceType = Type.GetTypeFromProgID("SAPI.SpVoice");
            var streamType = Type.GetTypeFromProgID("SAPI.SpMemoryStream");
            if (voiceType is null || streamType is null) return [];
            synthesizer = Activator.CreateInstance(voiceType);
            stream = Activator.CreateInstance(streamType);
            if (synthesizer is null || stream is null) return [];
            dynamic output = stream;
            format = output.Format;
            if (format is null) return [];
            ((dynamic)format).Type = 26; // SAFT24kHz16BitMono
            output.Format = format;
            dynamic voice = synthesizer;
            voice.AudioOutputStream = output;
            voice.Speak("Read the sample now.", 0);
            return output.GetData() is byte[] data && data.Length % 2 == 0 ? data : [];
        }
        catch (Exception ex) when (ex is COMException or Microsoft.CSharp.RuntimeBinder.RuntimeBinderException)
        {
            return [];
        }
        finally
        {
            if (synthesizer is not null) Marshal.FinalReleaseComObject(synthesizer);
            if (stream is not null) Marshal.FinalReleaseComObject(stream);
            if (format is not null) Marshal.FinalReleaseComObject(format);
        }
    }

    private static bool ContainsSpeech(byte[] bytes)
    {
        for (var index = 0; index + 1 < bytes.Length; index += 2)
            if (Math.Abs((int)BinaryPrimitives.ReadInt16LittleEndian(bytes.AsSpan(index, 2))) > 25) return true;
        return false;
    }
}

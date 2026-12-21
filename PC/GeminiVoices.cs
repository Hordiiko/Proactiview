using System.Globalization;
using System.IO;
using System.Net;
using System.Net.Http;
using System.Net.Http.Json;
using System.Text.Json;

namespace Proactiview;

internal static class GeminiVoices
{
    private const string Api = "https://generativelanguage.googleapis.com/v1beta/";
    private static readonly HttpClient Http = new(new HttpClientHandler { AllowAutoRedirect = false })
        { Timeout = TimeSpan.FromSeconds(20) };

    public sealed record Voice(string Id, string Label);

    public static async Task<Voice[]> ListAsync(string key, CultureInfo culture, CancellationToken cancellation, VoiceCache? cache = null)
    {
        cache ??= VoiceCache.Default;
        var identity = "catalog:prebuilt:" + culture.Name;
        var cached = await Task.Run(() => cache.Read(identity), cancellation).ConfigureAwait(false);
        if (cached is not null)
        {
            try
            {
                if (JsonSerializer.Deserialize<Voice[]>(cached) is { Length: > 0 } voices
                    && voices.All(voice => voice is { Id.Length: > 0, Label.Length: > 0 })) return voices;
            }
            catch (JsonException) { }
        }
        if (key.Length == 0) return [];

        const string catalog = Api + "voices?type=prebuilt&page_size=1000";
        var matches = new Dictionary<string, Voice>(StringComparer.Ordinal);
        var seenTokens = new HashSet<string>(StringComparer.Ordinal);
        var token = "";
        do
        {
            var url = token.Length == 0 ? catalog : catalog + "&page_token=" + Uri.EscapeDataString(token);
            using var request = new HttpRequestMessage(HttpMethod.Get, url);
            using var page = await RequestAsync(request, key, cancellation).ConfigureAwait(false);
            token = ReadPage(page.RootElement, culture, matches);
            if (token.Length != 0 && !seenTokens.Add(token)) throw new IOException("Repeated voice page token.");
        } while (token.Length != 0);

        var result = matches.Values.OrderBy(voice => voice.Label, StringComparer.Create(culture, true)).ToArray();
        if (result.Length > 0) await Task.Run(() => cache.Write(identity, JsonSerializer.SerializeToUtf8Bytes(result)),
            cancellation).ConfigureAwait(false);
        return result;
    }

    internal static string ReadPage(JsonElement page, CultureInfo culture, Dictionary<string, Voice> matches)
    {
        // Compare primary language subtags so every regional variant is included.
        if (page.TryGetProperty("voices", out var voices) && voices.ValueKind == JsonValueKind.Array)
        {
            foreach (var voice in voices.EnumerateArray())
            {
                if (!Text(voice, "type").Equals("prebuilt", StringComparison.OrdinalIgnoreCase)) continue;
                var id = Text(voice, "id");
                if (id.Length is 0 or > 256 || id != id.Trim() || id.Any(char.IsControl)) continue;
                var language = Text(voice, "language_code", "languageCode").Split('-', 2)[0];
                if (!language.Equals(culture.TwoLetterISOLanguageName, StringComparison.OrdinalIgnoreCase)) continue;
                var label = Text(voice, "display_name", "displayName");
                matches.TryAdd(id, new Voice(id, label.Length == 0 ? id : label));
            }
        }
        return Text(page, "next_page_token", "nextPageToken");
    }

    public static async Task<byte[]> SampleAsync(string key, string voice, string text, CancellationToken cancellation)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, Api + "interactions")
        {
            Content = JsonContent.Create(new
            {
                model = "gemini-3.8-flash-lite-tts",
                input = new[] { new { type = "user_input", content = new[] { new { type = "text", text } } } },
                response_format = new { type = "audio", mime_type = "audio/wav", sample_rate = 24_000 },
                generation_config = new { speech_config = new[] { new { voice } } }
            })
        };
        try
        {
            using var result = await RequestAsync(request, key, cancellation).ConfigureAwait(false);
            return ReadSample(result.RootElement);
        }
        catch (HttpRequestException error) when (error.StatusCode is HttpStatusCode.TooManyRequests
            or HttpStatusCode.ServiceUnavailable)
        {
            return await LiveSampleAsync(key, voice, text, cancellation).ConfigureAwait(false);
        }
    }

    internal static byte[] ReadSample(JsonElement result)
    {
        if (result.TryGetProperty("steps", out var steps) && steps.ValueKind == JsonValueKind.Array)
        {
            JsonElement sample = default;
            foreach (var step in steps.EnumerateArray())
            {
                if (Text(step, "type") != "model_output" || !step.TryGetProperty("content", out var parts)
                    || parts.ValueKind != JsonValueKind.Array) continue;
                foreach (var part in parts.EnumerateArray())
                {
                    if (Text(part, "type") == "audio" && Text(part, "data").Length != 0) sample = part;
                }
            }
            if (sample.ValueKind != JsonValueKind.Undefined)
            {
                var bytes = Convert.FromBase64String(Text(sample, "data"));
                var mime = Text(sample, "mime_type", "mimeType").Split(';', 2)[0].Trim();
                if (mime.Equals("audio/l16", StringComparison.OrdinalIgnoreCase)
                    || mime.Equals("audio/pcm", StringComparison.OrdinalIgnoreCase))
                    return PreviewWave.FromPcm(bytes);
                return bytes;
            }
        }
        throw new IOException("The sample response contained no audio.");
    }

    private static async Task<byte[]> LiveSampleAsync(string key, string voice, string text, CancellationToken cancellation)
    {
        using var request = CancellationTokenSource.CreateLinkedTokenSource(cancellation);
        request.CancelAfter(TimeSpan.FromSeconds(15));
        using var pcm = new MemoryStream();
        var session = new GeminiLive(key, "Read the user's text aloud exactly once, in its original language.",
            voice, [], allowGoogleSearch: false);
        var finished = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        var requested = 0;
        session.Ready += () =>
        {
            if (Interlocked.Exchange(ref requested, 1) == 0) _ = SendTextAsync();
        };
        session.Audio += bytes =>
        {
            var count = Math.Min(bytes.Length, 8 * 48_000 - (int)pcm.Length);
            if (count > 0) pcm.Write(bytes, 0, count - count % 2);
            if (pcm.Length >= 8 * 48_000) finished.TrySetResult();
        };
        session.TurnComplete += () =>
        {
            if (pcm.Length != 0) finished.TrySetResult();
        };
        var connection = session.RunAsync(request.Token);
        try
        {
            await Task.WhenAny(connection, finished.Task).WaitAsync(request.Token).ConfigureAwait(false);
        }
        finally
        {
            request.Cancel();
            await connection.ConfigureAwait(false);
        }
        cancellation.ThrowIfCancellationRequested();
        if (!finished.Task.IsCompleted) throw new IOException("The voice preview session ended before returning audio.");
        await finished.Task.ConfigureAwait(false);
        return PreviewWave.FromPcm(pcm.ToArray());

        async Task SendTextAsync()
        {
            if (!await session.SendTextAsync(text).ConfigureAwait(false))
                finished.TrySetException(new IOException("Could not request the voice sample."));
        }
    }

    private static async Task<JsonDocument> RequestAsync(HttpRequestMessage request, string key,
        CancellationToken cancellation)
    {
        request.Headers.Add("x-goog-api-key", key);
        using var response = await Http.SendAsync(request, cancellation).ConfigureAwait(false);
        response.EnsureSuccessStatusCode();
        await using var stream = await response.Content.ReadAsStreamAsync(cancellation).ConfigureAwait(false);
        return await JsonDocument.ParseAsync(stream, cancellationToken: cancellation).ConfigureAwait(false);
    }

    private static string Text(JsonElement value, string name, string? alternate = null)
    {
        if (value.ValueKind != JsonValueKind.Object) return "";
        if (value.TryGetProperty(name, out var item) && item.ValueKind == JsonValueKind.String) return item.GetString()!;
        return alternate is not null && value.TryGetProperty(alternate, out item) && item.ValueKind == JsonValueKind.String
            ? item.GetString()! : "";
    }
}

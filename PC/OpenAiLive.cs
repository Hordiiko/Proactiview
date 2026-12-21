using System.ComponentModel;
using System.IO;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;
using System.Windows.Threading;
using Microsoft.Web.WebView2.Core;

namespace Proactiview;

internal sealed class OpenAiLive(Dispatcher dispatcher, nint owner, string key, string instruction, string voice,
    IReadOnlyList<TranscriptLine> history, bool search) : ILiveSession
{
    private const string MediaPage = "https://proactiview.invalid/live.html";
    private static readonly HttpClient Http = new(new HttpClientHandler { AllowAutoRedirect = false })
        { Timeout = TimeSpan.FromSeconds(25) };
    private readonly TaskCompletionSource loaded = new(TaskCreationOptions.RunContinuationsAsynchronously);
    private readonly TaskCompletionSource<string> offer = new(TaskCreationOptions.RunContinuationsAsynchronously);
    private readonly TaskCompletionSource<string> finished = new(TaskCreationOptions.RunContinuationsAsynchronously);
    private readonly Dictionary<string, List<JsonElement>> delegations = new();
    private CoreWebView2? browser;
    private CancellationToken lifetime;
    private volatile bool ready;
    private int microphone;
    private int camera;
    private int audioQueued;
    private int videoQueued;
    private bool microphoneActive;
    private bool heardCaller;
    private bool? lastAssistant;
    private long transcriptEnd;

    public event Action? Ready;
    event Action? ILiveSession.Reconnecting { add { } remove { } }
    public event Action<int>? FirstAudioSent;
    public event Action<int>? FirstVideoSent;
    public event Action<byte[]>? Audio;
    public event Action<bool, string>? Transcript;
    public event Action? Interrupted;
    public event Action? TurnComplete;
    public event Action<int>? VideoFailed;
    public Func<bool, string?, bool, CancellationToken, Task<object>>? CaptureRequested { get; set; }

    public Task<string> RunAsync(CancellationToken cancellation) =>
        dispatcher.InvokeAsync(() => RunOnUiAsync(cancellation)).Task.Unwrap();

    private async Task<string> RunOnUiAsync(CancellationToken cancellation)
    {
        lifetime = cancellation;
        CoreWebView2Controller? controller = null;
        try
        {
            cancellation.ThrowIfCancellationRequested();
            var profile = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "Proactiview", "WebView2");
            var options = new CoreWebView2EnvironmentOptions("--autoplay-policy=no-user-gesture-required");
            var environment = await CoreWebView2Environment.CreateAsync(userDataFolder: profile, options: options);
            cancellation.ThrowIfCancellationRequested();
            controller = await environment.CreateCoreWebView2ControllerAsync(owner);
            cancellation.ThrowIfCancellationRequested();
            controller.IsVisible = false;
            browser = controller.CoreWebView2;
            browser.Settings.AreDefaultContextMenusEnabled = false;
            browser.Settings.AreDevToolsEnabled = false;
            browser.Settings.AreHostObjectsAllowed = false;
            browser.Settings.IsStatusBarEnabled = false;
            browser.NavigationStarting += (_, args) => args.Cancel = args.Uri != MediaPage;
            browser.NewWindowRequested += (_, args) => args.Handled = true;
            browser.PermissionRequested += (_, args) => args.State = CoreWebView2PermissionState.Deny;
            browser.ProcessFailed += (_, _) => finished.TrySetResult("call_network_error");
            browser.WebMessageReceived += ReceiveMediaMessage;
            browser.AddWebResourceRequestedFilter(MediaPage, CoreWebView2WebResourceContext.Document);
            browser.WebResourceRequested += (_, args) =>
            {
                if (args.Request.Uri != MediaPage) return;
                var resource = typeof(OpenAiLive).Assembly
                    .GetManifestResourceStream("Proactiview.Resources.OpenAiMedia.html");
                args.Response = environment.CreateWebResourceResponse(resource, 200, "OK",
                    "Content-Type: text/html; charset=utf-8");
            };
            browser.Navigate(MediaPage);
            if (!await AwaitSetup(loaded.Task, cancellation)) return await finished.Task;
            Post(new { kind = "open" });
            if (!await AwaitSetup(offer.Task, cancellation)) return await finished.Task;
            using var request = new HttpRequestMessage(HttpMethod.Post, "https://api.openai.com/v1/live/sessions")
            {
                Content = JsonContent.Create(OpenAiLiveProtocol.CreateSession(instruction, voice, history,
                    await offer.Task, search))
            };
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", key);
            using var response = await Http.SendAsync(request, cancellation);
            if (!response.IsSuccessStatusCode)
            {
                if (response.StatusCode is HttpStatusCode.TooManyRequests or HttpStatusCode.PaymentRequired)
                    return "call_quota_error";
                return (int)response.StatusCode >= 500 ? "call_network_error" : "call_api_error";
            }
            using var description = await response.Content.ReadFromJsonAsync<JsonDocument>(cancellationToken: cancellation);
            var sdp = description is not null && description.RootElement.TryGetProperty("transport", out var transport)
                ? transport.Text("sdp") : "";
            if (sdp.Length == 0) return "call_api_error";
            Post(new { kind = "answer", sdp });
            if (!await AwaitSetup(started.Task, cancellation)) return await finished.Task;
            return await finished.Task.WaitAsync(cancellation);
        }
        catch (OperationCanceledException) when (cancellation.IsCancellationRequested)
        {
            Post(new { kind = "close" });
            await Task.WhenAny(finished.Task, Task.Delay(750));
            return "call_ended";
        }
        catch (WebView2RuntimeNotFoundException) { return "openai_runtime_required"; }
        catch (TimeoutException) { return "call_timeout"; }
        catch (OperationCanceledException) { return "call_timeout"; }
        catch (HttpRequestException) { return "call_network_error"; }
        catch (Exception ex) when (ex is JsonException or InvalidOperationException or ArgumentException)
        {
            return "call_api_error";
        }
        catch (Exception ex) when (ex is COMException or Win32Exception or IOException or UnauthorizedAccessException)
        {
            return "call_network_error";
        }
        finally
        {
            ready = false;
            Post(new { kind = "dispose" });
            if (browser is not null) browser.WebMessageReceived -= ReceiveMediaMessage;
            browser = null;
            controller?.Close();
        }
    }

    private readonly TaskCompletionSource started = new(TaskCreationOptions.RunContinuationsAsynchronously);

    private async Task<bool> AwaitSetup(Task progress, CancellationToken cancellation) =>
        await Task.WhenAny(progress, finished.Task).WaitAsync(TimeSpan.FromSeconds(22), cancellation) == progress;

    public int ReplaceMicrophone()
    {
        var token = Interlocked.Increment(ref microphone);
        microphoneActive = false;
        heardCaller = false;
        if (ready) Post(new { kind = "reset-audio", token });
        return token;
    }

    public int ReplaceCamera()
    {
        var token = Interlocked.Increment(ref camera);
        if (ready) Post(new { kind = "reset-video", token });
        return token;
    }

    public (int Microphone, int Camera) PauseInputs() => (ReplaceMicrophone(), ReplaceCamera());

    public void SendAudio(int device, ReadOnlySpan<byte> pcm)
    {
        if (!ready || device != Volatile.Read(ref microphone) || !TryQueue(ref audioQueued, 6)) return;
        var data = Convert.ToBase64String(pcm);
        _ = dispatcher.BeginInvoke(DispatcherPriority.Background, () =>
        {
            Interlocked.Decrement(ref audioQueued);
            if (ready && device == microphone) Post(new { kind = "audio", token = device, data });
        });
    }

    public void SendVideo(int device, ReadOnlySpan<byte> jpeg)
    {
        if (!ready || device != Volatile.Read(ref camera) || !TryQueue(ref videoQueued, 1)) return;
        var data = Convert.ToBase64String(jpeg);
        _ = dispatcher.BeginInvoke(DispatcherPriority.Background, () =>
        {
            Interlocked.Decrement(ref videoQueued);
            if (ready && device == camera) Post(new { kind = "video", token = device, data });
        });
    }

    private static bool TryQueue(ref int pending, int limit)
    {
        if (Interlocked.Increment(ref pending) <= limit) return true;
        Interlocked.Decrement(ref pending);
        return false;
    }

    public Task<bool> SendTextAsync(string message) => Task.FromResult(ready
        && !string.IsNullOrWhiteSpace(message) && Encoding.UTF8.GetByteCount(message) <= 1200
        && SendEvent(OpenAiLiveProtocol.TypedMessage(message)));

    private bool SendEvent(object value) => Post(new { kind = "event", @event = value });

    private bool Post(object command)
    {
        if (browser is null) return false;
        try
        {
            browser.PostWebMessageAsJson(JsonSerializer.Serialize(command));
            return true;
        }
        catch (Exception ex) when (ex is COMException or InvalidOperationException) { return false; }
    }

    private void ReceiveMediaMessage(object? sender, CoreWebView2WebMessageReceivedEventArgs args)
    {
        if (args.Source != MediaPage) return;
        try
        {
            using var document = JsonDocument.Parse(args.WebMessageAsJson);
            var message = document.RootElement;
            switch (message.Text("kind"))
            {
                case "loaded": loaded.TrySetResult(); break;
                case "offer": offer.TrySetResult(message.Text("sdp")); break;
                case "ready":
                    if (ready || lifetime.IsCancellationRequested) break;
                    ready = true;
                    if (microphone != 0) Post(new { kind = "reset-audio", token = microphone });
                    if (camera != 0) Post(new { kind = "reset-video", token = camera });
                    started.TrySetResult();
                    Ready?.Invoke();
                    if (message.GetProperty("video").ValueKind == JsonValueKind.False) VideoFailed?.Invoke(camera);
                    break;
                case "audio":
                    if (ready && !lifetime.IsCancellationRequested)
                        Audio?.Invoke(Convert.FromBase64String(message.Text("data")));
                    break;
                case "audio-sent":
                    var token = message.GetProperty("token").GetInt32();
                    if (token != microphone || !ready || lifetime.IsCancellationRequested) break;
                    microphoneActive = true;
                    FirstAudioSent?.Invoke(token);
                    break;
                case "video-sent":
                    FirstVideoSent?.Invoke(message.GetProperty("token").GetInt32());
                    break;
                case "video-failed":
                    VideoFailed?.Invoke(message.GetProperty("token").GetInt32());
                    break;
                case "event":
                    HandleEvent(message.GetProperty("event"));
                    break;
                case "failed":
                    ready = false;
                    finished.TrySetResult("call_network_error");
                    break;
            }
        }
        catch (Exception ex) when (ex is JsonException or FormatException or InvalidOperationException
            or KeyNotFoundException or COMException)
        {
            finished.TrySetResult("call_api_error");
        }
    }

    private void HandleEvent(JsonElement value)
    {
        switch (value.Text("type"))
        {
            case "session.closed":
                ready = false;
                finished.TrySetResult(value.Text("reason") == "connection_lost" ? "call_network_error" : "call_ended");
                return;
            case "error":
                var code = value.TryGetProperty("error", out var error) ? error.Text("code") : "";
                if (code is "insufficient_quota" or "rate_limit_exceeded")
                    finished.TrySetResult("call_quota_error");
                else if (!ready) finished.TrySetResult("call_api_error");
                return;
        }
        if (!ready || lifetime.IsCancellationRequested) return;
        switch (value.Text("type"))
        {
            case "session.input_transcript.delta":
                ReadTranscript(value, assistant: false);
                break;
            case "session.output_transcript.delta":
                ReadTranscript(value, assistant: true);
                break;
            case "response.event":
                HandleDelegation(value);
                break;
        }
    }

    private void ReadTranscript(JsonElement value, bool assistant)
    {
        var text = value.Text("delta");
        if (text.Length == 0) return;
        if (!assistant && microphoneActive && !string.IsNullOrWhiteSpace(text)) heardCaller = true;
        var start = value.TryGetProperty("start_ms", out var startValue) && startValue.TryGetInt64(out var position)
            ? position : transcriptEnd;
        if (lastAssistant.HasValue && (lastAssistant.Value != assistant || start > transcriptEnd + 2000))
        {
            if (lastAssistant.Value && !assistant && start < transcriptEnd) Interrupted?.Invoke();
            TurnComplete?.Invoke();
        }
        lastAssistant = assistant;
        transcriptEnd = value.TryGetProperty("end_ms", out var end) && end.TryGetInt64(out var timestamp)
            ? timestamp : start;
        Transcript?.Invoke(assistant, text);
    }

    private void HandleDelegation(JsonElement value)
    {
        var id = value.Text("delegation_id");
        if (id.Length == 0 || !value.TryGetProperty("event", out var item)) return;
        if (item.Text("type") == "response.output_item.done" && item.TryGetProperty("item", out var call)
            && call.Text("type") == "function_call")
        {
            if (!delegations.TryGetValue(id, out var calls)) delegations.Add(id, calls = []);
            calls.Add(call.Clone());
        }
        if (item.Text("type") == "response.completed" && delegations.Remove(id, out var completed))
            _ = ReturnCapturesAsync(completed);
        if (item.Text("type") is "response.failed" or "response.incomplete") delegations.Remove(id);
    }

    private async Task ReturnCapturesAsync(List<JsonElement> calls)
    {
        foreach (var call in calls)
        {
            if (lifetime.IsCancellationRequested || !ready) return;
            object result = new { error = "Capture unavailable" };
            var name = call.Text("name");
            if (microphoneActive && heardCaller && name == OpenAiLiveProtocol.EndCall)
            {
                ready = false;
                Post(new { kind = "close" });
                if (!finished.Task.IsCompleted)
                    await Task.WhenAny(finished.Task, Task.Delay(1500));
                finished.TrySetResult("call_ended");
                return;
            }
            if (microphoneActive && heardCaller && CaptureRequested is not null
                && name is OpenAiLiveProtocol.TakePhoto or OpenAiLiveProtocol.TakeScreenshot)
            {
                try
                {
                    using var arguments = JsonDocument.Parse(call.Text("arguments"));
                    var root = arguments.RootElement;
                    result = await CaptureRequested(name == OpenAiLiveProtocol.TakeScreenshot, root.Text("name"),
                        root.TryGetProperty("userNamed", out var named) && named.ValueKind == JsonValueKind.True, lifetime);
                }
                catch (Exception ex) when (ex is JsonException or OperationCanceledException or InvalidOperationException) { }
            }
            if (lifetime.IsCancellationRequested || !ready) return;
            SendEvent(new
            {
                type = "response.item.create", event_id = Guid.NewGuid().ToString("N"),
                item = new { type = "function_call_output", call_id = call.Text("call_id"), output = JsonSerializer.Serialize(result) }
            });
        }
        SendEvent(OpenAiLiveProtocol.Event("response.create"));
    }
}

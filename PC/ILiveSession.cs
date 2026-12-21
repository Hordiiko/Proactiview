namespace Proactiview;

internal interface ILiveSession
{
    event Action? Ready;
    event Action? Reconnecting;
    event Action<int>? FirstAudioSent;
    event Action<int>? FirstVideoSent;
    event Action<byte[]>? Audio;
    event Action<bool, string>? Transcript;
    event Action? Interrupted;
    event Action? TurnComplete;
    Func<bool, string?, bool, CancellationToken, Task<object>>? CaptureRequested { get; set; }

    int ReplaceMicrophone();
    int ReplaceCamera();
    (int Microphone, int Camera) PauseInputs();
    void SendAudio(int device, ReadOnlySpan<byte> pcm);
    void SendVideo(int device, ReadOnlySpan<byte> jpeg);
    Task<bool> SendTextAsync(string message);
    Task<string> RunAsync(CancellationToken cancellation);
}

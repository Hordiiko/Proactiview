using System.IO;
using System.Runtime.InteropServices;
using Xunit;

namespace Proactiview.Tests;

public sealed class DiagnosticTests : IDisposable
{
    private readonly string root = Directory.CreateDirectory(Path.Combine(AppContext.BaseDirectory,
        "test-" + Guid.NewGuid().ToString("N"))).FullName;

    private sealed class Clock : TimeProvider
    {
        public DateTimeOffset Now { get; set; } = new(2026, 12, 1, 10, 0, 0, TimeSpan.Zero);
        public override DateTimeOffset GetUtcNow() => Now;
    }

    [Fact]
    public async Task RestartAndExportDropExpiredAndUnknownRecords()
    {
        var clock = new Clock();
        var first = new DiagnosticLog(root, clock);
        first.Record(DiagnosticEvent.AppStarted);
        clock.Now = clock.Now.AddHours(1);
        first.Record(DiagnosticEvent.Connected, TimeSpan.FromMilliseconds(123));
        await first.FlushAsync();
        var journal = Path.Combine(root, "events.log");
        File.AppendAllText(journal, "2026-12-01T11:00:00.000Z Connected DANE_TESTOWE\r\n" +
            "2026-12-01T11:00:00.000Z DANE_TESTOWE\r\n" +
            "2026-12-03T11:00:00.000Z QuotaError\r\n");
        clock.Now = clock.Now.AddHours(23);
        var next = new DiagnosticLog(root, clock);
        next.Record(DiagnosticEvent.Gemini4Live);
        next.Record((DiagnosticEvent)999);
        var path = await next.PrepareReportAsync();
        Assert.Equal("2026-12-01 UTC\r\n11:00:00 Connected 123ms\r\n2026-12-02 UTC\r\n10:00:00 Gemini4Live\r\n",
            File.ReadAllText(path));
        Assert.Equal(File.ReadAllText(journal), File.ReadAllText(path));
        clock.Now = clock.Now.AddHours(1);
        await next.PrepareReportAsync();
        Assert.Equal("2026-12-02 UTC\r\n10:00:00 Gemini4Live\r\n", File.ReadAllText(path));
        Assert.Equal(File.ReadAllText(journal), File.ReadAllText(path));
        next.DeleteAttachment();
        Assert.False(File.Exists(path));
    }

    [Fact]
    public async Task EarlierClockAndExpiredDataDoNotLeakIntoNewReports()
    {
        var clock = new Clock();
        var log = new DiagnosticLog(root, clock);
        log.Record(DiagnosticEvent.NetworkError);
        clock.Now = clock.Now.AddHours(-2);
        log.Record(DiagnosticEvent.MicrophoneError);
        var path = await log.PrepareReportAsync();
        Assert.EndsWith("MicrophoneError", Assert.Single(File.ReadAllLines(path).Skip(1)));
        clock.Now = clock.Now.AddHours(24);
        await log.PrepareReportAsync();
        Assert.Empty(File.ReadAllText(path));
        Assert.Empty(File.ReadAllText(Path.Combine(root, "events.log")));
    }

    [Fact]
    public async Task SizeLimitKeepsCompleteNewestEntriesAcrossRestart()
    {
        const string day = "2026-12-01 UTC\r\n";
        const string row = "09:00:00 Connected 10ms\r\n";
        var file = Path.Combine(root, "events.log");
        File.WriteAllText(file, day + string.Concat(Enumerable.Repeat(row, DiagnosticLog.MaximumBytes / row.Length + 100)));
        var log = new DiagnosticLog(root, new Clock());
        log.Record(DiagnosticEvent.FirstAudioAfterConnect, TimeSpan.FromMilliseconds(555));
        var path = await log.PrepareReportAsync();
        var lines = File.ReadAllLines(path);
        Assert.InRange(new FileInfo(path).Length, DiagnosticLog.MaximumBytes - row.Length, DiagnosticLog.MaximumBytes);
        Assert.Equal(day.TrimEnd(), lines[0]);
        Assert.Equal("10:00:00 FirstAudioAfterConnect 555ms", lines[^1]);
        Assert.All(lines[1..^1], line => Assert.Equal(row.TrimEnd(), line));
        Assert.Equal(File.ReadAllText(path), File.ReadAllText(file));
        var full = File.ReadAllBytes(file);
        await log.PrepareReportAsync(new Settings { EchoProtection = true });
        Assert.InRange(new FileInfo(path).Length, DiagnosticLog.MaximumBytes - row.Length, DiagnosticLog.MaximumBytes);
        Assert.Contains("\r\n2026-12-01 UTC\r\n09:00:00 Connected 10ms", File.ReadAllText(path));
        Assert.Equal(full, File.ReadAllBytes(file));
    }

    [Fact]
    public async Task MidnightMigrationAndSafeSettings()
    {
        var file = Path.Combine(root, "events.log");
        var clock = new Clock { Now = new DateTimeOffset(2026, 12, 2, 0, 0, 0, TimeSpan.Zero) };
        File.WriteAllText(file, "2026-12-01T23:59:59.999Z CameraOn\r\n");
        var log = new DiagnosticLog(root, clock);
        log.Record(DiagnosticEvent.ECHO_SETTING_ON);
        log.Record(DiagnosticEvent.ECHO_CALL_OFF);
        const string marker = "DANE_TESTOWE";
        var settings = new Settings
        {
            ApiKey = marker, CameraId = marker, CaptureFolder = marker, OpenAiSystemInstruction = marker,
            Voice = marker, ModelOrder = ["openai", marker, "gemini", "duplex"], EchoProtection = true,
            AllowGoogleSearch = false, DuplexUseGemini = true, AllowDuplexSearch = true
        };
        var path = await log.PrepareReportAsync(settings);
        var report = File.ReadAllText(path);
        Assert.Contains("ochrona przed echem – włączona", report);
        Assert.Contains("GPT Live, Gemini, Duplex", report);
        Assert.Contains("Duplex nie (jak Gemini)", report);
        Assert.DoesNotContain(marker, report);
        const string today = "2026-12-02 UTC\r\n00:00:00 ECHO_SETTING_ON\r\n00:00:00 ECHO_CALL_OFF\r\n";
        Assert.Equal("2026-12-01 UTC\r\n23:59:59 CameraOn\r\n" + today, File.ReadAllText(file));
        clock.Now = clock.Now.AddHours(24).AddMilliseconds(-1);
        await new DiagnosticLog(root, clock).PrepareReportAsync();
        Assert.Equal(today, File.ReadAllText(path));
    }

    [Fact]
    public async Task SecondsPreserveOrderAndDurationAfterMigration()
    {
        var clock = new Clock { Now = new DateTimeOffset(2026, 12, 1, 23, 19, 1, 999, TimeSpan.Zero) };
        var file = Path.Combine(root, "events.log");
        File.WriteAllText(file, "2026-12-01 UTC\r\n23:19:01.278 AppStarted\r\n23:19:01.501 Connected 159ms\r\n");
        var log = new DiagnosticLog(root, clock);
        log.Record(DiagnosticEvent.CameraOn);
        const string expected = "2026-12-01 UTC\r\n23:19:01 AppStarted\r\n23:19:01 Connected 159ms\r\n23:19:01 CameraOn\r\n";
        var path = await log.PrepareReportAsync();
        Assert.Equal(expected, File.ReadAllText(path));
        Assert.Equal(expected, File.ReadAllText(file));
        await new DiagnosticLog(root, clock).PrepareReportAsync();
        Assert.Equal(expected, File.ReadAllText(path));
    }

    [Fact]
    public void EchoTracksOnlyChanges()
    {
        var events = new List<DiagnosticEvent>();
        var monitor = new EchoMonitor(events.Add);
        foreach (bool value in new[] { false, true, true, true, false, false }) monitor.Observe(value);
        Assert.Equal(new[] { DiagnosticEvent.ECHO_BLOCK_START, DiagnosticEvent.ECHO_BLOCK_END }, events);
    }

    [Fact]
    public async Task ExportWaitsForWritesAndKeepsAStableCopy()
    {
        var log = new DiagnosticLog(root);
        Parallel.For(0, 100, _ => log.Record(DiagnosticEvent.CameraSent));
        var path = await log.PrepareReportAsync();
        log.Record(DiagnosticEvent.ScreenSent);
        await log.FlushAsync();
        Assert.Equal(100, File.ReadAllLines(path).Count(line => line.EndsWith("CameraSent")));
        Assert.Equal(101, File.ReadAllLines(Path.Combine(root, "events.log")).Count(line => !line.EndsWith(" UTC")));
    }

    [Fact]
    public async Task FailureToSaveDoesNotInterruptTheCallAndExportFailsExplicitly()
    {
        var path = Path.Combine(root, "events.log");
        File.WriteAllText(path, "");
        var log = new DiagnosticLog(path);
        log.Record(DiagnosticEvent.Connected);
        await log.FlushAsync();
        await Assert.ThrowsAsync<IOException>(() => log.PrepareReportAsync());
    }

    [Theory]
    [InlineData(0U, "Completed")]
    [InlineData(1U, "Cancelled")]
    [InlineData(2U, "Failed")]
    public void ComposeOpensOneEditableMessageAndDistinguishesCancellation(uint code, string outcome)
    {
        const string address = "test@example.invalid";
        const string subject = "Proactiview · Windows · 1.0.0 (1)";
        const string body = "Opis błędu";
        var path = Path.Combine(root, "załącznik.txt");
        var requests = 0;
        uint Simulate(nuint session, nint owner, in ReportMail.Message message, uint flags, uint reserved)
        {
            requests++;
            Assert.Equal(8u, flags & 8u);
            Assert.Equal(0u, flags & 4u);
            Assert.Equal(1u, message.RecipientCount);
            Assert.Equal(1u, message.AttachmentCount);
            Assert.Equal(subject, message.Subject);
            Assert.Equal(body, message.Body);
            var recipient = Marshal.PtrToStructure<ReportMail.Recipient>(message.Recipients);
            Assert.Equal(1u, recipient.RecipientClass);
            Assert.Equal("SMTP:" + address, recipient.Address);
            var file = Marshal.PtrToStructure<ReportMail.Attachment>(message.Attachments);
            Assert.Equal(path, file.Path);
            Assert.Equal("załącznik.txt", file.Name);
            return code;
        }
        Assert.Equal(outcome, ReportMail.Compose(0, address, subject, body, path, Simulate).ToString());
        Assert.Equal(1, requests);
    }

    [Fact]
    public void NoHistorySurvivesSwitchAndCannotReachTheBackup()
    {
        var store = new LocalStore(root);
        var transient = Conversation.New(keepHistory: false);
        transient.Transcript.Add(new TranscriptLine(false, "POMIŃ_TEST"));
        var switched = transient with { Transcript = [.. transient.Transcript] };
        Assert.False(switched.KeepHistory);
        store.SaveConversation(switched);
        Assert.False(store.HasLocalData);
        var saved = Conversation.New();
        store.SaveConversations([saved, switched]);
        var backup = Path.Combine(root, "export.json");
        store.Export(backup, includeApiKey: false);
        Assert.DoesNotContain("POMIŃ_TEST", File.ReadAllText(backup));
        Assert.Equal(saved.Id, Assert.Single(new LocalStore(root).ReadConversations()).Id);
    }

    public void Dispose()
    {
        foreach (var name in new[] { "events.log", "Proactiview.txt", "settings.json", "export.json" })
            File.Delete(Path.Combine(root, name));
        Directory.Delete(root);
    }
}

package pl.proactivelive.app;

import static org.junit.Assert.*;
import static pl.proactivelive.app.DiagnosticLog.Event.*;

import org.junit.Rule;
import org.junit.Test;
import org.junit.rules.TemporaryFolder;
import org.w3c.dom.Element;

import java.io.File;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

import javax.xml.parsers.DocumentBuilderFactory;

public final class DiagnosticLogTest {
    @Rule public final TemporaryFolder folder = new TemporaryFolder();
    private static final long NOW = Instant.parse("2026-01-03T00:00:00Z").toEpochMilli();

    @Test public void diagnostykaWyszukiwaniaNiePrzyjmujeZapytanAniWynikow() throws Exception {
        File file = folder.newFile();
        Files.writeString(file.toPath(), "2026-01-03 UTC\n00:00:00 GOOGLE_SEARCH_REQUEST tresc\n"
                + "00:00:00 DUPLEX_SEARCH_RESULT https://example.invalid/\n"
                + "00:00:00 GOOGLE_SEARCH_TIMEOUT\n", StandardCharsets.UTF_8);
        var log = new DiagnosticLog(file);
        log.record(NOW, DUPLEX_SEARCH_CALL, 0);
        assertEquals("2026-01-03 UTC\n00:00:00 GOOGLE_SEARCH_TIMEOUT\n00:00:00 DUPLEX_SEARCH_CALL\n",
                new String(log.report(NOW), StandardCharsets.UTF_8));
    }

    @Test
    public void launchAndReportBothPurgeEventsAtThe24HourBoundary() throws Exception {
        File file = folder.newFile();
        DiagnosticLog log = new DiagnosticLog(file);
        log.record(NOW, APP_START, 0);
        log.record(NOW + 1_000, CONNECTED_MS, 159);
        long later = NOW + 24 * 60 * 60 * 1000L;
        DiagnosticLog relaunched = new DiagnosticLog(file);
        relaunched.record(later, FOREGROUND, 0);
        String text = new String(Files.readAllBytes(file.toPath()), StandardCharsets.UTF_8);
        assertFalse(text.contains("APP_START"));
        assertTrue(text.contains("CONNECTED_MS 159"));
        byte[] report = relaunched.report(later + 1_000);
        assertArrayEquals(Files.readAllBytes(file.toPath()), report);
        assertEquals("2026-01-04 UTC\n00:00:00 FOREGROUND\n", new String(report, StandardCharsets.UTF_8));
    }

    @Test
    public void sizeLimitDropsOnlyWholeOldestRowsAtWriteAndOnRestart() throws Exception {
        File file = folder.newFile();
        String old = "00:00:00 API_ERROR\n";
        String latest = "00:00:00 CONNECTED_MS 123\n";
        String day = "2026-01-03 UTC\n";
        DiagnosticLog small = new DiagnosticLog(file, day.length() + old.length() + latest.length() - 1);
        small.record(NOW, API_ERROR, 0);
        small.record(NOW + 1, CONNECTED_MS, 123);
        assertEquals(day + latest, new String(Files.readAllBytes(file.toPath()), StandardCharsets.UTF_8));

        Files.write(file.toPath(), (day + old.repeat(1_000_000 / old.length() + 1) + latest).getBytes(StandardCharsets.UTF_8));
        byte[] report = new DiagnosticLog(file).report(NOW + 1);
        assertTrue(report.length <= 1_000_000 && report.length + old.length() > 1_000_000);
        assertArrayEquals(Files.readAllBytes(file.toPath()), report);
        assertTrue(new String(report, StandardCharsets.UTF_8).endsWith(latest));
    }

    @Test
    public void malformedAndUnknownDataIsExcludedFromTheReportAndLocalLog() throws Exception {
        File file = folder.newFile();
        String time = Instant.ofEpochMilli(NOW).toString();
        Files.write(file.toPath(), (time + " UNKNOWN\n" + time + " APP_START synthetic\n"
                + time + " CONNECTED_MS invalid\n" + time + " CONNECTED_MS 999999999\n"
                + time + " BACKGROUND\n" + Instant.ofEpochMilli(NOW + 1) + " FOREGROUND\n").getBytes(StandardCharsets.UTF_8));
        byte[] report = new DiagnosticLog(file).report(NOW);
        assertEquals("2026-01-03 UTC\n00:00:00 BACKGROUND\n", new String(report, StandardCharsets.UTF_8));
        assertArrayEquals(Files.readAllBytes(file.toPath()), report);
    }

    @Test
    public void midnightAndLegacyRowsKeepAbsoluteAge() throws Exception {
        File file = folder.newFile();
        Files.write(file.toPath(), "2026-01-02T23:59:59.999Z CAMERA_READY\n".getBytes(StandardCharsets.UTF_8));
        var log = new DiagnosticLog(file);
        log.record(NOW, ECHO_SETTING_ON, 0);
        log.record(NOW + 2, ECHO_CALL_OFF, 0);
        String today = "2026-01-03 UTC\n00:00:00 ECHO_SETTING_ON\n00:00:00 ECHO_CALL_OFF\n";
        assertEquals("2026-01-02 UTC\n23:59:59 CAMERA_READY\n" + today, new String(Files.readAllBytes(file.toPath()), StandardCharsets.UTF_8));
        var restarted = new DiagnosticLog(file);
        assertEquals(today, new String(restarted.report(NOW + DiagnosticLog.MAX_AGE_MS - 1), StandardCharsets.UTF_8));
        assertEquals(today, new String(Files.readAllBytes(file.toPath()), StandardCharsets.UTF_8));
    }

    @Test
    public void secondsPreserveOrderAndDurationAfterMigration() throws Exception {
        File file = folder.newFile();
        long now = Instant.parse("2026-01-03T23:19:01Z").toEpochMilli();
        String old = "2026-01-03 UTC\n23:19:01.278 FOREGROUND\n23:19:01.501 CONNECTED_MS 159\n";
        Files.write(file.toPath(), old.getBytes(StandardCharsets.UTF_8));
        var log = new DiagnosticLog(file);
        log.record(now + 999, CAMERA_READY, 0);
        String expected = "2026-01-03 UTC\n23:19:01 FOREGROUND\n23:19:01 CONNECTED_MS 159\n23:19:01 CAMERA_READY\n";
        byte[] data = expected.getBytes(StandardCharsets.UTF_8);
        assertArrayEquals(data, log.report(now + 1_000));
        assertArrayEquals(data, Files.readAllBytes(file.toPath()));
        assertArrayEquals(data, new DiagnosticLog(file).report(now + 1_000));
    }

    @Test
    public void reportIncludesOnlySelectedSettingsAndWholeRows() throws Exception {
        File file = folder.newFile();
        var settings = new DiagnosticLog.Settings(true, List.of("openai", "PRYWATNE", "gemini", "duplex"),
                false, true, true, true, true, ShakeGesture.Sensitivity.HIGH, false, true, false);
        var log = new DiagnosticLog(file, 560);
        for (int i = 0; i < 50; i++) log.record(NOW + i, MIC_STREAMING, 0);
        byte[] report = log.report(NOW + 50, settings);
        String text = new String(report, StandardCharsets.UTF_8);
        assertTrue(report.length <= 560);
        assertTrue(text.contains("ochrona przed echem – włączona"));
        assertTrue(text.contains("GPT Live, Gemini, Duplex"));
        assertTrue(text.contains("Duplex nie (jak Gemini)"));
        assertTrue(text.contains("wysoka czułość"));
        assertFalse(text.contains("PRYWATNE"));
        assertTrue(text.contains("\n2026-01-03 UTC\n00:00:00 MIC_STREAMING\n"));
        assertTrue(text.endsWith("00:00:00 MIC_STREAMING\n"));
        assertFalse(new String(Files.readAllBytes(file.toPath()), StandardCharsets.UTF_8).contains("Ustawienia"));
        var draft = ReportDraft.prepare("Opis", false, () -> log.report(NOW + 50, settings));
        assertNull(draft.attachment());
    }

    @Test
    public void echoRecordsChangesOnly() {
        List<DiagnosticLog.Event> events = new ArrayList<>();
        var monitor = new DiagnosticLog.EchoMonitor(events::add);
        for (boolean state : new boolean[]{false, true, true, true, false, false}) monitor.observe(state);
        assertEquals(List.of(ECHO_BLOCK_START, ECHO_BLOCK_END), events);
    }

    @Test
    public void attachmentProviderRequiresAnExplicitUriGrant() throws Exception {
        DocumentBuilderFactory factory = DocumentBuilderFactory.newInstance();
        factory.setFeature("http://apache.org/xml/features/disallow-doctype-decl", true);
        var providers = factory.newDocumentBuilder().parse(new File("src/main/AndroidManifest.xml"))
                .getElementsByTagName("provider");
        for (int i = 0; i < providers.getLength(); i++) {
            Element provider = (Element) providers.item(i);
            if (!".ReportProvider".equals(provider.getAttribute("android:name"))) continue;
            assertEquals("false", provider.getAttribute("android:exported"));
            assertEquals("true", provider.getAttribute("android:grantUriPermissions"));
            assertEquals("${applicationId}.diagnostics", provider.getAttribute("android:authorities"));
            return;
        }
        fail("Brak dostawcy załączników");
    }
}

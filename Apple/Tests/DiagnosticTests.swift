import XCTest
@testable import Proactiview

final class DiagnosticTests: XCTestCase {
    private let time = Date(timeIntervalSince1970: 1_800_000_000)

    private func testFile() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try FileManager.default.removeItem(at: directory) }
        return directory.appendingPathComponent("events.log")
    }

    func testDobaPonowneUruchomienieIPustaKolejka() async throws {
        let file = try testFile()
        let journal = DiagnosticLog(file: file)
        journal.record(.connectedMs, elapsed: 0.125, at: time)
        journal.record(.microphoneStreaming, at: time.addingTimeInterval(1))
        let before = try await journal.report(at: time.addingTimeInterval(2))
        XCTAssertTrue(String(decoding: before, as: UTF8.self).contains("connectedMs 125\n"))
        let next = DiagnosticLog(file: file)
        let after = try await next.report(at: time.addingTimeInterval(86_400))
        XCTAssertFalse(String(decoding: after, as: UTF8.self).contains("connectedMs"))
        XCTAssertTrue(String(decoding: after, as: UTF8.self).contains("microphoneStreaming"))
        let empty = try await next.report(at: time.addingTimeInterval(86_401))
        XCTAssertTrue(empty.isEmpty)
        XCTAssertEqual(try Data(contentsOf: file), empty)
    }

    func testObaLimityZostawiajaWylaczniePelneWiersze() async throws {
        let file = try testFile()
        XCTAssertEqual(DiagnosticLog.maxBytes, 1_000_000)
        let journal = DiagnosticLog(file: file, limit: 70)
        journal.record(.cameraReady, at: time)
        journal.record(.cameraFront, at: time.addingTimeInterval(1))
        journal.record(.cameraBack, at: time.addingTimeInterval(2))
        let result = try await journal.report(at: time.addingTimeInterval(2))
        XCTAssertLessThanOrEqual(result.count, 70)
        XCTAssertEqual(result, try Data(contentsOf: file))
        let lines = String(decoding: result, as: UTF8.self).split(separator: "\n")
        XCTAssertEqual(lines.count, 3)
        XCTAssertTrue(lines[0].hasSuffix(" UTC"))
        XCTAssertTrue(lines[1].hasSuffix(" cameraFront"))
        XCTAssertTrue(lines[2].hasSuffix(" cameraBack"))
        let after = try await journal.report(at: time.addingTimeInterval(86_401))
        XCTAssertEqual(String(decoding: after, as: UTF8.self), "\(lines[0])\n\(lines[2])\n")
    }

    func testPoZmniejszeniuLimituPozostajeDataNajnowszychWpisow() async throws {
        let file = try testFile()
        let log = DiagnosticLog(file: file)
        for i in 0..<10 { log.record(.cameraReady, at: time.addingTimeInterval(Double(i))) }
        let now = time.addingTimeInterval(10)
        let original = try await log.report(at: now)
        let rows = String(decoding: original, as: UTF8.self).split(separator: "\n")
        let expected = ([rows[0]] + rows.suffix(2)).joined(separator: "\n") + "\n"
        let restored = try await DiagnosticLog(file: file, limit: expected.utf8.count).report(at: now)
        XCTAssertEqual(String(decoding: restored, as: UTF8.self), expected)
        XCTAssertEqual(try Data(contentsOf: file), restored)
    }

    func testDwieDatyPoPolnocyIMigracjaStarszegoDziennika() async throws {
        let file = try testFile()
        let midnight = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-01-03T00:00:00Z"))
        try "2026-01-02T23:59:59.999Z cameraReady\n".write(to: file, atomically: true, encoding: .utf8)
        let log = DiagnosticLog(file: file)
        log.record(.echoSettingOn, at: midnight)
        log.record(.echoCallOff, at: midnight.addingTimeInterval(1))
        let today = "2026-01-03 UTC\n00:00:00 ECHO_SETTING_ON\n00:00:01 ECHO_CALL_OFF\n"
        let data = try await log.report(at: midnight.addingTimeInterval(1))
        XCTAssertEqual(String(decoding: data, as: UTF8.self), "2026-01-02 UTC\n23:59:59 cameraReady\n" + today)
        let after = try await DiagnosticLog(file: file).report(at: midnight.addingTimeInterval(86_400 - 0.0005))
        XCTAssertEqual(String(decoding: after, as: UTF8.self), today)
        XCTAssertEqual(try Data(contentsOf: file), after)
    }

    func testSekundyZachowujaKolejnoscIPomiarPoMigracji() async throws {
        let file = try testFile()
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-01-03T23:19:01Z"))
        let old = "2026-01-03 UTC\n23:19:01.278 appStart\n23:19:01.501 connectedMs 159\n"
        try old.write(to: file, atomically: true, encoding: .utf8)
        let log = DiagnosticLog(file: file)
        log.record(.cameraReady, at: now.addingTimeInterval(0.999))
        let expected = Data("2026-01-03 UTC\n23:19:01 appStart\n23:19:01 connectedMs 159\n23:19:01 cameraReady\n".utf8)
        let report = try await log.report(at: now.addingTimeInterval(1))
        XCTAssertEqual(report, expected)
        XCTAssertEqual(try Data(contentsOf: file), expected)
        let restored = try await DiagnosticLog(file: file).report(at: now.addingTimeInterval(1))
        XCTAssertEqual(restored, expected)
    }

    @MainActor
    func testBezpieczneUstawieniaILimitRaportu() async throws {
        let file = try testFile()
        let log = DiagnosticLog(file: file, limit: 560)
        for i in 0..<50 { log.record(.microphoneStreaming, at: time.addingTimeInterval(Double(i))) }
        let marker = "PRYWATNA_TRESC"
        var settings = AppSettings()
        settings.echoProtection = true
        settings.modelOrder = ["openai", marker, "gemini", "duplex"]
        settings.allowGoogleSearch = false
        settings.duplexUseGemini = true
        settings.allowDuplexSearch = true
        settings.systemInstruction = marker
        settings.voiceName = marker
        settings.captureAlbumName = marker
        settings.callControlPreparedMessage = marker
        let report = try await log.report(at: time.addingTimeInterval(50), settings: DiagnosticSettings(settings))
        let text = String(decoding: report, as: UTF8.self)
        XCTAssertLessThanOrEqual(report.count, 560)
        XCTAssertTrue(text.contains("ochrona przed echem – włączona"))
        XCTAssertTrue(text.contains("GPT Live, Gemini, Duplex"))
        XCTAssertTrue(text.contains("Duplex nie (jak Gemini)"))
        XCTAssertFalse(text.contains(marker))
        XCTAssertTrue(text.contains(" UTC\n"))
        XCTAssertTrue(text.hasSuffix(" microphoneStreaming\n"))
        XCTAssertFalse(try String(contentsOf: file, encoding: .utf8).contains("Ustawienia"))
    }

    func testOchronaRejestrujeTylkoZmianyBlokady() {
        var monitor = EchoMonitor()
        let events = [false, true, true, true, false, false].compactMap { monitor.transition(blocked: $0) }
        XCTAssertEqual(events, [.echoBlockStart, .echoBlockEnd])
    }

    func testNiePobieraTekstuBledowAniObcychWpisow() async throws {
        let file = try testFile()
        let marker = "SYMULOWANA_TRESC_PRYWATNA"
        let journal = DiagnosticLog(file: file)
        journal.record(.failure(GeminiLiveError.service(code: 429, status: marker, message: marker)), at: time)
        let valid = try await journal.report(at: time)
        let line = String(decoding: valid, as: UTF8.self)
        XCTAssertTrue(line.contains("quotaError"))
        XCTAssertFalse(line.contains(marker))
        try (line + line.replacingOccurrences(of: "quotaError", with: marker) +
             line.replacingOccurrences(of: "quotaError", with: "apiError " + marker)).write(
            to: file, atomically: true, encoding: .utf8)
        let restored = try await DiagnosticLog(file: file).report(at: time)
        XCTAssertEqual(restored, valid)
        XCTAssertEqual(try Data(contentsOf: file), valid)
    }

    @MainActor
    func testAdresatOpisIZdarzeniaTrafiajaDoJednejWiadomosci() throws {
        let report = ReportDraft(version: "5.3.4 (1)", data: Data("appStart\ncameraReady\n".utf8),
                                 body: "Zdjęcie + głos?\nPróba #1 &cc=obcy%20tekst")
        let url = try XCTUnwrap(report.mailLink)
        let parsed = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(parsed.scheme, "mailto")
        XCTAssertTrue(parsed.path == AppleSupport.email)
        let fields = try XCTUnwrap(parsed.queryItems)
        XCTAssertEqual(fields.map(\.name), ["subject", "body"])
        XCTAssertEqual(fields.first?.value, report.subject)
        XCTAssertEqual(fields.last?.value, report.body + "\n\n--- Proactiview ---\nappStart\ncameraReady\n")
        XCTAssertTrue(url.absoluteString.contains("%2B"))
        XCTAssertNil(parsed.fragment)
    }

    @MainActor
    func testWylaczenieLogowPomijaOdczytIZalacznikNawetPrzyDlugimOpisie() async throws {
        for text in ["Opis bez logów.\nDrugi wiersz.", String(repeating: "ź", count: 5000)] {
            let report = try await ReportDraft.prepare(version: "1", body: text, includeLogs: false) {
                XCTFail("Dziennik nie powinien być otwierany przy wyłączonych logach.")
                return Data("appStart".utf8)
            }
            XCTAssertTrue(report.data.isEmpty)
            XCTAssertNil(report.attachmentURL)
            XCTAssertEqual(report.body, text)
            if text.count == 5000 {
                XCTAssertNil(report.mailLink)
            } else {
                let url = try XCTUnwrap(report.mailLink)
                let parsed = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
                XCTAssertEqual(parsed.queryItems?.first(where: { $0.name == "body" })?.value, text)
            }
        }
    }

    @MainActor
    func testWlaczenieLogowDolaczaDziennikDoOpisuLubPliku() async throws {
        let short = try await ReportDraft.prepare(version: "1", body: "Opis", includeLogs: true) {
            Data("cameraReady\n".utf8)
        }
        let link = try XCTUnwrap(short.mailLink)
        let fields = URLComponents(url: link, resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertEqual(fields?.first(where: { $0.name == "body" })?.value, "Opis\n\n--- Proactiview ---\ncameraReady\n")
        let long = try await ReportDraft.prepare(version: "1", body: "Opis", includeLogs: true) {
            Data(repeating: 65, count: DiagnosticLog.maxBytes)
        }
        XCTAssertNil(long.mailLink)
        XCTAssertEqual(long.attachmentURL?.lastPathComponent, "Proactiview.txt")
    }

    @MainActor
    func testObszernyRaportNieTworzyUcietegoLinku() {
        let log = Data(repeating: 65, count: DiagnosticLog.maxBytes)
        let report = ReportDraft(version: "1", data: log, body: "Test")
        XCTAssertNil(report.mailLink)
        XCTAssertEqual(report.data.count, DiagnosticLog.maxBytes)
        let longText = ReportDraft(version: "1", data: Data(), body: String(repeating: "ź", count: 5000))
        XCTAssertNil(longText.mailLink)
    }

    @MainActor
    func testBrakHistoriiPrzyZmianieModeluINastepnaZwyklaRozmowa() async throws {
        let file = try testFile()
        let store = ConversationStore(fileURL: file)
        let model = AppModel(store: store)
        let test = Conversation(name: "Próba", transcript: [.init(gemini: false, text: "Test lokalny")])
        model.prepareConversation(continuing: nil, switching: false, saveHistory: false)
        for _ in 0..<3 {
            model.prepareConversation(continuing: test, switching: true, saveHistory: true)
            XCTAssertEqual(model.liveTranscript, test.transcript)
        }
        await model.saveLiveConversationIfNeeded()
        XCTAssertTrue(model.conversations.isEmpty)
        XCTAssertTrue(model.liveTranscript.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        model.prepareConversation(continuing: test, switching: false, saveHistory: true)
        await model.saveLiveConversationIfNeeded()
        let saved = try await store.load()
        XCTAssertEqual(saved.count, 1)
        XCTAssertEqual(saved.first?.transcript, test.transcript)
    }
}

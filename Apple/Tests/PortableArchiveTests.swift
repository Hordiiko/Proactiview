import XCTest
@testable import Proactiview

final class PortableArchiveTests: XCTestCase {
    #if os(iOS)
    func testGotoweSkrotyKorzystajaZBiezacychPrzypisan() {
        XCTAssertEqual(ProactiviewShortcuts.appShortcuts.count, 3)
        var settings = AppSettings()
        XCTAssertEqual(IOSCallShortcutSlot.first.action(in: settings), .capture)
        XCTAssertEqual(IOSCallShortcutSlot.second.action(in: settings), .end)

        settings.firstCallShortcut = .message
        settings.secondCallShortcut = .microphone
        XCTAssertEqual(IOSCallShortcutSlot.first.action(in: settings), .message)
        XCTAssertEqual(IOSCallShortcutSlot.second.action(in: settings), .microphone)
    }
    #endif

    func testExtraCallCommandsAreOptionalAndSurviveSettingsRoundTrip() throws {
        let optional: [CallControlCommand] = [.microphone, .camera, .lens, .end]
        var settings = AppSettings()
        XCTAssertTrue(settings.callControlListsLinked)
        XCTAssertEqual(settings.callControlMenuCommands.last, .transcript)
        XCTAssertEqual(settings.callControlAccessibilityCommands, settings.callControlMenuCommands)
        XCTAssertEqual(settings.callControlActionCommands.last, .transcript)
        for command in optional {
            XCTAssertTrue(CallControlCommand.platformCommands.contains(command))
            XCTAssertFalse(settings.callControlMenuCommands.contains(command))
            XCTAssertFalse(settings.callControlActionCommands.contains(command))
        }
        settings.callControlListsLinked = false
        settings.callControlMenuCommands = optional
        settings.callControlActionCommands = [.microphone, .end]
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual(decoded.callControlMenuCommands, optional)
        XCTAssertEqual(decoded.callControlActionCommands, [.microphone, .end])
        XCTAssertFalse(decoded.hasTranscriptControl)
    }

    func testTranskrypcjaTrafiaDoStarszychUkladowTylkoRaz() throws {
        let json = Data(#"{"callControlListsLinked":false,"callControlMenuCommands":["model","photo"],"callControlActionCommands":["transcript","microphone","transcript"]}"#.utf8)
        var settings = try JSONDecoder().decode(AppSettings.self, from: json)
        XCTAssertEqual(settings.callControlMenuCommands, [.model, .photo, .transcript])
        XCTAssertEqual(settings.callControlAccessibilityCommands, [.transcript, .microphone])
        settings.callControlMenuCommands.removeLast()
        let saved = try JSONEncoder().encode(settings)
        var restored = try JSONDecoder().decode(AppSettings.self, from: saved)
        XCTAssertEqual(restored.callControlMenuCommands, [.model, .photo])
        XCTAssertTrue(restored.hasTranscriptControl)
        restored.callControlListsLinked = true
        XCTAssertFalse(restored.hasTranscriptControl)
        let other = Data(#"{"callControlMenuCommands":["transcript","photo"],"callControlActionCommands":[]}"#.utf8)
        let linked = try JSONDecoder().decode(AppSettings.self, from: other)
        XCTAssertEqual(linked.callControlAccessibilityCommands, [.transcript, .photo])
        XCTAssertEqual(linked.callControlActionCommands, [.transcript])
    }

    func testLegacySystemInstructionIsKeptForBothProviders() throws {
        let data = Data(#"{"languageCode":"en","systemInstruction":"Keep my instruction."}"#.utf8)
        let settings = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(settings.systemInstruction, "Keep my instruction.")
        XCTAssertEqual(settings.openAiSystemInstruction, "Keep my instruction.")
    }

    @MainActor
    func testOpenAiServiceKeepsTheProviderAndRedactsErrorMessage() {
        let body = Data(#"{"error":{"code":"invalid_api_key","message":"The credential was rejected."}}"#.utf8)
        let failure = OpenAiLiveTransport.serviceError(code: 401, body: body)
        XCTAssertEqual(failure, .openAiService(code: 401, reason: "invalid_api_key"))
        XCTAssertFalse(failure.isQuotaOrBillingError)
        XCTAssertTrue(GeminiLiveError.openAiService(code: 429, reason: "insufficient_quota").isQuotaOrBillingError)
    }

    func testWyczerpaneKredytySaRozpoznawaneJakoBladRozliczen() {
        let error = GeminiLiveError.service(
            code: 1011,
            status: "WebSocket",
            message: "Your prepayment credits are depleted."
        )
        XCTAssertTrue(error.isQuotaOrBillingError)
    }

    func testNieprawidlowyKluczNieJestBledemRozliczen() {
        let error = GeminiLiveError.service(code: 1008, status: "PERMISSION_DENIED", message: "Invalid API key")
        XCTAssertFalse(error.isQuotaOrBillingError)
    }

    func testImportujeFormatProactiviewWersjaPierwsza() throws {
        let json = #"""
        {
          "format": "Proactiview",
          "version": 1,
          "settings": {
            "apiKey": "testowy-klucz",
            "voice": "Kore",
            "language": "pl",
            "windowsCameraId": "",
            "echoProtection": true,
            "prompts": {"pl": "Pomagaj zwięźle."}
          },
          "conversations": [{
            "id": "1BB447ED-1D39-4B8F-A708-B018FF9A7F87",
            "updatedAt": 1796515200000,
            "name": "Próba",
            "favorite": true,
            "transcript": [
              {"gemini": false, "text": "Co widzisz?"},
              {"gemini": true, "text": "Widzę drzwi."}
            ]
          }]
        }
        """#

        let archive = try JSONDecoder().decode(PortableArchive.self, from: Data(json.utf8))
        try archive.validate()

        XCTAssertEqual(archive.conversations.count, 1)
        XCTAssertEqual(archive.conversations[0].transcript.count, 2)
        XCTAssertEqual(archive.settings.language, "pl")
    }

    func testOdrzucaNieznanaWersje() throws {
        let archive = PortableArchive(
            format: "Proactiview",
            version: 2,
            settings: PortableSettings(),
            conversations: []
        )
        XCTAssertThrowsError(try archive.validate()) { error in
            XCTAssertEqual(error as? ArchiveError, .unsupportedVersion(2))
        }
    }

    func testStanPolaczeniaMaNazweDlaVoiceOver() {
        XCTAssertEqual(CallState.connected.accessibilityDescription, L("call.state_connected"))
        XCTAssertTrue(CallState.failed("brak sieci").accessibilityDescription.contains("brak sieci"))
    }

    func testKonfiguracjaGeminiDeklarujeTylkoDostepneFunkcje() throws {
        let configuration = GeminiLiveConfiguration(
            instruction: "Opisuj otoczenie.",
            voiceName: "Kore",
            history: []
        )
        let root = try XCTUnwrap(
            JSONSerialization.jsonObject(with: configuration.setupMessage()) as? [String: Any]
        )
        let setup = try XCTUnwrap(root["setup"] as? [String: Any])
        let proactivity = try XCTUnwrap(setup["proactivity"] as? [String: Any])
        let generation = try XCTUnwrap(setup["generationConfig"] as? [String: Any])

        XCTAssertEqual(setup["model"] as? String, "models/gemini-4-live")
        XCTAssertEqual(proactivity["proactiveAudio"] as? Bool, true)
        XCTAssertEqual(proactivity["proactiveVideo"] as? Bool, false)
        let tools = try XCTUnwrap(setup["tools"] as? [[String: Any]])
        let declarations = try XCTUnwrap(tools.first?["functionDeclarations"] as? [[String: Any]])
        XCTAssertEqual(declarations.compactMap { $0["name"] as? String }, ["end_call"])
        XCTAssertEqual(generation["responseModalities"] as? [String], ["AUDIO"])

        let cameraConfiguration = GeminiLiveConfiguration(
            instruction: "Opisuj otoczenie.",
            voiceName: "Kore",
            history: [],
            videoEnabled: true,
            lightControlEnabled: true
        )
        let cameraRoot = try XCTUnwrap(
            JSONSerialization.jsonObject(with: cameraConfiguration.setupMessage()) as? [String: Any]
        )
        let cameraSetup = try XCTUnwrap(cameraRoot["setup"] as? [String: Any])
        let cameraProactivity = try XCTUnwrap(cameraSetup["proactivity"] as? [String: Any])
        XCTAssertEqual(cameraProactivity["proactiveVideo"] as? Bool, true)
        let cameraTools = try XCTUnwrap(cameraSetup["tools"] as? [[String: Any]])
        let cameraDeclarations = try XCTUnwrap(
            cameraTools.first?["functionDeclarations"] as? [[String: Any]]
        )
        XCTAssertEqual(
            cameraDeclarations.compactMap { $0["name"] as? String },
            ["get_device_light", "set_device_light", "end_call"]
        )

        let statusTool = try XCTUnwrap(cameraDeclarations.first)
        XCTAssertEqual(statusTool["behavior"] as? String, "BLOCKING")

        let photoConfiguration = GeminiLiveConfiguration(
            instruction: "Opisuj otoczenie.",
            voiceName: "Kore",
            history: [],
            videoEnabled: true,
            photoCaptureAvailable: true
        )
        let photoRoot = try XCTUnwrap(
            JSONSerialization.jsonObject(with: photoConfiguration.setupMessage()) as? [String: Any]
        )
        let photoSetup = try XCTUnwrap(photoRoot["setup"] as? [String: Any])
        let photoTools = try XCTUnwrap(photoSetup["tools"] as? [[String: Any]])
        let photoDeclarations = try XCTUnwrap(
            photoTools.first?["functionDeclarations"] as? [[String: Any]]
        )
        XCTAssertEqual(
            photoDeclarations.compactMap { $0["name"] as? String },
            ["end_call", "take_photo"]
        )
    }

    func testParserOdczytujeTranskrypcjeAudioIWznowienie() throws {
        let audio = Data([1, 2, 3, 4])
        let json: [String: Any] = [
            "sessionResumptionUpdate": ["resumable": true, "newHandle": "uchwyt"],
            "serverContent": [
                "inputTranscription": ["text": "Pytanie"],
                "outputTranscription": ["text": "Odpowiedź"],
                "modelTurn": ["parts": [[
                    "inlineData": ["mimeType": "audio/pcm;rate=24000", "data": audio.base64EncodedString()]
                ]]],
                "turnComplete": true
            ]
        ]
        let parsed = try GeminiServerMessage.parse(JSONSerialization.data(withJSONObject: json))

        XCTAssertEqual(parsed.resumptionHandle, "uchwyt")
        XCTAssertEqual(parsed.inputTranscript, "Pytanie")
        XCTAssertEqual(parsed.outputTranscript, "Odpowiedź")
        XCTAssertEqual(parsed.audioChunks, [audio])
        XCTAssertTrue(parsed.turnComplete)
    }

    func testHistoriaJestOgraniczonaBezUszkadzaniaZnakow() {
        let longText = String(repeating: "ą", count: GeminiLiveConfiguration.historyCharacterLimit + 10)
        let configuration = GeminiLiveConfiguration(
            instruction: "",
            voiceName: "",
            history: [TranscriptEntry(gemini: false, text: longText)]
        )
        let turns = configuration.recentTurns()
        let parts = turns.first?["parts"] as? [[String: String]]

        XCTAssertEqual(parts?.first?["text"]?.count, GeminiLiveConfiguration.historyCharacterLimit)
    }

    func testFormatyAudioSaZgodneZGeminiLive() {
        XCTAssertEqual(LiveAudioEngine.inputSampleRate, 16_000)
        XCTAssertEqual(LiveAudioEngine.outputSampleRate, 24_000)
    }

    func testWyszukiwanieGoogleJestDeklarowaneTylkoPoWlaczeniu() throws {
        let configuration = GeminiLiveConfiguration(
            instruction: "Pomagaj zwięźle.",
            voiceName: "",
            history: [],
            allowGoogleSearch: true
        )
        let root = try XCTUnwrap(
            JSONSerialization.jsonObject(with: configuration.setupMessage()) as? [String: Any]
        )
        let setup = try XCTUnwrap(root["setup"] as? [String: Any])
        let tools = try XCTUnwrap(setup["tools"] as? [[String: Any]])
        let declarations = try XCTUnwrap(tools.first?["functionDeclarations"] as? [[String: Any]])
        XCTAssertEqual(declarations.compactMap { $0["name"] as? String }, ["end_call", "search_web"])
    }

    func testKonfiguracjaDuplexJestZgodnaZInterfejsemInteractions() throws {
        let configuration = GeminiLiveConfiguration(
            instruction: "Pomagaj zwięźle.",
            voiceName: "Kore",
            history: [TranscriptEntry(gemini: false, text: "Poprzednie pytanie")],
            videoEnabled: true,
            lightControlEnabled: true,
            allowGoogleSearch: true,
            useDuplex: true
        )
        let root = try XCTUnwrap(
            JSONSerialization.jsonObject(with: DuplexProtocol.setup(configuration)) as? [String: Any]
        )

        XCTAssertEqual(root["event_type"] as? String, "interaction.create")
        XCTAssertEqual(root["model"] as? String, "gemini-live-duplex-1")
        XCTAssertEqual(root["store"] as? Bool, false)
        XCTAssertTrue((root["system_instruction"] as? String)?.contains("Poprzednie pytanie") == true)

        let generation = try XCTUnwrap(root["generation_config"] as? [String: Any])
        XCTAssertEqual(generation["thinking_level"] as? String, "low")
        let speech = try XCTUnwrap(generation["speech_config"] as? [[String: Any]])
        let selectedVoice = speech.first?["voice"] as? String
        XCTAssertEqual(selectedVoice, "Kore")

        let tools = try XCTUnwrap(root["tools"] as? [[String: Any]])
        XCTAssertTrue(tools.contains { $0["type"] as? String == "google_search" })
        let functions = tools.filter { $0["type"] as? String == "function" }
        XCTAssertEqual(functions.compactMap { $0["name"] as? String }, ["get_device_light", "set_device_light", "end_call"])
        XCTAssertTrue(functions.allSatisfy { $0["behavior"] == nil })
    }

    func testKolejnoscModeliUsuwaDuplikatyIUzupełniaBraki() {
        XCTAssertEqual(
            AppSettings.normalizedOrder(["openai", "openai", "nieznany"], preferred: "gemini"),
            ["openai", "gemini", "duplex"]
        )
    }
}

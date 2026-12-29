import XCTest
import WebKit
@testable import Proactiview

final class LiveMediaTests: XCTestCase {
    @MainActor
    func testKontynuowanejRozmowyNieMoznaUsunacPodczasPauzy() async {
        let model = AppModel()
        let conversation = Conversation(name: "Próba")
        model.prepareConversation(continuing: conversation, switching: false, saveHistory: true)
        model.callState = .connected
        await model.setInterruption(.otherTab, active: true)?.value
        XCTAssertFalse(model.canDeleteConversation(conversation.id))
        XCTAssertTrue(model.canDeleteConversation(UUID()))
        model.callState = .ended
        XCTAssertTrue(model.canDeleteConversation(conversation.id))
    }

    func testZakladkiSaDomyslnieUkryteTakzePoAktualizacji() throws {
        let decoder = JSONDecoder()
        var settings = try decoder.decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertFalse(settings.showTabsDuringCall)
        settings.showTabsDuringCall = true
        let data = try JSONEncoder().encode(settings)
        XCTAssertTrue(try decoder.decode(AppSettings.self, from: data).showTabsDuringCall)
    }

    func testOdnowienieZalezyTylkoOdBiezacegoModelu() {
        var settings = AppSettings()
        let gemini = settings.liveOptions(for: "gemini")
        let openAI = settings.liveOptions(for: "openai")
        let duplex = settings.liveOptions(for: "duplex")
        settings.showTabsDuringCall = true
        settings.echoProtection.toggle()
        settings.modelOrder.reverse()
        settings.duplexVoice = "Kore"
        XCTAssertEqual(duplex, settings.liveOptions(for: "duplex"))
        settings.openAiVoice = "alloy"
        XCTAssertNotEqual(openAI, settings.liveOptions(for: "openai"))
        XCTAssertEqual(gemini, settings.liveOptions(for: "gemini"))
        settings.allowGoogleSearch.toggle()
        XCTAssertNotEqual(gemini, settings.liveOptions(for: "gemini"))
        XCTAssertNotEqual(duplex, settings.liveOptions(for: "duplex"))
        settings.duplexUseGemini = false
        let independent = settings.liveOptions(for: "duplex")
        settings.voiceName = "Puck"
        settings.systemInstruction = "Próba"
        XCTAssertEqual(independent, settings.liveOptions(for: "duplex"))
        settings.duplexSystemInstruction = "Próba"
        XCTAssertNotEqual(independent, settings.liveOptions(for: "duplex"))
    }

    func testPauzaBlokujeDzwiekIObrazPrzedKolejkaGemini() async throws {
        // Bez sieci transport odrzuca każdy obraz i raportuje co 25. pakiet audio.
        // Podczas pauzy dane w ogóle nie powinny dotrzeć do tej kolejki.
        let transport = GeminiLiveTransport()
        let events = await transport.eventStream()
        for paused in [true, false] {
            if paused { await transport.suspendMedia() }
            else { await transport.resumeMedia(microphoneEnabled: true) }
            for _ in 0..<25 { await transport.sendAudio(Data([0, 0])) }
            await transport.sendVideo(Data([1]))
        }
        await transport.close()
        var counts: [String: Int] = [:]
        for try await event in events {
            if case let .mediaDropped(type, count) = event { counts[type] = count }
        }
        XCTAssertEqual(counts, ["audio": 25, "wideo": 1])
    }

    @MainActor
    func testZakladkiNieWznawiajaWyciszonegoMikrofonu() async {
        let transport = GeminiLiveTransport()
        let model = AppModel(transport: transport)
        XCTAssertNil(model.setInterruption(.otherTab, active: true))
        model.callState = .connected
        model.toggleMicrophone(playSound: false)
        model.isTranscriptVisible = true
        await model.setInterruption(.otherTab, active: true)?.value
        await model.setInterruption(.otherTab, active: true)?.value
        let paused = await transport.mediaSuspended
        XCTAssertTrue(paused)
        XCTAssertTrue(model.isMediaSuspended)
        model.toggleMicrophone()
        await model.handleShakeGesture()
        XCTAssertFalse(model.isShakePaused)
        XCTAssertFalse(model.isMicrophoneEnabled)
        await model.setInterruption(.otherTab, active: false)?.value
        let resumed = await transport.mediaSuspended
        XCTAssertFalse(resumed)
        XCTAssertFalse(model.isMediaSuspended)
        XCTAssertFalse(model.isMicrophoneEnabled)
        XCTAssertTrue(model.isTranscriptVisible)
        XCTAssertEqual(model.callState, .connected)
    }

    @MainActor
    func testPowrotNieCofaPauzyPoPotrzasnieciu() async {
        let model = AppModel()
        model.callState = .connected
        await model.handleShakeGesture()
        await model.setInterruption(.otherTab, active: true)?.value
        await model.setInterruption(.otherTab, active: false)?.value
        XCTAssertTrue(model.isShakePaused)
        XCTAssertFalse(model.isMicrophoneEnabled)
        await model.handleShakeGesture()
        XCTAssertFalse(model.isShakePaused)
        XCTAssertTrue(model.isMicrophoneEnabled)
    }

    @MainActor
    func testTelefonIZakladkiWKazdejKolejnosci() async {
        for homeFirst in [true, false] {
            let transport = GeminiLiveTransport()
            let model = AppModel(transport: transport)
            model.callState = .connecting
            let first: AppModel.Interruption = homeFirst ? .otherTab : .phoneCall
            let last: AppModel.Interruption = homeFirst ? .phoneCall : .otherTab
            await model.setInterruption(first, active: true)?.value
            model.callState = .connected
            await model.setInterruption(last, active: true)?.value
            await model.setInterruption(.audioSession, active: true)?.value
            await model.setInterruption(first, active: false)?.value
            await model.setInterruption(.audioSession, active: false)?.value
            let paused = await transport.mediaSuspended
            XCTAssertTrue(paused)
            XCTAssertTrue(model.isMediaSuspended)
            await model.setInterruption(last, active: false)?.value
            let resumed = await transport.mediaSuspended
            XCTAssertFalse(resumed)
            XCTAssertTrue(model.isMicrophoneEnabled)
            XCTAssertFalse(model.isMediaSuspended)
        }
    }

    @MainActor
    func testSzybkieZmianyZakladekIRozlaczenie() async {
        let transport = GeminiLiveTransport()
        let model = AppModel(transport: transport)
        model.callState = .connected
        for _ in 0..<4 {
            model.setInterruption(.otherTab, active: true)
            model.setInterruption(.otherTab, active: false)
        }
        await model.setInterruption(.otherTab, active: true)?.value
        let suspended = await transport.mediaSuspended
        XCTAssertTrue(suspended)
        XCTAssertTrue(model.isMediaSuspended)
        await model.endConversation()
        XCTAssertFalse(model.isMediaSuspended)
        XCTAssertNil(model.setInterruption(.otherTab, active: false))
        let closed = await transport.mediaSuspended
        XCTAssertFalse(closed)
        XCTAssertFalse(model.isCallActive)
    }

    @MainActor
    func testPauzaOdlaczaTorWebRTCIPrzywracaStanMikrofonu() async throws {
        // Prawdziwy nadajnik WebRTC z lokalnym źródłem Web Audio, bez urządzeń i sieci.
        for duplex in [false, true] {
            let file = duplex ? "DuplexMedia" : "OpenAiMedia"
            let bridge = duplex ? "duplex" : "liveMedia"
            let url = try XCTUnwrap(Bundle.main.url(forResource: file, withExtension: "html"))
            let config = WKWebViewConfiguration()
            config.websiteDataStore = .nonPersistent()
            try OpenAiLiveTransport.installReplyPause(on: config)
            let loaded = expectation(description: "Załadowano \(file)")
            let observer = PageObserver(loaded)
            config.userContentController.add(observer, name: bridge)
            let view = WKWebView(frame: .zero, configuration: config)
            defer { config.userContentController.removeScriptMessageHandler(forName: bridge) }
            view.loadHTMLString(try String(contentsOf: url, encoding: .utf8),
                                baseURL: URL(string: "https://proactiview.invalid/test"))
            await fulfillment(of: [loaded], timeout: 10)
            let result = try await view.callAsyncJavaScript("""
                const ctx = new AudioContext();
                const source = ctx.createMediaStreamDestination().stream;
                const track = source.getAudioTracks()[0];
                const testPeer = new RTCPeerConnection();
                micSender = testPeer.addTrack(track, source);
                if (duplex) {
                    stream = source;
                    channel = { readyState: 'open' };
                } else {
                    microphone = source;
                    remotePlayback = document.createElement('audio');
                    ready = true;
                }
                const output = duplex ? player : remotePlayback;
                async function change(pause, enabled, token) {
                    if (duplex) window.receiveDuplex({kind:'audio', paused:pause, enabled});
                    else await window.receiveLiveMedia({kind:pause ? 'pause-session-audio' : 'resume-audio', token, enabled});
                    for (let n = 0; n < 60 && (micSender.track === null) !== pause; n++)
                        await new Promise(resolve => setTimeout(resolve, 10));
                    return (pause ? micSender.track === null : micSender.track === track)
                        && track.enabled === (enabled && !pause) && output.muted === pause;
                }
                const ok = await change(true, true, 1) && await change(false, true, 1)
                    && await change(true, false, 2) && await change(false, false, 2);
                testPeer.close();
                track.stop();
                await ctx.close();
                return ok;
                """, arguments: ["duplex": duplex], in: nil, contentWorld: .page)
            XCTAssertEqual(result as? Bool, true, file)
        }
    }

    @MainActor
    private final class PageObserver: NSObject, WKScriptMessageHandler {
        private let loaded: XCTestExpectation
        init(_ loaded: XCTestExpectation) { self.loaded = loaded }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            if (message.body as? [String: Any])?["kind"] as? String == "loaded" { loaded.fulfill() }
        }
    }

    @MainActor
    func testBundledTransportCreatesAnOfferWithoutOpeningDevices() async throws {
        let resource = try XCTUnwrap(Bundle.main.url(forResource: "OpenAiMedia", withExtension: "html"))
        let offered = expectation(description: "The bundled media page returns a WebRTC offer")
        let bridge = MediaOfferObserver(offered: offered)
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(bridge, name: "liveMedia")
        let view = WKWebView(frame: CGRect(x: 0, y: 0, width: 1, height: 1), configuration: config)
        OpenAiLiveTransport.attachMediaView(view)
        bridge.view = view
        let page = URL(string: "https://proactiview.invalid/live.html")!
        view.loadHTMLString(try String(contentsOf: resource, encoding: .utf8), baseURL: page)
        defer {
            config.userContentController.removeScriptMessageHandler(forName: "liveMedia")
            view.removeFromSuperview()
        }

        await fulfillment(of: [offered], timeout: 22)
        let phase = try? await view.evaluateJavaScript("window.liveMediaPhase || document.readyState")
        let sdp = try XCTUnwrap(bridge.offer, "WebKit stopped during \(String(describing: phase))")
        XCTAssertTrue(sdp.contains("m=audio"))
        XCTAssertTrue(sdp.contains("m=application"))
        _ = try? await view.evaluateJavaScript("window.receiveLiveMedia({kind:'dispose'})")
    }

    @MainActor
    private final class MediaOfferObserver: NSObject, WKScriptMessageHandler {
        weak var view: WKWebView?
        var offer: String?
        private let offered: XCTestExpectation

        init(offered: XCTestExpectation) { self.offered = offered }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame, let data = message.body as? [String: Any] else { return }
            switch data["kind"] as? String {
            case "loaded": view?.evaluateJavaScript(
                "window.receiveLiveMedia({kind:'open', withoutDevices:true})",
                completionHandler: nil
            )
            case "offer":
                offer = data["sdp"] as? String
                offered.fulfill()
            case "failed":
                XCTFail("WebKit failed to initialize the bundled live media page")
                offered.fulfill()
            default: break
            }
        }
    }
}

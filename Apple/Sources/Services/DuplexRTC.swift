#if os(iOS)
import Foundation
import WebKit

private final class DuplexRedirectGuard: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
}

@MainActor
final class DuplexRTC: NSObject, WKScriptMessageHandler, WKUIDelegate, WKNavigationDelegate {
    typealias Output = AsyncThrowingStream<GeminiLiveTransport.Event, Error>.Continuation
    private let output: Output
    private var key: String
    private let creation: Data
    private var interaction: String?
    private var web: WKWebView?
    private var timeout: Task<Void, Never>?
    private var setup: Task<Void, Never>?
    private var closed = false
    private var ready = false
    private var pageLoaded = false
    private var enabled = false
    private var paused = false
    private var duplexTranscripts: [String: (model: Bool, text: String)] = [:]
    private static let page = URL(string: "https://proactiview.invalid/duplex.html")!
    private let session = URLSession(configuration: .ephemeral, delegate: DuplexRedirectGuard(), delegateQueue: nil)

    init(key: String, creation: Data, output: Output) {
        self.key = key
        self.creation = creation
        self.output = output
    }

    func start() throws {
        guard !closed, let resource = Bundle.main.url(forResource: "DuplexMedia", withExtension: "html") else {
            throw GeminiLiveError.invalidResponse
        }
        let html = try String(contentsOf: resource, encoding: .utf8)
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.mediaTypesRequiringUserActionForPlayback = []
        config.allowsInlineMediaPlayback = true
        config.userContentController.add(self, name: "duplex")
        try OpenAiLiveTransport.installReplyPause(on: config)
        let view = WKWebView(frame: CGRect(x: 0, y: 0, width: 1, height: 1), configuration: config)
        view.navigationDelegate = self
        view.uiDelegate = self
        OpenAiLiveTransport.attachMediaView(view)
        web = view
        view.loadHTMLString(html, baseURL: Self.page)
        armTimeout()
    }

    private func armTimeout() {
        timeout?.cancel()
        timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(45))
            if !Task.isCancelled { self?.fail(GeminiLiveError.disconnected) }
        }
    }

    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping (WKPermissionDecision) -> Void
    ) {
        decisionHandler(!closed && frame.isMainFrame && type == .microphone ? .grant : .deny)
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let url = action.request.url
        decisionHandler(action.targetFrame?.isMainFrame == true &&
            (url == Self.page || url?.absoluteString == "about:blank") ? .allow : .cancel)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { fail(GeminiLiveError.disconnected) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { fail(error) }

    // Klucz użytkownika pozostaje po stronie natywnej. WebKit dostaje wyłącznie odpowiedź SDP.
    private func request(_ suffix: String, body: Data, field: String) async throws -> String {
        try Task.checkCancellation()
        guard !closed, let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/interactions" + suffix) else {
            throw GeminiLiveError.disconnected
        }
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.httpMethod = "POST"
        req.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = body
        let (data, response) = try await session.data(for: req)
        try Task.checkCancellation()
        guard let http = response as? HTTPURLResponse else { throw GeminiLiveError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            throw GeminiLiveError.service(code: http.statusCode, status: "", message: "")
        }
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let value = object[field] as? String, !value.isEmpty else { throw GeminiLiveError.invalidResponse }
        return value
    }

    private func negotiate(_ offer: String) async {
        do {
            if interaction == nil { interaction = try await request("", body: creation, field: "id") }
            guard let id = interaction, id != ".", id != "..",
                  let escaped = id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) else {
                throw GeminiLiveError.invalidResponse
            }
            let body = try JSONSerialization.data(withJSONObject: ["offer_sdp": offer])
            let answer = try await request("/" + escaped + ":webrtc", body: body, field: "answer_sdp")
            post(["kind": "answer", "sdp": answer])
        } catch { if !Task.isCancelled { fail(error) } }
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard !closed, message.frameInfo.isMainFrame, let value = message.body as? [String: Any],
              let kind = value["kind"] as? String else { return }
        switch kind {
        case "loaded":
            pageLoaded = true
            syncAudio()
            post(["kind": "open"])
        case "offer":
            guard let sdp = value["sdp"] as? String else { return }
            setup = Task { [weak self] in await self?.negotiate(sdp) }
        case "ready":
            guard !ready else { return }
            ready = true
            timeout?.cancel()
            syncAudio()
            output.yield(.connected)
        case "event": if let event = value["event"] as? [String: Any] { handle(event) }
        case "dropped": output.yield(.mediaDropped("wideo", 1))
        case "reply-muted": output.yield(.replyFinished)
        case "failure": fail(GeminiLiveError.disconnected)
        default: break
        }
    }

    private func handle(_ event: [String: Any]) {
        switch event["event_type"] as? String {
        case "output.transcript.start":
            guard let id = event["transcript_id"] as? String, let source = event["source"] as? String,
                  source == "user" || source == "model" else { return }
            duplexTranscripts[id] = (source == "model", "")
        case "output.transcript.delta":
            guard event["transcription_type"] as? String != "interim",
                  let id = event["transcript_id"] as? String,
                  let delta = event["text"] as? String else { return }
            duplexTranscripts[id]?.text.append(delta)
        case "output.transcript.stop":
            guard let id = event["transcript_id"] as? String,
                  let entry = duplexTranscripts.removeValue(forKey: id), !entry.text.isEmpty else { return }
            output.yield(entry.model ? .outputTranscript(entry.text) : .inputTranscript(entry.text))
            output.yield(.turnComplete)
        case "function_call":
            if let call = DuplexProtocol.toolCall(event) { output.yield(.toolRequested(call)) }
        case "output.audio.stop":
            output.yield(.replyFinished)
        case "interaction.completed", "interaction.cancelled":
            output.yield(.ended)
            return
        case "interaction.requires_reconnection":
            guard ready else { return }
            ready = false
            output.yield(.reconnecting)
            armTimeout()
            post(["kind": "reconnect"])
        case "error":
            let code = String(describing: (event["error"] as? [String: Any])?["code"] ?? "").lowercased()
            if ["quota", "rate_limit", "balance", "429"].contains(where: { code.contains($0) }) {
                fail(GeminiLiveError.service(code: 429, status: "", message: ""))
            } else { fail(GeminiLiveError.invalidResponse) }
        default: break
        }
    }

    func microphone(_ value: Bool) { enabled = value; syncAudio() }
    func suspendMedia() { paused = true; syncAudio() }
    func resumeMedia(microphoneEnabled: Bool) {
        enabled = microphoneEnabled
        paused = false
        syncAudio()
    }
    func setReplyPaused(_ paused: Bool) {
        if ready { post(["kind": "reply-pause", "paused": paused]) }
    }
    private func syncAudio() {
        if pageLoaded && !closed { post(["kind": "audio", "enabled": enabled, "paused": paused]) }
    }
    func video(_ data: Data) {
        if ready && !paused { post(["kind": "frame", "data": data.base64EncodedString()]) }
    }
    func stopVideo() { if ready { post(["kind": "stopVideo"]) } }
    func send(_ data: Data) throws {
        guard ready else { throw GeminiLiveError.disconnected }
        post(["kind": "send", "data": String(decoding: data, as: UTF8.self)])
    }
    private func post(_ value: [String: Any]) {
        guard let web, let data = try? JSONSerialization.data(withJSONObject: value) else { return }
        web.evaluateJavaScript("void window.receiveDuplex(" + String(decoding: data, as: UTF8.self) + ")") { [weak self] _, error in
            if error != nil { self?.fail(GeminiLiveError.disconnected) }
        }
    }
    private func fail(_ error: Error) {
        guard !closed else { return }
        close()
        output.finish(throwing: error)
    }
    func close() {
        guard !closed else { return }
        closed = true
        ready = false
        key = ""
        timeout?.cancel()
        setup?.cancel()
        session.invalidateAndCancel()
        guard let view = web else { return }
        post(["kind": "close"])
        web = nil
        view.configuration.userContentController.removeScriptMessageHandler(forName: "duplex")
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            view.stopLoading()
            view.removeFromSuperview()
        }
    }
}
#endif

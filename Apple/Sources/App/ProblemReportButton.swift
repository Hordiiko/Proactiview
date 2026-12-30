import SwiftUI
#if os(iOS)
import Intents
#else
import AppKit
#endif

struct ProblemReportButton: View {
    let version: String
    @State private var showingEditor = false
    @AccessibilityFocusState private var reportFocused: Bool

    var body: some View {
        Button(L("help_report_problem")) { showingEditor = true }
            .accessibilityFocused($reportFocused)
            .sheet(isPresented: $showingEditor, onDismiss: { reportFocused = true }) {
                ReportEditor(version: version)
                    #if os(macOS)
                    .frame(minWidth: 400, idealWidth: 520, minHeight: 360, idealHeight: 460)
                    #endif
            }
    }
}

private enum ReportError: Error { case unavailable }

struct ReportDraft: Identifiable {
    let id = UUID()
    let version: String
    let data: Data
    let body: String

    static let attachment = DiagnosticLog.directory.appendingPathComponent("Proactiview.txt")
    var attachmentURL: URL? { data.isEmpty ? nil : Self.attachment }

    static func prepare(version: String, body: String, includeLogs: Bool,
                        loadLogs: () async throws -> Data) async throws -> ReportDraft {
        let data = includeLogs ? try await loadLogs() : Data()
        return ReportDraft(version: version, data: data, body: body)
    }

    var subject: String {
        #if os(iOS)
        let platform = "iOS"
        #else
        let platform = "macOS"
        #endif
        return "\(L("help_report_problem")) – Proactiview \(version) (\(platform))"
    }
}

private struct ReportEditor: View {
    let version: String
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var details = ""
    @State private var includeLogs = true
    @State private var preparing = false
    #if os(iOS)
    @State private var draft: ReportDraft?
    @State private var sharingResult: SharingResult = .cancelled
    #else
    @State private var composer: MacReportComposer?
    #endif
    @State private var showError = false
    @FocusState private var writing: Bool
    @AccessibilityFocusState(for: .voiceOver) private var editorFocused: Bool

    var body: some View {
        GeometryReader { area in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("help_report_description"))
                        .font(.headline)
                        .accessibilityHidden(true)
                    TextEditor(text: $details)
                        .focused($writing)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .frame(height: max(96, min(320, area.size.height - 266)))
                        #if os(iOS)
                        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                        #else
                        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(nsColor: .separatorColor)))
                        .disabled(preparing)
                        #endif
                        .overlay(alignment: .topLeading) {
                            if details.isEmpty {
                                Text(L("help_report_body"))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 16)
                                    .allowsHitTesting(false)
                                    .accessibilityHidden(true)
                            }
                        }
                        .accessibilityLabel(L("help_report_description"))
                        .accessibilityHint(L("help_report_body"))
                        .accessibilityFocused($editorFocused)
                    Toggle(L("help_report_include_logs"), isOn: $includeLogs)
                        .toggleStyle(.switch)
                        .frame(minHeight: 44)
                        .disabled(preparing)
                    Button {
                        guard !preparing else { return }
                        #if os(iOS)
                        guard draft == nil else { return }
                        #endif
                        preparing = true
                        Task { await prepare() }
                    } label: {
                        Text(L("help_report_mail")).frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityHint(includeLogs ? L("help_report_hint") : "")
                    .disabled(preparing || details.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    Button { dismiss() } label: {
                        Text(L("common.cancel"))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .keyboardShortcut(.cancelAction)
                    .disabled(preparing)
                }
                .padding(20)
            }
            #if os(iOS)
            .scrollDismissesKeyboard(.interactively)
            #endif
        }
        .onAppear { focusEditor() }
        .interactiveDismissDisabled(preparing)
        .accessibilityAction(.escape) {
            if !preparing { dismiss() }
        }
        .alert(L("common.error"), isPresented: $showError) {
            Button("OK") { focusEditor() }
        } message: {
            Text(L("help_report_error"))
        }
        #if os(iOS)
        .sheet(item: $draft, onDismiss: finishSharing) { mail in
            ReportShare(draft: mail) { outcome in
                sharingResult = outcome
                draft = nil
            }
        }
        #endif
    }

    private func focusEditor() {
        writing = true
        editorFocused = true
    }

    @MainActor private func prepare() async {
        #if os(iOS)
        defer { preparing = false }
        #endif
        do {
            let message = try await ReportDraft.prepare(version: version, body: details, includeLogs: includeLogs) {
                try await DiagnosticLog.shared.report(settings: DiagnosticSettings(model.settings))
            }
            writing = false
            #if os(iOS)
            if let url = message.mailLink {
                guard await UIApplication.shared.open(url) else { throw ReportError.unavailable }
                dismiss()
                return
            }
            if let file = message.attachmentURL {
                try message.data.write(to: file, options: [.atomic, .completeFileProtection])
            }
            sharingResult = .cancelled
            draft = message
            #else
            let service = MacReportComposer()
            composer = service
            try service.open(message) { result in
                composer = nil
                preparing = false
                finish(result)
            }
            #endif
        } catch {
            #if os(macOS)
            composer = nil
            preparing = false
            #endif
            showError = true
        }
    }

    #if os(iOS)
    private func finishSharing() {
        if includeLogs { try? FileManager.default.removeItem(at: ReportDraft.attachment) }
        finish(sharingResult)
    }
    #endif

    private func finish(_ result: SharingResult) {
        switch result {
        case .completed: dismiss()
        case .cancelled: focusEditor()
        case .failed: showError = true
        }
    }
}

private enum SharingResult { case completed, cancelled, failed }

#if os(iOS)
extension ReportDraft {
    // Własny próg zgodności z klientami poczty. Po przekroczeniu przekazujemy pełny plik.
    private static let linkLimit = 16_000

    // Otwieramy domyślną aplikację pocztową. Sam wynik canSendMail nie potwierdza,
    // że systemowy edytor Poczty umożliwi wysłanie wiadomości.
    var mailLink: URL? {
        guard data.count <= Self.linkLimit, body.utf8.count <= Self.linkLimit else { return nil }
        var link = URLComponents()
        link.scheme = "mailto"
        link.path = AppleSupport.email
        let log = String(decoding: data, as: UTF8.self)
        let text = log.isEmpty ? body : body + "\n\n--- Proactiview ---\n" + log
        link.queryItems = [URLQueryItem(name: "subject", value: subject),
                           URLQueryItem(name: "body", value: text)]
        link.percentEncodedQuery = link.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard let url = link.url, url.absoluteString.utf8.count <= Self.linkLimit else { return nil }
        return url
    }
}

private struct ReportShare: UIViewControllerRepresentable {
    let draft: ReportDraft
    let completed: (SharingResult) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        var items: [Any] = [MailText(draft)]
        if let file = draft.attachmentURL { items.append(file) }
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, done, _, error in
            completed(error != nil ? .failed : done ? .completed : .cancelled)
        }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}

    final class MailText: NSObject, UIActivityItemSource {
        let draft: ReportDraft

        init(_ draft: ReportDraft) { self.draft = draft }

        func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
            draft.body
        }
        func activityViewController(_ activityViewController: UIActivityViewController,
                                    itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
            draft.body
        }
        func activityViewController(_ activityViewController: UIActivityViewController,
                                    subjectForActivityType activityType: UIActivity.ActivityType?) -> String {
            draft.subject
        }
        @available(iOS 18.0, *)
        func activityViewControllerShareRecipients(_ activityViewController: UIActivityViewController) -> [INPerson] {
            let address = INPersonHandle(value: AppleSupport.email, type: .emailAddress)
            return [INPerson(personHandle: address, nameComponents: nil, displayName: "Proactiview",
                             image: nil, contactIdentifier: nil, customIdentifier: nil)]
        }
    }
}
#else
@MainActor
private final class MacReportComposer: NSObject, NSSharingServiceDelegate {
    private var service: NSSharingService?
    private var attachment: URL?
    private var completion: ((SharingResult) -> Void)?

    func open(_ mail: ReportDraft, completed: @escaping (SharingResult) -> Void) throws {
        guard let service = NSSharingService(named: .composeEmail) else { throw ReportError.unavailable }
        var items: [Any] = [mail.body]
        if let file = mail.attachmentURL {
            try mail.data.write(to: file, options: .atomic)
            items.append(file)
        }
        guard service.canPerform(withItems: items) else {
            if let file = mail.attachmentURL { try? FileManager.default.removeItem(at: file) }
            throw ReportError.unavailable
        }
        attachment = mail.attachmentURL
        completion = completed
        self.service = service
        service.delegate = self
        service.recipients = [AppleSupport.email]
        service.subject = mail.subject
        service.perform(withItems: items)
    }

    func sharingService(_ sharingService: NSSharingService, didShareItems items: [Any]) {
        finish(.completed)
    }

    func sharingService(_ sharingService: NSSharingService, didFailToShareItems items: [Any], error: Error) {
        finish((error as NSError).code == NSUserCancelledError ? .cancelled : .failed)
    }

    private func finish(_ result: SharingResult) {
        if let attachment { try? FileManager.default.removeItem(at: attachment) }
        self.attachment = nil
        service = nil
        completion?(result)
        completion = nil
    }
}
#endif

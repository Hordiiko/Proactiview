import Foundation
#if os(iOS)
import AppIntents
#endif

enum IOSCallShortcutAction: String, CaseIterable, Codable, Sendable {
    case model, flashlight, microphone, camera, end, capture, message

    var titleKey: String {
        switch self {
        case .model: "switch_model"
        case .flashlight: "call.toggle_light"
        case .microphone: "call.toggle_microphone"
        case .camera: "call.toggle_camera"
        case .end: "call.end"
        case .capture: "call.photo"
        case .message: "call.send_shortcut_message"
        }
    }
}

#if os(iOS)
enum IOSCallShortcutSlot: String, CaseIterable, AppEnum, Sendable {
    case first, second

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "settings.call_shortcut")
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .first: "settings.call_shortcut_one",
        .second: "settings.call_shortcut_two"
    ]

    var titleKey: String {
        self == .first ? "settings.call_shortcut_one" : "settings.call_shortcut_two"
    }

    func action(in settings: AppSettings) -> IOSCallShortcutAction {
        self == .first ? settings.firstCallShortcut : settings.secondCallShortcut
    }
}

@MainActor
enum IOSCallShortcutBridge {
    static let model = AppModel()
}

struct StartProactiviewConversation: AppIntent {
    static var title: LocalizedStringResource = "home.start"
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        IOSCallShortcutBridge.model.shouldOpenCallFromShortcut = true
        return .result()
    }
}

struct ProactiviewShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartProactiviewConversation(),
            phrases: ["Start a conversation in \(.applicationName)"],
            shortTitle: "home.start",
            systemImageName: "waveform"
        )
        AppShortcut(
            intent: RunFirstProactiviewCallShortcut(),
            phrases: ["Run the first call shortcut in \(.applicationName)"],
            shortTitle: "settings.quick_start_one",
            systemImageName: "1.circle"
        )
        AppShortcut(
            intent: RunSecondProactiviewCallShortcut(),
            phrases: ["Run the second call shortcut in \(.applicationName)"],
            shortTitle: "settings.quick_start_two",
            systemImageName: "2.circle"
        )
    }
}

// Gotowe skróty nie pytają o numer. Przypisanie jest odczytywane przy każdym użyciu.
struct RunFirstProactiviewCallShortcut: AppIntent {
    static var title: LocalizedStringResource = "settings.call_shortcut_one"
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        await IOSCallShortcutBridge.model.runCallShortcut(.first)
        return .result()
    }
}

struct RunSecondProactiviewCallShortcut: AppIntent {
    static var title: LocalizedStringResource = "settings.call_shortcut_two"
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        await IOSCallShortcutBridge.model.runCallShortcut(.second)
        return .result()
    }
}

// Zachowujemy czynność z wyborem numeru dla wcześniej zapisanych skrótów.
struct RunProactiviewCallShortcut: AppIntent {
    static var title: LocalizedStringResource = "settings.run_call_shortcut"
    static var openAppWhenRun = true

    @Parameter(title: "settings.call_shortcut")
    var shortcut: IOSCallShortcutSlot

    @MainActor
    func perform() async throws -> some IntentResult {
        await IOSCallShortcutBridge.model.runCallShortcut(shortcut)
        return .result()
    }
}
#endif

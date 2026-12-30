import SwiftUI

@main
@MainActor
struct ProactiviewApp: App {
    #if os(iOS)
    @UIApplicationDelegateAdaptor(ProactiviewAppDelegate.self) private var appDelegate
    @StateObject private var model = IOSCallShortcutBridge.model
    #else
    @NSApplicationDelegateAdaptor(ProactiviewMacAppDelegate.self) private var appDelegate
    @StateObject private var model = MacAppBridge.model
    #endif

    var body: some Scene {
        let locale = Locale(identifier: model.settings.languageCode)
        WindowGroup {
            RootView()
                .environmentObject(model)
                .environment(\.locale, locale)
                .environment(\.layoutDirection, locale.language.characterDirection == .rightToLeft ? .rightToLeft : .leftToRight)
                .task { await model.load() }
                .onOpenURL(perform: handleOpenURL)
        }
        #if os(macOS)
        .defaultSize(width: 720, height: 620)
        #endif
    }

    private func handleOpenURL(_ url: URL) {
        #if os(iOS)
        if RayBan.shared.accepts(url) {
            Task {
                do { try await RayBan.shared.callback(url); RayBan.shared.refresh() }
                catch { RayBan.shared.failure = L("rayban.failed") }
            }
            return
        }
        guard url.host == "start" else { return }
        model.shouldOpenCallFromShortcut = true
        #endif
    }
}

#if os(macOS)
@MainActor
private enum MacAppBridge {
    static let model = AppModel()
}

@MainActor
final class ProactiviewMacAppDelegate: NSObject, NSApplicationDelegate {
    private var fallbackWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.openWindowIfNeeded(NSApplication.shared)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationShouldRestoreState(_ app: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard !flag else { return true }
        openWindowIfNeeded(sender)
        return true
    }

    private func openWindowIfNeeded(_ application: NSApplication) {
        if let window = application.windows.first(where: { $0.canBecomeMain && !$0.isMiniaturized }) {
            window.collectionBehavior.insert(.moveToActiveSpace)
            application.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        _ = application.sendAction(Selector(("newWindow:")), to: nil, from: nil)
        DispatchQueue.main.async { [weak self, weak application] in
            guard let self, let application,
                  !application.windows.contains(where: { $0.canBecomeMain }) else { return }
            self.openFallbackWindow()
        }
    }

    private func openFallbackWindow() {
        let model = MacAppBridge.model
        let locale = Locale(identifier: model.settings.languageCode)
        let rootView = RootView()
            .environmentObject(model)
            .environment(\.locale, locale)
            .environment(\.layoutDirection, locale.language.characterDirection == .rightToLeft ? .rightToLeft : .leftToRight)
            .task { await model.load() }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 620),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Proactiview"
        window.contentViewController = NSHostingController(rootView: rootView)
        window.center()
        window.makeKeyAndOrderFront(nil)
        fallbackWindow = window
    }
}
#endif

#if os(iOS)
final class ProactiviewAppDelegate: NSObject, UIApplicationDelegate {
    private let shortcutType = "pl.proactivelive.app.start-conversation"

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        if let item = launchOptions?[.shortcutItem] as? UIApplicationShortcutItem,
           item.type == shortcutType {
            IOSCallShortcutBridge.model.shouldOpenCallFromShortcut = true
        }
        return true
    }

    func application(
        _ application: UIApplication,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        guard shortcutItem.type == shortcutType else {
            completionHandler(false)
            return
        }
        IOSCallShortcutBridge.model.shouldOpenCallFromShortcut = true
        completionHandler(true)
    }
}
#endif

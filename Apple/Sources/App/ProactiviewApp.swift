import SwiftUI

@main
@MainActor
struct ProactiviewApp: App {
    #if os(iOS)
    @StateObject private var model = IOSCallShortcutBridge.model
    #else
    @StateObject private var model = AppModel()
    #endif

    var body: some Scene {
        let locale = Locale(identifier: model.settings.languageCode)
        WindowGroup {
            RootView()
                .environmentObject(model)
                .environment(\.locale, locale)
                .environment(\.layoutDirection, locale.language.characterDirection == .rightToLeft ? .rightToLeft : .leftToRight)
                .task { await model.load() }
        }
        #if os(macOS)
        .defaultSize(width: 720, height: 620)
        #endif
    }
}

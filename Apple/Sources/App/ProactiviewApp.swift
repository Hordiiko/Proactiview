import SwiftUI

@main
struct ProactiviewApp: App {
    @StateObject private var model = AppModel()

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

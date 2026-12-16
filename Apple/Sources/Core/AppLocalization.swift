import Foundation

enum AppLocalization {
    private static let preferenceKey = "ProactiviewAppLanguage"

    static var languageCode: String {
        let stored = UserDefaults.standard.string(forKey: preferenceKey)
        return stored.flatMap(AppSettings.localizedLanguageCode)
            ?? AppSettings.defaultLanguageCode
    }

    static func setLanguage(_ languageCode: String) {
        guard let code = AppSettings.localizedLanguageCode(languageCode) else { return }
        UserDefaults.standard.set(code, forKey: preferenceKey)
    }

    static func string(_ key: String, languageCode code: String = AppLocalization.languageCode) -> String {
        let languageBundle = Bundle.main.path(forResource: code, ofType: "lproj")
            .flatMap(Bundle.init(path:))
        let englishBundle = Bundle.main.path(forResource: "en", ofType: "lproj")
            .flatMap(Bundle.init(path:))
        let fallback = englishBundle?.localizedString(forKey: key, value: key, table: nil) ?? key
        return languageBundle?.localizedString(forKey: key, value: fallback, table: nil) ?? fallback
    }
}

func L(_ key: String) -> String {
    AppLocalization.string(key)
}

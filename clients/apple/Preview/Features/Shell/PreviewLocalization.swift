import Foundation

struct PreviewCopy {
    private let values: [String: String]

    init(bundle: Bundle = .main, preferredLanguages: [String] = Locale.preferredLanguages) {
        let codes = ["zh-Hans", "zh-Hant", "en", "ja", "ko", "es", "ru", "ar"]
        let language = Bundle.preferredLocalizations(from: codes, forPreferences: preferredLanguages).first ?? "zh-Hans"
        let url = bundle.url(forResource: language, withExtension: "json", subdirectory: "i18n")
            ?? bundle.url(forResource: "zh-Hans", withExtension: "json", subdirectory: "i18n")
        values = url.flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode([String: String].self, from: $0) } ?? [:]
    }

    func tr(_ key: String) -> String { values[key] ?? key }
}

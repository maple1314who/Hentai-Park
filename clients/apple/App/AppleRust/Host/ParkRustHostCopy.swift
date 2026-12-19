import Foundation

@MainActor
final class ParkRustHostCopy {
    static let shared = ParkRustHostCopy()

    private let tables: [String: [String: String]]

    init(bundle: Bundle = .main) {
        self.tables = Self.loadTable(bundle: bundle)
    }

    func tr(_ key: String, language: String? = nil) -> String {
        let code = Self.resolveLanguage(language ?? Self.preferredLanguage())
        let table = tables[code] ?? tables["zh-Hans"] ?? [:]
        return table[key] ?? tables["zh-Hans"]?[key] ?? key
    }

    static func preferredLanguage() -> String {
        if let override = UserDefaults.standard.stringArray(forKey: "AppleLanguages")?.first {
            return resolveLanguage(override)
        }
        return resolveLanguage(Locale.preferredLanguages.first ?? "zh-Hans")
    }

    static func resolveLanguage(_ raw: String) -> String {
        let normalized = raw.replacingOccurrences(of: "_", with: "-").lowercased()
        if normalized.hasPrefix("zh-hant") || normalized.hasPrefix("zh-tw") || normalized.hasPrefix("zh-hk") || normalized.hasPrefix("zh-mo") {
            return "zh-Hant"
        }
        if normalized.hasPrefix("zh") { return "zh-Hans" }
        if normalized.hasPrefix("ja") { return "ja" }
        if normalized.hasPrefix("ko") { return "ko" }
        if normalized.hasPrefix("es") { return "es" }
        if normalized.hasPrefix("ru") { return "ru" }
        if normalized.hasPrefix("ar") { return "ar" }
        return "en"
    }

    private static func loadTable(bundle: Bundle) -> [String: [String: String]] {
        guard let url = bundle.url(forResource: "AppleRustHostStrings", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: [String: String]].self, from: data) else {
            return [:]
        }
        return decoded
    }
}

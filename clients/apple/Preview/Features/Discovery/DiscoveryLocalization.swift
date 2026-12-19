import Foundation

/// 模块自带的八语言文案表（`Localization/DiscoveryStrings.json`）。
/// 集成时可把模块表合并进共享 i18n；宿主若传入自己的 `tr`，优先使用宿主的翻译。
public struct DiscoveryCopy {
    public static let supportedLanguages = ["zh-Hans", "zh-Hant", "en", "ja", "ko", "es", "ru", "ar"]

    private let table: [String: String]
    private let fallback: [String: String]

    public init(language: String? = nil, bundle: Bundle = .main) {
        let all = Self.loadTable(bundle: bundle)
        let code = Self.resolveLanguage(language ?? Self.preferredLanguage())
        self.table = all[code] ?? all["zh-Hans"] ?? [:]
        self.fallback = all["zh-Hans"] ?? [:]
    }

    public static func load(bundle: Bundle = .main) -> DiscoveryCopy {
        DiscoveryCopy(bundle: bundle)
    }

    public func tr(_ key: String) -> String {
        table[key] ?? fallback[key] ?? key
    }

    public static func preferredLanguage() -> String {
        if let override = UserDefaults.standard.stringArray(forKey: "AppleLanguages")?.first {
            return resolveLanguage(override)
        }
        return resolveLanguage(Locale.preferredLanguages.first ?? "zh-Hans")
    }

    public static func resolveLanguage(_ raw: String) -> String {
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
        guard let url = bundle.url(forResource: "DiscoveryStrings", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: [String: String]].self, from: data) else {
            return [:]
        }
        return decoded
    }
}

/// 把宿主翻译与模块表组合：宿主已翻译的键优先，其余回退到模块表。
public func discoveryTranslator(host: ((String) -> String)? = nil, copy: DiscoveryCopy = DiscoveryCopy()) -> (String) -> String {
    guard let host = host else { return copy.tr }
    return { key in
        let value = host(key)
        return value == key ? copy.tr(key) : value
    }
}

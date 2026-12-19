import Foundation

// MARK: - Navigation sections

enum ParkSettingsSection: String, CaseIterable, Identifiable {
    case sites, reader, blocking, translation, network, backup

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .sites: return "站点与账号"
        case .reader: return "阅读外观"
        case .blocking: return "屏蔽"
        case .translation: return "翻译"
        case .network: return "网络与存储"
        case .backup: return "备份与诊断"
        }
    }

    var symbol: String {
        switch self {
        case .sites: return "globe"
        case .reader: return "textformat.size"
        case .blocking: return "eye.slash"
        case .translation: return "character.bubble"
        case .network: return "network"
        case .backup: return "externaldrive"
        }
    }

    var identifier: String { rawValue }
}

// MARK: - Sites and accounts

enum ParkSiteAccount: Equatable {
    case signedOut
    case signedIn(name: String)
}

struct ParkSettingsSite: Identifiable, Equatable {
    let id: String
    let name: String
    let host: String
    let capabilityKey: String
    var enabled: Bool
    var includedInSearch: Bool
    var account: ParkSiteAccount

    var isSignedIn: Bool {
        if case .signedIn = account { return true }
        return false
    }

    var searchIncludedEffectively: Bool { enabled && includedInSearch }
}

// MARK: - Reader appearance

enum ParkReaderTheme: String, CaseIterable, Identifiable {
    case paper, warm, green, night

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .paper: return "纸张"
        case .warm: return "护眼（暖色）"
        case .green: return "护眼绿"
        case .night: return "夜间"
        }
    }
}

enum ParkReaderFont: String, CaseIterable, Identifiable {
    case system, serif, mono

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .system: return "系统字体"
        case .serif: return "衬线字体"
        case .mono: return "等宽字体"
        }
    }
}

struct ParkReaderAppearance: Equatable {
    var theme: ParkReaderTheme = .paper
    var font: ParkReaderFont = .serif
    var fontSize: Double = 18
    var lineSpacing: Double = 8

    static let fontSizeRange: ClosedRange<Double> = 14...28
    static let lineSpacingRange: ClosedRange<Double> = 4...16
    static let fontSizeStep: Double = 1
    static let lineSpacingStep: Double = 2
    static let defaults = ParkReaderAppearance()
}

// MARK: - Blocking

struct ParkBlockingRule: Identifiable, Equatable {
    let id: String
    var term: String
    var aliases: [String]
    var active: Bool
}

struct ParkBlockPreset: Identifiable, Equatable {
    let id: String
    let nameKey: String
    var enabled: Bool
    var titleMatching: Bool
    var expandedMatching: Bool
    var ordinary: [ParkBlockingRule]
    var expanded: [ParkBlockingRule]

    var hasExpandedRules: Bool { !expanded.isEmpty }
    var totalPrimaryCount: Int { ordinary.count + expanded.count }

    var activePrimaryCount: Int {
        (ordinary + expanded).filter(isEffective).count
    }

    func isEffective(_ rule: ParkBlockingRule) -> Bool {
        enabled && rule.active && (ordinary.contains { $0.id == rule.id } || expandedMatching)
    }
}

enum ParkRuleLocation: Equatable {
    case preset(presetID: String, expanded: Bool)
    case custom
}

enum ParkBlockingValidation: Error, Equatable {
    case empty
    case tooLong
    case duplicate

    var messageKey: String {
        switch self {
        case .empty: return "请输入有效的屏蔽词"
        case .tooLong: return "屏蔽规则不能超过 256 个字符"
        case .duplicate: return "该屏蔽词已存在"
        }
    }
}

struct ParkBlockingState: Equatable {
    var presets: [ParkBlockPreset]
    var customRules: [ParkBlockingRule]
    var temporaryReveal: Bool = false

    var activePresetCount: Int { presets.filter(\.enabled).count }

    /// Primary rules only: aliases are excluded by design.
    var activePrimaryRuleCount: Int {
        presets.reduce(0) { $0 + $1.activePrimaryCount } + customRules.filter(\.active).count
    }

    var activeCustomRuleCount: Int { customRules.filter(\.active).count }

    var demoHiddenWorkCount: Int {
        temporaryReveal ? 0 : activePrimaryRuleCount
    }
}

// MARK: - Translation

enum ParkTargetLanguage: String, CaseIterable, Identifiable {
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case ja = "ja"
    case en = "en"

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .zhHans: return "简体中文"
        case .zhHant: return "繁體中文"
        case .ja: return "日本語"
        case .en: return "English"
        }
    }
}

enum ParkTranslationService: String, CaseIterable, Identifiable {
    case google

    var id: String { rawValue }

    var titleKey: String { "谷歌翻译" }
}

enum ParkTranslationPackageState: Equatable {
    case installed(version: String)
    case available
}

struct ParkTranslationPackage: Identifiable, Equatable {
    let id: String
    let siteName: String
    let languageName: String
    var state: ParkTranslationPackageState

    var isInstalled: Bool {
        if case .installed = state { return true }
        return false
    }

    var version: String? {
        if case .installed(let version) = state { return version }
        return nil
    }
}

struct ParkTranslationState: Equatable {
    var targetLanguage: ParkTargetLanguage = .zhHans
    var autoTranslate: Bool = false
    var translateQuery: Bool = true
    var service: ParkTranslationService = .google
    var packages: [ParkTranslationPackage]
}

// MARK: - Network and storage

struct ParkCookieBucket: Identifiable, Equatable {
    let id: String
    let siteName: String
    var count: Int
}

struct ParkNetworkState: Equatable {
    var proxyEnabled: Bool = false
    var proxyAddress: String = "127.0.0.1:7890"
    var dnsFallback: Bool = false
    var downloadConcurrency: Int = 3
    var cacheMB: Int = 128
    var downloadsMB: Int = 1280
    var databaseMB: Int = 24
    var cookies: [ParkCookieBucket]

    static let concurrencyRange: ClosedRange<Int> = 1...6

    var totalMB: Int { cacheMB + downloadsMB + databaseMB }
}

// MARK: - Backup and diagnostics

enum ParkBackupScope: String, CaseIterable, Identifiable {
    case libraryHistory, subscriptions, settings, sites

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .libraryHistory: return "收藏、分类、阅读进度、历史"
        case .subscriptions: return "订阅"
        case .settings: return "设置"
        case .sites: return "站点与账号"
        }
    }
}

struct ParkBackupState: Equatable {
    var autoBackup: Bool = true
    var lastAutoBackup: String?
    var scopes: Set<ParkBackupScope> = Set(ParkBackupScope.allCases)
}

enum ParkLogMode: String, CaseIterable, Identifiable {
    case off, current, next

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .off: return "关闭"
        case .current: return "仅本次开启"
        case .next: return "仅下次开启"
        }
    }

    var statusKey: String {
        switch self {
        case .off: return "已关闭"
        case .current: return "已开启，仅本次运行有效"
        case .next: return "将在下次启动时开启"
        }
    }
}

struct ParkDiagnosticsState: Equatable {
    var logMode: ParkLogMode = .off
    var redacted: Bool = true
    var persistent: Bool = false
    var demoLines: [String]
}

// MARK: - Root state

struct ParkSettingsState: Equatable {
    var sites: [ParkSettingsSite]
    var reader: ParkReaderAppearance
    var blocking: ParkBlockingState
    var translation: ParkTranslationState
    var network: ParkNetworkState
    var backup: ParkBackupState
    var diagnostics: ParkDiagnosticsState

    static var demo: ParkSettingsState {
        ParkSettingsState(
            sites: [
                ParkSettingsSite(
                    id: "demo-a",
                    name: "山海站",
                    host: "shanhai.demo",
                    capabilityKey: "视频 · 小说",
                    enabled: true,
                    includedInSearch: true,
                    account: .signedIn(name: "演示读者")
                ),
                ParkSettingsSite(
                    id: "demo-b",
                    name: "星图站",
                    host: "xingtu.demo",
                    capabilityKey: "图片 · 漫画",
                    enabled: true,
                    includedInSearch: true,
                    account: .signedOut
                ),
                ParkSettingsSite(
                    id: "demo-c",
                    name: "纸页站",
                    host: "zhiye.demo",
                    capabilityKey: "小说 · 文章",
                    enabled: false,
                    includedInSearch: false,
                    account: .signedOut
                )
            ],
            reader: .defaults,
            blocking: ParkBlockingState(
                presets: [
                    ParkBlockPreset(
                        id: "common",
                        nameKey: "常见标签",
                        enabled: true,
                        titleMatching: false,
                        expandedMatching: false,
                        ordinary: [
                            ParkBlockingRule(id: "guro", term: "guro", aliases: ["猎奇", "グロ"], active: true),
                            ParkBlockingRule(id: "scat", term: "scat", aliases: ["排泄"], active: true)
                        ],
                        expanded: [
                            ParkBlockingRule(id: "loli", term: "loli", aliases: ["萝莉"], active: false)
                        ]
                    ),
                    ParkBlockPreset(
                        id: "ai",
                        nameKey: "AI 生成",
                        enabled: false,
                        titleMatching: false,
                        expandedMatching: false,
                        ordinary: [
                            ParkBlockingRule(id: "ai-generated", term: "ai-generated", aliases: ["AI生成"], active: true)
                        ],
                        expanded: []
                    )
                ],
                customRules: [
                    ParkBlockingRule(id: "spoiler", term: "剧透", aliases: ["spoiler"], active: true),
                    ParkBlockingRule(id: "ad", term: "广告", aliases: [], active: false)
                ],
                temporaryReveal: false
            ),
            translation: ParkTranslationState(
                targetLanguage: .zhHans,
                autoTranslate: false,
                translateQuery: true,
                service: .google,
                packages: [
                    ParkTranslationPackage(
                        id: "shanhai-zh-Hans",
                        siteName: "山海站",
                        languageName: "简体中文",
                        state: .installed(version: "1.2.0")
                    ),
                    ParkTranslationPackage(
                        id: "xingtu-zh-Hans",
                        siteName: "星图站",
                        languageName: "简体中文",
                        state: .available
                    ),
                    ParkTranslationPackage(
                        id: "zhiye-ja",
                        siteName: "纸页站",
                        languageName: "日本語",
                        state: .installed(version: "0.9.1")
                    )
                ]
            ),
            network: ParkNetworkState(
                cookies: [
                    ParkCookieBucket(id: "demo-a", siteName: "山海站", count: 6),
                    ParkCookieBucket(id: "demo-b", siteName: "星图站", count: 2)
                ]
            ),
            backup: ParkBackupState(
                autoBackup: true,
                lastAutoBackup: nil,
                scopes: Set(ParkBackupScope.allCases)
            ),
            diagnostics: ParkDiagnosticsState(
                logMode: .off,
                redacted: true,
                persistent: false,
                demoLines: [
                    "[12:00:01] app=demo version=preview",
                    "[12:00:02] source=demo-a event=search result=ok items=4",
                    "[12:00:03] source=demo-b event=request result=timeout host=xingtu.demo",
                    "[12:00:04] media=demo:v event=playback state=paused"
                ]
            )
        )
    }
}

// MARK: - Change callback

enum ParkSettingsChange: Equatable {
    case siteEnabled(siteID: String, enabled: Bool)
    case siteSearchIncluded(siteID: String, included: Bool)
    case demoSignOut(siteID: String)

    case readerTheme(ParkReaderTheme)
    case readerFont(ParkReaderFont)
    case readerFontSize(Double)
    case readerLineSpacing(Double)
    case readerAppearanceReset

    case blockingPresetEnabled(presetID: String, enabled: Bool)
    case blockingTitleMatching(presetID: String, enabled: Bool)
    case blockingExpandedMatching(presetID: String, enabled: Bool)
    case blockingRuleActive(presetID: String?, expanded: Bool, ruleID: String, active: Bool)
    case blockingCustomAdded(term: String)
    case blockingRuleEdited(term: String)
    case blockingRuleRemoved(term: String)
    case blockingTemporaryReveal(Bool)

    case translationTargetLanguage(ParkTargetLanguage)
    case autoTranslateVisible(Bool)
    case translateQuery(Bool)
    case translationService(ParkTranslationService)
    case translationPackageRemoved(packageID: String)

    case proxyEnabled(Bool)
    case proxyAddress(String)
    case dnsFallback(Bool)
    case downloadConcurrency(Int)
    case cacheCleared(megabytes: Int)
    case cookiesCleared(siteID: String, count: Int)

    case autoBackup(Bool)
    case backupScope(ParkBackupScope, Bool)

    case diagnosticsLogMode(ParkLogMode)
    case diagnosticsRedacted(Bool)
    case diagnosticsPersistent(Bool)
}

// MARK: - Notice

enum ParkSettingsNoticeTone: Equatable {
    case info
    case warning
    case success
}

struct ParkSettingsNotice: Identifiable, Equatable {
    let id: UUID
    let text: String
    let tone: ParkSettingsNoticeTone

    init(text: String, tone: ParkSettingsNoticeTone = .info) {
        self.id = UUID()
        self.text = text
        self.tone = tone
    }
}

/// A rule edit request shown in a sheet. The rule's current values are captured so the
/// editor can start from them and cancel without touching the store.
struct ParkRuleEditorTarget: Identifiable {
    let id = UUID()
    let location: ParkRuleLocation
    let ruleID: String
    let term: String
    let aliases: [String]
}

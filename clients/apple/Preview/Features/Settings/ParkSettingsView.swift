import SwiftUI

struct ParkSettingsView: View {
    let settings: ParkSettingsState
    let onChange: (ParkSettingsState) -> Void
    let tr: (String) -> String

    @State private var section: ParkSettingsSection?
    @State private var prompt: Prompt?
    @State private var notice = ""
    private enum Prompt: Identifiable {
        case logout(ParkSettingsSite), restore
        var id: String { switch self { case .logout(let site): return site.id; case .restore: return "restore" } }
    }

    private var values: Binding<ParkSettingsState> {
        Binding(get: { settings }, set: onChange)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if section != nil {
                    Button { section = nil; notice = "" } label: {
                        Label(tr("返回"), systemImage: "chevron.backward").frame(minHeight: 44)
                    }
                }
                Text(tr(section?.titleKey ?? "设置")).font(.largeTitle.bold())
                Text(tr("本地演示 · 更改仅在本次预览有效")).font(.subheadline).foregroundStyle(.secondary)
                if !notice.isEmpty { Text(tr(notice)).font(.callout).accessibilityIdentifier("settings-feedback") }
                switch section {
                case nil:
                    ForEach(ParkSettingsSection.allCases) { item in
                        Button { section = item; notice = "" } label: {
                            HStack {
                                Label(tr(item.titleKey), systemImage: item.symbol)
                                Spacer()
                                Image(systemName: "chevron.forward").foregroundStyle(.secondary)
                            }.frame(minHeight: 44).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        Divider()
                    }
                case .sites: sites
                case .reader: reader
                case .blocking: blocking
                case .translation:
                    Toggle(tr("自动翻译可见内容"), isOn: values.translation.autoTranslate)
                    Text(settings.translation.autoTranslate ? "山间星图" : "Mountain Atlas").font(.title2)
                    Text(tr("内置译文示例，不请求翻译服务。")).foregroundStyle(.secondary)
                case .network:
                    Toggle(tr("备用 DNS"), isOn: values.network.dnsFallback)
                    Stepper(tr("下载并发") + " · " + String(settings.network.downloadConcurrency),
                            value: values.network.downloadConcurrency, in: ParkNetworkState.concurrencyRange)
                    Divider()
                    Text(tr("存储空间")).font(.headline)
                    Text(tr("媒体缓存") + " · \(settings.network.cacheMB) MB")
                    Text(tr("下载") + " · \(settings.network.downloadsMB) MB")
                    Text(tr("演示用量，不读取设备存储。")).foregroundStyle(.secondary)
                case .backup: backup
                }
            }.padding().frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
        }.toggleStyle(.switch)
        .alert(item: $prompt) { request in
            let cancel = Alert.Button.cancel(Text(tr("取消"))) { notice = "已取消，设置未改变。" }
            switch request {
            case .logout(let site):
                return Alert(title: Text(tr("退出演示账号？")), message: Text(site.name),
                             primaryButton: .destructive(Text(tr("退出"))) {
                    guard let i = settings.sites.firstIndex(where: { $0.id == site.id }) else { return }
                    values.sites[i].account.wrappedValue = .signedOut
                    notice = "仅已退出本站的演示账号。"
                }, secondaryButton: cancel)
            case .restore:
                return Alert(title: Text(tr("恢复备份？")), message: Text(tr("样例范围：阅读外观与站点偏好。不含账号和书库。")),
                             primaryButton: .default(Text(tr("查看恢复说明"))) { notice = "未接通恢复，未读取文件或替换设置。" },
                             secondaryButton: cancel)
            }
        }
    }

    @ViewBuilder private var sites: some View {
        ForEach(Array(settings.sites.enumerated()), id: \.element.id) { index, site in
            Text(site.name).font(.headline)
            Toggle(tr("启用"), isOn: values.sites[index].enabled)
            Toggle(tr("参与搜索的站点"), isOn: values.sites[index].includedInSearch).disabled(!site.enabled)
                .accessibilityIdentifier("settings-search-" + site.id)
            switch site.account {
            case .signedIn(let name):
                Text(name)
                Button(tr("退出登录")) { prompt = .logout(site) }
            case .signedOut:
                Text(tr("登录未接通，不收集账号信息。")).foregroundStyle(.secondary)
            }
            Divider()
        }
    }

    @ViewBuilder private var reader: some View {
        Picker(tr("阅读主题"), selection: values.reader.theme) {
            ForEach(ParkReaderTheme.allCases) { Text(tr($0.titleKey)).tag($0) }
        }
        Picker(tr("字体"), selection: values.reader.font) {
            ForEach(ParkReaderFont.allCases) { Text(tr($0.titleKey)).tag($0) }
        }
        Stepper(tr("字号") + " · \(Int(settings.reader.fontSize))", value: values.reader.fontSize,
                in: ParkReaderAppearance.fontSizeRange)
        Picker(tr("行距"), selection: values.reader.lineSpacing) {
            Text(tr("紧凑")).tag(4.0)
            Text(tr("标准")).tag(8.0)
            Text(tr("宽松")).tag(16.0)
        }
        Text(verbatim: "山路转了一个弯，海面才从雾里显出来。")
            .lineSpacing(settings.reader.lineSpacing)
            .font(.system(size: settings.reader.fontSize, design: settings.reader.font == .mono ? .monospaced : settings.reader.font == .serif ? .serif : .default))
            .foregroundColor(settings.reader.theme == .night ? .white : .black)
            .padding().frame(maxWidth: .infinity, alignment: .leading)
            .background(settings.reader.theme == .night ? Color(white: 0.15) : settings.reader.theme == .warm ? Color(red: 1, green: 0.91, blue: 0.72) : settings.reader.theme == .green ? Color(red: 0.86, green: 0.91, blue: 0.83) : Color(white: 0.96))
            .cornerRadius(8)
    }

    @ViewBuilder private var blocking: some View {
        Text(tr("预设屏蔽") + " · \(settings.blocking.activePrimaryRuleCount)").font(.headline)
        ForEach(Array(settings.blocking.presets.enumerated()), id: \.element.id) { i, preset in
            Toggle(tr(preset.nameKey), isOn: values.blocking.presets[i].enabled)
            if preset.enabled {
                Toggle(tr("同时匹配标题"), isOn: values.blocking.presets[i].titleMatching)
                ForEach(Array(preset.ordinary.enumerated()), id: \.element.id) { j, rule in
                    Toggle(rule.term, isOn: values.blocking.presets[i].ordinary[j].active)
                }
                if preset.hasExpandedRules {
                    Toggle(tr("扩大匹配范围"), isOn: values.blocking.presets[i].expandedMatching)
                    if preset.expandedMatching {
                        ForEach(Array(preset.expanded.enumerated()), id: \.element.id) { j, rule in
                            Toggle(rule.term, isOn: values.blocking.presets[i].expanded[j].active)
                        }
                    }
                }
            }
            Divider()
        }
        Text(tr("屏蔽词")).font(.headline)
        ForEach(Array(settings.blocking.customRules.enumerated()), id: \.element.id) { j, rule in
            Toggle(rule.term, isOn: values.blocking.customRules[j].active)
        }
    }

    @ViewBuilder private var backup: some View {
        Text(tr("备份与恢复")).font(.headline)
        Text(tr("样例范围：阅读外观与站点偏好。不含账号和书库。"))
        Button(tr("预览样例恢复")) { prompt = .restore }.frame(minHeight: 44)
        Divider()
        Text(tr("诊断")).font(.headline)
        ForEach(settings.diagnostics.demoLines, id: \.self) { Text(verbatim: $0).font(.caption.monospaced()) }
        Text(tr("只显示内置样例，不读取日志，不上传。")).foregroundStyle(.secondary)
    }
}

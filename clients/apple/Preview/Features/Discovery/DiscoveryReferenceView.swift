import SwiftUI

public struct DiscoveryReferenceView: View {
    @ObservedObject private var model: DiscoveryReferenceModel
    private let tr: (String) -> String
    private let onOpen: (DiscoveryOpenRequest) -> Void
    @State private var query = ""

    public init(
        model: DiscoveryReferenceModel,
        tr: @escaping (String) -> String,
        onOpen: @escaping (DiscoveryOpenRequest) -> Void
    ) {
        self.model = model
        self.tr = tr
        self.onOpen = onOpen
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if model.referenceSites.isEmpty {
                DiscoveryStatusRow(systemImage: "person.text.rectangle", text: tr("没有启用的资料插件"))
                    .padding(.horizontal, 16)
            } else {
                HStack(spacing: 8) {
                    TextField(tr("搜索资料"), text: $query)
                        .textFieldStyle(.plain)
                        .font(.body)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 12).fill(DiscoveryTheme.surface))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(DiscoveryTheme.line, lineWidth: 1))
                        .onSubmit { submit() }
                        .accessibilityIdentifier("discovery-reference-query")
                    DiscoveryActionButton(
                        tr("搜索"),
                        systemImage: "magnifyingglass",
                        identifier: "discovery-reference-submit"
                    ) {
                        submit()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if !model.hasSubmitted {
                            Text(tr("独立搜索人物、制作组等作品资料"))
                                .font(.subheadline)
                                .foregroundStyle(DiscoveryTheme.muted)
                        } else {
                            ForEach(model.sections) { section in
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(section.site.name)
                                        .font(.headline)
                                        .foregroundStyle(DiscoveryTheme.ink)
                                    if section.busy {
                                        HStack {
                                            ProgressView()
                                            Spacer()
                                        }
                                        .frame(minHeight: 44)
                                    } else if section.failed {
                                        Text(tr("加载失败"))
                                            .font(.subheadline)
                                            .foregroundStyle(DiscoveryTheme.muted)
                                    } else {
                                        ForEach(section.works) { work in
                                            DiscoveryWorkRow(
                                                work: work,
                                                tr: tr,
                                                identifier: "discovery-reference-hit-\(work.siteKey)-\(work.workID)",
                                                onOpen: onOpen
                                            )
                                        }
                                    }
                                }
                            }
                            if model.isFinishedEmpty {
                                Text(tr("未找到作品资料"))
                                    .font(.subheadline)
                                    .foregroundStyle(DiscoveryTheme.muted)
                            }
                            if model.isSearching && model.hasResults {
                                HStack(spacing: 8) {
                                    ProgressView()
                                    Text(tr("仍在搜索"))
                                        .font(.subheadline)
                                        .foregroundStyle(DiscoveryTheme.muted)
                                }
                            }
                            if model.sections.contains(where: \.failed) && !model.isSearching {
                                DiscoveryFooterButton(
                                    tr(model.allFailed ? "搜索失败 · 重试" : "部分结果未加载 · 重试"),
                                    systemImage: "arrow.clockwise",
                                    identifier: "discovery-reference-retry"
                                ) {
                                    model.retryFailed()
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                }
            }
        }
    }

    private func submit() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        model.submit(trimmed)
    }
}

import SwiftUI

public struct DiscoverySearchView: View {
    @ObservedObject private var model: DiscoverySearchModel
    private let showsDemoKeywords: Bool
    private let tr: (String) -> String
    private let onOpen: (DiscoveryOpenRequest) -> Void
    @FocusState private var editing: Bool

    public init(
        model: DiscoverySearchModel,
        showsDemoKeywords: Bool = true,
        tr: @escaping (String) -> String,
        onOpen: @escaping (DiscoveryOpenRequest) -> Void
    ) {
        self.model = model
        self.showsDemoKeywords = showsDemoKeywords
        self.tr = tr
        self.onOpen = onOpen
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            controls
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if !model.hasSubmitted {
                        emptyHint
                    } else {
                        if !model.cards.isEmpty {
                            LazyVGrid(
                                columns: [GridItem(.adaptive(minimum: 150), spacing: 12)],
                                spacing: 12
                            ) {
                                ForEach(model.cards) { card in
                                    DiscoveryWorkCard(
                                        work: card.work,
                                        tr: tr,
                                        identifier: "discovery-hit-\(card.key.siteKey)-\(card.key.workID)",
                                        onOpen: { editing = false; onOpen($0) }
                                    )
                                }
                            }
                        }
                        footer
                    }
                }
                .padding(.bottom, 24)
            }
            .accessibilityIdentifier("discovery-results")
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                DiscoveryChip(
                    tr("全部"),
                    selected: model.activeMode == .all,
                    identifier: "discovery-mode-all"
                ) {
                    model.selectMode(.all)
                }
                DiscoveryChip(
                    tr("搜视频"),
                    selected: model.activeMode == .video,
                    identifier: "discovery-mode-video"
                ) {
                    model.selectMode(.video)
                }
                if model.hasSubmitted {
                    Spacer()
                    Text(tr("作品数：{count}").replacingOccurrences(of: "{count}", with: String(model.cards.count)))
                        .font(.caption.monospacedDigit()).foregroundStyle(DiscoveryTheme.muted)
                        .accessibilityIdentifier("discovery-hit-count")
                }
            }
            HStack(spacing: 8) {
                TextField(tr("搜索作品名、标签或作者"), text: $model.draftQuery)
                    .focused($editing)
                    .textFieldStyle(.plain)
                    .font(.body)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(RoundedRectangle(cornerRadius: 12).fill(DiscoveryTheme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(DiscoveryTheme.line, lineWidth: 1))
                    .onSubmit { submit() }
                    .accessibilityIdentifier("discovery-query")
                DiscoveryActionButton(
                    tr("搜索"),
                    systemImage: "magnifyingglass",
                    identifier: "discovery-submit"
                ) {
                    submit()
                }
                if model.hasSubmitted || !model.draftQuery.isEmpty {
                    Button {
                        model.clear()
                    } label: {
                        Text(tr("清空"))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(DiscoveryTheme.accent)
                            .frame(minHeight: 44)
                            .padding(.horizontal, 4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("discovery-clear")
                }
            }
            if showsDemoKeywords {
                demoKeywords
            }
        }
    }

    private var demoKeywords: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Text(tr("演示关键词"))
                    .font(.caption)
                    .foregroundStyle(DiscoveryTheme.muted)
                ForEach(["山", "潮", "夜", "鲸"], id: \.self) { keyword in
                    Button {
                        editing = false
                        model.submit(keyword)
                    } label: {
                        Text(keyword)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(DiscoveryTheme.ink)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .background(Capsule().fill(DiscoveryTheme.accentSoft))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("discovery-chip-\(keyword)")
                }
            }
        }
    }

    private var emptyHint: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("试试「山」「潮」「夜」"))
                .font(.headline)
                .foregroundStyle(DiscoveryTheme.ink)
            Text(tr("一次搜索全部可用站点"))
                .font(.subheadline)
                .foregroundStyle(DiscoveryTheme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14).fill(DiscoveryTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(DiscoveryTheme.line, lineWidth: 1))
    }

    @ViewBuilder
    private var footer: some View {
        switch model.footerState {
        case .idle, .loadMore:
            EmptyView()
        case .noNodes:
            DiscoveryStatusRow(systemImage: "exclamationmark.triangle", text: tr("暂无可用站点"))
                .accessibilityIdentifier("discovery-footer")
        case .searching:
            HStack(spacing: 8) {
                ProgressView()
                Text(tr("正在搜索"))
                    .font(.subheadline)
                    .foregroundStyle(DiscoveryTheme.muted)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .accessibilityIdentifier("discovery-footer")
        case .searchingWithResults:
            HStack(spacing: 8) {
                ProgressView()
                Text(tr("仍在搜索"))
                    .font(.subheadline)
                    .foregroundStyle(DiscoveryTheme.muted)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .accessibilityIdentifier("discovery-footer")
        case .partialFailure:
            DiscoveryFooterButton(
                tr("部分结果未加载 · 重试"),
                systemImage: "arrow.clockwise",
                identifier: "discovery-retry"
            ) {
                model.retryFailed()
            }
        case .allFailed:
            DiscoveryFooterButton(
                tr("搜索失败 · 重试"),
                systemImage: "arrow.clockwise",
                identifier: "discovery-retry"
            ) {
                model.retryFailed()
            }
        case .notFound:
            DiscoveryStatusRow(
                systemImage: "magnifyingglass",
                text: tr(model.activeMode == .video ? "未找到相关视频" : "没有匹配的作品")
            )
            .accessibilityIdentifier("discovery-footer")
        }
        if model.canLoadMore {
            DiscoveryFooterButton(
                tr("加载更多"),
                systemImage: "plus",
                identifier: "discovery-load-more"
            ) {
                model.loadMore()
            }
        }
    }

    private func submit() {
        editing = false
        model.submit(model.draftQuery)
    }
}

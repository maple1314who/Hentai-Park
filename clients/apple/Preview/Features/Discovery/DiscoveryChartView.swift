import SwiftUI

public struct DiscoveryChartView: View {
    @ObservedObject private var model: DiscoveryChartModel
    private let tr: (String) -> String
    private let onOpen: (DiscoveryOpenRequest) -> Void

    public init(
        model: DiscoveryChartModel,
        tr: @escaping (String) -> String,
        onOpen: @escaping (DiscoveryOpenRequest) -> Void
    ) {
        self.model = model
        self.tr = tr
        self.onOpen = onOpen
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if model.chartSites.isEmpty {
                    DiscoveryStatusRow(systemImage: "chart.bar", text: tr("榜单暂无内容"))
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(model.chartSites) { site in
                                DiscoveryChip(
                                    site.name,
                                    selected: site.key == model.selectedSiteKey,
                                    identifier: "discovery-chart-site-\(site.key)"
                                ) {
                                    model.selectSite(site)
                                }
                            }
                        }
                    }
                    if let site = model.selectedSite {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(site.charts) { chart in
                                    DiscoveryChip(
                                        chart.title,
                                        selected: chart.id == model.selectedChartID,
                                        identifier: "discovery-chart-\(chart.id)"
                                    ) {
                                        model.selectChart(chart)
                                    }
                                }
                            }
                        }
                        if model.isLoading {
                            HStack {
                                ProgressView()
                                Spacer()
                            }
                            .frame(minHeight: 44)
                        } else if model.failed {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(tr("加载失败"))
                                    .font(.subheadline)
                                    .foregroundStyle(DiscoveryTheme.muted)
                                DiscoveryFooterButton(
                                    tr("重试"),
                                    systemImage: "arrow.clockwise",
                                    identifier: "discovery-chart-retry"
                                ) {
                                    model.retry()
                                }
                            }
                        } else if model.works.isEmpty {
                            DiscoveryStatusRow(systemImage: "chart.bar", text: tr("榜单暂无内容"))
                        } else if site.mediaType == .novel {
                            LazyVStack(spacing: 8) {
                                ForEach(model.works) { work in
                                    DiscoveryWorkRow(
                                        work: work,
                                        tr: tr,
                                        identifier: "discovery-chart-hit-\(work.siteKey)-\(work.workID)",
                                        onOpen: onOpen
                                    )
                                }
                            }
                        } else {
                            DiscoveryWorkGrid(
                                works: model.works,
                                tr: tr,
                                identifierPrefix: "discovery-chart-hit",
                                onOpen: onOpen
                            )
                        }
                    }
                }
            }
            .padding(16)
        }
        .onAppear {
            model.loadIfNeeded()
        }
    }
}

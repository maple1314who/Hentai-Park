import SwiftUI

@MainActor
struct ParkRustHomeContinueView: View {
    @ObservedObject var model: ParkRustHistoryModel
    let context: ParkRustContext

    var body: some View {
        Group {
            if let row = model.latestRow {
                Button {
                    model.open(row, using: context)
                } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.white.opacity(0.16))
                            Image(systemName: row.isVideo ? "play.fill" : "book.fill")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .frame(width: 44, height: 44)

                        VStack(alignment: .leading, spacing: 3) {
                            Text(context.tr(row.actionKey))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.82))
                            Text(row.title)
                                .font(.headline)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(row.progressText(tr: context.tr))
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.82))
                                .lineLimit(1)
                        }

                        Spacer(minLength: 0)

                        Image(systemName: "chevron.forward")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(red: 0.10, green: 0.30, blue: 0.24))
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("park-continue")
            }
        }
        .task { await model.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .parkHistoryChanged)) { _ in
            Task { @MainActor in await model.refresh() }
        }
    }
}

@MainActor
struct ParkRustLibraryHistoryView: View {
    @ObservedObject var model: ParkRustHistoryModel
    let context: ParkRustContext
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.lastWriteFailed {
                writeFailureBanner
            }
            if model.loadFailed {
                loadFailureCard
            } else if model.rows.isEmpty {
                if model.loading {
                    HStack {
                        ProgressView()
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 8)
                } else {
                    ParkLibraryEmptyState(
                        symbol: "clock.arrow.circlepath",
                        title: context.tr("还没有历史记录"),
                        message: context.tr("打开作品后，继续阅读和播放位置会显示在这里。"),
                        restoreTitle: nil,
                        restoreAction: nil
                    )
                }
            } else {
                ForEach(model.rows) { row in
                    rowView(row)
                }
            }
        }
        .task { await model.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .parkHistoryChanged)) { _ in
            Task { @MainActor in await model.refresh() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("park-rust-history")
    }

    private var writeFailureBanner: some View {
        ParkLibraryCard(scheme: scheme) {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(ParkLibraryPalette.danger(scheme))
                Text(context.tr("保存失败"))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(ParkLibraryPalette.text(scheme))
                Spacer(minLength: 0)
                Button(context.tr("关闭")) {
                    model.clearWriteFailure()
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ParkLibraryPalette.accent(scheme))
                .frame(minHeight: 44)
                .buttonStyle(.plain)
                .accessibilityIdentifier("park-rust-history-write-failed-dismiss")
            }
        }
        .accessibilityIdentifier("park-rust-history-write-failed")
    }

    private var loadFailureCard: some View {
        ParkLibraryCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: 10) {
                Text(context.tr("加载失败"))
                    .font(.headline)
                    .foregroundStyle(ParkLibraryPalette.text(scheme))
                ParkLibraryActionButton(
                    title: context.tr("重试"),
                    systemImage: "arrow.clockwise",
                    style: .secondary
                ) {
                    Task { @MainActor in await model.refresh() }
                }
                .accessibilityIdentifier("park-rust-history-retry")
            }
        }
        .accessibilityIdentifier("park-rust-history-load-failed")
    }

    private func rowView(_ row: ParkRustHistoryRow) -> some View {
        ParkLibraryCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: 10) {
                ParkLibraryWorkHeader(
                    work: ParkLibraryWork(
                        content: row.content,
                        title: row.title,
                        sourceName: row.sourceName
                    ),
                    kindLabel: context.tr(ParkLibraryKindStyle.labelKey(for: row.content.kind)),
                    badge: nil
                )
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(row.progressText(tr: context.tr))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(ParkLibraryPalette.text(scheme))
                        .lineLimit(2)
                    Spacer(minLength: 0)
                    Text(row.timeText(locale: context.locale))
                        .font(.caption)
                        .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                        .lineLimit(1)
                }
                ParkLibraryActionRow {
                    ParkLibraryActionButton(
                        title: context.tr(row.actionKey),
                        systemImage: row.actionSymbol,
                        style: .primary
                    ) {
                        model.open(row, using: context)
                    }
                    .accessibilityIdentifier("park-library-history-open-\(row.id)")
                }
            }
        }
        .accessibilityIdentifier("park-library-history-row-\(row.id)")
    }
}

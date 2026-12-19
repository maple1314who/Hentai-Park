import SwiftUI

// MARK: - Favorites

struct ParkLibraryFavoritesSection: View {
    @ObservedObject var store: ParkLibraryStore
    let tr: (String) -> String
    let open: (ParkOpenRequest) -> Void
    let confirm: (ParkLibraryPendingAction) -> Void
    let restoreDemo: (() -> Void)?

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if store.localFavorites.isEmpty && store.originalFavorites.isEmpty {
            ParkLibraryEmptyState(
                symbol: "books.vertical",
                title: tr("书库还是空的"),
                message: tr("收藏、历史、订阅和下载会显示在这里。"),
                restoreTitle: restoreDemo == nil ? nil : tr("恢复演示数据"),
                restoreAction: restoreDemo
            )
        } else {
            VStack(alignment: .leading, spacing: 16) {
                localGroup
                originalGroup
            }
        }
    }

    private var localGroup: some View {
        ParkLibraryCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: 12) {
                ParkLibraryGroupHeader(
                    symbol: "internaldrive",
                    title: tr("本地收藏"),
                    count: store.localFavorites.count,
                    description: tr("本地收藏仅保存在这台设备，与原站收藏分开。")
                )
                if store.localFavorites.isEmpty {
                    Text(tr("还没有收藏"))
                        .font(.subheadline)
                        .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                        .frame(minHeight: 44, alignment: .leading)
                } else {
                    ForEach(Array(store.localFavorites.enumerated()), id: \.element.id) { index, item in
                        if index > 0 { Divider() }
                        localFavoriteRow(item)
                    }
                }
            }
        }
        .accessibilityIdentifier("park-library-local-favorites-group")
    }

    private func localFavoriteRow(_ item: ParkLibraryFavorite) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ParkLibraryWorkHeader(
                work: item.work,
                kindLabel: tr(ParkLibraryKindStyle.labelKey(for: item.work.content.kind)),
                badge: ParkLibraryBadgeSpec(tr("本地"), symbol: "internaldrive", tone: .neutral)
            )
            if let note = item.note {
                Text(note)
                    .font(.subheadline)
                    .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
            }
            ParkLibraryActionRow {
                ParkLibraryActionButton(
                    title: tr("打开"),
                    systemImage: "arrow.up.right.square",
                    style: .primary
                ) {
                    open(ParkOpenRequest(content: item.work.content))
                }
                .accessibilityIdentifier("park-library-local-favorite-open-\(item.id)")

                ParkLibraryActionButton(
                    title: tr("移除"),
                    systemImage: "trash",
                    style: .destructive
                ) {
                    confirm(.removeLocalFavorite(id: item.id, title: item.work.title))
                }
                .accessibilityIdentifier("park-library-local-favorite-remove-\(item.id)")
            }
        }
    }

    private var originalGroup: some View {
        ParkLibraryCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: 12) {
                ParkLibraryGroupHeader(
                    symbol: "globe",
                    title: tr("原站收藏"),
                    count: store.originalFavorites.count,
                    description: tr("原站收藏来自演示账号快照，本预览不会修改账号。")
                )
                if store.originalFavorites.isEmpty {
                    Text(tr("暂无内容"))
                        .font(.subheadline)
                        .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                        .frame(minHeight: 44, alignment: .leading)
                } else {
                    ForEach(Array(store.originalFavorites.enumerated()), id: \.element.id) { index, item in
                        if index > 0 { Divider() }
                        originalFavoriteRow(item)
                    }
                }
            }
        }
        .accessibilityIdentifier("park-library-original-favorites-group")
    }

    private func originalFavoriteRow(_ item: ParkLibraryFavorite) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ParkLibraryWorkHeader(
                work: item.work,
                kindLabel: tr(ParkLibraryKindStyle.labelKey(for: item.work.content.kind)),
                badge: ParkLibraryBadgeSpec(tr("原站"), symbol: "globe", tone: .accent)
            )
            if let note = item.note {
                Text(note)
                    .font(.subheadline)
                    .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
            }
            ParkLibraryActionRow {
                ParkLibraryActionButton(
                    title: tr("打开"),
                    systemImage: "arrow.up.right.square",
                    style: .primary
                ) {
                    open(ParkOpenRequest(content: item.work.content))
                }
                .accessibilityIdentifier("park-library-original-favorite-open-\(item.id)")
            }
        }
    }
}

// MARK: - History

struct ParkLibraryHistorySection: View {
    @ObservedObject var store: ParkLibraryStore
    let tr: (String) -> String
    let open: (ParkOpenRequest) -> Void
    let confirm: (ParkLibraryPendingAction) -> Void
    let restoreDemo: (() -> Void)?

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if store.history.isEmpty {
            ParkLibraryEmptyState(
                symbol: "clock.arrow.circlepath",
                title: tr("还没有历史记录"),
                message: tr("打开作品后，继续阅读和播放位置会显示在这里。"),
                restoreTitle: restoreDemo == nil ? nil : tr("恢复演示数据"),
                restoreAction: restoreDemo
            )
        } else {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(store.history) { item in
                    historyRow(item)
                }
            }
        }
    }

    private func historyRow(_ item: ParkLibraryHistoryItem) -> some View {
        ParkLibraryCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: 10) {
                ParkLibraryWorkHeader(
                    work: item.work,
                    kindLabel: tr(ParkLibraryKindStyle.labelKey(for: item.work.content.kind)),
                    badge: nil
                )
                HStack(spacing: 6) {
                    Text(item.progressText)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(ParkLibraryPalette.text(scheme))
                    Text("·")
                        .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                    Text(item.timeText)
                        .font(.caption)
                        .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                }
                ParkLibraryActionRow {
                    ParkLibraryActionButton(
                        title: tr(item.actionKey),
                        systemImage: item.intent == .play ? "play.fill" : "arrow.right",
                        style: .primary
                    ) {
                        open(item.openRequest)
                    }
                    .accessibilityIdentifier("park-library-history-open-\(item.id)")

                    ParkLibraryActionButton(
                        title: tr("移除记录"),
                        systemImage: "trash",
                        style: .destructive
                    ) {
                        confirm(.removeHistory(id: item.id, title: item.work.title))
                    }
                    .accessibilityIdentifier("park-library-history-remove-\(item.id)")
                }
            }
        }
    }
}

// MARK: - Subscription updates

struct ParkLibraryUpdatesSection: View {
    @ObservedObject var store: ParkLibraryStore
    let tr: (String) -> String
    let open: (ParkOpenRequest) -> Void
    let restoreDemo: (() -> Void)?

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if store.updates.isEmpty {
            ParkLibraryEmptyState(
                symbol: "bell",
                title: tr("暂无更新"),
                message: tr("订阅的作品有新内容时会显示在这里。"),
                restoreTitle: restoreDemo == nil ? nil : tr("恢复演示数据"),
                restoreAction: restoreDemo
            )
        } else {
            VStack(alignment: .leading, spacing: 12) {
                summaryCard
                ForEach(store.updates) { update in
                    updateRow(update)
                }
            }
        }
    }

    private var summaryCard: some View {
        ParkLibraryCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: 10) {
                Text(summaryText)
                    .font(.headline)
                    .foregroundStyle(ParkLibraryPalette.text(scheme))
                    .fixedSize(horizontal: false, vertical: true)
                if !store.subscriptionTargets.isEmpty {
                    Text(tr("订阅") + " · " + store.subscriptionTargets.map(\.label).joined(separator: " / "))
                        .font(.caption)
                        .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if store.unreadUpdateCount > 0 {
                    ParkLibraryActionRow {
                        ParkLibraryActionButton(
                            title: tr("全部标为已读"),
                            systemImage: "checkmark.circle",
                            style: .secondary
                        ) {
                            store.markAllUpdatesRead()
                        }
                        .accessibilityIdentifier("park-library-updates-read-all")
                    }
                } else {
                    ParkLibraryBadge(spec: ParkLibraryBadgeSpec(tr("已读"), symbol: "checkmark.circle.fill", tone: .success))
                }
            }
        }
    }

    private var summaryText: String {
        tr("{value0} 部作品有 {value1} 个新章节")
            .replacingOccurrences(of: "{value0}", with: "\(store.updatedWorkCount)")
            .replacingOccurrences(of: "{value1}", with: "\(store.updates.count)")
    }

    private func updateRow(_ update: ParkLibrarySubscriptionUpdate) -> some View {
        let badge = update.isUnread
            ? ParkLibraryBadgeSpec(tr("未读"), symbol: "circle.fill", tone: .accent)
            : ParkLibraryBadgeSpec(tr("已读"), symbol: "checkmark.circle", tone: .neutral)
        return ParkLibraryCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: 10) {
                ParkLibraryWorkHeader(
                    work: update.work,
                    kindLabel: tr(ParkLibraryKindStyle.labelKey(for: update.work.content.kind)),
                    badge: badge
                )
                HStack(spacing: 6) {
                    Text(update.detail)
                        .font(.subheadline)
                        .foregroundStyle(ParkLibraryPalette.text(scheme))
                    Text("·")
                        .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                    Text(update.timeText)
                        .font(.caption)
                        .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                }
                ParkLibraryActionRow {
                    ParkLibraryActionButton(
                        title: tr("打开"),
                        systemImage: "arrow.up.right.square",
                        style: .primary
                    ) {
                        open(update.openRequest)
                    }
                    .accessibilityIdentifier("park-library-update-open-\(update.id)")

                    if update.isUnread {
                        ParkLibraryActionButton(
                            title: tr("标为已读"),
                            systemImage: "checkmark.circle",
                            style: .secondary
                        ) {
                            store.markUpdateRead(id: update.id)
                        }
                        .accessibilityIdentifier("park-library-update-read-\(update.id)")
                    }
                }
            }
        }
    }
}

// MARK: - Recordings

struct ParkLibraryRecordingsSection: View {
    @ObservedObject var store: ParkLibraryStore
    let tr: (String) -> String
    let open: (ParkOpenRequest) -> Void
    let confirm: (ParkLibraryPendingAction) -> Void
    let restoreDemo: (() -> Void)?

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if store.recordings.isEmpty {
            ParkLibraryEmptyState(
                symbol: "record.circle",
                title: tr("还没有录制"),
                message: tr("录制的直播会保存在这里，与播放分开。"),
                restoreTitle: restoreDemo == nil ? nil : tr("恢复演示数据"),
                restoreAction: restoreDemo
            )
        } else {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(store.recordings) { item in
                    recordingRow(item)
                }
            }
        }
    }

    private func recordingRow(_ item: ParkLibraryRecording) -> some View {
        let badge = item.isRecording
            ? ParkLibraryBadgeSpec(tr("正在录制"), symbol: "record.circle.fill", tone: .danger)
            : ParkLibraryBadgeSpec(tr("录制已完成"), symbol: "checkmark.circle.fill", tone: .success)
        return ParkLibraryCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: 10) {
                ParkLibraryWorkHeader(
                    work: item.work,
                    kindLabel: tr(ParkLibraryKindStyle.labelKey(for: item.work.content.kind)),
                    badge: badge
                )
                HStack(spacing: 6) {
                    Text(item.elapsedText)
                        .font(.subheadline.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(ParkLibraryPalette.text(scheme))
                    Text("·")
                        .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                    Text("\(tr("录制分卷")) \(max(1, item.volumeCount))")
                        .font(.caption)
                        .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                }
                if item.isRecording {
                    Text(tr("录制进行中，未在播放；停止后可播放录制文件。"))
                        .font(.caption)
                        .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
                ParkLibraryActionRow {
                    if item.isRecording {
                        ParkLibraryActionButton(
                            title: tr("停止录制"),
                            systemImage: "stop.fill",
                            style: .primary
                        ) {
                            store.stopRecording(id: item.id)
                        }
                        .accessibilityIdentifier("park-library-recording-stop-\(item.id)")
                    } else if let request = item.playRequest {
                        ParkLibraryActionButton(
                            title: tr("播放"),
                            systemImage: "play.fill",
                            style: .primary
                        ) {
                            open(request)
                        }
                        .accessibilityIdentifier("park-library-recording-play-\(item.id)")
                    }

                    ParkLibraryActionButton(
                        title: tr("删除录制"),
                        systemImage: "trash",
                        style: .destructive
                    ) {
                        confirm(.deleteRecording(id: item.id, title: item.work.title))
                    }
                    .accessibilityIdentifier("park-library-recording-delete-\(item.id)")
                }
            }
        }
    }
}

// MARK: - Offline works

struct ParkLibraryOfflineSection: View {
    @ObservedObject var store: ParkLibraryStore
    let tr: (String) -> String
    let openOffline: (ParkLibraryOfflineWork) -> Void
    let redownload: (ParkLibraryOfflineWork) -> Void
    let confirm: (ParkLibraryPendingAction) -> Void
    let restoreDemo: (() -> Void)?

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if store.offlineWorks.isEmpty {
            ParkLibraryEmptyState(
                symbol: "arrow.down.circle",
                title: tr("还没有可离线打开的作品"),
                message: tr("下载完成的章节和视频会出现在这里。"),
                restoreTitle: restoreDemo == nil ? nil : tr("恢复演示数据"),
                restoreAction: restoreDemo
            )
        } else {
            VStack(alignment: .leading, spacing: 12) {
                ParkLibrarySectionNote(text: tr("可离线打开的作品与下载任务分开管理；文件缺失时不会自动联网。"))
                HStack(spacing: 6) {
                    Text("\(store.availableOfflineCount) \(tr("可离线打开"))")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ParkLibraryPalette.success(scheme))
                    if store.missingOfflineCount > 0 {
                        Text("·")
                            .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                        Text("\(store.missingOfflineCount) \(tr("文件缺失"))")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ParkLibraryPalette.danger(scheme))
                    }
                }
                .padding(.horizontal, 2)

                ForEach(store.offlineWorks) { item in
                    offlineRow(item)
                }
            }
        }
    }

    private func badge(for availability: ParkLibraryOfflineAvailability) -> ParkLibraryBadgeSpec {
        switch availability {
        case .available:
            return ParkLibraryBadgeSpec(tr("可离线打开"), symbol: "checkmark.circle.fill", tone: .success)
        case .partial:
            return ParkLibraryBadgeSpec(tr("部分下载"), symbol: "circle.lefthalf.filled", tone: .warning)
        case .missing:
            return ParkLibraryBadgeSpec(tr("文件缺失"), symbol: "exclamationmark.triangle.fill", tone: .danger)
        }
    }

    private func offlineRow(_ item: ParkLibraryOfflineWork) -> some View {
        let isMissing = item.availability == .missing
        let actionTitle = tr(ParkLibraryKindStyle.offlineActionKey(for: item.work.content.kind))
        let actionSymbol = isMissing ? "exclamationmark.triangle" : ParkLibraryKindStyle.offlineActionSymbol(for: item.work.content.kind)
        return ParkLibraryCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: 10) {
                ParkLibraryWorkHeader(
                    work: item.work,
                    kindLabel: tr(ParkLibraryKindStyle.labelKey(for: item.work.content.kind)),
                    badge: badge(for: item.availability)
                )
                Text(item.detail)
                    .font(.subheadline)
                    .foregroundStyle(isMissing ? ParkLibraryPalette.danger(scheme) : ParkLibraryPalette.secondaryText(scheme))
                    .fixedSize(horizontal: false, vertical: true)
                ParkLibraryActionRow {
                    ParkLibraryActionButton(
                        title: actionTitle,
                        systemImage: actionSymbol,
                        style: isMissing ? .secondary : .primary
                    ) {
                        openOffline(item)
                    }
                    .accessibilityIdentifier("park-library-offline-open-\(item.id)")

                    if isMissing {
                        ParkLibraryActionButton(
                            title: tr("重新下载"),
                            systemImage: "arrow.clockwise",
                            style: .primary
                        ) {
                            redownload(item)
                        }
                        .accessibilityIdentifier("park-library-offline-redownload-\(item.id)")
                    }

                    ParkLibraryActionButton(
                        title: tr("删除"),
                        systemImage: "trash",
                        style: .destructive
                    ) {
                        confirm(.deleteOffline(id: item.id, title: item.work.title))
                    }
                    .accessibilityIdentifier("park-library-offline-delete-\(item.id)")
                }
            }
        }
    }
}

// MARK: - Download tasks

struct ParkLibraryDownloadsSection: View {
    @ObservedObject var store: ParkLibraryStore
    let tr: (String) -> String
    let confirm: (ParkLibraryPendingAction) -> Void
    let restoreDemo: (() -> Void)?

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if store.downloadTasks.isEmpty {
            ParkLibraryEmptyState(
                symbol: "square.and.arrow.down",
                title: tr("没有下载任务"),
                message: tr("进行中、暂停、失败和已完成的任务会显示在这里。"),
                restoreTitle: restoreDemo == nil ? nil : tr("恢复演示数据"),
                restoreAction: restoreDemo
            )
        } else {
            VStack(alignment: .leading, spacing: 12) {
                ParkLibrarySectionNote(text: tr("进行中、暂停、失败与已完成分别显示；移除任务不会删除已下载文件。"))
                ForEach(store.downloadTasks) { task in
                    taskRow(task)
                }
            }
        }
    }

    private func badge(for status: ParkLibraryDownloadStatus) -> ParkLibraryBadgeSpec {
        switch status {
        case .downloading:
            return ParkLibraryBadgeSpec(tr("下载中"), symbol: "arrow.down.circle.fill", tone: .accent)
        case .paused:
            return ParkLibraryBadgeSpec(tr("已暂停"), symbol: "pause.circle.fill", tone: .warning)
        case .waiting:
            return ParkLibraryBadgeSpec(tr("等待中"), symbol: "clock.fill", tone: .neutral)
        case .failed:
            return ParkLibraryBadgeSpec(tr("下载失败"), symbol: "exclamationmark.triangle.fill", tone: .danger)
        case .completed:
            return ParkLibraryBadgeSpec(tr("已完成"), symbol: "checkmark.circle.fill", tone: .success)
        }
    }

    private func tint(for status: ParkLibraryDownloadStatus) -> Color {
        switch status {
        case .downloading: return ParkLibraryPalette.accent(scheme)
        case .paused: return ParkLibraryPalette.warning(scheme)
        case .waiting: return ParkLibraryPalette.secondaryText(scheme)
        case .failed: return ParkLibraryPalette.danger(scheme)
        case .completed: return ParkLibraryPalette.success(scheme)
        }
    }

    private func taskRow(_ task: ParkLibraryDownloadTask) -> some View {
        ParkLibraryCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: 10) {
                ParkLibraryWorkHeader(
                    work: task.work,
                    kindLabel: tr(ParkLibraryKindStyle.labelKey(for: task.work.content.kind)),
                    badge: badge(for: task.status)
                )
                ParkLibraryProgressRow(value: task.clampedProgress, tint: tint(for: task.status))
                if let detail = task.detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(task.status == .failed ? ParkLibraryPalette.danger(scheme) : ParkLibraryPalette.secondaryText(scheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
                ParkLibraryActionRow {
                    switch task.status {
                    case .downloading:
                        ParkLibraryActionButton(
                            title: tr("暂停"),
                            systemImage: "pause.fill",
                            style: .primary
                        ) {
                            store.pauseTask(id: task.id)
                        }
                        .accessibilityIdentifier("park-library-task-pause-\(task.id)")
                    case .paused:
                        ParkLibraryActionButton(
                            title: tr("继续"),
                            systemImage: "play.fill",
                            style: .primary
                        ) {
                            store.resumeTask(id: task.id)
                        }
                        .accessibilityIdentifier("park-library-task-resume-\(task.id)")
                    case .failed:
                        ParkLibraryActionButton(
                            title: tr("重试"),
                            systemImage: "arrow.clockwise",
                            style: .primary
                        ) {
                            store.retryTask(id: task.id)
                        }
                        .accessibilityIdentifier("park-library-task-retry-\(task.id)")
                    case .waiting:
                        EmptyView()
                    case .completed:
                        EmptyView()
                    }

                    if task.status == .failed || task.status == .completed || task.status == .waiting {
                        ParkLibraryActionButton(
                            title: tr("移除任务（保留文件）"),
                            systemImage: "trash",
                            style: .destructive
                        ) {
                            confirm(.removeTask(id: task.id, title: task.work.title))
                        }
                        .accessibilityIdentifier("park-library-task-remove-\(task.id)")
                    }
                }
            }
        }
    }
}

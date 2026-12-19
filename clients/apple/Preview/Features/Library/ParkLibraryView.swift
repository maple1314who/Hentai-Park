import SwiftUI

/// Entry view for the library and downloads module.
///
/// The host owns navigation; this view only emits `ParkOpenRequest` callbacks.
/// - `onOpen`: regular online open (favorites, history, subscription updates, completed recordings).
/// - `onOpenOffline`: open an available or partially downloaded offline work. Missing files never
///   invoke either callback and instead show an inline alert.
/// All changes are in-memory only (`ParkLibraryStore`); no real library, files, accounts, or
/// network are read or written.
@MainActor
struct ParkLibraryView: View {
    @StateObject private var store: ParkLibraryStore
    private let tr: (String) -> String
    private let onOpen: (ParkOpenRequest) -> Void
    private let onOpenOffline: (ParkOpenRequest) -> Void
    private let showsDemoControls: Bool
    private let externalHistory: AnyView?
    private let externalHistoryCount: Int?

    @State private var section: ParkLibrarySection
    @State private var alert: ParkLibraryAlert?
    @State private var noticeKey: String?
    @Environment(\.colorScheme) private var scheme

    init(
        store: ParkLibraryStore? = nil,
        initialSection: ParkLibrarySection = .favorites,
        tr: @escaping (String) -> String,
        onOpen: @escaping (ParkOpenRequest) -> Void,
        onOpenOffline: ((ParkOpenRequest) -> Void)? = nil,
        showsDemoControls: Bool = true,
        historyContent: AnyView? = nil,
        historyCount: Int? = nil
    ) {
        _store = StateObject(wrappedValue: store ?? ParkLibraryStore())
        _section = State(initialValue: initialSection)
        self.tr = tr
        self.onOpen = onOpen
        self.onOpenOffline = onOpenOffline ?? onOpen
        self.showsDemoControls = showsDemoControls
        self.externalHistory = historyContent
        self.externalHistoryCount = historyCount
    }

    /// 正式宿主传入真实历史区后，不再显示演示预置历史或“仅在内存”声明。
    private var usesExternalHistory: Bool { externalHistory != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                sectionBar
                if let noticeKey {
                    noticeBanner(noticeKey)
                }
                sectionContent
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            .frame(maxWidth: 760, alignment: .topLeading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(ParkLibraryPalette.page(scheme).ignoresSafeArea())
        .alert(
            alert.map { tr($0.titleKey) } ?? "",
            isPresented: Binding(
                get: { alert != nil },
                set: { if !$0 { alert = nil } }
            ),
            presenting: alert
        ) { item in
            switch item {
            case .confirm(let pending):
                Button(tr("取消"), role: .cancel) {
                    alert = nil
                }
                Button(tr(pending.confirmKey), role: .destructive) {
                    perform(pending)
                    alert = nil
                }
            case .missingFile:
                Button(tr("确定"), role: .cancel) {
                    alert = nil
                }
            }
        } message: { item in
            if let title = item.detailTitle {
                Text(title + "\n" + tr(item.messageKey))
            } else {
                Text(tr(item.messageKey))
            }
        }
        .accessibilityIdentifier("park-library")
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(usesExternalHistory ? "PARK  /  LIBRARY" : "PARK  /  DEMO")
                    .font(.caption.weight(.semibold))
                    .tracking(1.4)
                    .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                Text(tr("书库"))
                    .font(.system(size: 32, weight: .bold, design: .serif))
                    .foregroundStyle(ParkLibraryPalette.text(scheme))
                if !usesExternalHistory {
                    Text(tr("演示数据") + " · " + tr("仅在内存生效"))
                        .font(.subheadline)
                        .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            if showsDemoControls && !usesExternalHistory {
                demoMenu
            }
        }
    }

    private var demoMenu: some View {
        Menu {
            ForEach(ParkLibraryDemoScenario.allCases) { scenario in
                Button {
                    store.apply(scenario)
                    noticeKey = nil
                } label: {
                    if store.scenario == scenario {
                        Label(tr(scenario.titleKey), systemImage: "checkmark")
                    } else {
                        Text(tr(scenario.titleKey))
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 13, weight: .semibold))
                Text(tr("演示状态"))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(ParkLibraryPalette.accent(scheme))
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(
                Capsule().fill(ParkLibraryPalette.card(scheme))
            )
            .overlay(
                Capsule().stroke(ParkLibraryPalette.border(scheme), lineWidth: 1)
            )
            .contentShape(Capsule())
        }
        .accessibilityIdentifier("park-library-demo-menu")
    }

    // MARK: - Section navigation

    private var sectionBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ParkLibrarySection.allCases) { item in
                        sectionChip(item)
                            .id(item.id)
                    }
                }
                .padding(.vertical, 1)
            }
            .onAppear {
                proxy.scrollTo(section.id, anchor: .center)
            }
        }
    }

    private func sectionChip(_ item: ParkLibrarySection) -> some View {
        let selected = section == item
        let count = item == .history && usesExternalHistory
            ? (externalHistoryCount ?? 0)
            : store.count(for: item)
        return Button {
            section = item
            noticeKey = nil
        } label: {
            HStack(spacing: 6) {
                Image(systemName: item.symbol)
                    .font(.system(size: 13, weight: .semibold))
                Text(tr(item.titleKey))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                if count > 0 {
                    Text("\(count)")
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule().fill(
                                selected
                                    ? Color.white.opacity(0.22)
                                    : ParkLibraryPalette.countBackground(scheme)
                            )
                        )
                }
            }
            .foregroundStyle(
                selected
                    ? ParkLibraryPalette.accentForeground(scheme)
                    : ParkLibraryPalette.text(scheme)
            )
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(
                Capsule().fill(
                    selected
                        ? ParkLibraryPalette.accent(scheme)
                        : ParkLibraryPalette.card(scheme)
                )
            )
            .overlay(
                Capsule().stroke(
                    selected ? Color.clear : ParkLibraryPalette.border(scheme),
                    lineWidth: 1
                )
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("park-library-section-\(item.identifier)")
    }

    private func noticeBanner(_ key: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(ParkLibraryPalette.success(scheme))
            Text(tr(key))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(ParkLibraryPalette.text(scheme))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 44)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(ParkLibraryPalette.success(scheme).opacity(scheme == .dark ? 0.16 : 0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(ParkLibraryPalette.success(scheme).opacity(0.25), lineWidth: 1)
        )
        .accessibilityIdentifier("park-library-notice")
    }

    // MARK: - Sections

    @ViewBuilder private var sectionContent: some View {
        switch section {
        case .favorites:
            ParkLibraryFavoritesSection(
                store: store,
                tr: tr,
                open: onOpen,
                confirm: requestConfirm,
                restoreDemo: restoreDemo
            )
        case .history:
            if let externalHistory {
                externalHistory
            } else {
                ParkLibraryHistorySection(
                    store: store,
                    tr: tr,
                    open: onOpen,
                    confirm: requestConfirm,
                    restoreDemo: restoreDemo
                )
            }
        case .updates:
            ParkLibraryUpdatesSection(
                store: store,
                tr: tr,
                open: onOpen,
                restoreDemo: restoreDemo
            )
        case .recordings:
            ParkLibraryRecordingsSection(
                store: store,
                tr: tr,
                open: onOpen,
                confirm: requestConfirm,
                restoreDemo: restoreDemo
            )
        case .offline:
            ParkLibraryOfflineSection(
                store: store,
                tr: tr,
                openOffline: handleOfflineOpen,
                redownload: handleRedownload,
                confirm: requestConfirm,
                restoreDemo: restoreDemo
            )
        case .downloads:
            ParkLibraryDownloadsSection(
                store: store,
                tr: tr,
                confirm: requestConfirm,
                restoreDemo: restoreDemo
            )
        }
    }

    private var restoreDemo: (() -> Void)? {
        guard showsDemoControls, !usesExternalHistory else { return nil }
        return {
            store.apply(.full)
            noticeKey = nil
        }
    }

    private func requestConfirm(_ action: ParkLibraryPendingAction) {
        alert = .confirm(action)
    }

    private func perform(_ action: ParkLibraryPendingAction) {
        store.apply(action)
    }

    private func handleOfflineOpen(_ item: ParkLibraryOfflineWork) {
        switch store.offlineDecision(id: item.id) {
        case .openOffline(let request):
            onOpenOffline(request)
        case .openOnline(let request):
            onOpen(request)
        case .missingFile:
            alert = .missingFile(workTitle: item.work.title)
        }
    }

    private func handleRedownload(_ item: ParkLibraryOfflineWork) {
        if store.redownloadOffline(id: item.id) {
            noticeKey = "已加入下载队列"
        }
    }
}

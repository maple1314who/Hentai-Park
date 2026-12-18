import Foundation
import ParkCore
import SwiftUI

struct VideoSearchLinkTarget: Identifiable, Equatable, Sendable {
  let siteKey: String
  let workID: String

  var id: String { siteKey + "|" + workID }
}

enum VideoSearchRoute {
  case details(InstalledSite, String, SiteWork?)
  case player(ChapterKey, String)
}

@MainActor private final class VideoSearchLane {
  let siteKey: String
  let search: AggregateSearch
  var started = false
  var consumer: Task<Void, Never>?

  init(siteKey: String, search: AggregateSearch) {
    self.siteKey = siteKey
    self.search = search
  }
}

@MainActor final class VideoSearchController: ObservableObject {
  @Published var draft: String = ""
  @Published private(set) var keyword: String = ""
  @Published private(set) var board = VideoSearchBoard<SiteWork>()
  @Published private(set) var sites: [String: InstalledSite] = [:]
  @Published private(set) var preparing = false
  @Published private(set) var scopeFailed = false
  @Published private(set) var hasSearched = false
  @Published private(set) var notice: String?
  @Published private(set) var linkChoices: [VideoSearchLinkTarget] = []
  @Published var directLink: VideoSearchLinkTarget?
  @Published var route: VideoSearchRoute?
  @Published var scrollAnchor: VideoSearchWorkKey?

  private var session: ProgressSession?
  private var library: SourceLibrary?
  private var epoch = 0
  private var preparation: Task<Void, Never>?
  private var lanes: [String: VideoSearchLane] = [:]
  private var pendingStarts: [String] = []
  private var activeSiteKeys = Set<String>()
  private let maxActiveLanes = 6

  func submit(word: String, session: ProgressSession, library: SourceLibrary) {
    let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    beginSearch(trimmed, session: session, library: library)
  }

  func loadMore() {
    guard !preparing, !scopeFailed, !keyword.isEmpty else { return }
    let keys = board.eligibleNextPageSiteKeys
    guard !keys.isEmpty else { return }
    let current = epoch
    var next = board
    var enqueued = false
    for key in keys where !pendingStarts.contains(key) && !activeSiteKeys.contains(key) {
      if next.markBusy(epoch: current, siteKey: key) {
        pendingStarts.append(key)
        enqueued = true
      }
    }
    if enqueued {
      board = next
      pump()
    }
  }

  func retry() {
    guard !preparing else { return }
    if scopeFailed {
      guard let session, let library, !keyword.isEmpty else { return }
      beginSearch(keyword, session: session, library: library)
      return
    }
    guard !keyword.isEmpty else { return }
    let failed = board.failedSiteKeys
    guard !failed.isEmpty else { return }
    let current = epoch
    var next = board
    var enqueued = false
    for key in failed where !pendingStarts.contains(key) && !activeSiteKeys.contains(key) {
      if next.markBusy(epoch: current, siteKey: key) {
        pendingStarts.append(key)
        enqueued = true
      }
    }
    if enqueued {
      board = next
      pump()
    }
  }

  func clearDirectLink() {
    directLink = nil
  }

  func clearLinkChoices() {
    linkChoices = []
  }

  func end() {
    cancelCurrent()
    epoch += 1
    var next = VideoSearchBoard<SiteWork>()
    next.reset(epoch: epoch)
    board = next
    sites = [:]
    preparing = false
    scopeFailed = false
    hasSearched = false
    notice = nil
    linkChoices = []
    directLink = nil
    route = nil
    scrollAnchor = nil
    keyword = ""
    draft = ""
    session = nil
    library = nil
  }

  private func beginSearch(_ word: String, session: ProgressSession, library: SourceLibrary) {
    cancelCurrent()
    epoch += 1
    let current = epoch
    self.session = session
    self.library = library
    keyword = word
    var next = VideoSearchBoard<SiteWork>()
    next.reset(epoch: current)
    board = next
    sites = [:]
    preparing = true
    scopeFailed = false
    hasSearched = false
    notice = nil
    linkChoices = []
    directLink = nil
    route = nil
    scrollAnchor = nil
    preparation = Task { [weak self] in
      await self?.prepareAndSearch(word: word, epoch: current, session: session, library: library)
    }
  }

  private func cancelCurrent() {
    preparation?.cancel()
    preparation = nil
    pendingStarts.removeAll()
    activeSiteKeys.removeAll()
    let active = lanes.values
    lanes.removeAll()
    for lane in active {
      lane.consumer?.cancel()
      let search = lane.search
      Task { await search.close() }
    }
  }

  private func prepareAndSearch(word: String, epoch: Int, session: ProgressSession, library: SourceLibrary) async {
    do {
      var videoSites: [InstalledSite] = []
      var seenSites = Set<String>()
      for domain in VideoSearchDomains.all {
        let scope = try await session.searchScope(library, category: domain)
        try Task.checkCancellation()
        guard epoch == self.epoch else { return }
        for site in scope.sites where VideoSearchDomains.isEligible(
          mediaType: site.mediaType, category: site.category, search: site.search,
          browsable: site.isBrowsableSite, excluded: scope.excluded.contains(site.key)
        ) {
          if seenSites.insert(site.key).inserted { videoSites.append(site) }
        }
      }
      try Task.checkCancellation()
      guard epoch == self.epoch else { return }
      sites = Dictionary(uniqueKeysWithValues: videoSites.map { ($0.key, $0) })

      let rawMatches = try await session.recognizedSearchWorks(library, keyword: word, category: nil, linksOnly: true)
      try Task.checkCancellation()
      guard epoch == self.epoch else { return }
      if !rawMatches.isEmpty {
        let allowed = Set(videoSites.map(\.key))
        var seenTargets = Set<String>()
        let targets = rawMatches.compactMap { pair -> VideoSearchLinkTarget? in
          let site = pair.0
          let workID = pair.1
          guard allowed.contains(site.key) else { return nil }
          let target = VideoSearchLinkTarget(siteKey: site.key, workID: workID)
          return seenTargets.insert(target.id).inserted ? target : nil
        }
        preparing = false
        hasSearched = false
        if targets.isEmpty {
          notice = "该媒体暂不支持，请在原站打开"
        } else if targets.count == 1 {
          directLink = targets[0]
        } else {
          linkChoices = targets
        }
        return
      }

      var prepared: [(InstalledSite, SearchScope)] = []
      for site in videoSites {
        let scope = try await session.searchScope(library, category: site.category, preferred: site.key)
        try Task.checkCancellation()
        guard epoch == self.epoch else { return }
        guard scope.sites.contains(where: { $0.key == site.key }) else { continue }
        prepared.append((site, scope))
      }
      guard epoch == self.epoch else { return }
      var nextBoard = VideoSearchBoard<SiteWork>()
      nextBoard.begin(epoch: epoch, siteKeys: prepared.map { $0.0.key })
      board = nextBoard
      preparing = false
      hasSearched = true
      pendingStarts = prepared.map { $0.0.key }
      for (site, scope) in prepared {
        let search = AggregateSearch(session: session, library: library, keyword: word, scope: scope)
        let lane = VideoSearchLane(siteKey: site.key, search: search)
        lanes[site.key] = lane
        startConsumer(lane: lane, epoch: epoch)
      }
      pump()
    } catch {
      guard epoch == self.epoch, !Task.isCancelled else { return }
      preparing = false
      scopeFailed = true
      hasSearched = false
    }
  }

  private func startConsumer(lane: VideoSearchLane, epoch: Int) {
    guard lane.consumer == nil else { return }
    let updates = lane.search.updates
    let siteKey = lane.siteKey
    lane.consumer = Task { [weak self] in
      for await snapshot in updates {
        guard !Task.isCancelled, let self, self.epoch == epoch else { break }
        self.apply(snapshot: snapshot, epoch: epoch)
        if snapshot.contains(where: { $0.site.key == siteKey && !$0.busy }) {
          self.operationDidFinish(siteKey: siteKey, epoch: epoch)
        }
      }
    }
  }

  private func pump() {
    guard !preparing, !scopeFailed, !keyword.isEmpty else { return }
    while activeSiteKeys.count < maxActiveLanes, !pendingStarts.isEmpty {
      let key = pendingStarts.removeFirst()
      guard activeSiteKeys.insert(key).inserted, let lane = lanes[key] else { continue }
      let search = lane.search
      if !lane.started {
        lane.started = true
        Task { await search.start() }
      } else {
        Task { await search.more(site: key) }
      }
    }
  }

  private func apply(snapshot: [SiteSearchSection], epoch: Int) {
    guard epoch == self.epoch else { return }
    var next = board
    var changed = false
    for section in snapshot {
      let key = section.site.key
      guard sites[key] != nil else { continue }
      let incoming = section.items.map { VideoSearchIncoming(id: $0.id, item: $0) }
      let failed = section.error != nil && !section.busy
      if next.apply(epoch: epoch, siteKey: key, busy: section.busy, hasNext: section.hasNext, failed: failed, total: section.total, items: incoming) {
        changed = true
      }
    }
    if changed { board = next }
  }

  private func operationDidFinish(siteKey: String, epoch: Int) {
    guard epoch == self.epoch else { return }
    if activeSiteKeys.remove(siteKey) != nil {
      pump()
    }
  }
}

@MainActor struct VideoSearchPage: View {
  let session: ProgressSession
  let library: SourceLibrary
  let locale: String
  let incognito: Bool
  let tr: (String) -> String
  let back: () -> Void
  @ObservedObject var controller: VideoSearchController

  private struct PreviewTarget: Identifiable {
    let site: InstalledSite
    let work: SiteWork
    var id: String { site.key + "|" + work.id }
  }

  @Environment(\.sizeCategory) private var textSize
  @Environment(\.colorScheme) private var scheme
  @FocusState private var searchFocused: Bool
  @State private var previewAlert: PreviewTarget?
  @State private var unavailableMessage: String?
  @State private var opening: Task<Void, Never>?

  var body: some View {
    Group {
      if let route = controller.route {
        switch route {
        case .details(let site, let workID, let preview):
          SiteDetails(
            session: session, library: library, site: site, workId: workID, preview: preview,
            locale: locale, incognito: incognito, tr: tr,
            close: { controller.route = nil }
          ).id(site.key + "|" + workID)
        case .player(let key, let title):
          MovieReader(
            key: key, title: title, incognito: incognito, showBack: true, tr: tr,
            back: { controller.route = nil },
            library: library
          ).id(key)
        }
      } else {
        searchRoot
      }
    }
    .onChange(of: controller.directLink) { target in
      guard let target else { return }
      guard let site = controller.sites[target.siteKey] else {
        controller.clearDirectLink()
        return
      }
      controller.clearDirectLink()
      openDetails(site: site, workID: target.workID, preview: nil, anchor: nil)
    }
    .onChange(of: incognito) { _ in
      cancelOpening()
      controller.end()
      previewAlert = nil
      unavailableMessage = nil
      searchFocused = false
    }
    .sheet(isPresented: Binding(
      get: { !controller.linkChoices.isEmpty },
      set: { shown in if !shown { controller.clearLinkChoices() } }
    )) {
      linkChooser
    }
    .alert(tr("仅预览"), isPresented: Binding(
      get: { previewAlert != nil },
      set: { shown in if !shown { previewAlert = nil } }
    ), presenting: previewAlert) { target in
      if target.site.detail {
        Button(tr("查看详情")) {
          previewAlert = nil
          openDetails(site: target.site, workID: target.work.id, preview: target.work, anchor: controller.scrollAnchor)
        }
      }
      Button(tr("取消"), role: .cancel) {
        previewAlert = nil
      }
    } message: { _ in
      Text(tr("该视频仅提供预览，无法直接播放"))
    }
    .alert(tr("无法播放"), isPresented: Binding(
      get: { unavailableMessage != nil },
      set: { shown in if !shown { unavailableMessage = nil } }
    ), presenting: unavailableMessage) { _ in
      Button(tr("确定")) {
        unavailableMessage = nil
      }
    } message: { key in
      Text(tr(key))
    }
  }

  private var searchRoot: some View {
    GeometryReader { geometry in
      VStack(alignment: .leading, spacing: 0) {
        header
        ScrollViewReader { proxy in
          ScrollView {
            VStack(alignment: .leading, spacing: ParkGap.l) {
              content(width: geometry.size.width)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, ParkGap.xl)
          }
          .onAppear {
            guard let anchor = controller.scrollAnchor else { return }
            DispatchQueue.main.async {
              proxy.scrollTo(anchor, anchor: .center)
            }
          }
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .background(ParkPalette.surface(scheme))
    }
    .onDisappear { cancelOpening() }
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: ParkGap.s) {
      HStack(spacing: ParkGap.s) {
        Button(tr("返回")) { leave() }
          .accessibilityIdentifier("video-search-back")
        Text(tr("搜视频")).font(.headline)
        Spacer()
      }
      Group {
        if textSize.isAccessibilityCategory {
          VStack(alignment: .leading, spacing: ParkGap.s) {
            keywordField
            submitButton
          }
        } else {
          HStack(spacing: ParkGap.s) {
            keywordField
            submitButton
          }
        }
      }
    }
    .padding(.horizontal, ParkGap.page)
    .padding(.top, ParkGap.m)
    .padding(.bottom, ParkGap.s)
  }

  private var keywordField: some View {
    TextField(tr("搜索"), text: $controller.draft)
      .textFieldStyle(.roundedBorder)
      .focused($searchFocused)
      .submitLabel(.search)
      .onSubmit { submit() }
      .accessibilityIdentifier("video-search-keyword")
  }

  private var submitButton: some View {
    Button(tr("搜索")) { submit() }
      .disabled(controller.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      .accessibilityIdentifier("video-search-submit")
  }

  @ViewBuilder private func content(width: CGFloat) -> some View {
    if controller.preparing {
      searchingView
    } else if controller.scopeFailed {
      ParkEmptyState(
        icon: "exclamationmark.triangle",
        title: tr("站点加载失败，请重试"),
        actionTitle: tr("重试"),
        action: { controller.retry() }
      )
      .frame(maxWidth: .infinity)
      .padding(.vertical, ParkGap.xl)
    } else if let notice = controller.notice {
      ParkEmptyState(icon: "exclamationmark.triangle", title: tr(notice))
        .frame(maxWidth: .infinity)
        .padding(.vertical, ParkGap.xl)
    } else if !controller.hasSearched {
      ParkEmptyState(icon: "magnifyingglass", title: tr("输入关键词后搜索"))
        .frame(maxWidth: .infinity)
        .padding(.vertical, ParkGap.xl)
    } else {
      resultsContent(width: width)
    }
  }

  @ViewBuilder private func resultsContent(width: CGFloat) -> some View {
    let state = controller.board.footerState
    if state == .noNodes {
      ParkEmptyState(icon: "film", title: tr("没有可用的视频站点"))
        .frame(maxWidth: .infinity)
        .padding(.vertical, ParkGap.xl)
    } else if state == .searching {
      searchingView
    } else if state == .allFailed {
      retryButton("搜索失败 · 重试")
        .frame(maxWidth: .infinity)
        .padding(.vertical, ParkGap.xl)
    } else if state == .notFound {
      ParkEmptyState(icon: "magnifyingglass", title: tr("未找到相关视频"))
        .frame(maxWidth: .infinity)
        .padding(.vertical, ParkGap.xl)
    } else if state == .partialFailure && controller.board.cards.isEmpty {
      retryButton("部分结果未加载 · 重试")
        .frame(maxWidth: .infinity)
        .padding(.vertical, ParkGap.xl)
    } else {
      cardGrid(width: width)
      footer(state)
    }
  }

  private func cardGrid(width: CGFloat) -> some View {
    LazyVGrid(columns: gridColumns(width: width), alignment: .leading, spacing: ParkGap.l) {
      ForEach(controller.board.cards, id: \.key) { card in
        if let site = controller.sites[card.key.siteKey] {
          VideoSearchCardView(
            session: session,
            site: site,
            work: card.item,
            tr: tr,
            textSize: textSize,
            open: { open(card: card) }
          )
          .id(card.key)
        }
      }
    }
    .padding(.horizontal, ParkGap.page)
  }

  private func gridColumns(width: CGFloat) -> [GridItem] {
    let usable = max(160, width - ParkGap.page * 2)
    let target: CGFloat = textSize.isAccessibilityCategory ? 280 : (width < 550 ? 130 : 200)
    let count = max(1, Int((usable + ParkGap.m) / (target + ParkGap.m)))
    let capped = min(textSize.isAccessibilityCategory ? 2 : 5, max(1, count))
    return Array(repeating: GridItem(.flexible(minimum: 110), spacing: ParkGap.m, alignment: .top), count: capped)
  }

  private var searchingView: some View {
    VStack(spacing: ParkGap.s) {
      ProgressView()
      Text(tr("正在搜索"))
        .font(.subheadline)
        .foregroundColor(ParkPalette.onSurfaceVariant(scheme))
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, ParkGap.xxl)
    .accessibilityElement(children: .combine)
  }

  private func retryButton(_ titleKey: String) -> some View {
    Button(action: { controller.retry() }) {
      Text(tr(titleKey))
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .background(Capsule().fill(ParkPalette.surfaceHighest(scheme)))
        .foregroundColor(ParkPalette.onSurface(scheme))
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("video-search-retry")
  }

  @ViewBuilder private func footer(_ state: VideoSearchFooterState) -> some View {
    switch state {
    case .searchingWithResults:
      HStack(spacing: ParkGap.s) {
        ProgressView()
        Text(tr("仍在搜索"))
          .font(.subheadline)
          .foregroundColor(ParkPalette.onSurfaceVariant(scheme))
      }
      .frame(maxWidth: .infinity)
      .padding(.vertical, ParkGap.l)
    case .partialFailure:
      retryButton("部分结果未加载 · 重试")
        .frame(maxWidth: .infinity)
        .padding(.vertical, ParkGap.l)
    case .loadMore:
      Button(action: { controller.loadMore() }) {
        Text(tr("加载更多"))
          .font(.subheadline.weight(.semibold))
          .padding(.horizontal, 18)
          .padding(.vertical, 9)
          .background(Capsule().fill(ParkPalette.surfaceHighest(scheme)))
          .foregroundColor(ParkPalette.onSurface(scheme))
      }
      .buttonStyle(.plain)
      .frame(maxWidth: .infinity)
      .padding(.vertical, ParkGap.l)
      .accessibilityIdentifier("video-search-load-more")
    default:
      EmptyView()
    }
  }

  private var linkChooser: some View {
    VStack(alignment: .leading, spacing: ParkGap.l) {
      Text(tr("选择作品")).font(.headline)
      ScrollView {
        VStack(alignment: .leading, spacing: ParkGap.s) {
          ForEach(controller.linkChoices) { target in
            if let site = controller.sites[target.siteKey] {
              Button {
                controller.clearLinkChoices()
                openDetails(site: site, workID: target.workID, preview: nil, anchor: nil)
              } label: {
                Text((site.name ?? site.key) + "  " + target.workID)
                  .frame(maxWidth: .infinity, alignment: .leading)
                  .padding(.vertical, 6)
                  .contentShape(Rectangle())
              }
              .buttonStyle(.plain)
            }
          }
        }
      }
      HStack {
        Spacer()
        Button(tr("取消")) { controller.clearLinkChoices() }
      }
    }
    .padding(ParkGap.l)
  }

  private func submit() {
    let word = controller.draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !word.isEmpty else { return }
    cancelOpening()
    searchFocused = false
    controller.submit(word: word, session: session, library: library)
  }

  private func leave() {
    cancelOpening()
    searchFocused = false
    controller.end()
    back()
  }

  private func open(card: VideoSearchCard<SiteWork>) {
    cancelOpening()
    guard let site = controller.sites[card.key.siteKey] else {
      unavailableMessage = "该媒体暂不支持，请在原站打开"
      return
    }
    let work = card.item
    controller.scrollAnchor = card.key
    let chapterIDs = (work.chapters ?? []).map(\.id)
    let decision = VideoSearchPlaybackPolicy.route(
      chapterIDs: chapterIDs, singleChapterID: work.singleChapterId,
      chaptersComplete: work.chaptersComplete, onlyPreviews: work.onlyPreviews
    )
    switch decision {
    case .previewOnly:
      previewAlert = PreviewTarget(site: site, work: work)
    case .direct(let chapterID):
      openPlayer(site: site, work: work, chapterID: chapterID)
    case .details:
      guard site.detail else {
        unavailableMessage = "该媒体暂不支持，请在原站打开"
        return
      }
      openDetails(site: site, workID: work.id, preview: work, anchor: card.key)
    }
  }

  private func openDetails(site: InstalledSite, workID: String, preview: SiteWork?, anchor: VideoSearchWorkKey?) {
    cancelOpening()
    if let anchor { controller.scrollAnchor = anchor }
    controller.route = .details(site, workID, preview)
  }

  private func openPlayer(site: InstalledSite, work: SiteWork, chapterID: String) {
    cancelOpening()
    let key = ChapterKey(source: site.key, workId: work.id, chapterId: chapterID)
    let title = work.chapters?.first(where: { $0.id == chapterID })?.title ?? work.title
    opening = Task { @MainActor in
      do {
        _ = try await session.openSiteWork(library, site: site, item: work, incognito: incognito)
        guard !Task.isCancelled else { return }
        controller.route = .player(key, title)
      } catch {
        if Task.isCancelled || error is CancellationError { return }
        if site.detail {
          controller.route = .details(site, work.id, work)
        } else {
          unavailableMessage = "该媒体暂不支持，请在原站打开"
        }
      }
    }
  }

  private func cancelOpening() {
    opening?.cancel()
    opening = nil
  }
}

@MainActor private struct VideoSearchCardView: View {
  let session: ProgressSession
  let site: InstalledSite
  let work: SiteWork
  let tr: (String) -> String
  let textSize: ContentSizeCategory
  let open: () -> Void

  @Environment(\.colorScheme) private var scheme

  private var aspect: CGFloat {
    ParkAspect.itemAspect(for: work, mediaType: site.mediaType, category: site.category)
  }

  private var episodeCount: Int? {
    guard work.chaptersComplete == true, let chapters = work.chapters else { return nil }
    let ids = Set(chapters.map { $0.id.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })
    return ids.count > 1 ? ids.count : nil
  }

  private var metadata: String {
    var parts: [String] = []
    if let count = episodeCount {
      parts.append(tr("{count} 集").replacingOccurrences(of: "{count}", with: String(count)))
    }
    if work.onlyPreviews { parts.append(tr("仅预览")) }
    return parts.joined(separator: " · ")
  }

  private var accessibilityText: String {
    var parts = [work.title]
    if let duration = ParkAspect.formatDuration(work.duration) { parts.append(duration) }
    if !metadata.isEmpty { parts.append(metadata) }
    return parts.joined(separator: ", ")
  }

  var body: some View {
    Button(action: open) {
      VStack(alignment: .leading, spacing: ParkGap.s) {
        ParkCoverImage(
          session: session,
          source: site.key,
          address: work.cover ?? "",
          aspect: aspect,
          placeholder: "film",
          coverBlurred: work.coverBlurred == true,
          duration: work.duration,
          maxDecodeSize: 512,
          cornerRadius: ParkRadii.small
        )
        Text(work.title)
          .font(.subheadline.weight(.semibold))
          .foregroundColor(ParkPalette.onSurface(scheme))
          .lineLimit(textSize.isAccessibilityCategory ? 4 : 2)
          .multilineTextAlignment(.leading)
          .fixedSize(horizontal: false, vertical: true)
        if !metadata.isEmpty {
          Text(metadata)
            .font(.caption)
            .foregroundColor(ParkPalette.onSurfaceVariant(scheme))
            .lineLimit(2)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .combine)
    .accessibilityLabel(Text(accessibilityText))
    .accessibilityIdentifier("video-search-card-" + site.key + "-" + work.id)
  }
}

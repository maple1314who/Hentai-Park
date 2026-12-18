import Foundation

enum VideoSearchDomains {
  static let all = ["anime", "aiDrama", "jav", "adult", "shortvideo", "recording"]

  static func isEligible(mediaType: String?, category: String?, search: Bool?, browsable: Bool, excluded: Bool) -> Bool {
    guard let category, all.contains(category), !excluded else { return false }
    return mediaType == "video" && search == true && browsable
  }
}

struct VideoSearchWorkKey: Hashable, Sendable {
  let siteKey: String
  let workID: String
}

struct VideoSearchIncoming<Item> {
  let id: String
  let item: Item
}

struct VideoSearchCard<Item> {
  let key: VideoSearchWorkKey
  let item: Item
}

struct VideoSearchNodeState: Equatable, Sendable {
  let siteKey: String
  var busy = true
  var hasNext = true
  var failed = false
  var loadedOnce = false
  var total: Int?
}

enum VideoSearchFooterState: Equatable, Sendable {
  case noNodes
  case searching
  case searchingWithResults
  case partialFailure
  case allFailed
  case loadMore
  case notFound
  case idle
}

enum VideoSearchPlaybackRoute: Equatable, Sendable {
  case previewOnly
  case direct(String)
  case details
}

enum VideoSearchPlaybackPolicy {
  static func route(
    chapterIDs: [String], singleChapterID: String?, chaptersComplete: Bool?, onlyPreviews: Bool
  ) -> VideoSearchPlaybackRoute {
    if onlyPreviews { return .previewOnly }
    var seen = Set<String>()
    var unique: [String] = []
    for raw in chapterIDs {
      let id = raw.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !id.isEmpty, seen.insert(id).inserted else { continue }
      unique.append(id)
    }
    if unique.count > 1 { return .details }
    let single = singleChapterID?.trimmingCharacters(in: .whitespacesAndNewlines)
    if let id = unique.first {
      if let single, !single.isEmpty, single != id { return .details }
      return chaptersComplete == true ? .direct(id) : .details
    }
    if let single, !single.isEmpty { return .direct(single) }
    return .details
  }
}

struct VideoSearchBoard<Item> {
  private(set) var epoch = 0
  private(set) var cards: [VideoSearchCard<Item>] = []
  private var seen = Set<VideoSearchWorkKey>()
  private(set) var nodes: [VideoSearchNodeState] = []
  private var nodeIndex: [String: Int] = [:]

  mutating func begin(epoch: Int, siteKeys: [String]) {
    self.epoch = epoch
    cards = []
    seen = []
    nodes = []
    nodeIndex = [:]
    for key in siteKeys where nodeIndex[key] == nil {
      nodeIndex[key] = nodes.count
      nodes.append(VideoSearchNodeState(siteKey: key))
    }
  }

  mutating func reset(epoch: Int? = nil) {
    if let epoch { self.epoch = epoch }
    cards = []
    seen = []
    nodes = []
    nodeIndex = [:]
  }

  @discardableResult
  mutating func apply(
    epoch: Int, siteKey: String, busy: Bool, hasNext: Bool, failed: Bool, total: Int?,
    items: [VideoSearchIncoming<Item>]
  ) -> Bool {
    guard epoch == self.epoch, let index = nodeIndex[siteKey] else { return false }
    var node = nodes[index]
    node.busy = busy
    node.hasNext = hasNext
    node.failed = failed && !busy
    if !busy && !node.failed { node.loadedOnce = true }
    if let total { node.total = total }
    nodes[index] = node
    for incoming in items {
      let key = VideoSearchWorkKey(siteKey: siteKey, workID: incoming.id)
      if seen.insert(key).inserted {
        cards.append(VideoSearchCard(key: key, item: incoming.item))
      }
    }
    return true
  }

  @discardableResult
  mutating func markBusy(epoch: Int, siteKey: String) -> Bool {
    guard epoch == self.epoch, let index = nodeIndex[siteKey], !nodes[index].busy else { return false }
    nodes[index].busy = true
    nodes[index].failed = false
    return true
  }

  @discardableResult
  mutating func markFailed(epoch: Int, siteKey: String) -> Bool {
    guard epoch == self.epoch, let index = nodeIndex[siteKey] else { return false }
    nodes[index].busy = false
    nodes[index].failed = true
    return true
  }

  var failedSiteKeys: [String] {
    nodes.filter(\.failed).map(\.siteKey)
  }

  var eligibleNextPageSiteKeys: [String] {
    nodes.filter { !$0.busy && !$0.failed && $0.hasNext }.map(\.siteKey)
  }

  var hasPendingTasks: Bool {
    nodes.contains(where: \.busy)
  }

  var footerState: VideoSearchFooterState {
    guard !nodes.isEmpty else { return .noNodes }
    let failed = nodes.filter(\.failed).count
    if failed == nodes.count {
      return cards.isEmpty ? .allFailed : .partialFailure
    }
    if failed > 0 { return .partialFailure }
    if nodes.contains(where: \.busy) {
      return cards.isEmpty ? .searching : .searchingWithResults
    }
    if cards.isEmpty {
      return nodes.contains(where: \.hasNext) ? .loadMore : .notFound
    }
    return nodes.contains(where: \.hasNext) ? .loadMore : .idle
  }
}

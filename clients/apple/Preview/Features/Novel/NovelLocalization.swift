import Foundation

typealias NovelTr = (String) -> String

enum NovelCopy {
    /// Replaces `{value0}`, `{value1}`… in a translated template so the module
    /// can share the host's existing translation keys and placeholders.
    static func text(_ key: String, _ values: [String] = [], tr: NovelTr) -> String {
        var result = tr(key)
        for (index, value) in values.enumerated() {
            result = result.replacingOccurrences(of: "{value\(index)}", with: value)
        }
        return result
    }

    static func chapterOrdinal(_ ordinal: Int, tr: NovelTr) -> String {
        text("第 {value0} 章", ["\(ordinal)"], tr: tr)
    }

    static func chapterLabel(_ ordinal: Int, _ title: String, tr: NovelTr) -> String {
        chapterOrdinal(ordinal, tr: tr) + " " + title
    }

    static func paragraphOrdinal(_ ordinal: Int, tr: NovelTr) -> String {
        text("第 {value0} 段", ["\(ordinal)"], tr: tr)
    }
}

extension NovelBook {
    func latestChapterLabel(tr: NovelTr) -> String {
        NovelCopy.chapterLabel(latestChapterOrdinal, latestChapterTitle, tr: tr)
    }
}

extension NovelChapterSummary {
    func displayLabel(tr: NovelTr) -> String {
        NovelCopy.chapterLabel(ordinal, title, tr: tr)
    }
}

extension NovelReadingPosition {
    /// Compact provenance line used in the bibliography and work page.
    func shortLabel(tr: NovelTr) -> String {
        NovelCopy.chapterLabel(chapterOrdinal, chapterTitle, tr: tr)
            + " · " + NovelCopy.paragraphOrdinal(paragraphNumber, tr: tr)
    }
}

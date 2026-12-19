import Foundation

struct ParkNovelText {
    struct Row {
        let text: String
        let offset: Int
        let id: String
    }

    let length: Int
    let rows: [Row]

    init(_ text: String) {
        let source = text as NSString
        length = source.length
        var result: [Row] = []
        var start = 0
        while start < source.length {
            var end = start
            var contentsEnd = start
            source.getLineStart(nil, end: &end, contentsEnd: &contentsEnd,
                                for: NSRange(location: start, length: 0))
            let line = source.substring(with: NSRange(location: start, length: contentsEnd - start))
            if !line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                result.append(Row(text: line, offset: start, id: "\(start):\(source.length)"))
            }
            start = end
        }
        rows = result
    }

    func restore(_ offset: Int) -> String? {
        rows.last(where: { $0.offset <= offset })?.id ?? rows.first?.id
    }
}

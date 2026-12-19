import SwiftUI

@MainActor enum ParkRustPlayback {
    static func page(_ c: ParkRustContext, _ target: ParkRustTarget) -> AnyView {
        AnyView(RustVodPage(model: RustVodModel(context: c, target: target)).id(target.route))
    }
}

@MainActor private struct RustVodPage: View {
    @StateObject var model: RustVodModel
    private func tr(_ key: String) -> String { model.context.tr(key) }
    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Button(tr("返回"), action: model.back)
                Text(model.target.title).font(.headline)
            }
            PlaybackPlayerSurface(player: model.player)
            if let key = model.message {
                Text(tr(key))
                Button(tr("重试")) { model.selectChapter(model.chapterID ?? model.target.chapters.first?.id ?? "") }
            } else if model.playing && !model.ready { ProgressView() }
            HStack {
                Button(tr(model.playing ? "暂停" : "播放"), action: model.toggle)
                    .disabled(model.playing && !model.ready)
                Text(PlaybackFormat.time(model.seconds)).monospacedDigit()
                Slider(value: Binding(get: { model.seconds }, set: { model.seek($0) }), in: 0...max(1,model.duration))
                    .disabled(!model.ready)
            }
            if model.saveFailed { Text(tr("保存失败，请重试")) }
            ScrollView(.horizontal) {
                HStack { ForEach(model.target.chapters, id: \.id) { chapter in
                    PlaybackChoiceChip(title: chapter.title, selected: model.chapterID == chapter.id, identifier: "episode-" + chapter.id) { model.selectChapter(chapter.id) }
                } }
            }.accessibilityLabel(tr("选集"))
            ScrollView(.horizontal) {
                HStack { ForEach(model.lineIDs, id: \.self) { line in
                    PlaybackChoiceChip(title: model.lineName(line), selected: model.lineID == line, identifier: "line-" + line) { model.selectLine(line) }
                } }
            }.accessibilityLabel(PlaybackText.localized("线路"))
        }
        .padding().preferredColorScheme(.dark)
        .onAppear(perform: model.start).onDisappear(perform: model.stop)
    }
}

import SwiftUI

struct MoreAudioDemo: View {
    var tr: (String) -> String = MoreLocalization.tr
    var onBack: () -> Void = {}
    let tracks = ["海堤的脚步", "潮线", "归航的钟声"]
    @State private var selected = 0

    var body: some View {
        VStack(alignment: .leading) {
            Button(tr("返回"), action: onBack)
            Text("潮声录音室").font(.largeTitle.bold())
            List {
                Section(header: Text(tr("目录"))) {
                    ForEach(tracks.indices, id: \.self) { i in
                        Button { selected = i } label: {
                            HStack {
                                Text(String(format: "%02d", i + 1)).monospacedDigit()
                                Text(tracks[i])
                                Spacer()
                                if selected == i { Image(systemName: "checkmark") }
                            }.frame(minHeight: 44)
                        }.accessibilityAddTraits(selected == i ? .isSelected : [])
                    }
                }
            }
            Text(tr("当前曲目")).font(.caption)
            Text(tracks[selected]).font(.title2).accessibilityIdentifier("audio-current")
            HStack {
                Button(tr("上一曲")) { selected -= 1 }.disabled(selected == 0)
                Spacer()
                Button(tr("下一曲")) { selected += 1 }.disabled(selected + 1 == tracks.count)
            }.frame(minHeight: 44)
        }.padding()
    }
}

struct MoreAudioPreview: PreviewProvider {
    static var previews: some View { MoreAudioDemo() }
}

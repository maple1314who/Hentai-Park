import SwiftUI

struct MoreGameDemo: View {
    var tr: (String) -> String = MoreLocalization.tr
    var onBack: () -> Void = {}
    @State private var running = false
    @State private var queued = Set<String>()
    @State private var checkpoint: Int?
    @State private var stage = 1

    var body: some View {
        VStack(alignment: .leading) {
            Button(tr("返回"), action: onBack)
            Text("灯塔漫游").font(.largeTitle.bold())
            Text(tr("本地演示")).foregroundStyle(.secondary)
            List {
                Section(header: Text(tr("游戏启动"))) {
                    Button(tr(running ? "结束游戏" : "开始游戏")) {
                        running.toggle()
                        if running { stage = 1 }
                    }
                    if running {
                        Text("灯塔 · \(stage)F").accessibilityIdentifier("game-stage")
                        Button(tr("继续")) { stage += 1 }.accessibilityIdentifier("game-advance")
                    }
                }
                Section(header: Text(tr("资源下载"))) {
                    ForEach(["1.2 · macOS · 48 MB", "1.1 · Windows · 42 MB"], id: \.self) { version in
                        VStack(alignment: .leading) {
                            Text(version)
                            Button(tr(queued.contains(version) ? "已加入下载队列" : "下载")) {
                                queued.insert(version)
                            }.disabled(queued.contains(version))
                        }
                    }
                }
                Section(header: Text(tr("本地存档"))) {
                    if let checkpoint {
                        Text("灯塔 · \(checkpoint)F")
                        Button(tr("继续")) { stage = checkpoint; running = true }
                            .accessibilityLabel(tr("本地存档") + " · " + tr("继续")).accessibilityIdentifier("game-restore")
                    } else { Text(tr("暂无内容")).foregroundStyle(.secondary) }
                    Button(tr("保存当前进度")) { checkpoint = stage }.disabled(!running)
                }
            }
        }.padding()
    }
}

struct MoreGamePreview: PreviewProvider {
    static var previews: some View { MoreGameDemo() }
}

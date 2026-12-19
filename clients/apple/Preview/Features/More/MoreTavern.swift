import SwiftUI

private struct MoreBottomPosition: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

private struct MoreChatLine: Identifiable {
    let id = UUID()
    let name: String
    var text: String
}

struct MoreTavernDemo: View {
    var tr: (String) -> String = MoreLocalization.tr
    var onBack: () -> Void = {}
    @State private var chatting = false
    @State private var draft = ""
    @State private var lines = (1...20).map {
        MoreChatLine(name: "守塔人", text: "航海日志 · \($0)｜" + ["今晚的雾很浓。", "刚看见一盏船灯。", "西面的浪已经小了。"][$0 % 3])
    }
    @State private var following = true
    @State private var unread = 0
    @State private var jump = 0
    @State private var pending: UUID?
    @State private var confirmExit = false

    var body: some View {
        VStack(alignment: .leading) {
            Button(tr("返回")) {
                if chatting { chatting = false }
                else if draft.isEmpty { onBack() }
                else { confirmExit = true }
            }
            if chatting {
                Text("灯塔会客室").font(.title2.bold())
                HStack {
                    Text(tr("演示会话")).font(.caption)
                    Spacer()
                    Button(tr("模拟新消息")) { receive() }
                }
                transcript
                HStack {
                    TextField(tr("输入消息"), text: $draft).textFieldStyle(.roundedBorder)
                    Button(tr("发送")) {
                        append(.init(name: "访客", text: draft))
                        draft = ""
                        pending = UUID()
                    }.disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || pending != nil)
                }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Label(tr("角色卡"), systemImage: "person.crop.rectangle")
                        Text("守塔人").font(.largeTitle.bold())
                        Text("她记得北岸每一艘经过的船。")
                        Button(tr("开始对话")) { chatting = true }.buttonStyle(.borderedProminent)
                        if !draft.isEmpty { Text(tr("草稿已保留")) }
                        Divider()
                        DisclosureGroup(tr("世界书")) { Text("潮汐档案 · 北岸灯塔位于旧港外侧。") }
                    }.padding(.vertical)
                }
            }
        }.padding()
        .task(id: pending) {
            guard pending != nil else { return }
            do { try await Task.sleep(nanoseconds: 1500000000) } catch { return }
            receive()
            pending = nil
        }
        .alert(tr("离开会话？"), isPresented: $confirmExit) {
            Button(tr("取消"), role: .cancel) {}
            Button(tr("丢弃编辑草稿？"), role: .destructive) { draft = ""; onBack() }
        } message: { Text(tr("内容尚未保存。")) }
    }

    private var transcript: some View {
        GeometryReader { viewport in
            ScrollViewReader { proxy in
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(lines) { line in
                                VStack(alignment: .leading, spacing: 4) {
                                    Label(line.name, systemImage: line.name == "访客" ? "person.circle" : "lightbulb")
                                        .font(.caption).foregroundStyle(.secondary)
                                    Text(line.text).textSelection(.enabled)
                                }.frame(maxWidth: .infinity, alignment: line.name == "访客" ? .trailing : .leading)
                            }
                            GeometryReader { g in
                                Color.clear.preference(key: MoreBottomPosition.self, value: g.frame(in: .named("more-chat")).maxY)
                            }.frame(height: 1).id("end")
                        }
                    }.coordinateSpace(name: "more-chat")
                    .onPreferenceChange(MoreBottomPosition.self) { bottom in
                        following = bottom <= viewport.size.height - 44 + 8
                        if following { unread = 0 }
                    }
                    .onAppear { proxy.scrollTo("end", anchor: .bottom) }
                    .onChange(of: jump) { _ in proxy.scrollTo("end", anchor: .bottom) }
                    HStack {
                        if unread > 0 { Text(tr("{count} 条新消息").replacingOccurrences(of: "{count}", with: String(unread))) }
                        Spacer()
                        Button(tr("回到底部")) { jump += 1 }.disabled(following)
                    }.frame(height: 44)
                }
            }
        }
    }

    private func receive() {
        append(.init(name: "守塔人", text: "我看到了，北岸的灯还亮着。"))
    }

    private func append(_ line: MoreChatLine) {
        lines.append(line)
        if following { jump += 1 } else { unread += 1 }
    }
}

struct MoreTavernPreview: PreviewProvider {
    static var previews: some View { MoreTavernDemo() }
}

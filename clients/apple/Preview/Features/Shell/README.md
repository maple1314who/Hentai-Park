# 接入无 Rust 预览

在各自的 `Features/<Module>/` 编写入口 View、展示模型和本地样例。入口只收数据和闭包，不创建 ParkCore 会话，也不直接切换全局栏目。

首页以当前窗口实际读过或播放过的作品提供续读、续播；初次进入不展示样例进度。三个内容馆和搜索使用相同的作品身份。书库中的本地样例记录不等于用户本次已阅读。

下面是已编入预览的最小调用。打开「发现 → 模块接入示例」可试用；目录属于进入它的栏目，媒体详情独占窗口。

```swift
ParkModuleExampleView(
    items: [.init(content: .init(source: "preview-novel", workID: "wuhai-laixin", kind: .novel),
                  title: "雾海来信", kindKey: "小说")],
    onOpen: { request in navigation.open(request) },
    onBack: { navigation.pop() },
    tr: copy.tr
)
```

- 模块向 `onOpen` 发送 `ParkOpenRequest(content:chapterID:page:intent:)`；必填身份是来源、源内作品 ID 和类型，不用标题或临时 URL 做主键。章节 ID、页码和意图由适配器按模块契约解释，根栏目不因打开作品而改变。
- 浏览页保存自己的输入、筛选和列表位置。壳层按窗口持有四条路径，非沉浸页可切栏；播放、阅读等详情覆盖一级导航，`onBack()` 一次只退一层。播放器与可取消任务的生命周期由持有它们的模块负责。
- 提交给 01：入口签名、一段可编译的本地调用、源文件与资源清单（含 bundle 相对路径）、八语言键值、验证产物和未覆盖行为。01 在预览目录或对应栏目接线并纳入目标。未交付时使用标明「演示数据」的后备页；后备页不代表该模块已接入。
- `tr` 来自宿主八语言字典。演示作品名、正文和用户输入保留原文。正式客户端和 Rust 不依赖此目录。

# ParkPreview · Apple 无 Rust 预览总交接

**这版是用户认可的 SwiftUI 页面基线，不是正式客户端发布版。** 从发现、搜索或书库打开同一部演示作品，再回到上次播放或阅读的位置，是这版要保住的主流程。预览只用仓库内的样片、图片、正文和演示提供器，不需要安装 Rust，不连接真实站点，不读取正式账号、书库或下载目录。

## 从干净检出运行

在装有完整 Xcode 的 Mac 上，从仓库根目录打开 `clients/apple/Preview/ParkPreview.xcodeproj`，选 [ParkPreview 共享 scheme](ParkPreview.xcodeproj/xcshareddata/xcschemes/ParkPreview.xcscheme)，目标选 **My Mac** 或一台已有的 iPhone 模拟器，按 **⌘R**。预览的应用标识为 `local.park.contentpreview`。最低部署目标是 macOS 12 和 iOS 15；这不是对所有系统版本的实测声明。

只验证能否编译时，在仓库根目录串行运行以下命令。第二条构建使用通用模拟器目标，不会启动模拟器。

```sh
p=clients/apple/Preview/ParkPreview.xcodeproj
xcodebuild -project "$p" -scheme ParkPreview -destination 'platform=macOS' -jobs 1 build
xcodebuild -project "$p" -scheme ParkPreview -destination 'generic/platform=iOS Simulator' -jobs 1 build
```

若命令行只选中了 Command Line Tools，在当前终端将 `DEVELOPER_DIR` 指向已安装 Xcode 的 `Contents/Developer`。**若提示缺少 ParkCore 或 XCFramework，先确认没有打开正式的 `clients/apple/Park.xcodeproj`**；运行预览不需要生成绑定、使用 `-park-rewrite` 或打 IPA。正式客户端的构建方法见[开发说明](../../../docs/DEVELOPMENT.md)。

## 八个模块与代码入口

| 模块 | 这版可以做什么 | 维护入口 |
| --- | --- | --- |
| 01 壳层和发现首页 | 四栏导航；从首页进入视频馆、小说馆、图片馆；产生本窗口的实际进度后才出现「继续观看／阅读」。 | [根视图与路由](Features/Shell/PreviewRootView.swift)、[首页](Features/Shell/PreviewDiscoveryHome.swift)、[共享导航类型](../App/ParkRewriteShell.swift) |
| 02 搜索与浏览 | 多站点结果混排，不显示来源、不按站分组。切换「搜视频」以已提交的词重新查；失败站可重试，健康站可独立翻页。分类与依赖筛选保留在各站内，另有榜单与资料检索。 | [搜索模型](Features/Discovery/DiscoverySearchModel.swift)、[提供器接口](Features/Discovery/DiscoveryModels.swift) |
| 03 视频 | 两条同名作品各播自己的样片，支持选集、换线和会话内续播。仅预览、不可播、短片、无地址直播间与本地直播演示分别处理。 | [素材映射](Features/Shell/PreviewSearchClip.swift)、[播放器](Features/Playback/PlaybackScreen.swift)、[播放引擎](Features/Playback/PlaybackEngine.swift) |
| 04 小说 | 从书目或搜索进入《雾海来信》。正文支持切章、调整排版和按章记录段落；另有空章、失败章样例。 | [阅读器](Features/Novel/NovelReaderView.swift)、[逐书逐章的位置](Features/Novel/NovelSessionStore.swift) |
| 05 图片与漫画 | 《潮汐线》相册支持缩放、跨章、缺图重试；阅读器将页码交还给相册和历史。 | [相册](Features/Gallery/GalleryAlbumView.swift)、[阅读器](Features/Gallery/GalleryReaderView.swift)、[适配器](Features/Shell/PreviewContentAdapters.swift) |
| 06 书库与下载 | 收藏、历史、订阅更新、录制、离线作品和下载队列均为内存演示。本地收藏与原站收藏分开；离线缺件提示原因，不走联网详情。 | [书库状态](Features/Library/ParkLibraryStore.swift)、[书库视图](Features/Library/ParkLibraryView.swift) |
| 07 设置 | 六组设置。站点的「参与搜索」控制实际查询范围；阅读外观与正文共用状态。账号、备份和诊断不操作真实数据。 | [设置](Features/Settings/ParkSettingsView.swift)、[窗口会话](Features/Shell/PreviewHistory.swift) |
| 08 其他内容 | 音声切轨、游戏资源与存档、文章／帖子附件、角色卡与酒馆会话。切轨不等于音频实播，游戏和会话也不连接外部服务。 | [模块入口](Features/Shell/PreviewMoreAdapter.swift)、[酒馆会话](Features/More/MoreTavern.swift) |

## 跨模块的约定

- [ContentPreviewApp](ContentPreview.swift) 创建预览窗口。[PreviewWindowSession](Features/Shell/PreviewHistory.swift) 持有该窗口的书库、进度和设置；关闭窗口或重启应用不保证恢复。书库自带的样例历史不是首页的真实会话进度。
- 打开作品传 `ParkOpenRequest`：用 `ParkContentRef(source:workID:kind:)` 区分身份，再传章节、页码和打开意图。跨源样例用显式映射；不按同名标题找资源。图集页码从 1 开始，有章 ID 时按章内页解释。离线路径独立，只允许确有本地内容的样例。
- 「从播放器返回搜索」与「退出后续播」是两项检查：前者保留搜索词、顺序和滚动位置；后者按作品保存分集、线路、时间和播放／暂停意图。阅读器保存段落而不是滚动百分比，图集记录具体页。
- 画廊的 8 张 PNG、播放器的 2 段 MP4 都是本地生成的演示素材。界面使用八语言共享词表（[简体中文](../../../assets/i18n/zh-Hans.json)）和[搜索词表](Features/Discovery/Localization/DiscoveryStrings.json)。更改 Xcode 目标后应核对这 19 份资源都在应用包内。作品名和正文保留原文。

## 验证证据和边界

归档时，用 Xcode 27.0 在 Apple silicon 上从 Git 暂存区导出源码，移除对本机工作区的依赖：副本没有 `test/` 和生成的核心绑定，构建命令的 `PATH` 中也没有 `cargo` 或 `rustc`。macOS 与 iOS 模拟器的 arm64 Debug 应用均串行构建成功；每个包的 19 份演示与语言资源均与 Git 输入逐字节一致。这是应用构建检查，不是 UI 测试。

| 证据 | 可据此判断的事 |
| --- | --- |
| 搜索模型：归档时复跑 78 项通过 | 切模式后迟到的旧结果不混入；部分失败时翻页和重试互不阻塞；站点开关改变实际收到查询的节点。 |
| macOS 原生宿主：搜索与 AVPlayer 的既有记录 | 搜「山」时，`rong/sa-101` 播日出，`yu/sa-101` 播潮汐，两者播放时钟均前进。该夹具从第二页《山雾来信》返回后，10 条已加载结果的顺序未变，滚动偏移仍为 525 pt。 |
| 跨入口回归：归档时复跑 29 项通过 | 两部同名视频的分集、线路、时间和暂停意图不串；小说搜索进入对应正文；《潮汐线》从第 3 张更新到第 4 张后，首页和书库的目标同步；缺失离线文件没有产生普通打开请求。 |
| 其他模块的既有记录 | 书库 98 项内存检查通过；另有小说段落、画廊原序与缺图重试、设置站点隔离及文章／帖子附件顺序的检查记录。 |
| iPhone 模拟器 | 本地终包曾覆盖安装并启动，设备注册包与当时产物的可执行文件和 19 份资源一致。**没有该终包逐项点击／手势全通过的记录**；用户认可本版不等于所有 UI 用例已执行。 |

这些记录区分了模型、原生宿主与设备实操。原工作区的 `test/park-final-integration/` 保存详细复核记录；按仓库约定，`test/` 的用例、截图、日志和构建产物不进 Git。干净检出可以构建、运行应用，但 **⌘U / `build-for-testing`** 引用的 `test/01-shell/` UI 用例不是随仓库交付的测试套件。不要把缺本机测试文件误判为应用依赖 Rust。

## 新会话复验顺序

1. **搜索和视频：** 输入「山」，从「全部」切到「搜视频」；有节点失败时先翻健康节点的下一页。分别播放两条《山海日出》，把第一条停在第 2 集、线路 B，播放另一条再重开第一条，核对画面、时间和暂停状态。另从第二页《山雾来信》返回，对照搜索词、结果顺序和同一张卡片的位置。
2. **小说：** 从搜索打开《雾海来信》，读到第二章第六段「她想起那封信的末尾还有半页空白。」改字号、行距和纸色，切章再回，再从首页继续阅读。核对实际可见的原句，而不只看恢复提示。
3. **图库和书库：** 新会话先从书库的《潮汐线》历史进入第 3 张「港湾」，放大、翻到第 4 张「灯笼」、返回。核对第 4 张缩略图可见且选中，再点原历史行应直达第 4 张。
4. **其他交互：** 关闭一个搜索站点后重搜；取消恢复或删除后核对原值；缺件不跳联网。音声看当前曲名，游戏从 2F 存档后回到 2F，酒馆回看时核对新消息没有抢走当前阅读位置。

下一次开发从**新的具体需求**开始，无需重开八个模块。若任务涉及真实数据，保留独立预览提供器，在正式客户端另外验证搜索、播放授权、存量书库和升级回退；这些不是本版承诺。真机、窄屏大字号、iPad 分屏、VoiceOver 及八语言逐页排版也不在已有验收结论内。

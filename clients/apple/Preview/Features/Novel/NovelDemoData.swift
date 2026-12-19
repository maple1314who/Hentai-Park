import Foundation

/// Local-only demo library. 《雾海来信》 is the normal reading book; the other
/// two books exist to exercise the empty-chapter and load-failure states.
enum NovelDemoData {
    static let primaryBookID = "wuhai-laixin"
    static let emptyChapterBookID = "zhiye-zhijian"
    static let failingChapterBookID = "dengta-shilian"

    static let books: [NovelBook] = [
        NovelBook(
            id: primaryBookID,
            title: "雾海来信",
            author: "林见山",
            category: "幻想小说",
            source: "山野书房 · 演示来源",
            summary: "潮水退去以后，码头上的雾一天比一天厚。一封没有寄件人的信，把抄写员沈知微引上了驶向远岸的渡船。",
            latestChapterOrdinal: 3,
            latestChapterTitle: "归航"
        ),
        NovelBook(
            id: emptyChapterBookID,
            title: "纸页之间",
            author: "周听雨",
            category: "短篇小说",
            source: "岛屿文库 · 演示来源",
            summary: "旧书铺的学徒在修补一本缺页的游记时，发现每一张空白纸页都在等一个恰好的下午。",
            latestChapterOrdinal: 2,
            latestChapterTitle: "空白的一页"
        ),
        NovelBook(
            id: failingChapterBookID,
            title: "灯塔失联",
            author: "沈砚",
            category: "旅行随笔",
            source: "海雾书社 · 演示来源",
            summary: "守塔人记录了一个冬天的潮声与灯讯。直到某个雾夜，第二本值守簿再也没有传回来。",
            latestChapterOrdinal: 2,
            latestChapterTitle: "没有回音"
        )
    ]

    static let chapters: [String: [NovelChapterSummary]] = [
        primaryBookID: [
            NovelChapterSummary(id: "wuhai-ch1", ordinal: 1, title: "启程"),
            NovelChapterSummary(id: "wuhai-ch2", ordinal: 2, title: "远岸"),
            NovelChapterSummary(id: "wuhai-ch3", ordinal: 3, title: "归航")
        ],
        emptyChapterBookID: [
            NovelChapterSummary(id: "zhiye-ch1", ordinal: 1, title: "灯下抄书"),
            NovelChapterSummary(id: "zhiye-ch2", ordinal: 2, title: "空白的一页")
        ],
        failingChapterBookID: [
            NovelChapterSummary(id: "dengta-ch1", ordinal: 1, title: "雾夜值守"),
            NovelChapterSummary(id: "dengta-ch2", ordinal: 2, title: "没有回音")
        ]
    ]

    static let failingChapterIDs: Set<String> = ["dengta-ch2"]

    static let paragraphTexts: [String: [String]] = [
        "wuhai-ch1": [
            "清晨六点，码头还没有人。沈知微把一本空白的抄写簿塞进帆布包，沿着潮水退去后留下的石阶，一级一级走向渡船。",
            "雾从防波堤外漫过来，把系船柱、缆绳和远处的浮标都泡成同一片灰白。她回头看了一眼镇子，只有钟楼的尖顶还浮在雾上，像一枚忘了收起的书签。",
            "船老大姓周，正在舱口擦一盏旧风灯。他没有问她去哪里，只指了指船舱里唯一一张干燥的长凳，又把一只搪瓷杯推到她手边。",
            "杯子里是加了姜片的粗茶，辣味顺着喉咙一路落到胃里。沈知微这才发觉自己的手指冻得发僵，连翻页都有些困难。",
            "“去雾岛？”周老大终于开口，声音被雾气压得很低，“这个季节，雾岛不一定肯让人靠岸。”",
            "她没有立刻回答。三天前，那封没有寄件人的信被塞进镇邮局的门缝，信封上只有她的名字，和一行被水渍晕开的字：请在雾散以前，替我读完最后一页。",
            "渡船解开缆绳时，船身轻轻一沉。岸上的钟楼响了一声，余音在雾里散得很慢，像是有人隔着很远的地方，替她合上了一本书。",
            "沈知微取出抄写簿，在第一页写下日期、潮汐和风向。写完之后，她又在页脚添了一行小字：今日启程，目的地尚未看清。",
            "船头切开灰白的水面，雾气贴着船舷往后退去。她听见螺旋桨规律的拍击声，像一支缓慢的节拍器，把清晨分成了一格一格。",
            "就在这时，雾里忽然亮起一点微弱的暖黄。周老大抬头看了一眼，低声说：“灯塔的人，大概也听见钟声了。”"
        ],
        "wuhai-ch2": [
            "船驶过第一座浮标时，雾还很厚。浮标上的铜钟被浪推着，发出短促而钝重的响声，像有人在远处翻动一页受潮的纸。",
            "沈知微坐在长凳上，把抄写簿摊在膝头。她习惯把每天见到的事情按顺序写下来：几点起雾，几次钟响，谁在什么时候说了什么话。",
            "周老大在船尾点了一支烟，火星在灰白里明明灭灭。他告诉她，这条水道原本有十三座浮标，如今只剩下七座还挂着钟。",
            "“剩下六座呢？”她问。周老大用鞋尖拨了拨脚边的缆绳，说，被潮水带走的东西，不必每一件都找回来。",
            "船身拐过一道暗礁，雾气忽然变薄，水面露出深青色的一角。沈知微看见几只海鸟贴着浪尖飞过，翅膀上沾着亮晶晶的水珠。",
            "她想起那封信的末尾还有半页空白。写信的人似乎很着急，笔迹越往后越斜，最后几个字几乎要滑出纸边。",
            "“还有多久？”她问。周老大没有回头，只伸出三根手指，又慢慢收回去一根。“雾散的时候，就到了。”",
            "沈知微把围巾往上拉了拉，继续低头抄写。她写雾，写潮声，也写船舷上那道被缆绳磨出来的旧痕，仿佛只要写得足够详细，就能把这一刻留在纸上。",
            "大约过了半个时辰，前方的雾里浮出一道细长的黑影。那影子的顶端有一点光，时明时暗，像谁在很远的地方举着一盏灯。",
            "周老大熄了烟，走到船头，示意她坐稳。渡船调转方向，朝着那一点光缓缓靠过去，船底传来细碎的摩擦声，像铅笔划过纸背。",
            "船过第三座浮标时，雾忽然让开一条缝。远岸像一行尚未干透的字，从水面上慢慢显出来，先是石阶，再是屋檐，最后才是那座立在崖边的灯塔。",
            "沈知微合上抄写簿，指尖在封皮上停了停。她知道，信里没有写完的那一页，大概就藏在那座灯塔里。"
        ],
        "wuhai-ch3": [
            "回程的潮水比来时更急。渡船离开雾岛时，太阳刚从云层后露出半边，海面像铺开了一张晒得微暖的旧信纸。",
            "沈知微坐在原来的长凳上，抄写簿已经写到第三十七页。最后几页没有写潮汐，也没有写风向，只抄了灯塔里那本名册上的名字。",
            "周老大把风灯挂回船舱，灯罩上有一道新擦出的亮痕。他说，雾岛的灯每隔十年就要换一次灯芯，换灯的人得先读完上一任留下的值守簿。",
            "“所以你早就知道信是谁写的。”沈知微说。周老大笑了一下，没有承认，也没有否认，只把搪瓷杯重新添满姜茶。",
            "船驶过最后一座浮标时，铜钟又响了一声。这一次她没有急着记录时间，而是抬头看着钟锤来回摆动，直到余音完全散进风里。",
            "镇子的轮廓渐渐清楚起来。钟楼、码头的石阶、晾在屋外的渔网，一样一样从雾里回到原来的位置，像被谁逐字校对过一遍。",
            "她翻开信纸，在最后那半页空白上写下第一行字：灯已换好，名册完整，雾散于午后三时。",
            "写完之后，她把信仔细折好，放进帆布包最里面的夹层。那本抄写簿则留在膝头，封面被海风吹得有些卷边。",
            "渡船靠岸时，码头上已经有人在等。沈知微没有立刻下船，她先把最后一行日期写完，才起身向周老大点了点头。",
            "雾已经退到很远的海面上。她沿着石阶往回走，听见身后的渡船再次拉响汽笛，那声音穿过午后的阳光，清清楚楚地落在镇子的屋顶上。"
        ],
        "zhiye-ch1": [
            "旧书铺打烊以后，檐下的灯才真正亮起来。顾遥把门板一块块合上，回到柜台后面，继续修补白天收来的那本缺页游记。",
            "书页边缘已经发脆，翻动时会落下细小的纸屑。她用毛笔蘸了稀薄的浆糊，把裂口一点点对齐，再覆上一层吸水的棉纸。",
            "师父从前教过她，补书不是把破的地方藏起来，而是让它还能被安静地翻开。顾遥一直记得这句话，也记得师父说这话时手里的动作。",
            "游记写到第一百零三页便断了。下一篇的标题还在，正文却只剩半张空白，像是装订时被人有意抽走了一页。",
            "顾遥把书举到灯下，纸面上隐约透出一行旧水印。她凑近看了很久，才认出那是隔壁巷口刻字铺的印记。",
            "夜雨落在瓦檐上，声音细而密。她把裁纸刀放回木盒，给书脊重新穿线，针脚在灯影里一明一暗。",
            "快天亮的时候，修补总算完成。顾遥在扉页右下角写上当天的日期，又照例留出一小行空白，等书的主人回来填写。",
            "第二天下午，一个穿灰呢外套的陌生人推门进来，点名要取那本游记。顾遥把书递过去时，他先翻到了第一百零三页。"
        ],
        "zhiye-ch2": [],
        "dengta-ch1": [
            "十一月的第一个雾夜，灯塔的旋转机比往常慢了半拍。陆沉把油壶放在铁梯旁，侧耳听了一会儿齿轮的声响，又在记录簿上添了一笔。",
            "值守簿的纸是特制的，能抵住海风的潮气。每一页都分成三栏：时间、能见度、灯讯，最下面留出一整块空白，写值班人的见闻。",
            "今晚的能见度不足二十步。陆沉站在灯室里，只能看见光束切开雾气的那一瞬，像有人在黑暗中翻过一页白纸。",
            "九点整，他按例向对岸回了一次灯讯。三长一短，意思是潮位正常、灯器完好、值守人在岗。",
            "对岸的回应来得很迟，只剩下两短一长，中间还夹着一阵杂音。陆沉皱了皱眉，把时间记在第三栏，又在旁边画了个问号。",
            "他从抽屉里取出上一任守塔人留下的旧簿子。纸页已经泛黄，字迹却很稳，每一页的页脚都写着同一句话：灯亮着，就有人看得见回家的路。",
            "午夜过后，雾更浓了。灯室的玻璃蒙上一层水汽，陆沉用手指擦出一个很小的圆，看见海面上一片漆黑。",
            "他决定等天亮以后，再对岸问个清楚。合上值守簿之前，他在最后一栏写下：今夜灯讯异常，待续。"
        ]
    ]

    static func paragraphs(chapterID: String, texts: [String]) -> [NovelParagraph] {
        texts.enumerated().map { index, text in
            NovelParagraph(id: String(format: "%@-p%02d", chapterID, index + 1), text: text)
        }
    }
}

/// Deterministic local provider:
/// - 《雾海来信》 has three readable chapters with 10–12 paragraphs each.
/// - 《纸页之间》 chapter 2 (`zhiye-ch2`) returns an empty paragraph list.
/// - 《灯塔失联》 chapter 2 (`dengta-ch2`) always throws so retry keeps failing.
struct NovelDemoProvider: NovelContentProviding {
    /// A short delay lets the loading states render in local previews.
    let latencyNanoseconds: UInt64

    init(latencyNanoseconds: UInt64 = 90_000_000) {
        self.latencyNanoseconds = latencyNanoseconds
    }

    func chapters(for bookID: String) async throws -> [NovelChapterSummary] {
        if latencyNanoseconds > 0 {
            try await Task.sleep(nanoseconds: latencyNanoseconds)
        }
        guard let list = NovelDemoData.chapters[bookID] else {
            throw NovelContentError.notFound
        }
        return list
    }

    func content(for bookID: String, chapterID: String) async throws -> NovelChapterContent {
        if latencyNanoseconds > 0 {
            try await Task.sleep(nanoseconds: latencyNanoseconds)
        }
        guard let list = NovelDemoData.chapters[bookID],
              let summary = list.first(where: { $0.id == chapterID }) else {
            throw NovelContentError.notFound
        }
        if NovelDemoData.failingChapterIDs.contains(chapterID) {
            throw NovelContentError.unavailable
        }
        let texts = NovelDemoData.paragraphTexts[chapterID] ?? []
        return NovelChapterContent(
            chapterID: chapterID,
            title: summary.title,
            paragraphs: NovelDemoData.paragraphs(chapterID: chapterID, texts: texts)
        )
    }
}

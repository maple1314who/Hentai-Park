import Foundation

/// New localization keys introduced by the More module, prepared for all eight host
/// languages. Session 01 merges these into `assets/i18n/*.json`; existing keys are
/// supplied by the host `tr` closure.
enum MoreLocalization {
    static let languageCodes = ["zh-Hans", "zh-Hant", "en", "ja", "ko", "es", "ru", "ar"]

    static let entries: [String: [String: String]] = [
        "其余内容": [
            "zh-Hans": "其余内容", "zh-Hant": "其餘內容", "en": "More content",
            "ja": "その他のコンテンツ", "ko": "기타 콘텐츠", "es": "Más contenido",
            "ru": "Другой контент", "ar": "محتوى آخر"
        ],
        "本地演示": [
            "zh-Hans": "本地演示", "zh-Hant": "本機示範", "en": "Local demo",
            "ja": "ローカルデモ", "ko": "로컬 데모", "es": "Demostración local",
            "ru": "Локальная демонстрация", "ar": "عرض محلي"
        ],
        "目录与切轨": [
            "zh-Hans": "目录与切轨", "zh-Hant": "目錄與切換音軌",
            "en": "Folders and track switching", "ja": "ディレクトリとトラック切替",
            "ko": "디렉터리 및 트랙 전환", "es": "Directorios y cambio de pista",
            "ru": "Каталоги и переключение дорожек", "ar": "المجلدات وتبديل المقاطع"
        ],
        "启动、资源下载与存档": [
            "zh-Hans": "启动、资源下载与存档", "zh-Hant": "啟動、資源下載與存檔",
            "en": "Launch, resource downloads, and saves",
            "ja": "起動・リソースダウンロード・セーブ",
            "ko": "실행, 리소스 다운로드 및 저장",
            "es": "Inicio, descargas de recursos y partidas",
            "ru": "Запуск, загрузка ресурсов и сохранения",
            "ar": "التشغيل وتنزيل الموارد والحفظ"
        ],
        "正文与混合附件顺序": [
            "zh-Hans": "正文与混合附件顺序", "zh-Hant": "正文與混合附件順序",
            "en": "Body text and mixed attachment order",
            "ja": "本文と混在添付の順序", "ko": "본문 및 혼합 첨부 순서",
            "es": "Texto y orden de archivos adjuntos mixtos",
            "ru": "Текст и порядок смешанных вложений",
            "ar": "النص وترتيب المرفقات المختلطة"
        ],
        "角色卡与演示会话": [
            "zh-Hans": "角色卡与演示会话", "zh-Hant": "角色卡與示範會話",
            "en": "Character cards and demo sessions",
            "ja": "キャラクターカードとデモ会話",
            "ko": "캐릭터 카드 및 데모 세션",
            "es": "Tarjetas de personaje y sesiones de demostración",
            "ru": "Карточки персонажей и демо-сеансы",
            "ar": "بطاقات الشخصيات وجلسات العرض"
        ],
        "上一曲": [
            "zh-Hans": "上一曲", "zh-Hant": "上一曲", "en": "Previous track",
            "ja": "前の曲", "ko": "이전 곡", "es": "Pista anterior",
            "ru": "Предыдущая дорожка", "ar": "المقطع السابق"
        ],
        "下一曲": [
            "zh-Hans": "下一曲", "zh-Hant": "下一曲", "en": "Next track",
            "ja": "次の曲", "ko": "다음 곡", "es": "Pista siguiente",
            "ru": "Следующая дорожка", "ar": "المقطع التالي"
        ],
        "音轨": [
            "zh-Hans": "音轨", "zh-Hant": "音軌", "en": "Tracks",
            "ja": "トラック", "ko": "트랙", "es": "Pistas",
            "ru": "Дорожки", "ar": "المقاطع"
        ],
        "播放中": [
            "zh-Hans": "播放中", "zh-Hant": "播放中", "en": "Playing",
            "ja": "再生中", "ko": "재생 중", "es": "Reproduciendo",
            "ru": "Воспроизведение", "ar": "قيد التشغيل"
        ],
        "游戏启动": [
            "zh-Hans": "游戏启动", "zh-Hant": "遊戲啟動", "en": "Game launch",
            "ja": "ゲーム起動", "ko": "게임 실행", "es": "Inicio del juego",
            "ru": "Запуск игры", "ar": "تشغيل اللعبة"
        ],
        "资源下载": [
            "zh-Hans": "资源下载", "zh-Hant": "資源下載", "en": "Resource downloads",
            "ja": "リソースのダウンロード", "ko": "리소스 다운로드",
            "es": "Descargas de recursos", "ru": "Загрузка ресурсов",
            "ar": "تنزيل الموارد"
        ],
        "本地存档": [
            "zh-Hans": "本地存档", "zh-Hant": "本機存檔", "en": "Local saves",
            "ja": "ローカルセーブ", "ko": "로컬 저장", "es": "Partidas locales",
            "ru": "Локальные сохранения", "ar": "الحفظ المحلي"
        ],
        "启动中": [
            "zh-Hans": "启动中", "zh-Hant": "啟動中", "en": "Launching",
            "ja": "起動中", "ko": "실행 중", "es": "Iniciando",
            "ru": "Запуск", "ar": "قيد التشغيل"
        ],
        "运行中": [
            "zh-Hans": "运行中", "zh-Hant": "執行中", "en": "Running",
            "ja": "実行中", "ko": "실행 중", "es": "En ejecución",
            "ru": "Работает", "ar": "قيد العمل"
        ],
        "结束游戏": [
            "zh-Hans": "结束游戏", "zh-Hant": "結束遊戲", "en": "End game",
            "ja": "ゲームを終了", "ko": "게임 종료", "es": "Finalizar juego",
            "ru": "Завершить игру", "ar": "إنهاء اللعبة"
        ],
        "保存当前进度": [
            "zh-Hans": "保存当前进度", "zh-Hant": "儲存目前進度",
            "en": "Save current progress", "ja": "現在の進行を保存",
            "ko": "현재 진행 저장", "es": "Guardar progreso actual",
            "ru": "Сохранить текущий прогресс", "ar": "حفظ التقدم الحالي"
        ],
        "删除存档？": [
            "zh-Hans": "删除存档？", "zh-Hant": "刪除存檔？", "en": "Delete save?",
            "ja": "セーブを削除しますか？", "ko": "저장을 삭제할까요?",
            "es": "¿Eliminar partida?", "ru": "Удалить сохранение?",
            "ar": "حذف الحفظ؟"
        ],
        "存档已删除": [
            "zh-Hans": "存档已删除", "zh-Hant": "存檔已刪除", "en": "Save deleted",
            "ja": "セーブを削除しました", "ko": "저장이 삭제되었습니다",
            "es": "Partida eliminada", "ru": "Сохранение удалено",
            "ar": "تم حذف الحفظ"
        ],
        "正文": [
            "zh-Hans": "正文", "zh-Hant": "正文", "en": "Body",
            "ja": "本文", "ko": "본문", "es": "Cuerpo",
            "ru": "Текст", "ar": "النص"
        ],
        "混合附件": [
            "zh-Hans": "混合附件", "zh-Hant": "混合附件", "en": "Mixed attachments",
            "ja": "混在添付", "ko": "혼합 첨부", "es": "Archivos adjuntos mixtos",
            "ru": "Смешанные вложения", "ar": "مرفقات مختلطة"
        ],
        "按正文顺序": [
            "zh-Hans": "按正文顺序", "zh-Hant": "依正文順序", "en": "In body order",
            "ja": "本文の順序", "ko": "본문 순서", "es": "En orden del texto",
            "ru": "В порядке текста", "ar": "بترتيب النص"
        ],
        "图片附件": [
            "zh-Hans": "图片附件", "zh-Hant": "圖片附件", "en": "Image attachment",
            "ja": "画像添付", "ko": "이미지 첨부", "es": "Adjunto de imagen",
            "ru": "Вложение-изображение", "ar": "مرفق صورة"
        ],
        "视频附件": [
            "zh-Hans": "视频附件", "zh-Hant": "影片附件", "en": "Video attachment",
            "ja": "動画添付", "ko": "동영상 첨부", "es": "Adjunto de vídeo",
            "ru": "Видеовложение", "ar": "مرفق فيديو"
        ],
        "打开附件": [
            "zh-Hans": "打开附件", "zh-Hant": "開啟附件", "en": "Open attachment",
            "ja": "添付を開く", "ko": "첨부 열기", "es": "Abrir adjunto",
            "ru": "Открыть вложение", "ar": "فتح المرفق"
        ],
        "发布于": [
            "zh-Hans": "发布于", "zh-Hant": "發佈於", "en": "Published",
            "ja": "公開日", "ko": "게시일", "es": "Publicado",
            "ru": "Опубликовано", "ar": "نُشر في"
        ],
        "已交给图片/视频模块": [
            "zh-Hans": "已交给图片/视频模块", "zh-Hant": "已交給圖片/影片模組",
            "en": "Handed off to image/video module",
            "ja": "画像・動画モジュールに引き渡しました",
            "ko": "이미지/동영상 모듈로 전달됨",
            "es": "Entregado al módulo de imágenes/vídeo",
            "ru": "Передано модулю изображений/видео",
            "ar": "تم التسليم إلى وحدة الصور/الفيديو"
        ],
        "本地演示占位：正式接入由图片/视频模块打开共享附件浏览器。": [
            "zh-Hans": "本地演示占位：正式接入由图片/视频模块打开共享附件浏览器。",
            "zh-Hant": "本機示範佔位：正式接入由圖片/影片模組開啟共用附件瀏覽器。",
            "en": "Local demo placeholder: in production, the image/video module opens the shared attachment browser.",
            "ja": "ローカルデモのプレースホルダー：正式接続時は画像・動画モジュールが共有添付ブラウザーを開きます。",
            "ko": "로컬 데모 자리 표시자: 실제 연결 시 이미지/동영상 모듈이 공유 첨부 브라우저를 엽니다.",
            "es": "Marcador de posición de la demo local: en producción, el módulo de imágenes/vídeo abre el navegador compartido de adjuntos.",
            "ru": "Локальная демонстрационная заглушка: в рабочей версии модуль изображений/видео открывает общий просмотр вложений.",
            "ar": "عنصر عرض محلي مؤقت: عند الربط الفعلي تفتح وحدة الصور/الفيديو مستعرض المرفقات المشترك."
        ],
        "请求内容": [
            "zh-Hans": "请求内容", "zh-Hant": "請求內容", "en": "Request payload",
            "ja": "リクエスト内容", "ko": "요청 내용", "es": "Contenido de la solicitud",
            "ru": "Содержимое запроса", "ar": "محتوى الطلب"
        ],
        "选中附件": [
            "zh-Hans": "选中附件", "zh-Hant": "選取的附件", "en": "Selected attachment",
            "ja": "選択中の添付", "ko": "선택된 첨부", "es": "Adjunto seleccionado",
            "ru": "Выбранное вложение", "ar": "المرفق المحدد"
        ],
        "演示会话": [
            "zh-Hans": "演示会话", "zh-Hant": "示範會話", "en": "Demo session",
            "ja": "デモ会話", "ko": "데모 세션", "es": "Sesión de demostración",
            "ru": "Демо-сеанс", "ar": "جلسة عرض"
        ],
        "模拟新消息": [
            "zh-Hans": "模拟新消息", "zh-Hant": "模擬新訊息", "en": "Simulate new message",
            "ja": "新着メッセージをシミュレート", "ko": "새 메시지 시뮬레이션",
            "es": "Simular mensaje nuevo", "ru": "Имитировать новое сообщение",
            "ar": "محاكاة رسالة جديدة"
        ],
        "草稿已保留": [
            "zh-Hans": "草稿已保留", "zh-Hant": "草稿已保留", "en": "Draft kept",
            "ja": "下書きを保持しました", "ko": "임시 저장됨",
            "es": "Borrador conservado", "ru": "Черновик сохранён",
            "ar": "تم الاحتفاظ بالمسودة"
        ],
        "{count} 条新消息": [
            "zh-Hans": "{count} 条新消息", "zh-Hant": "{count} 則新訊息",
            "en": "{count} new messages", "ja": "新着メッセージ {count} 件",
            "ko": "새 메시지 {count}개", "es": "{count} mensajes nuevos",
            "ru": "Новых сообщений: {count}", "ar": "{count} رسائل جديدة"
        ]
    ]

    static func preferredLanguage() -> String {
        let preferred = Locale.preferredLanguages.first ?? "zh-Hans"
        if preferred.hasPrefix("zh-Hant") || preferred.hasPrefix("zh-TW") || preferred.hasPrefix("zh-HK") {
            return "zh-Hant"
        }
        if preferred.hasPrefix("zh") { return "zh-Hans" }
        for code in languageCodes where preferred.hasPrefix(code) { return code }
        return "zh-Hans"
    }

    static func translate(_ key: String, language: String? = nil) -> String {
        let code = language ?? preferredLanguage()
        return entries[key]?[code] ?? entries[key]?["zh-Hans"] ?? key
    }

    /// Default `tr` closure for standalone previews; hosts with shared translations pass
    /// their own closure that already contains the merged keys.
    static func tr(_ key: String) -> String {
        translate(key)
    }

    /// Combines an existing host lookup with the new keys prepared by this module.
    static func make(_ base: @escaping (String) -> String, language: String? = nil) -> (String) -> String {
        let code = language ?? preferredLanguage()
        return { key in
            let value = base(key)
            if value != key { return value }
            return translate(key, language: code)
        }
    }
}

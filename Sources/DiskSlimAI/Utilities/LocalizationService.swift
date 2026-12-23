import Foundation

// MARK: - 8 Worldwide Consumer Languages (EN, DE, JA, ES, FR, ZH, PT, KO)

enum AppLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case en = "en"
    case de = "de"
    case ja = "ja"
    case es = "es"
    case fr = "fr"
    case zhHans = "zh-Hans"
    case pt = "pt"
    case ko = "ko"

    var id: String { rawValue }
    var locale: Locale { Locale(identifier: rawValue) }

    var shortBadge: String {
        switch self {
        case .en: return "EN"
        case .de: return "DE"
        case .ja: return "JA"
        case .es: return "ES"
        case .fr: return "FR"
        case .zhHans: return "中文"
        case .pt: return "PT"
        case .ko: return "KO"
        }
    }

    var displayName: String {
        switch self {
        case .en: return "🇺🇸🇬🇧 English"
        case .de: return "🇩🇪🇨🇭 Deutsch"
        case .ja: return "🇯🇵 日本語"
        case .es: return "🇪🇸🇲🇽 Español"
        case .fr: return "🇫🇷🇨🇦 Français"
        case .zhHans: return "🇨🇳🇸🇬 简体中文"
        case .pt: return "🇧🇷🇵🇹 Português"
        case .ko: return "🇰🇷 한국어"
        }
    }

    static func detectFromSystem(preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        for raw in preferredLanguages {
            let lower = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if lower.hasPrefix("de") { return .de }
            if lower.hasPrefix("en") { return .en }
            if lower.hasPrefix("ja") { return .ja }
            if lower.hasPrefix("es") { return .es }
            if lower.hasPrefix("fr") { return .fr }
            if lower.hasPrefix("zh") { return .zhHans }
            if lower.hasPrefix("pt") { return .pt }
            if lower.hasPrefix("ko") { return .ko }
        }
        return .en
    }
}

enum AppLanguagePreference: String, CaseIterable, Identifiable, Codable, Sendable {
    case auto = "auto"
    case en = "en"
    case de = "de"
    case ja = "ja"
    case es = "es"
    case fr = "fr"
    case zhHans = "zh-Hans"
    case pt = "pt"
    case ko = "ko"

    var id: String { rawValue }

    func resolved(systemPreferred: [String] = Locale.preferredLanguages) -> AppLanguage {
        switch self {
        case .auto: return AppLanguage.detectFromSystem(preferredLanguages: systemPreferred)
        case .en: return .en
        case .de: return .de
        case .ja: return .ja
        case .es: return .es
        case .fr: return .fr
        case .zhHans: return .zhHans
        case .pt: return .pt
        case .ko: return .ko
        }
    }

    func pickerTitle(currentResolved: AppLanguage) -> String {
        switch self {
        case .auto: return "🌐 Auto (\(currentResolved.shortBadge))"
        case .en: return AppLanguage.en.displayName
        case .de: return AppLanguage.de.displayName
        case .ja: return AppLanguage.ja.displayName
        case .es: return AppLanguage.es.displayName
        case .fr: return AppLanguage.fr.displayName
        case .zhHans: return AppLanguage.zhHans.displayName
        case .pt: return AppLanguage.pt.displayName
        case .ko: return AppLanguage.ko.displayName
        }
    }
}

enum L10n {
    private static let table: [String: [AppLanguage: String]] = [
        "overview": [.en: "Overview", .de: "Übersicht", .ja: "概要", .es: "Resumen", .fr: "Aperçu", .zhHans: "总览", .pt: "Visão geral", .ko: "개요"],
        "everyday": [.en: "Everyday Mac Bloat", .de: "Alltags-Ballast", .ja: "日常キャッシュ", .es: "Basura diaria", .fr: "Caches quotidiens", .zhHans: "日常缓存与安装包", .pt: "Lixo diário", .ko: "일상 캐시"],
        "cookies_browser": [.en: "Cookies & Browser Caches", .de: "Cookies & Browser-Caches", .ja: "Cookieとブラウザキャッシュ", .es: "Cookies y caché web", .fr: "Cookies & caches navigateur", .zhHans: "Cookie 与浏览器缓存", .pt: "Cookies e cache web", .ko: "쿠키 및 브라우저 캐시"],
        "ai_models": [.en: "AI & LLM Models", .de: "KI- & LLM-Modelle", .ja: "AI・LLMモデル", .es: "Modelos IA / LLM", .fr: "Modèles IA & LLM", .zhHans: "本地 AI 大模型", .pt: "Modelos IA & LLM", .ko: "AI 및 LLM 모델"],
        "dev_caches": [.en: "Developer & Build", .de: "Entwickler & Build", .ja: "開発・ビルド", .es: "Desarrollo y Build", .fr: "Dév & Build", .zhHans: "开发与构建缓存", .pt: "Dev & Build", .ko: "개발 및 빌드"],
        "duplicates": [.en: "Large Duplicates", .de: "Große Duplikate", .ja: "大容量の重複", .es: "Duplicados grandes", .fr: "Gros doublons", .zhHans: "大文件重复项", .pt: "Duplicados grandes", .ko: "대용량 중복 파일"],
        "smart_search": [.en: "Smart Search", .de: "Intelligente Suche", .ja: "スマート検索", .es: "Búsqueda inteligente", .fr: "Recherche intelligente", .zhHans: "智能搜索", .pt: "Busca inteligente", .ko: "스마트 검색"],
        "external_drives": [.en: "External Drives", .de: "Externe Festplatten", .ja: "外部ドライブ", .es: "Discos externos", .fr: "Disques externes", .zhHans: "外置硬盘与U盘", .pt: "Discos externos", .ko: "외장 드라이브"],
        "file_recovery": [.en: "File Recovery (+€15)", .de: "Daten-Rettung (+15 €)", .ja: "データ復元 (+€15)", .es: "Recuperación (+15 €)", .fr: "Récupération (+15 €)", .zhHans: "数据恢复与重建 (+€15)", .pt: "Recuperação (+€15)", .ko: "파일 복구 (+€15)"],
        "license_settings": [.en: "License & Suite", .de: "Lizenz & Suite", .ja: "ライセンス", .es: "Licencia y Suite", .fr: "Licence & Suite", .zhHans: "授权与套件", .pt: "Licença e Suite", .ko: "라이선스"],
        "scan_now": [.en: "Smart Deep Scan", .de: "Tiefenscan starten", .ja: "ディープスキャン", .es: "Escaneo profundo", .fr: "Analyse profonde", .zhHans: "开始深度扫描", .pt: "Varredura profunda", .ko: "정밀 스캔 시작"],
        "scanning": [.en: "Scanning SSD…", .de: "Scanne SSD…", .ja: "SSDをスキャン中…", .es: "Escaneando SSD…", .fr: "Analyse du SSD…", .zhHans: "正在极速扫描 SSD…", .pt: "Analisando SSD…", .ko: "SSD 스캔 중…"],
        "move_to_trash": [.en: "Move Selected to Trash", .de: "Auswahl sicher in Papierkorb", .ja: "選択項目をゴミ箱へ移動", .es: "Mover selección a la Papelera", .fr: "Mettre la sélection à la Corbeille", .zhHans: "安全移入废纸篓", .pt: "Mover seleção para o Lixo", .ko: "선택 항목 휴지통으로 이동"],
        "reclaimable": [.en: "Safely Reclaimable", .de: "Sicher freigebbar", .ja: "安全に解放可能", .es: "Recuperable sin riesgo", .fr: "Libérable sans risque", .zhHans: "可安全释放空间", .pt: "Liberável com segurança", .ko: "안전하게 확보 가능"],
        "ssd_free": [.en: "Free on Macintosh HD", .de: "Frei auf Macintosh HD", .ja: "空き容量", .es: "Libre en disco", .fr: "Libre sur le disque", .zhHans: "磁盘可用空间", .pt: "Livre no disco", .ko: "디스크 여유 공간"],
        "lifetime_saved": [.en: "Total Reclaimed", .de: "Gesamt bereinigt", .ja: "累計解放容量", .es: "Total recuperado", .fr: "Total libéré", .zhHans: "累计已释放", .pt: "Total liberado", .ko: "누적 확보 용량"],
        "safety_badge": [.en: "100% Safe: Moves exclusively to macOS Trash (never rm -rf)", .de: "100 % Sicher: Verschiebt nur in den macOS-Papierkorb (niemals rm -rf)", .ja: "100%安全：macOSのゴミ箱へ移動（即時削除しません）", .es: "100 % seguro: Mueve solo a la Papelera de macOS", .fr: "100 % sûr : Déplace uniquement vers la Corbeille macOS", .zhHans: "100% 安全承诺：仅移入 macOS 废纸篓（绝不执行 rm -rf）", .pt: "100% seguro: Move apenas para o Lixo do macOS", .ko: "100% 안전: macOS 휴지통으로만 이동 (영구 삭제 없음)"],
        "free_allowance": [.en: "Free Cleanup Quota", .de: "Gratis-Kontingent", .ja: "無料クリーン枠", .es: "Cuota gratuita", .fr: "Quota gratuit", .zhHans: "免费清理额度", .pt: "Cota gratuita", .ko: "무료 정리 한도"],
        "unlock_pro": [.en: "Unlock Pro Cleaner (€19)", .de: "Pro Cleaner freischalten (19 €)", .ja: "Pro Cleaner解除 (€19)", .es: "Desbloquear Pro (19 €)", .fr: "Débloquer Pro (19 €)", .zhHans: "解锁无限清理 Pro (€19)", .pt: "Desbloquear Pro (€19)", .ko: "무제한 Pro 잠금 해제 (€19)"],
        "unlock_recovery": [.en: "Unlock Data Recovery (+€15)", .de: "Daten-Rettung freischalten (+15 €)", .ja: "データ復元を解除 (+€15)", .es: "Activar Recuperación (+15 €)", .fr: "Débloquer Récupération (+15 €)", .zhHans: "解锁数据恢复与重建 (+€15)", .pt: "Ativar Recuperação (+€15)", .ko: "파일 복구 잠금 해제 (+€15)"],
        "confirm_title": [.en: "Confirm Safe Move to macOS Trash", .de: "Sichere Bereinigung in den Papierkorb bestätigen", .ja: "ゴミ箱への安全な移動を確認", .es: "Confirmar envío seguro a la Papelera", .fr: "Confirmer la mise à la Corbeille", .zhHans: "确认安全移入 macOS 废纸篓", .pt: "Confirmar envio seguro ao Lixo", .ko: "휴지통으로 안전하게 이동 확인"],
        "cancel": [.en: "Cancel", .de: "Abbrechen", .ja: "キャンセル", .es: "Cancelar", .fr: "Annuler", .zhHans: "取消", .pt: "Cancelar", .ko: "취소"],
        "select_safe": [.en: "Select Recommended", .de: "Empfohlene wählen", .ja: "推奨を選択", .es: "Seleccionar recomendados", .fr: "Sélection recommandée", .zhHans: "选择推荐清理项", .pt: "Selecionar recomendados", .ko: "권장 항목 선택"],
        "deselect_all": [.en: "Clear Selection", .de: "Auswahl aufheben", .ja: "選択解除", .es: "Limpiar selección", .fr: "Tout désélectionner", .zhHans: "取消全选", .pt: "Limpar seleção", .ko: "선택 해제"],
        "reveal_finder": [.en: "Show in Finder", .de: "Im Finder zeigen", .ja: "Finderで表示", .es: "Mostrar en Finder", .fr: "Afficher dans le Finder", .zhHans: "在访达中显示", .pt: "Mostrar no Finder", .ko: "Finder에서 보기"],
    ]

    static func tr(_ key: String, lang: AppLanguage) -> String {
        if let row = table[key], let val = row[lang] {
            return val
        }
        return table[key]?[.en] ?? key
    }
}

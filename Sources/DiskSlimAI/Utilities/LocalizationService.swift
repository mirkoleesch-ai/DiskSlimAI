import Foundation

// MARK: - 8 Worldwide Consumer Languages (EN, DE, JA, ES, FR, ZH-Hans, PT, KO)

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
    static let table: [String: [AppLanguage: String]] = [
        // Top Navigation Tabs
        "tab_overview": [.en: "Overview", .de: "Übersicht", .ja: "概要", .es: "Resumen", .fr: "Aperçu", .zhHans: "总览", .pt: "Visão", .ko: "개요"],
        "tab_cleaner": [.en: "Cleaner", .de: "Bereinigen", .ja: "クリーン", .es: "Limpiar", .fr: "Nettoyer", .zhHans: "清理", .pt: "Limpar", .ko: "정리"],
        "tab_search": [.en: "Search", .de: "Suche", .ja: "検索", .es: "Buscar", .fr: "Recherche", .zhHans: "智能搜索", .pt: "Busca", .ko: "검색"],
        "tab_external": [.en: "Drives", .de: "Externe", .ja: "外部ドライブ", .es: "Discos", .fr: "Disques", .zhHans: "外置盘", .pt: "Discos", .ko: "외장"],
        "tab_recovery": [.en: "Recovery+", .de: "Rettung+", .ja: "復元+", .es: "Rescate+", .fr: "Récup+", .zhHans: "数据恢复+", .pt: "Resgate+", .ko: "복구+"],
        "tab_license": [.en: "License", .de: "Lizenz", .ja: "ライセンス", .es: "Licencia", .fr: "Licence", .zhHans: "授权", .pt: "Licença", .ko: "라이선스"],

        // Categories & Subtitles
        "overview": [.en: "Overview", .de: "Übersicht", .ja: "概要", .es: "Resumen", .fr: "Aperçu", .zhHans: "总览", .pt: "Visão geral", .ko: "개요"],
        "everyday": [.en: "Everyday Mac Bloat", .de: "Alltags-Ballast", .ja: "日常キャッシュ", .es: "Basura diaria", .fr: "Caches quotidiens", .zhHans: "日常缓存与安装包", .pt: "Lixo diário", .ko: "일상 캐시"],
        "cookies_browser": [.en: "Cookies & Browser Caches", .de: "Cookies & Browser-Caches", .ja: "Cookieとブラウザキャッシュ", .es: "Cookies y caché web", .fr: "Cookies & caches navigateur", .zhHans: "Cookie 与浏览器缓存", .pt: "Cookies e cache web", .ko: "쿠키 및 브라우저 캐시"],
        "ai_models": [.en: "AI & LLM Models", .de: "KI- & LLM-Modelle", .ja: "AI・LLMモデル", .es: "Modelos IA / LLM", .fr: "Modèles IA & LLM", .zhHans: "本地 AI 大模型", .pt: "Modelos IA & LLM", .ko: "AI 및 LLM 모델"],
        "dev_caches": [.en: "Developer & Build", .de: "Entwickler & Build", .ja: "開発・ビルド", .es: "Desarrollo y Build", .fr: "Dév & Build", .zhHans: "开发与构建缓存", .pt: "Dev & Build", .ko: "개발 및 빌드"],
        "duplicates": [.en: "Large Duplicates", .de: "Große Duplikate", .ja: "大容量の重複", .es: "Duplicados grandes", .fr: "Gros doublons", .zhHans: "大文件重复项", .pt: "Duplicados grandes", .ko: "대용량 중복 파일"],
        "sub_everyday": [.en: "Safe app caches, old .dmg/.pkg installers & diagnostic logs", .de: "App-Caches, alte .dmg/.pkg-Installer, Diagnose-Logs & App-Reste", .ja: "安全なアプリキャッシュ、古い.dmg/.pkgインストーラ、診断ログ", .es: "Cachés seguras, instaladores .dmg/.pkg antiguos y registros", .fr: "Caches d'apps sûrs, anciens .dmg/.pkg et journaux", .zhHans: "安全应用缓存、旧 .dmg/.pkg 安装包与崩溃日志", .pt: "Caches seguros, instaladores .dmg/.pkg antigos e logs", .ko: "안전한 앱 캐시, 오래된 .dmg/.pkg 설치 파일 및 로그"],
        "sub_cookies": [.en: "Browser & ServiceWorker caches (safe) + Cookie stores (logins protected)", .de: "Browser- & ServiceWorker-Caches (sicher) + Cookie-Speicher (Logins geschützt)", .ja: "ブラウザキャッシュ（安全）＋Cookie保存領域（ログイン状態を保護）", .es: "Caché web segura + almacén de Cookies (sesiones protegidas)", .fr: "Caches navigateur sûrs + Cookies (connexions protégées)", .zhHans: "浏览器与 ServiceWorker 缓存（安全）+ Cookie 库（默认保留登录状态）", .pt: "Caches de navegador seguros + Cookies (logins protegidos)", .ko: "브라우저 캐시(안전) + 쿠키 저장소(로그인 세션 보호)"],
        "sub_ai": [.en: "Ollama blobs, HuggingFace Hub, LM Studio, MLX & Whisper/PyTorch caches", .de: "Ollama, HuggingFace, LM Studio, MLX & Whisper/PyTorch-Modelle", .ja: "Ollama未参照レイヤー、HuggingFace、LM Studio、MLX、PyTorch", .es: "Capas huérfanas de Ollama, HuggingFace, LM Studio, MLX y PyTorch", .fr: "Blobs Ollama orphelins, HuggingFace, LM Studio, MLX & PyTorch", .zhHans: "Ollama 孤立权重层、HuggingFace、LM Studio、MLX 与 PyTorch 缓存", .pt: "Camadas órfãs do Ollama, HuggingFace, LM Studio, MLX e PyTorch", .ko: "Ollama 고아 레이어, HuggingFace, LM Studio, MLX 및 PyTorch 캐시"],
        "sub_dev": [.en: "Xcode DerivedData, stale node_modules, SwiftPM, Homebrew & pip/uv", .de: "Xcode DerivedData, alte node_modules, SwiftPM, Homebrew & pip/uv", .ja: "Xcode DerivedData、古いnode_modules、SwiftPM、Homebrew、pip/uv", .es: "Xcode DerivedData, node_modules inactivos, SwiftPM, Homebrew y pip/uv", .fr: "Xcode DerivedData, node_modules inactifs, SwiftPM, Homebrew & pip/uv", .zhHans: "Xcode DerivedData、闲置 node_modules、SwiftPM、Homebrew 与 pip/uv", .pt: "Xcode DerivedData, node_modules inativos, SwiftPM, Homebrew e pip/uv", .ko: "Xcode DerivedData, 오래된 node_modules, SwiftPM, Homebrew 및 pip/uv"],
        "sub_dup": [.en: "Exact SHA-256 duplicates ≥ 15 MB (oldest original stays locked & safe)", .de: "Exakte SHA-256-Duplikate ≥ 15 MB (Original bleibt immer geschützt)", .ja: "SHA-256完全一致の重複ファイル（最古の元ファイルは自動保護）", .es: "Duplicados exactos SHA-256 ≥ 15 MB (el original queda bloqueado)", .fr: "Doublons exacts SHA-256 ≥ 15 Mo (l'original reste verrouillé)", .zhHans: "SHA-256 字节级完全重复文件（自动锁定保护最早原文件）", .pt: "Duplicados exatos SHA-256 ≥ 15 MB (o arquivo original fica protegido)", .ko: "정확한 SHA-256 중복 파일 ≥ 15MB (가장 오래된 원본 자동 보호)"],

        // Header & Badges
        "free_on": [.en: "free on", .de: "frei auf", .ja: "空き /", .es: "libres en", .fr: "libres sur", .zhHans: "可用 /", .pt: "livres em", .ko: "여유 /"],
        "fda_active": [.en: "Full Disk ✓", .de: "Vollzugriff ✓", .ja: "フルアクセス ✓", .es: "Acceso total ✓", .fr: "Accès complet ✓", .zhHans: "完全磁盘访问 ✓", .pt: "Acesso total ✓", .ko: "전체 디스크 ✓"],
        "fda_grant": [.en: "Grant Access", .de: "Vollzugriff geben", .ja: "アクセス許可", .es: "Dar acceso", .fr: "Autoriser accès", .zhHans: "授予磁盘权限", .pt: "Permitir acesso", .ko: "권한 허용"],
        "mg_connected": [.en: "MacGuardian Co-Pilot ✓", .de: "MacGuardian Co-Pilot ✓", .ja: "MacGuardian 連携中 ✓", .es: "MacGuardian Co-Pilot ✓", .fr: "MacGuardian Co-Pilot ✓", .zhHans: "MacGuardian 协同防护 ✓", .pt: "MacGuardian Co-Pilot ✓", .ko: "MacGuardian 연동됨 ✓"],
        "mg_missing": [.en: "Get MacGuardian", .de: "MacGuardian fehlt", .ja: "MacGuardian 未導入", .es: "Instalar MacGuardian", .fr: "Installer MacGuardian", .zhHans: "推荐安装 MacGuardian", .pt: "Baixar MacGuardian", .ko: "MacGuardian 설치"],

        // Core Actions & Metrics
        "scan_now": [.en: "Smart Deep Scan", .de: "Tiefenscan starten", .ja: "ディープスキャン", .es: "Escaneo profundo", .fr: "Analyse profonde", .zhHans: "开始深度扫描", .pt: "Varredura profunda", .ko: "정밀 스캔 시작"],
        "scanning": [.en: "Scanning SSD…", .de: "Scanne SSD…", .ja: "SSDをスキャン中…", .es: "Escaneando SSD…", .fr: "Analyse du SSD…", .zhHans: "正在极速扫描 SSD…", .pt: "Analisando SSD…", .ko: "SSD 스캔 중…"],
        "move_to_trash": [.en: "Move Selected to Trash", .de: "Auswahl sicher in Papierkorb", .ja: "選択項目をゴミ箱へ移動", .es: "Mover selección a la Papelera", .fr: "Mettre la sélection à la Corbeille", .zhHans: "安全移入废纸篓", .pt: "Mover seleção para o Lixo", .ko: "선택 항목 휴지통으로 이동"],
        "reclaimable": [.en: "Safely Reclaimable", .de: "Sicher freigebbar", .ja: "安全に解放可能", .es: "Recuperable sin riesgo", .fr: "Libérable sans risque", .zhHans: "可安全释放空间", .pt: "Liberável com segurança", .ko: "안전하게 확보 가능"],
        "ssd_free": [.en: "Free Disk Space", .de: "Freier SSD-Speicher", .ja: "ディスク空き容量", .es: "Espacio libre en SSD", .fr: "Espace SSD libre", .zhHans: "磁盘可用空间", .pt: "Espaço livre no SSD", .ko: "디스크 여유 공간"],
        "lifetime_saved": [.en: "Total Reclaimed", .de: "Gesamt bereinigt", .ja: "累計解放容量", .es: "Total recuperado", .fr: "Total libéré", .zhHans: "累计已释放", .pt: "Total liberado", .ko: "누적 확보 용량"],
        "safety_badge": [.en: "100% Safe: Moves exclusively to macOS Trash (never rm -rf)", .de: "100 % Sicher: Verschiebt nur in den macOS-Papierkorb (niemals rm -rf)", .ja: "100%安全：macOSのゴミ箱へ移動（即時削除しません）", .es: "100 % seguro: Mueve solo a la Papelera de macOS", .fr: "100 % sûr : Déplace uniquement vers la Corbeille macOS", .zhHans: "100% 安全承诺：仅移入 macOS 废纸篓（绝不执行 rm -rf）", .pt: "100% seguro: Move apenas para o Lixo do macOS", .ko: "100% 안전: macOS 휴지통으로만 이동 (영구 삭제 없음)"],
        "free_allowance": [.en: "Trial Allowance", .de: "Trial-Kontingent", .ja: "無料体験枠", .es: "Cuota de prueba", .fr: "Quota d'essai", .zhHans: "试用清理额度", .pt: "Cota de teste", .ko: "무료 체험 한도"],
        "items_detected": [.en: "items detected", .de: "Einträge gefunden", .ja: "件を検出", .es: "elementos detectados", .fr: "éléments détectés", .zhHans: "项可清理内容", .pt: "itens detectados", .ko: "개 항목 감지됨"],
        "items_review": [.en: "items to review →", .de: "Elemente prüfen →", .ja: "件を確認 →", .es: "elementos a revisar →", .fr: "éléments à vérifier →", .zhHans: "项待检查 →", .pt: "itens para revisar →", .ko: "개 항목 검토 →"],
        "breakdown_title": [.en: "Detected Reclaimable Space Breakdown", .de: "Gefundener Speicher-Ballast nach Bereich", .ja: "カテゴリ別の解放可能容量", .es: "Desglose de espacio recuperable", .fr: "Répartition de l'espace libérable", .zhHans: "按类别统计可释放空间", .pt: "Divisão de espaço liberável", .ko: "카테고리별 확보 가능 용량"],

        // Safety Pills
        "pill_safe": [.en: "Safe Cache", .de: "Sicherer Cache", .ja: "安全なキャッシュ", .es: "Caché segura", .fr: "Cache sûr", .zhHans: "安全缓存", .pt: "Cache seguro", .ko: "안전한 캐시"],
        "pill_unused": [.en: "Unused", .de: "Inaktiv", .ja: "未使用", .es: "Inactivo", .fr: "Inactif", .zhHans: "长期未用", .pt: "Inativo", .ko: "미사용"],
        "pill_manual": [.en: "Manual Opt-In", .de: "Manuell prüfen", .ja: "手動選択", .es: "Selección manual", .fr: "Choix manuel", .zhHans: "手动勾选", .pt: "Seleção manual", .ko: "수동 선택"],

        // MacGuardian Co-Pilot Banner
        "mg_banner_ok_title": [.en: "MacGuardian AI Co-Pilot Connected", .de: "MacGuardian AI Kooperation aktiv", .ja: "MacGuardian AI セキュリティ連携中", .es: "Co-Pilot MacGuardian AI conectado", .fr: "Co-Pilot MacGuardian AI connecté", .zhHans: "MacGuardian AI 实时协同防护已连接", .pt: "Co-Pilot MacGuardian AI conectado", .ko: "MacGuardian AI 보안 코파일럿 연결됨"],
        "mg_banner_ok_sub": [.en: "External USB/SSD drives are automatically pre-screened for malware, ClickFix & AI prompt injections before cleanup.", .de: "Externe Festplatten werden vor der Bereinigung automatisch mit MacGuardian auf Trojaner, ClickFix & KI-Angriffe geprüft.", .ja: "外部ドライブのクリーンアップ前にマルウェア・ClickFix・AIプロンプト攻撃を自動検査・隔離します。", .es: "Los discos externos se analizan automáticamente con MacGuardian contra troyanos y ClickFix antes de limpiar.", .fr: "Les disques externes sont inspectés par MacGuardian contre les chevaux de Troie et ClickFix avant nettoyage.", .zhHans: "清理外置硬盘前自动联动 MacGuardian 查杀伪装木马、ClickFix 脚本与 AI 提示词注入。", .pt: "Discos externos são verificados automaticamente pelo MacGuardian contra trojans e ClickFix antes da limpeza.", .ko: "외장 드라이브 정리 전 MacGuardian과 연동하여 트로이목마·ClickFix·AI 프롬프트 공격을 사전 격리합니다."],
        "mg_banner_miss_title": [.en: "MacGuardian AI Not Installed — Security Co-Pilot Recommended", .de: "MacGuardian AI nicht gefunden — Download empfohlen", .ja: "MacGuardian AI が未導入です（導入を推奨）", .es: "MacGuardian AI no instalado — Recomendado", .fr: "MacGuardian AI non installé — Recommandé", .zhHans: "未检测到 MacGuardian AI — 推荐下载协同防护", .pt: "MacGuardian AI não instalado — Recomendado", .ko: "MacGuardian AI 미설치 — 보안 연동 권장"],
        "mg_banner_miss_sub": [.en: "Install MacGuardian AI so both apps cooperate to detect & quarantine threats on external drives before cleaning.", .de: "Lade MacGuardian AI herunter, damit beide Apps kooperieren und Gefahren auf externen Laufwerken vorab gebannt werden.", .ja: "MacGuardian AIを導入すると、外部ドライブの脅威を事前に自動隔離して安全にクリーンアップできます。", .es: "Instala MacGuardian AI para aislar amenazas en discos externos automáticamente antes de limpiar.", .fr: "Installez MacGuardian AI pour mettre en quarantaine les menaces USB avant tout nettoyage.", .zhHans: "安装 MacGuardian AI 后双应用将自动协同，在清理外置盘前自动隔离恶意脚本。", .pt: "Instale o MacGuardian AI para isolar ameaças em discos externos antes da limpeza.", .ko: "MacGuardian AI를 설치하면 외장 드라이브 정리 전 악성 위협을 자동 격리합니다."],

        // Smart Search, External Drives & Paid Data Recovery
        "search_placeholder": [.en: "Intelligent Search: e.g. 'videos > 500mb', 'dmg > 30d', 'cookies', 'ollama'…", .de: "Intelligente Suche: z. B. 'videos > 500mb', 'dmg älter als 30 tage', 'cookies', 'ollama'…", .ja: "スマート検索：例 'videos > 500mb'、'dmg > 30d'、'cookies'、'ollama'…", .es: "Búsqueda inteligente: ej. 'videos > 500mb', 'dmg > 30d', 'cookies', 'ollama'…", .fr: "Recherche intelligente : ex. 'videos > 500mb', 'dmg > 30d', 'cookies', 'ollama'…", .zhHans: "智能搜索：例如 'videos > 500mb'、'dmg > 30d'、'cookies'、'ollama'…", .pt: "Busca inteligente: ex. 'videos > 500mb', 'dmg > 30d', 'cookies', 'ollama'…", .ko: "스마트 검색: 예 'videos > 500mb', 'dmg > 30d', 'cookies', 'ollama'…"],
        "search_btn": [.en: "Search", .de: "Suchen", .ja: "検索", .es: "Buscar", .fr: "Chercher", .zhHans: "搜索", .pt: "Buscar", .ko: "검색"],
        "recovery_card_title": [.en: "File Recovery & Reconstruction", .de: "Daten-Rettung & Rekonstruktion", .ja: "データ復元・バイナリ再構築", .es: "Recuperación y Reconstrucción", .fr: "Récupération & Reconstruction", .zhHans: "数据恢复与二进制重建", .pt: "Recuperação e Reconstrução", .ko: "데이터 복구 및 바이너리 재구성"],
        "recovery_card_sub": [.en: "Rescue deleted files, AutoSaves & reconstruct JPEG/PNG/PDF via Magic-Bytes (free preview scan)", .de: "Gelöschte Dateien, AutoSaves & beschädigte JPEG/PNG/PDF per Magic-Bytes rekonstruieren (Vorschau gratis)", .ja: "削除済みファイルや破損したJPEG/PNG/PDFをMagic-Byteで再構築（無料プレビュースキャン）", .es: "Rescata archivos borrados y reconstruye JPEG/PNG/PDF por Magic-Bytes (vista previa gratis)", .fr: "Récupérez fichiers supprimés et reconstruisez JPEG/PNG/PDF par Magic-Bytes (aperçu gratuit)", .zhHans: "找回已删文件并通过 Magic-Bytes 从损坏容器中重建 JPEG/PNG/PDF（免费预览扫描）", .pt: "Resgate arquivos apagados e reconstrua JPEG/PNG/PDF via Magic-Bytes (prévia grátis)", .ko: "삭제된 파일 복구 및 Magic-Byte 기반 JPEG/PNG/PDF 재구성 (무료 미리보기 스캔)"],
        "recovery_card_cta": [.en: "Open free recovery preview scan →", .de: "Kostenlosen Rettungs-Scan öffnen →", .ja: "無料復元プレビューを開く →", .es: "Abrir escaneo de vista previa gratis →", .fr: "Ouvrir l'aperçu gratuit →", .zhHans: "打开免费恢复预览扫描 →", .pt: "Abrir varredura gratuita →", .ko: "무료 복구 미리보기 열기 →"],

        // Licensing & Dialogs
        "license_settings": [.en: "License & Suite", .de: "Lizenz & Suite", .ja: "ライセンス", .es: "Licencia y Suite", .fr: "Licence & Suite", .zhHans: "授权与套件", .pt: "Licença e Suite", .ko: "라이선스"],
        "unlock_pro": [.en: "Unlock Pro Cleaner (€19)", .de: "Pro Cleaner freischalten (19 €)", .ja: "Pro Cleanerを解除 (€19)", .es: "Desbloquear Pro (19 €)", .fr: "Débloquer Pro (19 €)", .zhHans: "解锁无限清理 Pro (€19)", .pt: "Desbloquear Pro (€19)", .ko: "Pro 클리너 잠금 해제 (€19)"],
        "unlock_recovery": [.en: "Unlock Data Recovery (+€15)", .de: "Daten-Rettung freischalten (+15 €)", .ja: "データ復元を解除 (+€15)", .es: "Activar Recuperación (+15 €)", .fr: "Débloquer Récupération (+15 €)", .zhHans: "解锁数据恢复与重建 (+€15)", .pt: "Ativar Recuperação (+€15)", .ko: "데이터 복구 잠금 해제 (+€15)"],
        "confirm_title": [.en: "Confirm Safe Move to macOS Trash", .de: "Sichere Bereinigung in den Papierkorb bestätigen", .ja: "ゴミ箱への安全な移動を確認", .es: "Confirmar envío seguro a la Papelera", .fr: "Confirmer la mise à la Corbeille", .zhHans: "确认安全移入 macOS 废纸篓", .pt: "Confirmar envio seguro ao Lixo", .ko: "휴지통으로 안전하게 이동 확인"],
        "cancel": [.en: "Cancel", .de: "Abbrechen", .ja: "キャンセル", .es: "Cancelar", .fr: "Annuler", .zhHans: "取消", .pt: "Cancelar", .ko: "취소"],
        "select_safe": [.en: "Select Recommended", .de: "Empfohlene wählen", .ja: "推奨を選択", .es: "Seleccionar recomendados", .fr: "Sélection recommandée", .zhHans: "选择推荐清理项", .pt: "Selecionar recomendados", .ko: "권장 항목 선택"],
        "deselect_all": [.en: "Clear Selection", .de: "Auswahl aufheben", .ja: "選択解除", .es: "Limpiar selección", .fr: "Tout désélectionner", .zhHans: "取消全选", .pt: "Limpar seleção", .ko: "선택 해제"],
        "reveal_finder": [.en: "Show in Finder", .de: "Im Finder zeigen", .ja: "Finderで表示", .es: "Mostrar en Finder", .fr: "Afficher dans le Finder", .zhHans: "在访达中显示", .pt: "Mostrar no Finder", .ko: "Finder에서 보기"],
        "selected_label": [.en: "Selected", .de: "Ausgewählt", .ja: "選択中", .es: "Seleccionado", .fr: "Sélectionné", .zhHans: "已选择", .pt: "Selecionado", .ko: "선택됨"],
        "copy_paths": [.en: "Copy Paths", .de: "Pfade kopieren", .ja: "パスをコピー", .es: "Copiar rutas", .fr: "Copier les chemins", .zhHans: "复制完整路径", .pt: "Copiar caminhos", .ko: "경로 복사"],
        "paths_copied": [.en: "✓ Paths Copied", .de: "✓ Pfade kopiert", .ja: "✓ コピー完了", .es: "✓ Rutas copiadas", .fr: "✓ Chemins copiés", .zhHans: "✓ 已复制路径", .pt: "✓ Caminhos copiados", .ko: "✓ 경로 복사됨"],
        "keep_active_warm": [.en: "Keep Active (<18h) Warm", .de: "Aktive (<18h) schützen", .ja: "直近ビルド(<18h)を保護", .es: "Proteger activos (<18h)", .fr: "Garder actifs (<18h)", .zhHans: "保留活跃构建 (<18h)", .pt: "Manter ativos (<18h)", .ko: "최근 빌드(<18h) 보호"],
        "active_warm_pill": [.en: "Active • Index Warm", .de: "Aktiv • Index warm", .ja: "使用中・保護", .es: "Activo • Índice", .fr: "Actif • Index", .zhHans: "活跃构建 • 已保护", .pt: "Ativo • Índice", .ko: "활성 빌드 • 보호됨"],
    ]

    static func tr(_ key: String, lang: AppLanguage) -> String {
        if let row = table[key], let val = row[lang] {
            return val
        }
        return table[key]?[.en] ?? key
    }
}

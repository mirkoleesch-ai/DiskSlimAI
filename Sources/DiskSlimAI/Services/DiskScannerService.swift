import CryptoKit
import Foundation

/// High-speed, read-only Apple Silicon Disk & AI-Bloat Analyzer (`DiskScannerService.swift`).
enum DiskScannerService {

    /// System & critical Apple caches inside `~/Library/Caches` that must NEVER be touched.
    private static let protectedAppleCachePrefixes: [String] = [
        "com.apple.",
        "cloudkit",
        "familycircle",
        "geoservices",
        "passkit",
        "keychain",
        "coresymbolicationd",
        "metadata",
    ]

    /// Browser cache directories inside `~/Library/Caches` handled by `scanCookiesAndBrowserBloat` so they aren't double-counted.
    private static let browserCacheFolderNames: Set<String> = [
        "Google",
        "BraveSoftware",
        "Arc",
        "company.thebrowser.Browser",
        "Firefox",
        "org.mozilla.firefox",
        "Microsoft Edge",
        "com.microsoft.edgemac",
        "com.operasoftware.Opera",
    ]

    /// Developer caches inside `~/Library/Caches` categorized under `devCaches` instead of `everydayMac`.
    private static let devCacheFolderNames: Set<String> = [
        "Homebrew",
        "org.swift.swiftpm",
        "com.apple.dt.Xcode",
        "pip",
        "uv",
        "ms-playwright",
        "Cypress",
        "CocoaPods",
        "JetBrains",
        "go-build",
        "node-gyp",
        "yarn",
        "pnpm",
    ]

    static func readBootVolumeOverview(at rootURL: URL = URL(fileURLWithPath: "/")) -> DiskVolumeOverview {
        let keys: Set<URLResourceKey> = [
            .volumeNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey,
        ]
        guard let vals = try? rootURL.resourceValues(forKeys: keys) else {
            return DiskVolumeOverview()
        }
        let name = vals.volumeName ?? "Macintosh HD"
        let total = Int64(vals.volumeTotalCapacity ?? 500_000_000_000)
        let availImportant = vals.volumeAvailableCapacityForImportantUsage ?? Int64(vals.volumeAvailableCapacity ?? 0)
        return DiskVolumeOverview(
            volumeName: name,
            totalBytes: total,
            availableBytes: max(0, availImportant)
        )
    }

    /// Runs a complete 5-category scan rooted at `homeDir` (customizable for deterministic unit tests!).
    static func performFullScan(
        homeDir: URL = FileManager.default.homeDirectoryForCurrentUser,
        minDuplicateSizeBytes: Int64 = 15 * 1024 * 1024,
        staleNodeModulesDays: Int = 21
    ) async -> [ReclaimableItem] {
        let canonicalHome = homeDir.resolvingSymlinksInPath()
        async let everyday = scanEverydayMacBloat(homeDir: canonicalHome)
        async let cookiesBrowser = scanCookiesAndBrowserBloat(homeDir: canonicalHome)
        async let ai = scanAIModelBloat(homeDir: canonicalHome)
        async let dev = scanDeveloperBloat(homeDir: canonicalHome, staleNodeModulesDays: staleNodeModulesDays)
        async let dups = scanLargeDuplicates(homeDir: canonicalHome, minSizeBytes: minDuplicateSizeBytes)

        let combined = await (everyday + cookiesBrowser + ai + dev + dups)
        return combined.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    // MARK: - 1. Everyday Mac & App Caches

    static func scanEverydayMacBloat(homeDir: URL) -> [ReclaimableItem] {
        var items: [ReclaimableItem] = []
        let fm = FileManager.default

        // A. Safe third-party Application Caches (`~/Library/Caches/*`)
        let cachesRoot = homeDir.appendingPathComponent("Library/Caches", isDirectory: true)
        if let children = try? fm.contentsOfDirectory(at: cachesRoot, includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey], options: [.skipsHiddenFiles]) {
            for child in children {
                let name = child.lastPathComponent
                let lower = name.lowercased()
                if devCacheFolderNames.contains(name) || browserCacheFolderNames.contains(name) { continue }
                if protectedAppleCachePrefixes.contains(where: { lower.hasPrefix($0) }) { continue }

                let (bytes, latestDate) = directorySizeAndLatestDate(at: child, maxFiles: 12_000)
                guard bytes >= 4 * 1024 * 1024 else { continue } // >= 4 MB worth showing
                let days = daysBetween(latestDate, and: Date())
                items.append(
                    ReclaimableItem(
                        id: "cache|\(child.path)",
                        category: .everydayMac,
                        title: friendlyCacheTitle(for: name),
                        subtitle: "Application Cache • ~/Library/Caches/\(name)",
                        path: child.path,
                        sizeBytes: bytes,
                        lastAccessedDate: latestDate,
                        daysSinceAccess: days,
                        safety: .safeCache,
                        isSelected: true,
                        duplicateGroupHash: nil
                    )
                )
            }
        }

        // B. Forgotten `.dmg` & `.pkg` installers in `~/Downloads` (>= 3 days old, >= 5 MB)
        let downloadsDir = homeDir.appendingPathComponent("Downloads", isDirectory: true)
        if let dlFiles = try? fm.contentsOfDirectory(at: downloadsDir, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey], options: [.skipsHiddenFiles]) {
            for file in dlFiles {
                let ext = file.pathExtension.lowercased()
                guard ext == "dmg" || ext == "pkg" else { continue }
                guard let vals = try? file.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]),
                      vals.isRegularFile == true else { continue }
                let sz = Int64(vals.fileSize ?? 0)
                let mod = vals.contentModificationDate
                let days = daysBetween(mod, and: Date())
                guard sz >= 5 * 1024 * 1024, days >= 3 else { continue }
                items.append(
                    ReclaimableItem(
                        id: "installer|\(file.path)",
                        category: .everydayMac,
                        title: file.lastPathComponent,
                        subtitle: "Installer Disk Image (\(days)d old in Downloads)",
                        path: file.path,
                        sizeBytes: sz,
                        lastAccessedDate: mod,
                        daysSinceAccess: days,
                        safety: .reviewUnused,
                        isSelected: days >= 14,
                        duplicateGroupHash: nil
                    )
                )
            }
        }

        // C. User Application Logs (`~/Library/Logs/*`, >= 5 MB)
        let logsRoot = homeDir.appendingPathComponent("Library/Logs", isDirectory: true)
        if let logChildren = try? fm.contentsOfDirectory(at: logsRoot, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
            for child in logChildren {
                let (bytes, latestDate) = directorySizeAndLatestDate(at: child, maxFiles: 6_000)
                guard bytes >= 5 * 1024 * 1024 else { continue }
                let days = daysBetween(latestDate, and: Date())
                items.append(
                    ReclaimableItem(
                        id: "logs|\(child.path)",
                        category: .everydayMac,
                        title: "\(child.lastPathComponent) Logs",
                        subtitle: "Diagnostic & Crash Logs • ~/Library/Logs/\(child.lastPathComponent)",
                        path: child.path,
                        sizeBytes: bytes,
                        lastAccessedDate: latestDate,
                        daysSinceAccess: days,
                        safety: .safeCache,
                        isSelected: true,
                        duplicateGroupHash: nil
                    )
                )
            }
        }

        // D. Local iOS Device Backups (Manual Opt-In ONLY — never auto-selected!)
        let iosBackups = homeDir.appendingPathComponent("Library/Application Support/MobileSync/Backup", isDirectory: true)
        if let backups = try? fm.contentsOfDirectory(at: iosBackups, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
            for bkp in backups {
                let (bytes, latestDate) = directorySizeAndLatestDate(at: bkp, maxFiles: 25_000)
                guard bytes >= 50 * 1024 * 1024 else { continue }
                let days = daysBetween(latestDate, and: Date())
                items.append(
                    ReclaimableItem(
                        id: "iosbkp|\(bkp.path)",
                        category: .everydayMac,
                        title: "iPhone / iPad Backup (\(bkp.lastPathComponent.prefix(8))…)",
                        subtitle: "Local iOS Backup (\(days)d old) • Manual Opt-In Only",
                        path: bkp.path,
                        sizeBytes: bytes,
                        lastAccessedDate: latestDate,
                        daysSinceAccess: days,
                        safety: .manualOptIn,
                        isSelected: false,
                        duplicateGroupHash: nil
                    )
                )
            }
        }

        // E. Orphaned Leftovers of Uninstalled Mac Apps (Pearcleaner-grade Application Support / Saved State audit)
        items.append(contentsOf: scanOrphanedAppLeftovers(homeDir: homeDir))

        // F. Heavy Messenger Media Caches (Telegram / WhatsApp cached videos & media)
        let groupContainers = homeDir.appendingPathComponent("Library/Group Containers", isDirectory: true)
        if let groups = try? fm.contentsOfDirectory(at: groupContainers, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
            for grp in groups {
                let low = grp.lastPathComponent.lowercased()
                if low.contains("ru.keepcoder.telegram") || low.contains("whatsapp") {
                    let (bytes, latestDate) = directorySizeAndLatestDate(at: grp, maxFiles: 15_000)
                    guard bytes >= 120 * 1024 * 1024 else { continue }
                    let label = low.contains("telegram") ? "Telegram Media & Video Storage" : "WhatsApp Desktop Media Storage"
                    let days = daysBetween(latestDate, and: Date())
                    items.append(
                        ReclaimableItem(
                            id: "msg_media|\(grp.path)",
                            category: .everydayMac,
                            title: label,
                            subtitle: "Local Messenger Media Container • Manual Opt-In Only",
                            path: grp.path,
                            sizeBytes: bytes,
                            lastAccessedDate: latestDate,
                            daysSinceAccess: days,
                            safety: .manualOptIn,
                            isSelected: false,
                            duplicateGroupHash: nil
                        )
                    )
                }
            }
        }

        return items
    }

    // MARK: - 1A. Orphaned Leftover Folders of Uninstalled Mac Apps

    static func scanOrphanedAppLeftovers(homeDir: URL) -> [ReclaimableItem] {
        let fm = FileManager.default
        var installedIDs: Set<String> = []
        var installedNames: Set<String> = []

        let appRoots = [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications", isDirectory: true),
            homeDir.appendingPathComponent("Applications", isDirectory: true)
        ]
        for root in appRoots {
            guard let list = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { continue }
            for u in list where u.pathExtension.lowercased() == "app" {
                let baseName = u.deletingPathExtension().lastPathComponent.lowercased()
                    .replacingOccurrences(of: " ", with: "")
                installedNames.insert(baseName)
                if let b = Bundle(url: u), let bid = b.bundleIdentifier?.lowercased() {
                    installedIDs.insert(bid)
                    let parts = bid.split(separator: ".").map(String.init)
                    if let last = parts.last, last.count >= 4 {
                        installedNames.insert(last)
                    }
                }
            }
        }

        // Always protect Apple, CLI runtimes, browsers, developer toolchains & our own Mac Suite
        let protectedTokens = [
            "apple", "icloud", "safari", "webkit", "google", "chrome", "firefox", "mozilla", "brave", "arc",
            "microsoft", "adobe", "jetbrains", "code", "cursor", "windsurf", "claude", "openai", "ollama",
            "docker", "homebrew", "steam", "epic", "discord", "slack", "zoom", "telegram", "whatsapp",
            "macguardian", "diskslim", "dictatebar", "shrinkdrop", "vaultscan", "taxsnap", "clipbrain", "subguard",
            "knowledge", "cloudkit", "crashreporter", "addressbook", "callhistory", "dock", "finder", "spotlight", "syncservices"
        ]

        var leftovers: [ReclaimableItem] = []
        let candidateRoots: [(URL, String)] = [
            (homeDir.appendingPathComponent("Library/Saved Application State", isDirectory: true), "Saved Window State"),
            (homeDir.appendingPathComponent("Library/Application Support", isDirectory: true), "Application Support")
        ]

        for (dirRoot, kindLabel) in candidateRoots {
            guard let children = try? fm.contentsOfDirectory(at: dirRoot, includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey], options: [.skipsHiddenFiles]) else { continue }
            for child in children {
                let rawName = child.lastPathComponent
                let low = rawName.lowercased()
                let stripped = low
                    .replacingOccurrences(of: ".savedstate", with: "")
                    .replacingOccurrences(of: " ", with: "")
                if protectedTokens.contains(where: { low.contains($0) }) { continue }
                if installedIDs.contains(stripped) || installedNames.contains(stripped) { continue }
                if installedNames.contains(where: { $0.count >= 4 && (stripped.contains($0) || $0.contains(stripped)) }) { continue }
                if installedIDs.contains(where: { stripped.hasPrefix($0) || $0.hasPrefix(stripped) }) { continue }

                let (bytes, latestDate) = directorySizeAndLatestDate(at: child, maxFiles: 6_000)
                let minThreshold: Int64 = kindLabel == "Saved Window State" ? (2 * 1024 * 1024) : (12 * 1024 * 1024)
                let days = daysBetween(latestDate, and: Date())
                guard bytes >= minThreshold, days >= 21 else { continue }

                leftovers.append(
                    ReclaimableItem(
                        id: "leftover|\(child.path)",
                        category: .everydayMac,
                        title: "App-Rest: \(rawName)",
                        subtitle: "Verwaister \(kindLabel)-Ordner (\(days)T inaktiv • App nicht in /Applications)",
                        path: child.path,
                        sizeBytes: bytes,
                        lastAccessedDate: latestDate,
                        daysSinceAccess: days,
                        safety: .manualOptIn,
                        isSelected: false,
                        duplicateGroupHash: nil
                    )
                )
            }
        }
        return leftovers
    }

    // MARK: - 1B. Cookie-, Tracking- & Browser-Website-Data Caches (Safe Caches Auto-Selected, Active Login Cookies Protected!)

    static func scanCookiesAndBrowserBloat(homeDir: URL) -> [ReclaimableItem] {
        var items: [ReclaimableItem] = []
        let fm = FileManager.default

        // A. Safe HTTP, ServiceWorker, GPUShader & WebKit WebsiteData Caches (Safe to clear without losing active logins!)
        let safeBrowserCacheTargets: [(String, String, String)] = [
            ("Library/Caches/Google/Chrome", "Google Chrome HTTP & Media Cache", "Safe browser cache • Keeps logins & passwords intact"),
            ("Library/Application Support/Google/Chrome/Default/Service Worker/CacheStorage", "Chrome ServiceWorker Offline Bloat", "Background web-app cache • Safe to clear"),
            ("Library/Application Support/Google/Chrome/Default/GPUCache", "Chrome WebGPU & Shader Cache", "Graphics shader cache • Rebuilds automatically"),
            ("Library/Caches/BraveSoftware/Brave-Browser", "Brave Browser HTTP & Media Cache", "Safe browser cache • Keeps logins intact"),
            ("Library/Application Support/BraveSoftware/Brave-Browser/Default/Service Worker/CacheStorage", "Brave ServiceWorker CacheStorage", "Background web-app cache • Safe to clear"),
            ("Library/Caches/company.thebrowser.Browser", "Arc Browser HTTP & Media Cache", "Safe browser cache • Keeps Spaces & logins intact"),
            ("Library/Application Support/Arc/User Data/Default/Service Worker/CacheStorage", "Arc ServiceWorker Offline Bloat", "Background web-app cache • Safe to clear"),
            ("Library/Caches/Firefox", "Mozilla Firefox HTTP & Media Cache", "Safe browser cache • Keeps logins intact"),
            ("Library/Caches/com.microsoft.edgemac", "Microsoft Edge HTTP & Media Cache", "Safe browser cache • Keeps logins intact"),
            ("Library/Caches/com.operasoftware.Opera", "Opera HTTP & Media Cache", "Safe browser cache • Keeps logins intact"),
            ("Library/WebKit/WebsiteData", "WebKit & Embedded Browser WebsiteData", "Cached WebKit storage & trackers • Safe to clear"),
        ]

        for (rel, title, subtitle) in safeBrowserCacheTargets {
            let target = homeDir.appendingPathComponent(rel)
            guard fm.fileExists(atPath: target.path) else { continue }
            let (bytes, latestDate) = directorySizeAndLatestDate(at: target, maxFiles: 18_000)
            guard bytes >= 512 * 1024 else { continue } // >= 512 KB
            let days = daysBetween(latestDate, and: Date())
            items.append(
                ReclaimableItem(
                    id: "browser_cache|\(target.path)",
                    category: .cookiesAndBrowser,
                    title: title,
                    subtitle: subtitle,
                    path: target.path,
                    sizeBytes: bytes,
                    lastAccessedDate: latestDate,
                    daysSinceAccess: days,
                    safety: .safeCache,
                    isSelected: true,
                    duplicateGroupHash: nil
                )
            )
        }

        // B. Cookie Databases & `.binarycookies` Stores — STRICTLY `Manual Opt-In` (`isSelected: false`) so active browser sessions stay logged in!
        let cookiesDir = homeDir.appendingPathComponent("Library/Cookies", isDirectory: true)
        if let cookieFiles = try? fm.contentsOfDirectory(
            at: cookiesDir,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) {
            for cf in cookieFiles where cf.pathExtension.lowercased() == "binarycookies" || cf.lastPathComponent.lowercased().contains("cookies") {
                // Skip protected core Apple iCloud/Account cookies
                let lower = cf.lastPathComponent.lowercased()
                if lower.contains("apple.account") || lower.contains("icloud") || lower.contains("appleid") { continue }
                guard let vals = try? cf.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]),
                      vals.isRegularFile == true else { continue }
                let sz = Int64(vals.fileSize ?? 0)
                guard sz >= 16 * 1024 else { continue } // >= 16 KB cookie jar
                let days = daysBetween(vals.contentModificationDate, and: Date())
                items.append(
                    ReclaimableItem(
                        id: "cookie_bin|\(cf.path)",
                        category: .cookiesAndBrowser,
                        title: "Cookie Store: \(cf.lastPathComponent)",
                        subtitle: "App/Web Cookie Database • Manual Opt-In (clearing logs out sessions)",
                        path: cf.path,
                        sizeBytes: sz,
                        lastAccessedDate: vals.contentModificationDate,
                        daysSinceAccess: days,
                        safety: .manualOptIn,
                        isSelected: false,
                        duplicateGroupHash: nil
                    )
                )
            }
        }

        let browserCookieDatabases: [(String, String)] = [
            ("Library/Application Support/Google/Chrome/Default/Cookies", "Google Chrome Cookie & Tracker DB"),
            ("Library/Application Support/BraveSoftware/Brave-Browser/Default/Cookies", "Brave Browser Cookie & Tracker DB"),
            ("Library/Application Support/Arc/User Data/Default/Cookies", "Arc Browser Cookie & Tracker DB"),
            ("Library/Application Support/Microsoft Edge/Default/Cookies", "Microsoft Edge Cookie & Tracker DB"),
        ]
        for (rel, title) in browserCookieDatabases {
            let dbURL = homeDir.appendingPathComponent(rel)
            guard fm.fileExists(atPath: dbURL.path),
                  let vals = try? dbURL.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]),
                  vals.isRegularFile == true else { continue }
            let sz = Int64(vals.fileSize ?? 0)
            guard sz >= 32 * 1024 else { continue }
            let days = daysBetween(vals.contentModificationDate, and: Date())
            items.append(
                ReclaimableItem(
                    id: "cookie_db|\(dbURL.path)",
                    category: .cookiesAndBrowser,
                    title: title,
                    subtitle: "Browser Login & Tracking Cookies • Manual Opt-In Only (keeps active logins safe)",
                    path: dbURL.path,
                    sizeBytes: sz,
                    lastAccessedDate: vals.contentModificationDate,
                    daysSinceAccess: days,
                    safety: .manualOptIn,
                    isSelected: false,
                    duplicateGroupHash: nil
                )
            )
        }

        return items
    }

    // MARK: - 2. Local AI & LLM Model Bloat (Ollama, HuggingFace, LM Studio, MLX, Whisper/PyTorch)

    static func scanAIModelBloat(homeDir: URL, minOllamaManifestBytes: Int64 = 50 * 1024 * 1024) -> [ReclaimableItem] {
        var items: [ReclaimableItem] = []
        let fm = FileManager.default

        // A. Ollama Manifests + Orphaned Blobs (`~/.ollama/models`) — P0 Fix: Accurate Exclusive Blob Size & Atomic Trash!
        let ollamaModels = homeDir.appendingPathComponent(".ollama/models", isDirectory: true)
        let manifestsRoot = ollamaModels.appendingPathComponent("manifests", isDirectory: true)
        let blobsRoot = ollamaModels.appendingPathComponent("blobs", isDirectory: true)
        var referencedBlobNames: Set<String> = []
        var blobReferenceCounts: [String: Int] = [:]
        var parsedManifests: [(url: URL, label: String, modDate: Date?, blobNames: [String])] = []

        if fm.fileExists(atPath: manifestsRoot.path),
           let enumerator = fm.enumerator(at: manifestsRoot, includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey], options: [.skipsHiddenFiles]) {
            for case let fileURL as URL in enumerator {
                guard let vals = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .contentModificationDateKey]),
                      vals.isRegularFile == true,
                      let raw = try? Data(contentsOf: fileURL),
                      let json = try? JSONSerialization.jsonObject(with: raw) as? [String: Any] else { continue }

                let comps = fileURL.pathComponents
                let modelLabel: String = comps.count >= 2
                    ? "\(comps[comps.count - 2]):\(comps[comps.count - 1])"
                    : fileURL.lastPathComponent

                var digests: [String] = []
                if let cfg = json["config"] as? [String: Any], let d = cfg["digest"] as? String {
                    digests.append(d)
                }
                if let layers = json["layers"] as? [[String: Any]] {
                    for l in layers {
                        if let d = l["digest"] as? String { digests.append(d) }
                    }
                }
                let uniqueBlobNames = Array(Set(digests.map { $0.replacingOccurrences(of: ":", with: "-") }))
                for bName in uniqueBlobNames {
                    referencedBlobNames.insert(bName)
                    blobReferenceCounts[bName, default: 0] += 1
                }
                parsedManifests.append((fileURL, modelLabel, vals.contentModificationDate, uniqueBlobNames))
            }
        }

        for entry in parsedManifests {
            var totalModelBytes: Int64 = 0
            var exclusiveBytes: Int64 = 0
            var exclusiveBlobPaths: [String] = []
            for bName in entry.blobNames {
                let bf = blobsRoot.appendingPathComponent(bName)
                if let bsz = (try? bf.resourceValues(forKeys: [.fileSizeKey]))?.fileSize {
                    totalModelBytes += Int64(bsz)
                    if (blobReferenceCounts[bName] ?? 0) <= 1 {
                        exclusiveBytes += Int64(bsz)
                        exclusiveBlobPaths.append(bf.path)
                    }
                }
            }
            let days = daysBetween(entry.modDate, and: Date())
            let displayBytes = max(exclusiveBytes, totalModelBytes)
            if displayBytes >= minOllamaManifestBytes {
                let manifestFileBytes = Int64((try? entry.url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 1024)
                items.append(
                    ReclaimableItem(
                        id: "ollama_manifest|\(entry.url.path)",
                        category: .aiModels,
                        title: "Ollama Model: \(entry.label)",
                        subtitle: "Lokales LLM (\(days)T alt) • Entfernt Manifest + \(exclusiveBlobPaths.count) exklusive Gewicht-Layer",
                        path: entry.url.path,
                        sizeBytes: max(manifestFileBytes, exclusiveBytes > 0 ? exclusiveBytes : totalModelBytes),
                        lastAccessedDate: entry.modDate,
                        daysSinceAccess: days,
                        safety: .manualOptIn,
                        isSelected: false,
                        duplicateGroupHash: nil,
                        associatedPaths: exclusiveBlobPaths
                    )
                )
            }
        }

        // Orphaned Ollama Blobs (unreferenced by ANY manifest — 100% dead disk weight!)
        if let blobFiles = try? fm.contentsOfDirectory(at: blobsRoot, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey], options: [.skipsHiddenFiles]) {
            for blob in blobFiles {
                guard !referencedBlobNames.contains(blob.lastPathComponent) else { continue }
                guard let vals = try? blob.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]),
                      vals.isRegularFile == true else { continue }
                let sz = Int64(vals.fileSize ?? 0)
                guard sz >= 5 * 1024 * 1024 else { continue }
                let days = daysBetween(vals.contentModificationDate, and: Date())
                items.append(
                    ReclaimableItem(
                        id: "ollama_orphan|\(blob.path)",
                        category: .aiModels,
                        title: "Orphaned Ollama Layer (\(blob.lastPathComponent.prefix(19))…)",
                        subtitle: "Unreferenced dead LLM weight blob • Safe to trash",
                        path: blob.path,
                        sizeBytes: sz,
                        lastAccessedDate: vals.contentModificationDate,
                        daysSinceAccess: days,
                        safety: .safeCache,
                        isSelected: true,
                        duplicateGroupHash: nil
                    )
                )
            }
        }

        // B. HuggingFace Hub Models (`~/.cache/huggingface/hub/models--*`)
        let hfHub = homeDir.appendingPathComponent(".cache/huggingface/hub", isDirectory: true)
        if let hfDirs = try? fm.contentsOfDirectory(at: hfHub, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
            for dir in hfDirs where dir.lastPathComponent.hasPrefix("models--") || dir.lastPathComponent.hasPrefix("datasets--") {
                let (bytes, latestDate) = directorySizeAndLatestDate(at: dir, maxFiles: 10_000)
                guard bytes >= 10 * 1024 * 1024 else { continue }
                let days = daysBetween(latestDate, and: Date())
                let cleanLabel = dir.lastPathComponent
                    .replacingOccurrences(of: "models--", with: "")
                    .replacingOccurrences(of: "datasets--", with: "dataset: ")
                    .replacingOccurrences(of: "--", with: "/")
                items.append(
                    ReclaimableItem(
                        id: "hf|\(dir.path)",
                        category: .aiModels,
                        title: "HuggingFace: \(cleanLabel)",
                        subtitle: "Cached HF Hub weights • Last modified \(days)d ago",
                        path: dir.path,
                        sizeBytes: bytes,
                        lastAccessedDate: latestDate,
                        daysSinceAccess: days,
                        safety: days >= 21 ? .safeCache : .reviewUnused,
                        isSelected: days >= 21,
                        duplicateGroupHash: nil
                    )
                )
            }
        }

        // C. LM Studio, Whisper, PyTorch & MLX Caches
        let extraAICaches: [(String, String, SafetyConfidence)] = [
            (".cache/lm-studio/models", "LM Studio Cached Models", .manualOptIn),
            (".lmstudio/models", "LM Studio Local Models", .manualOptIn),
            (".cache/torch", "PyTorch Hub & Weights Cache", .safeCache),
            (".cache/whisper", "OpenAI Whisper Local Audio Models", .reviewUnused),
            (".cache/mlx", "Apple MLX Model Cache", .reviewUnused),
        ]
        for (rel, label, safety) in extraAICaches {
            let url = homeDir.appendingPathComponent(rel, isDirectory: true)
            guard fm.fileExists(atPath: url.path) else { continue }
            let (bytes, latestDate) = directorySizeAndLatestDate(at: url, maxFiles: 12_000)
            guard bytes >= 10 * 1024 * 1024 else { continue }
            let days = daysBetween(latestDate, and: Date())
            items.append(
                ReclaimableItem(
                    id: "ai_extra|\(url.path)",
                    category: .aiModels,
                    title: label,
                    subtitle: "~/\(rel) • Last touched \(days)d ago",
                    path: url.path,
                    sizeBytes: bytes,
                    lastAccessedDate: latestDate,
                    daysSinceAccess: days,
                    safety: safety,
                    isSelected: safety == .safeCache,
                    duplicateGroupHash: nil
                )
            )
        }

        return items
    }

    // MARK: - 3. Developer & Build Bloat (Per-Project Xcode DerivedData, SwiftPM, Homebrew, npm/uv/pip, Stale node_modules)

    static func scanDeveloperBloat(
        homeDir: URL,
        staleNodeModulesDays: Int,
        minDerivedDataBytes: Int64 = 2 * 1024 * 1024
    ) -> [ReclaimableItem] {
        var items: [ReclaimableItem] = []
        let fm = FileManager.default

        if let derivedDataItem = scanXcodeDerivedDataItem(homeDir: homeDir, minTotalBytes: minDerivedDataBytes) {
            items.append(derivedDataItem)
        }

        let knownDevDirs: [(String, String, Bool)] = [
            ("Library/Developer/Xcode/Archives", "Xcode Old App Archives (.xcarchive)", false),
            ("Library/Developer/Xcode/iOS DeviceSupport", "Xcode Old iOS Device Symbols", false),
            ("Library/Developer/CoreSimulator/Caches", "Xcode iOS Simulator Caches", true),
            ("Library/Developer/CoreSimulator/Devices", "Xcode iOS Simulator Virtual Devices", false),
            ("Library/Containers/com.docker.docker/Data/vms", "Docker Desktop Linux VM Disk Image", false),
            ("Library/Caches/Homebrew", "Homebrew Downloaded Packages Cache", true),
            ("Library/Caches/org.swift.swiftpm", "Swift Package Manager Cache", true),
            ("Library/Caches/pip", "Python pip Download Cache", true),
            ("Library/Caches/uv", "Astral uv Python Package Cache", true),
            (".npm/_cacache", "Node.js npm Tarball Cache", true),
            (".pnpm-store", "pnpm Content-Addressable Cache", false),
            (".cargo/registry/cache", "Rust Cargo Crate Cache", true),
            ("Library/Caches/ms-playwright", "Playwright Headless Browser Binaries", false),
        ]

        for (rel, title, autoSelect) in knownDevDirs {
            let dir = homeDir.appendingPathComponent(rel, isDirectory: true)
            guard fm.fileExists(atPath: dir.path) else { continue }
            let (bytes, latestDate) = directorySizeAndLatestDate(at: dir, maxFiles: 25_000)
            guard bytes >= 8 * 1024 * 1024 else { continue }
            let days = daysBetween(latestDate, and: Date())
            items.append(
                ReclaimableItem(
                    id: "dev|\(dir.path)",
                    category: .devCaches,
                    title: title,
                    subtitle: "~/\(rel) • Rebuilds automatically when needed",
                    path: dir.path,
                    sizeBytes: bytes,
                    lastAccessedDate: latestDate,
                    daysSinceAccess: days,
                    safety: autoSelect ? .safeCache : .reviewUnused,
                    isSelected: autoSelect,
                    duplicateGroupHash: nil
                )
            )
        }

        // Scan common project directories (up to depth 3) for stale `node_modules` untouched >= staleNodeModulesDays
        let projectRoots = ["Projects", "Developer", "Code", "Sites", "Documents", "Desktop"]
        for rootName in projectRoots {
            let rootURL = homeDir.appendingPathComponent(rootName, isDirectory: true)
            guard fm.fileExists(atPath: rootURL.path) else { continue }
            findStaleNodeModules(in: rootURL, currentDepth: 0, maxDepth: 3, staleDays: staleNodeModulesDays, results: &items)
        }

        return items
    }

    /// Scans `~/Library/Developer/Xcode/DerivedData` down to individual `<ProjectName>-<Hash>` targets
    /// so developers can inspect and uncheck active workspace builds (`< 18h` untouched by default)
    /// while safely moving stale project build folders and module caches to macOS Trash.
    static func scanXcodeDerivedDataItem(
        homeDir: URL,
        minTotalBytes: Int64 = 2 * 1024 * 1024,
        activeBuildProtectionWindowHours: Double = 18.0,
        now: Date = Date()
    ) -> ReclaimableItem? {
        let fm = FileManager.default
        let derivedRoot = homeDir.appendingPathComponent("Library/Developer/Xcode/DerivedData", isDirectory: true)
        guard fm.fileExists(atPath: derivedRoot.path) else { return nil }

        guard let children = try? fm.contentsOfDirectory(
            at: derivedRoot,
            includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }

        var subItems: [ReclaimableSubItem] = []
        var latestOverall: Date? = nil
        var totalSubBytes: Int64 = 0

        for child in children {
            let folderName = child.lastPathComponent
            if folderName == ".DS_Store" { continue }
            let (bytes, latestChildDate) = directorySizeAndLatestDate(at: child, maxFiles: 18_000)
            guard bytes >= 64 * 1024 else { continue }

            totalSubBytes += bytes
            if let m = latestChildDate {
                if latestOverall == nil || m > latestOverall! { latestOverall = m }
            }

            let days = daysBetween(latestChildDate, and: now)
            let hoursSinceTouch: Double = {
                guard let m = latestChildDate else { return 9999.0 }
                return max(0.0, now.timeIntervalSince(m) / 3_600.0)
            }()

            let (cleanTitle, detailSubtitle, isSharedCache) = describeDerivedDataTarget(
                at: child,
                folderName: folderName,
                homePath: homeDir.path,
                daysOld: days,
                hoursOld: hoursSinceTouch
            )

            // Active workspace builds touched within the protection window stay unchecked by default
            // so Xcode keeps warm incremental build & indexing caches for today's project!
            let isRecentWorkspaceBuild = (!isSharedCache && hoursSinceTouch < activeBuildProtectionWindowHours)
            let defaultSelected = !isRecentWorkspaceBuild

            subItems.append(
                ReclaimableSubItem(
                    id: "derived_sub|\(child.path)",
                    title: cleanTitle,
                    subtitle: detailSubtitle,
                    path: child.path,
                    sizeBytes: bytes,
                    lastAccessedDate: latestChildDate,
                    daysSinceAccess: days,
                    isActiveRecentBuild: isRecentWorkspaceBuild,
                    isSelected: defaultSelected
                )
            )
        }

        if subItems.isEmpty {
            let (fallbackBytes, fallbackDate) = directorySizeAndLatestDate(at: derivedRoot, maxFiles: 25_000)
            guard fallbackBytes >= minTotalBytes else { return nil }
            let days = daysBetween(fallbackDate, and: now)
            return ReclaimableItem(
                id: "dev|\(derivedRoot.path)",
                category: .devCaches,
                title: "Xcode DerivedData (Build Artifacts)",
                subtitle: "~/Library/Developer/Xcode/DerivedData • Rebuilds automatically when needed",
                path: derivedRoot.path,
                sizeBytes: fallbackBytes,
                lastAccessedDate: fallbackDate,
                daysSinceAccess: days,
                safety: .safeCache,
                isSelected: true,
                duplicateGroupHash: nil
            )
        }

        guard totalSubBytes >= minTotalBytes else { return nil }
        subItems.sort { $0.sizeBytes > $1.sizeBytes }

        let activeProtectedCount = subItems.filter(\.isActiveRecentBuild).count
        let selectedDefaultCount = subItems.filter(\.isSelected).count
        let overallDays = daysBetween(latestOverall, and: now)

        let subSummary: String
        if activeProtectedCount > 0 {
            subSummary = "~/Library/Developer/Xcode/DerivedData • \(selectedDefaultCount)/\(subItems.count) targets selected (\(activeProtectedCount) active <18h kept warm)"
        } else {
            subSummary = "~/Library/Developer/Xcode/DerivedData • \(subItems.count) Xcode targets (expand to select per project)"
        }

        return ReclaimableItem(
            id: "dev|\(derivedRoot.path)",
            category: .devCaches,
            title: "Xcode DerivedData (\(subItems.count) Targets)",
            subtitle: subSummary,
            path: derivedRoot.path,
            sizeBytes: totalSubBytes,
            lastAccessedDate: latestOverall,
            daysSinceAccess: overallDays,
            safety: .safeCache,
            isSelected: selectedDefaultCount > 0,
            duplicateGroupHash: nil,
            associatedPaths: [],
            subItems: subItems
        )
    }

    private static func describeDerivedDataTarget(
        at childURL: URL,
        folderName: String,
        homePath: String,
        daysOld: Int,
        hoursOld: Double
    ) -> (title: String, subtitle: String, isSharedCache: Bool) {
        let lower = folderName.lowercased()
        if lower == "modulecache.noindex" || lower == "modulecache" {
            return ("Swift & Clang ModuleCache", "\(folderName) • Shared compiler module cache (\(daysOld)d)", true)
        }
        if lower == "sdkstatcaches.noindex" || lower.hasPrefix("sdkstatcaches") {
            return ("Xcode SDK Stat Caches", "\(folderName) • SDK stat cache (\(daysOld)d)", true)
        }
        if lower == "symbolcache.noindex" || lower == "symbolcache" {
            return ("Xcode Symbol Cache", "\(folderName) • Debug symbol index (\(daysOld)d)", true)
        }

        // Parse `<ProjectName>-<28charHash>` if present
        var parsedProject = folderName
        if let dashRange = folderName.range(of: "-", options: .backwards) {
            let prefix = String(folderName[..<dashRange.lowerBound])
            let suffix = String(folderName[dashRange.upperBound...])
            let isXcodeHash = suffix.count >= 12 && suffix.count <= 36 && suffix.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
            if !prefix.isEmpty && isXcodeHash {
                parsedProject = prefix
            }
        }

        // Read optional `info.plist` / `Info.plist` for `WorkspacePath`
        var workspaceHint: String? = nil
        for plistName in ["info.plist", "Info.plist"] {
            let plistURL = childURL.appendingPathComponent(plistName)
            if let raw = try? Data(contentsOf: plistURL),
               let plist = try? PropertyListSerialization.propertyList(from: raw, options: [], format: nil) as? [String: Any],
               let wsPath = plist["WorkspacePath"] as? String,
               !wsPath.isEmpty {
                let prettyWS = wsPath.hasPrefix(homePath)
                    ? "~" + String(wsPath.dropFirst(homePath.count))
                    : wsPath
                workspaceHint = prettyWS
                break
            }
        }

        let ageBadge = hoursOld < 18.0
            ? String(format: "Active %.0fh ago (index kept warm)", max(1.0, hoursOld))
            : (daysOld == 0 ? "Modified <24h ago" : "Untouched \(daysOld)d")

        if let workspaceHint {
            return (parsedProject, "\(folderName) • \(ageBadge) • \(workspaceHint)", false)
        }
        return (parsedProject, "~/Library/Developer/Xcode/DerivedData/\(folderName) • \(ageBadge)", false)
    }

    private static func findStaleNodeModules(
        in dir: URL,
        currentDepth: Int,
        maxDepth: Int,
        staleDays: Int,
        results: inout [ReclaimableItem]
    ) {
        guard currentDepth <= maxDepth else { return }
        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey], options: [.skipsHiddenFiles]) else {
            return
        }
        for child in children {
            guard (try? child.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { continue }
            let name = child.lastPathComponent
            if name == ".git" || name == ".venv" || name == "venv" { continue }
            if name == "node_modules" {
                let modDate = (try? child.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                let days = daysBetween(modDate, and: Date())
                if days >= staleDays {
                    let (bytes, _) = directorySizeAndLatestDate(at: child, maxFiles: 30_000)
                    if bytes >= 15 * 1024 * 1024 {
                        let projectName = dir.lastPathComponent
                        results.append(
                            ReclaimableItem(
                                id: "nodemod|\(child.path)",
                                category: .devCaches,
                                title: "node_modules (\(projectName))",
                                subtitle: "Inactive for \(days)d • Restore anytime via npm/pnpm install",
                                path: child.path,
                                sizeBytes: bytes,
                                lastAccessedDate: modDate,
                                daysSinceAccess: days,
                                safety: .reviewUnused,
                                isSelected: days >= 45,
                                duplicateGroupHash: nil
                            )
                        )
                    }
                }
                continue // Never recurse inside node_modules
            }
            findStaleNodeModules(in: child, currentDepth: currentDepth + 1, maxDepth: maxDepth, staleDays: staleDays, results: &results)
        }
    }

    // MARK: - 4. Two-Stage Streaming SHA-256 Large Duplicate Finder (Original Always Protected!)

    static func scanLargeDuplicates(homeDir: URL, minSizeBytes: Int64) -> [ReclaimableItem] {
        let fm = FileManager.default
        let roots = ["Downloads", "Desktop", "Documents", "Movies"]
        var bySize: [Int64: [URL]] = [:]

        for r in roots {
            let rootURL = homeDir.appendingPathComponent(r, isDirectory: true)
            guard fm.fileExists(atPath: rootURL.path),
                  let enumerator = fm.enumerator(
                      at: rootURL,
                      includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .creationDateKey, .contentModificationDateKey],
                      options: [.skipsHiddenFiles, .skipsPackageDescendants]
                  ) else { continue }

            var scannedInRoot = 0
            for case let fileURL as URL in enumerator {
                if fileURL.pathComponents.contains("node_modules") || fileURL.pathComponents.contains(".git") {
                    enumerator.skipDescendants()
                    continue
                }
                scannedInRoot += 1
                if scannedInRoot > 8_000 { break }
                guard let vals = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
                      vals.isRegularFile == true,
                      vals.isSymbolicLink != true else { continue }
                let sz = Int64(vals.fileSize ?? 0)
                guard sz >= minSizeBytes else { continue }
                bySize[sz, default: []].append(fileURL)
            }
        }

        var duplicateItems: [ReclaimableItem] = []

        for (fileSize, sameSizeURLs) in bySize where sameSizeURLs.count >= 2 {
            // Stage 1: Fast 64 KB head+tail pre-hash so non-matching same-size files skip full read
            var byQuickHash: [String: [URL]] = [:]
            for url in sameSizeURLs {
                if let qh = quickHeadTailHash(of: url, fileSize: fileSize) {
                    byQuickHash[qh, default: []].append(url)
                }
            }

            // Stage 2: Full streaming SHA-256 verification on quick-hash collisions
            for (_, candidates) in byQuickHash where candidates.count >= 2 {
                var byFullHash: [String: [URL]] = [:]
                for url in candidates {
                    if let fh = fullStreamingSHA256(of: url) {
                        byFullHash[fh, default: []].append(url)
                    }
                }

                for (shaHex, confirmedGroup) in byFullHash where confirmedGroup.count >= 2 {
                    // Sort oldest creation/modification first -> index 0 is the PROTECTED ORIGINAL!
                    let sorted = confirmedGroup.sorted { a, b in
                        let da = ((try? a.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date.distantPast)
                        let db = ((try? b.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date.distantPast)
                        if da != db { return da < db }
                        return a.path.count < b.path.count
                    }
                    let protectedOriginal = sorted[0]
                    for dup in sorted.dropFirst() {
                        let mod = (try? dup.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                        let days = daysBetween(mod, and: Date())
                        duplicateItems.append(
                            ReclaimableItem(
                                id: "dup|\(dup.path)",
                                category: .duplicates,
                                title: dup.lastPathComponent,
                                subtitle: "Exact SHA-256 duplicate (Original kept at ~/…/\(protectedOriginal.deletingLastPathComponent().lastPathComponent)/\(protectedOriginal.lastPathComponent))",
                                path: dup.path,
                                sizeBytes: fileSize,
                                lastAccessedDate: mod,
                                daysSinceAccess: days,
                                safety: .reviewUnused,
                                isSelected: true,
                                duplicateGroupHash: String(shaHex.prefix(16))
                            )
                        )
                    }
                }
            }
        }

        return duplicateItems
    }

    // MARK: - Helpers

    private static func quickHeadTailHash(of url: URL, fileSize: Int64) -> String? {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? fh.close() }
        var hasher = SHA256()
        let chunk = 32 * 1024
        if let head = try? fh.read(upToCount: chunk) {
            hasher.update(data: head)
        }
        if fileSize > Int64(chunk * 2) {
            try? fh.seek(toOffset: UInt64(fileSize - Int64(chunk)))
            if let tail = try? fh.read(upToCount: chunk) {
                hasher.update(data: tail)
            }
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    static func fullStreamingSHA256(of url: URL) -> String? {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? fh.close() }
        var hasher = SHA256()
        while true {
            let data = (try? fh.read(upToCount: 512 * 1024)) ?? Data()
            if data.isEmpty { break }
            hasher.update(data: data)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private static func directorySizeAndLatestDate(at dirURL: URL, maxFiles: Int) -> (Int64, Date?) {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: dirURL.path, isDirectory: &isDir) else { return (0, nil) }
        if !isDir.boolValue {
            let vals = try? dirURL.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileSizeKey, .contentModificationDateKey])
            let sz = Int64(max(vals?.fileSize ?? 0, vals?.totalFileAllocatedSize ?? 0))
            return (sz, vals?.contentModificationDate)
        }

        guard let enumerator = fm.enumerator(
            at: dirURL,
            includingPropertiesForKeys: [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileSizeKey, .contentModificationDateKey],
            options: []
        ) else {
            return (0, nil)
        }

        var total: Int64 = 0
        var latest: Date? = nil
        var count = 0
        for case let fileURL as URL in enumerator {
            count += 1
            if count > maxFiles { break }
            guard let vals = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileSizeKey, .contentModificationDateKey]),
                  vals.isRegularFile == true else { continue }
            total += Int64(max(vals.fileSize ?? 0, vals.totalFileAllocatedSize ?? 0))
            if let m = vals.contentModificationDate {
                if latest == nil || m > latest! { latest = m }
            }
        }
        return (total, latest)
    }

    private static func daysBetween(_ past: Date?, and now: Date) -> Int {
        guard let past else { return 0 }
        let sec = max(0, now.timeIntervalSince(past))
        return Int(sec / 86_400)
    }

    private static func friendlyCacheTitle(for folderName: String) -> String {
        let parts = folderName.split(separator: ".").map(String.init)
        if parts.count >= 3, (parts[0] == "com" || parts[0] == "org" || parts[0] == "io" || parts[0] == "net") {
            let appPart = parts.dropFirst(2).joined(separator: " ")
            return "\(appPart.capitalized) Cache"
        }
        return "\(folderName) Cache"
    }

    // MARK: - 5. Interactive Visual Space Lens Analyzer (DaisyDisk-Style Folder Drill-Down)

    static func scanSpaceLensChildren(at rootURL: URL, maxFilesPerChild: Int = 10_000) -> [SpaceLensNode] {
        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(
            at: rootURL,
            includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .totalFileAllocatedSizeKey],
            options: [.skipsPackageDescendants]
        ) else {
            return []
        }

        var rawNodes: [(name: String, path: String, isDir: Bool, bytes: Int64)] = []
        for child in children {
            let name = child.lastPathComponent
            if name == ".DS_Store" || name == ".Trash" { continue }
            guard let vals = try? child.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .totalFileAllocatedSizeKey]),
                  vals.isSymbolicLink != true else { continue }
            let isDir = (vals.isDirectory == true)
            let bytes: Int64
            if isDir {
                bytes = directorySizeAndLatestDate(at: child, maxFiles: maxFilesPerChild).0
            } else {
                bytes = Int64(max(vals.fileSize ?? 0, vals.totalFileAllocatedSize ?? 0))
            }
            guard bytes >= 256 * 1024 else { continue } // >= 256 KB
            rawNodes.append((name, child.path, isDir, bytes))
        }

        rawNodes.sort { $0.bytes > $1.bytes }
        let top = Array(rawNodes.prefix(40))
        let maxBytes = max(Int64(1), top.first?.bytes ?? 1)
        return top.map { entry in
            SpaceLensNode(
                name: entry.name,
                path: entry.path,
                isDirectory: entry.isDir,
                sizeBytes: entry.bytes,
                fractionOfParent: min(1.0, max(0.03, Double(entry.bytes) / Double(maxBytes)))
            )
        }
    }
}

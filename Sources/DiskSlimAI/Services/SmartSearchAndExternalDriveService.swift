import Darwin
import Foundation

// MARK: - 1. Intelligent Natural-Language & Token Search Engine (`SmartSearchEngine`)

/// Parses natural-language & structured queries in German & English (e.g. `"videos > 500mb"`,
/// `"dmg älter als 30 tage"`, `"ollama"`, `"cookie"`, `"pdf > 20mb"`, `"> 1gb"`) across scanned
/// bloat items, user directories (`~/Downloads`, `~/Desktop`, `~/Documents`, `~/Movies`), and
/// mounted external drives!
enum SmartSearchEngine {

    struct ParsedSmartQuery: Sendable {
        var minBytes: Int64? = nil
        var maxBytes: Int64? = nil
        var minDaysOld: Int? = nil
        var allowedExtensions: Set<String> = []
        var categoryFilter: CleanupCategory? = nil
        var textKeywords: [String] = []
    }

    private static let stopWords: Set<String> = [
        "älter", "als", "older", "than", "tage", "tag", "days", "day",
        "größer", "groesser", "kleiner", "over", "under", "larger", "bigger",
        "dateien", "files", "alle", "all", "in", "auf", "und", "and", "unused", "inaktiv"
    ]

    static func parseQuery(_ raw: String) -> ParsedSmartQuery {
        var q = ParsedSmartQuery()
        var working = raw.lowercased()
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: "größer als", with: ">")
            .replacingOccurrences(of: "groesser als", with: ">")
            .replacingOccurrences(of: "larger than", with: ">")
            .replacingOccurrences(of: "over ", with: "> ")
            .replacingOccurrences(of: "kleiner als", with: "<")
            .replacingOccurrences(of: "smaller than", with: "<")
            .replacingOccurrences(of: "älter als", with: "age>")
            .replacingOccurrences(of: "aelter als", with: "age>")
            .replacingOccurrences(of: "older than", with: "age>")

        // Regex 1: Size comparisons like `> 500mb`, `>=1.5gb`, `< 50 mb`, `>100m`
        if let sizeRegex = try? NSRegularExpression(pattern: "(>=|<=|>|<)\\s*([0-9]+(?:\\.[0-9]+)?)\\s*(kb|mb|gb|tb|m|g)\\b") {
            let ns = working as NSString
            let matches = sizeRegex.matches(in: working, range: NSRange(location: 0, length: ns.length))
            for m in matches.reversed() {
                let op = ns.substring(with: m.range(at: 1))
                let num = Double(ns.substring(with: m.range(at: 2))) ?? 0
                let unit = ns.substring(with: m.range(at: 3))
                let mult: Double
                switch unit {
                case "kb": mult = 1024
                case "mb", "m": mult = 1024 * 1024
                case "gb", "g": mult = 1024 * 1024 * 1024
                case "tb": mult = 1024 * 1024 * 1024 * 1024
                default: mult = 1
                }
                let bytes = Int64(num * mult)
                if op.hasPrefix(">") {
                    q.minBytes = bytes
                } else {
                    q.maxBytes = bytes
                }
                working = (working as NSString).replacingCharacters(in: m.range, with: " ")
            }
        }

        // Regex 2: Age comparisons like `age> 30`, `> 30d`, `> 30 tage`, `> 14 days`
        if let ageRegex = try? NSRegularExpression(pattern: "(?:age>|>=|>)\\s*([0-9]+)\\s*(?:d|t|tage|tag|days|day)?\\b") {
            let ns = working as NSString
            let matches = ageRegex.matches(in: working, range: NSRange(location: 0, length: ns.length))
            for m in matches.reversed() {
                if let days = Int(ns.substring(with: m.range(at: 1))) {
                    q.minDaysOld = days
                }
                working = (working as NSString).replacingCharacters(in: m.range, with: " ")
            }
        }

        let tokens = working
            .components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-")).inverted)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !stopWords.contains($0) }

        for tok in tokens {
            switch tok {
            case "video", "videos", "film", "filme", "movies":
                q.allowedExtensions.formUnion(["mp4", "mov", "mkv", "avi", "webm", "m4v"])
            case "bild", "bilder", "foto", "fotos", "image", "images", "photos":
                q.allowedExtensions.formUnion(["jpg", "jpeg", "png", "heic", "webp", "tiff", "psd", "raw"])
            case "audio", "musik", "music":
                q.allowedExtensions.formUnion(["mp3", "wav", "flac", "m4a", "aac", "aiff"])
            case "installer", "installers", "dmg", "pkg":
                q.allowedExtensions.formUnion(["dmg", "pkg", "iso"])
            case "archiv", "archive", "archives", "zip":
                q.allowedExtensions.formUnion(["zip", "tar", "gz", "tgz", "7z", "rar", "xz"])
            case "pdf", "dokument", "dokumente", "docs", "documents":
                q.allowedExtensions.formUnion(["pdf", "docx", "xlsx", "pptx", "pages", "numbers", "key"])
            case "cookie", "cookies", "tracker", "browser":
                q.categoryFilter = .cookiesAndBrowser
            case "ki", "ai", "llm", "modelle", "models":
                q.categoryFilter = .aiModels
            case "duplikat", "duplikate", "duplicate", "duplicates":
                q.categoryFilter = .duplicates
            case "dev", "xcode", "build":
                q.categoryFilter = .devCaches
            default:
                if tok.hasPrefix(".") && tok.count >= 2 {
                    q.allowedExtensions.insert(String(tok.dropFirst()))
                } else {
                    q.textKeywords.append(tok)
                }
            }
        }

        return q
    }

    static func executeSearch(
        rawQuery: String,
        scannedBloatItems: [ReclaimableItem],
        homeDir: URL = FileManager.default.homeDirectoryForCurrentUser,
        externalVolumeURLs: [URL] = [],
        maxResults: Int = 250
    ) -> [SmartSearchResultItem] {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let parsed = parseQuery(trimmed)
        var seenPaths: Set<String> = []
        var matches: [SmartSearchResultItem] = []

        // 1. Match against already-scanned bloat items first (fast & carries exact safety badges)
        for item in scannedBloatItems {
            if let catFilter = parsed.categoryFilter, item.category != catFilter { continue }
            if let minB = parsed.minBytes, item.sizeBytes < minB { continue }
            if let maxB = parsed.maxBytes, item.sizeBytes > maxB { continue }
            if let minD = parsed.minDaysOld, item.daysSinceAccess < minD { continue }

            let ext = URL(fileURLWithPath: item.path).pathExtension.lowercased()
            if !parsed.allowedExtensions.isEmpty && !parsed.allowedExtensions.contains(ext) {
                continue
            }

            let haystack = "\(item.title) \(item.subtitle) \(item.path)".lowercased()
            if !parsed.textKeywords.allSatisfy({ haystack.contains($0) }) {
                continue
            }

            let stdPath = URL(fileURLWithPath: item.path).standardizedFileURL.path
            guard seenPaths.insert(stdPath).inserted else { continue }
            matches.append(
                SmartSearchResultItem(
                    id: "search_bloat|\(stdPath)",
                    title: item.title,
                    locationLabel: item.subtitle,
                    path: item.path,
                    sizeBytes: item.sizeBytes,
                    daysOld: item.daysSinceAccess,
                    kindBadge: item.category.rawValue.uppercased(),
                    safety: item.safety,
                    isSelected: false
                )
            )
        }

        // 2. If no specific bloat-only category filter restricts us (or user searches files across Mac & External Drives), walk user folders + mounted external volumes!
        if parsed.categoryFilter == nil {
            let fm = FileManager.default
            var searchRoots: [(URL, String)] = [
                (homeDir.appendingPathComponent("Downloads", isDirectory: true), "~/Downloads"),
                (homeDir.appendingPathComponent("Desktop", isDirectory: true), "~/Desktop"),
                (homeDir.appendingPathComponent("Documents", isDirectory: true), "~/Documents"),
                (homeDir.appendingPathComponent("Movies", isDirectory: true), "~/Movies"),
            ]
            for extVol in externalVolumeURLs {
                searchRoots.append((extVol, "💽 \(extVol.lastPathComponent)"))
            }

            let defaultFloorBytes: Int64 = trimmed.isEmpty ? (25 * 1024 * 1024) : (parsed.minBytes ?? 64 * 1024)

            for (rootURL, rootBadge) in searchRoots {
                guard fm.fileExists(atPath: rootURL.path),
                      let enumerator = fm.enumerator(
                          at: rootURL,
                          includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey],
                          options: [.skipsHiddenFiles, .skipsPackageDescendants]
                      ) else { continue }

                var visited = 0
                for case let fileURL as URL in enumerator {
                    let comps = fileURL.pathComponents
                    if comps.contains("node_modules") || comps.contains(".git") || comps.contains(".gemini") {
                        enumerator.skipDescendants()
                        continue
                    }
                    visited += 1
                    if visited > 5_000 { break }

                    guard let vals = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]),
                          vals.isRegularFile == true else { continue }
                    let sz = Int64(vals.fileSize ?? 0)
                    guard sz >= defaultFloorBytes else { continue }
                    if let minB = parsed.minBytes, sz < minB { continue }
                    if let maxB = parsed.maxBytes, sz > maxB { continue }

                    let days = max(0, Int(Date().timeIntervalSince(vals.contentModificationDate ?? Date()) / 86_400))
                    if let minD = parsed.minDaysOld, days < minD { continue }

                    let ext = fileURL.pathExtension.lowercased()
                    if !parsed.allowedExtensions.isEmpty && !parsed.allowedExtensions.contains(ext) {
                        continue
                    }

                    let haystack = "\(fileURL.lastPathComponent) \(fileURL.path)".lowercased()
                    if !parsed.textKeywords.allSatisfy({ haystack.contains($0) }) {
                        continue
                    }

                    let stdPath = fileURL.standardizedFileURL.path
                    guard seenPaths.insert(stdPath).inserted else { continue }

                    matches.append(
                        SmartSearchResultItem(
                            id: "search_file|\(stdPath)",
                            title: fileURL.lastPathComponent,
                            locationLabel: "\(rootBadge) • \(days)d",
                            path: fileURL.path,
                            sizeBytes: sz,
                            daysOld: days,
                            kindBadge: ext.isEmpty ? "FILE" : ext.uppercased(),
                            safety: .manualOptIn,
                            isSelected: false
                        )
                    )
                }
            }
        }

        matches.sort { $0.sizeBytes > $1.sizeBytes }
        if matches.count > maxResults {
            return Array(matches.prefix(maxResults))
        }
        return matches
    }
}

// MARK: - 2. External Drive Security Pre-Check & Space Analyzer (`ExternalDriveService`)

enum ExternalDriveService {

    private static let internalAppleVolumeNames: Set<String> = [
        "macintosh hd",
        "macintosh hd - daten",
        "macintosh hd - data",
        "preboot",
        "recovery",
        "vm",
        "update",
        "xarts",
        "iscpreboot",
        "hardware",
    ]

    /// Lists mounted external USB / Thunderbolt / SD / ExFAT / APFS drives under `/Volumes`.
    static func listMountedExternalVolumes() -> [ExternalVolumeInfo] {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [
            .volumeNameKey,
            .volumeIsInternalKey,
            .volumeIsRootFileSystemKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey,
            .volumeLocalizedFormatDescriptionKey,
        ]
        guard let urls = fm.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) else {
            return []
        }

        var out: [ExternalVolumeInfo] = []
        for url in urls {
            let stdPath = url.standardizedFileURL.path
            if stdPath == "/" || !stdPath.hasPrefix("/Volumes/") { continue }
            guard let vals = try? url.resourceValues(forKeys: Set(keys)) else { continue }
            if vals.volumeIsRootFileSystem == true { continue }

            let name = vals.volumeName ?? url.lastPathComponent
            if internalAppleVolumeNames.contains(name.lowercased()) { continue }

            // Include all removable/external drives AND mounted disk images / network shares under `/Volumes`
            if vals.volumeIsInternal == true && stdPath.contains("/System/Volumes/") { continue }

            out.append(
                ExternalVolumeInfo(
                    name: name,
                    path: stdPath,
                    totalBytes: Int64(vals.volumeTotalCapacity ?? 0),
                    availableBytes: Int64(vals.volumeAvailableCapacity ?? 0),
                    fileSystemType: vals.volumeLocalizedFormatDescription ?? "External Volume"
                )
            )
        }
        return out
    }

    /// Runs the mandatory 2-Phase External Drive Audit:
    /// - **Phase 1 (Security Pre-Check with MacGuardian AI):** Scans for malware lures, ClickFix scripts,
    ///   disguised double-extension executables, and invisible AI prompt injections. If `MacGuardian AI` is
    ///   installed on the Mac, threats are immediately neutralized & quarantined (`chmod 000` + Quarantine vault).
    ///   If `MacGuardian AI` is NOT installed, flags all threats and recommends downloading `MacGuardian AI`!
    /// - **Phase 2 (External Storage Bloat & Duplicate Scan):** Detects hidden `.Trashes`, `._*` AppleDouble ghost
    ///   files, `.DS_Store` junk, old `.dmg`/`.pkg` installers, and exact SHA-256 duplicates on the external drive.
    static func performGuardedExternalDriveCheck(
        volume: ExternalVolumeInfo,
        coopStatus: MacGuardianCoopStatus,
        customQuarantineDirectory: URL? = nil,
        minDuplicateSizeBytes: Int64 = 10 * 1024 * 1024
    ) -> ExternalDriveScanReport {
        let volURL = URL(fileURLWithPath: volume.path, isDirectory: true)

        // Phase 1: Mandatory MacGuardian AI Threat Pre-Check & Quarantine BEFORE space scan
        let threats = MacGuardianBridgeService.scanAndNeutralizeExternalVolumeThreats(
            at: volURL,
            coopStatus: coopStatus,
            customQuarantineDirectory: customQuarantineDirectory
        )
        let neutralizedCount = threats.filter(\.isNeutralized).count

        // Phase 2: External Drive Space Bloat Scan (runs after threats are quarantined/flagged)
        let bloatItems = scanExternalVolumeBloat(at: volURL, volumeName: volume.name, minDuplicateSizeBytes: minDuplicateSizeBytes)

        return ExternalDriveScanReport(
            volume: volume,
            scannedAt: Date(),
            cooperatedWithMacGuardian: coopStatus.isInstalled,
            recommendMacGuardianDownload: !coopStatus.isInstalled,
            securityPrecheckCompleted: true,
            threats: threats,
            threatsNeutralizedCount: neutralizedCount,
            reclaimableItems: bloatItems
        )
    }

    private static func scanExternalVolumeBloat(
        at volumeURL: URL,
        volumeName: String,
        minDuplicateSizeBytes: Int64
    ) -> [ReclaimableItem] {
        let fm = FileManager.default
        var items: [ReclaimableItem] = []

        // 1. Hidden External `.Trashes` folder (often holds tens of GBs on USB drives that still block free space!)
        let extTrashes = volumeURL.appendingPathComponent(".Trashes", isDirectory: true)
        if fm.fileExists(atPath: extTrashes.path),
           let uidDirs = try? fm.contentsOfDirectory(at: extTrashes, includingPropertiesForKeys: nil, options: []) {
            for sub in uidDirs {
                if let trashFiles = try? fm.contentsOfDirectory(at: sub, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey], options: []) {
                    for tf in trashFiles {
                        let sz = Int64((try? tf.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
                        guard sz >= 64 * 1024 else { continue }
                        items.append(
                            ReclaimableItem(
                                id: "ext_trash|\(tf.path)",
                                category: .everydayMac,
                                title: "Hidden Drive Trash: \(tf.lastPathComponent)",
                                subtitle: "💽 \(volumeName)/.Trashes • Blocks USB/SSD free space until cleared",
                                path: tf.path,
                                sizeBytes: sz,
                                lastAccessedDate: Date(),
                                daysSinceAccess: 0,
                                safety: .reviewUnused,
                                isSelected: false,
                                duplicateGroupHash: nil
                            )
                        )
                    }
                }
            }
        }

        // 2. Walk external volume via POSIX-backed `contentsOfDirectory(atPath:)` (unlike CFURLEnumerator, raw `readdir` never hides `._*` AppleDouble ghost files on USB/ExFAT/APFS drives!)
        var bySize: [Int64: [URL]] = [:]
        var visited = 0
        let skippedDirs: Set<String> = [
            ".Trashes", ".Spotlight-V100", ".fseventsd", ".DocumentRevisions-V100", ".git", "node_modules", ".TemporaryItems"
        ]

        func posixEntries(in path: String) -> [String] {
            guard let dp = Darwin.opendir(path) else { return [] }
            defer { Darwin.closedir(dp) }
            var out: [String] = []
            while let ep = Darwin.readdir(dp) {
                var rawName = ep.pointee.d_name
                let name = withUnsafePointer(to: &rawName) {
                    $0.withMemoryRebound(to: CChar.self, capacity: Int(NAME_MAX) + 1) {
                        String(cString: $0)
                    }
                }
                if name != "." && name != ".." {
                    out.append(name)
                }
            }
            return out
        }

        func walkDirectory(_ dirURL: URL, depth: Int) {
            guard depth <= 8, visited < 10_000 else { return }
            let names = posixEntries(in: dirURL.path)
            for name in names {
                if visited >= 10_000 { break }
                if skippedDirs.contains(name) { continue }
                let childURL = dirURL.appendingPathComponent(name)
                guard let attrs = try? fm.attributesOfItem(atPath: childURL.path),
                      let fType = attrs[.type] as? FileAttributeType else { continue }

                if fType == .typeSymbolicLink { continue }
                if fType == .typeDirectory {
                    if childURL.pathExtension.lowercased() == "app" { continue }
                    walkDirectory(childURL, depth: depth + 1)
                    continue
                }
                guard fType == .typeRegular else { continue }
                visited += 1

                let sz = (attrs[.size] as? NSNumber)?.int64Value ?? 0
                let modDate = attrs[.modificationDate] as? Date
                let days = max(0, Int(Date().timeIntervalSince(modDate ?? Date()) / 86_400))

                // AppleDouble `._*` metadata ghost files or `.DS_Store` clutter on ExFAT/FAT32/USB external drives
                if (name.hasPrefix("._") || name == ".DS_Store") && sz > 0 {
                    items.append(
                        ReclaimableItem(
                            id: "ext_ghost|\(childURL.path)",
                            category: .everydayMac,
                            title: "macOS Ghost Metadata (\(name))",
                            subtitle: "💽 \(volumeName) • Safe AppleDouble / Finder clutter",
                            path: childURL.path,
                            sizeBytes: max(sz, 4096),
                            lastAccessedDate: modDate,
                            daysSinceAccess: days,
                            safety: .safeCache,
                            isSelected: true,
                            duplicateGroupHash: nil
                        )
                    )
                    continue
                }

                let ext = childURL.pathExtension.lowercased()
                if (ext == "dmg" || ext == "pkg") && sz >= 5 * 1024 * 1024 {
                    items.append(
                        ReclaimableItem(
                            id: "ext_dmg|\(childURL.path)",
                            category: .everydayMac,
                            title: name,
                            subtitle: "💽 \(volumeName) • Old Installer Image (\(days)d)",
                            path: childURL.path,
                            sizeBytes: sz,
                            lastAccessedDate: modDate,
                            daysSinceAccess: days,
                            safety: .reviewUnused,
                            isSelected: days >= 14,
                            duplicateGroupHash: nil
                        )
                    )
                    continue
                }

                if sz >= minDuplicateSizeBytes {
                    bySize[sz, default: []].append(childURL)
                }
            }
        }

        walkDirectory(volumeURL, depth: 0)

        // Exact SHA-256 duplicate check on external drive (oldest original stays protected!)
        for (sz, group) in bySize where group.count >= 2 {
            var byHash: [String: [URL]] = [:]
            for u in group {
                if let sha = DiskScannerService.fullStreamingSHA256(of: u) {
                    byHash[sha, default: []].append(u)
                }
            }
            for (sha, exacts) in byHash where exacts.count >= 2 {
                let sorted = exacts.sorted { a, b in
                    let da = ((try? a.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date.distantPast)
                    let db = ((try? b.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date.distantPast)
                    return da != db ? da < db : a.path.count < b.path.count
                }
                let orig = sorted[0]
                for dup in sorted.dropFirst() {
                    items.append(
                        ReclaimableItem(
                            id: "ext_dup|\(dup.path)",
                            category: .duplicates,
                            title: dup.lastPathComponent,
                            subtitle: "💽 \(volumeName) • Exact SHA-256 duplicate (Original kept: \(orig.lastPathComponent))",
                            path: dup.path,
                            sizeBytes: sz,
                            lastAccessedDate: nil,
                            daysSinceAccess: 0,
                            safety: .reviewUnused,
                            isSelected: true,
                            duplicateGroupHash: String(sha.prefix(16))
                        )
                    )
                }
            }
        }

        return items.sorted { $0.sizeBytes > $1.sizeBytes }
    }
}

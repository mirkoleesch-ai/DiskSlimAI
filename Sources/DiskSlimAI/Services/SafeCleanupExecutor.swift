import Foundation

struct CleanupExecutionOutcome: Sendable {
    let ok: Bool
    let movedCount: Int
    let bytesReclaimed: Int64
    let hitFreeQuotaPaywall: Bool
    let skippedReasons: [String]
    let updatedHistory: CleanupHistoryState
}

/// Trash-only cleanup engine (`SafeCleanupExecutor.swift`).
///
/// Safety guarantees:
/// 1. NEVER calls `FileManager.removeItem` or shell `rm -rf`. Every approved item is moved
///    exclusively to the user's macOS Trash (`FileManager.trashItem`), preserving 1-click Undo.
/// 2. Enforces a strict path boundary guard (`isPathSafeToTrash`): refuses system paths,
///    top-level user folders (`~/Desktop`, `~/Documents`, `~/Downloads`), credentials (`~/.ssh`,
///    `~/.gnupg`, `~/.aws`, `Keychains`, `.env`), `.git` repositories, and `.gemini` agent workspaces.
/// 3. Tracks lifetime reclaimed bytes & enforces the 2.0 GiB free starter allowance before Pro unlock.
actor SafeCleanupExecutor {

    private let historyURL: URL
    private let customTrashDirectory: URL?
    private let enforceHardwareQuotaAnchor: Bool

    init(customStorageDirectory: URL? = nil, customTrashDirectory: URL? = nil) {
        let fm = FileManager.default
        self.customTrashDirectory = customTrashDirectory
        if let customTrashDirectory {
            try? fm.createDirectory(at: customTrashDirectory, withIntermediateDirectories: true)
        }
        if let customStorageDirectory {
            try? fm.createDirectory(at: customStorageDirectory, withIntermediateDirectories: true)
            self.historyURL = customStorageDirectory.appendingPathComponent("cleanup_history.json")
            self.enforceHardwareQuotaAnchor = false
        } else {
            let appSup = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
            let dir = appSup.appendingPathComponent("DiskSlimAI", isDirectory: true)
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            self.historyURL = dir.appendingPathComponent("cleanup_history.json")
            self.enforceHardwareQuotaAnchor = true
        }
    }

    func loadHistory() -> CleanupHistoryState {
        var state: CleanupHistoryState
        if let raw = try? Data(contentsOf: historyURL),
           let decoded = try? JSONDecoder().decode(CleanupHistoryState.self, from: raw) {
            state = decoded
        } else {
            state = CleanupHistoryState()
        }
        if enforceHardwareQuotaAnchor {
            let hwm = KeychainHelper.loadFreeQuotaHighWaterMark()
            if hwm > state.freeTierBytesUsed {
                state.freeTierBytesUsed = hwm
            }
        }
        return state
    }

    private func saveHistory(_ state: CleanupHistoryState) {
        if enforceHardwareQuotaAnchor {
            KeychainHelper.recordFreeQuotaHighWaterMark(state.freeTierBytesUsed)
        }
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: historyURL, options: .atomic)
        }
    }

    /// Pure deterministic path guardrail — unit-tested directly against traversal & secret paths.
    /// Allows approved subpaths inside `homeDirectory` OR inside mounted external drives (`/Volumes/<DriveName>/...`),
    /// while unconditionally blocking system roots, top-level folders, credentials, Keychains, `.git`, and `.gemini`.
    nonisolated static func isPathSafeToTrash(
        _ rawPath: String,
        homeDirectory: String = FileManager.default.homeDirectoryForCurrentUser.path,
        extraAllowedVolumeRoots: [String] = []
    ) -> Bool {
        let standardizedHome = URL(fileURLWithPath: homeDirectory).standardizedFileURL.path
        let url = URL(fileURLWithPath: rawPath).standardizedFileURL
        let cleanPath = url.path

        let comps = url.pathComponents.map { $0.lowercased() }
        if comps.contains(".git") || comps.last == ".env" || comps.last?.hasPrefix(".env.") == true {
            return false
        }

        // Case A: Mounted External Drive subpath (`/Volumes/<VolumeName>/<item>`) or unit-test mock volume root
        if cleanPath.hasPrefix("/Volumes/") {
            let volParts = cleanPath.dropFirst("/Volumes/".count).split(separator: "/")
            // Must be strictly deeper than `/Volumes/<VolumeName>` (at least 2 components after `/Volumes/`)
            guard volParts.count >= 2 else { return false }
            let volRootName = String(volParts[0]).lowercased()
            if volRootName == "macintosh hd" || volRootName == "macintosh hd - daten" || volRootName == "preboot" || volRootName == "recovery" {
                return false
            }
            let blockedSysDirs: Set<String> = ["system", ".fseventsd", ".documentrevisions-v100"]
            if blockedSysDirs.contains(String(volParts[1]).lowercased()) {
                return false
            }
            return true
        }

        for extraVol in extraAllowedVolumeRoots {
            let stdVol = URL(fileURLWithPath: extraVol).standardizedFileURL.path
            if cleanPath.hasPrefix(stdVol + "/") && cleanPath.count > stdVol.count + 2 {
                return true
            }
        }

        // Case B: Must sit strictly inside the user's home directory (never home root itself!)
        guard cleanPath.hasPrefix(standardizedHome + "/"),
              cleanPath.count > standardizedHome.count + 2 else {
            return false
        }

        // Never trash top-level user directories themselves
        let protectedExactRoots: Set<String> = [
            "\(standardizedHome)/Desktop",
            "\(standardizedHome)/Documents",
            "\(standardizedHome)/Downloads",
            "\(standardizedHome)/Movies",
            "\(standardizedHome)/Music",
            "\(standardizedHome)/Pictures",
            "\(standardizedHome)/Library",
            "\(standardizedHome)/Library/Caches",
            "\(standardizedHome)/Library/Cookies",
            "\(standardizedHome)/Library/Application Support",
            "\(standardizedHome)/.Trash",
        ]
        if protectedExactRoots.contains(cleanPath) {
            return false
        }

        // Never touch credentials, SSH/GPG keys, Keychains, active AI agent workspaces, or git internals
        let lowerRel = String(cleanPath.dropFirst(standardizedHome.count + 1)).lowercased()
        let forbiddenPrefixes = [
            ".ssh",
            ".gnupg",
            ".aws",
            ".config",
            ".gemini",
            "library/keychains",
            "library/passwords",
            "library/mail",
            "library/messages",
            ".trash",
        ]
        for prefix in forbiddenPrefixes {
            if lowerRel == prefix || lowerRel.hasPrefix(prefix + "/") {
                return false
            }
        }

        return true
    }

    /// Abbreviates user home prefix as `~` for clean, readable audit paths while keeping full subpath detail.
    nonisolated static func abbreviateHomePath(
        _ rawPath: String,
        homeDirectory: String = FileManager.default.homeDirectoryForCurrentUser.path
    ) -> String {
        let stdHome = URL(fileURLWithPath: homeDirectory).standardizedFileURL.path
        let stdPath = URL(fileURLWithPath: rawPath).standardizedFileURL.path
        if stdPath.hasPrefix(stdHome + "/") {
            return "~" + String(stdPath.dropFirst(stdHome.count))
        }
        if rawPath.hasPrefix(homeDirectory + "/") {
            return "~" + String(rawPath.dropFirst(homeDirectory.count))
        }
        return rawPath
    }

    /// Builds the exact, untruncated list of filesystem targets (including individual `DerivedData/<Project-Hash>`
    /// folders and exclusive `sha256-*` Ollama layer blobs) that will move to macOS Trash upon confirmation.
    nonisolated static func buildPreviewTargets(
        for items: [ReclaimableItem],
        homeDirectory: String = FileManager.default.homeDirectoryForCurrentUser.path
    ) -> [TrashPreviewTarget] {
        var targets: [TrashPreviewTarget] = []
        for item in items {
            if item.hasSubItems {
                for sub in item.selectedSubItems {
                    targets.append(
                        TrashPreviewTarget(
                            id: sub.id,
                            title: sub.title,
                            displayPath: abbreviateHomePath(sub.path, homeDirectory: homeDirectory),
                            rawPath: sub.path,
                            sizeBytes: sub.sizeBytes,
                            category: item.category,
                            associatedExclusivePaths: []
                        )
                    )
                }
            } else if item.isSelected {
                let prettyAssoc = item.associatedPaths.map { abbreviateHomePath($0, homeDirectory: homeDirectory) }
                targets.append(
                    TrashPreviewTarget(
                        id: item.id,
                        title: item.title,
                        displayPath: abbreviateHomePath(item.path, homeDirectory: homeDirectory),
                        rawPath: item.path,
                        sizeBytes: item.sizeBytes,
                        category: item.category,
                        associatedExclusivePaths: prettyAssoc
                    )
                )
            }
        }
        return targets
    }

    private func performTrashMove(of sourceURL: URL, using fm: FileManager) throws {
        if let customTrashDirectory {
            let dest = customTrashDirectory.appendingPathComponent("\(UUID().uuidString.prefix(8))_\(sourceURL.lastPathComponent)")
            try fm.moveItem(at: sourceURL, to: dest)
        } else {
            var trashedURL: NSURL?
            try fm.trashItem(at: sourceURL, resultingItemURL: &trashedURL)
        }
    }

    func moveSelectedItemsToTrash(
        _ items: [ReclaimableItem],
        licenseState: DiskSlimLicenseState,
        isExternalDriveCleanup: Bool = false,
        homeDirectory: String = FileManager.default.homeDirectoryForCurrentUser.path
    ) -> CleanupExecutionOutcome {
        var history = loadHistory()
        let selected = items.filter { $0.effectiveSelectedTargetCount > 0 }
        guard !selected.isEmpty else {
            return CleanupExecutionOutcome(
                ok: true,
                movedCount: 0,
                bytesReclaimed: 0,
                hitFreeQuotaPaywall: false,
                skippedReasons: [],
                updatedHistory: history
            )
        }

        // Enforce Restricted 5-Day Trial feature boundaries!
        if !licenseState.isPaidPro {
            if licenseState.isTrialExpired {
                return CleanupExecutionOutcome(
                    ok: false,
                    movedCount: 0,
                    bytesReclaimed: 0,
                    hitFreeQuotaPaywall: true,
                    skippedReasons: ["5-Day Free Trial has ended — unlock Pro Cleaner (€19) to clean files."],
                    updatedHistory: history
                )
            }
            if isExternalDriveCleanup {
                return CleanupExecutionOutcome(
                    ok: false,
                    movedCount: 0,
                    bytesReclaimed: 0,
                    hitFreeQuotaPaywall: true,
                    skippedReasons: ["External Drive Cleanup is a Pro Cleaner feature (€19)."],
                    updatedHistory: history
                )
            }
            let hasProOnlyCategory = selected.contains { !licenseState.canCleanCategory($0.category) }
            if hasProOnlyCategory {
                return CleanupExecutionOutcome(
                    ok: false,
                    movedCount: 0,
                    bytesReclaimed: 0,
                    hitFreeQuotaPaywall: true,
                    skippedReasons: ["AI Models, Developer/Xcode Bloat & SHA-256 Duplicates require Pro Cleaner (€19) — Restricted Trial includes Basic & Browser Caches."],
                    updatedHistory: history
                )
            }

            let totalRequestedBytes = selected.reduce(Int64(0)) { $0 + $1.effectiveSelectedBytes }
            let remainingFree = max(0, DiskSlimLicenseState.freeQuotaBytes - history.freeTierBytesUsed)
            if totalRequestedBytes > remainingFree {
                return CleanupExecutionOutcome(
                    ok: false,
                    movedCount: 0,
                    bytesReclaimed: 0,
                    hitFreeQuotaPaywall: true,
                    skippedReasons: ["Selection exceeds remaining 2.0 GB trial cleanup allowance."],
                    updatedHistory: history
                )
            }
        }

        let fm = FileManager.default
        var moved = 0
        var reclaimed: Int64 = 0
        var skipped: [String] = []

        for item in selected {
            if item.hasSubItems {
                for sub in item.selectedSubItems {
                    guard Self.isPathSafeToTrash(sub.path, homeDirectory: homeDirectory) else {
                        skipped.append("Protected path blocked: \(sub.title)")
                        continue
                    }
                    let subURL = URL(fileURLWithPath: sub.path)
                    guard fm.fileExists(atPath: subURL.path) else { continue }
                    do {
                        try performTrashMove(of: subURL, using: fm)
                        moved += 1
                        reclaimed += sub.sizeBytes
                    } catch {
                        skipped.append("\(sub.title): \(error.localizedDescription)")
                    }
                }
                continue
            }

            guard Self.isPathSafeToTrash(item.path, homeDirectory: homeDirectory) else {
                skipped.append("Protected path blocked: \(item.title)")
                continue
            }
            let targetURL = URL(fileURLWithPath: item.path)
            guard fm.fileExists(atPath: targetURL.path) else { continue }

            do {
                try performTrashMove(of: targetURL, using: fm)
                for assocPath in item.associatedPaths {
                    guard Self.isPathSafeToTrash(assocPath, homeDirectory: homeDirectory),
                          fm.fileExists(atPath: assocPath) else { continue }
                    try? performTrashMove(of: URL(fileURLWithPath: assocPath), using: fm)
                }
                moved += 1
                reclaimed += item.sizeBytes
            } catch {
                skipped.append("\(item.title): \(error.localizedDescription)")
            }
        }

        if reclaimed > 0 {
            history.totalBytesReclaimedLifetime += reclaimed
            if !licenseState.isPaidPro {
                history.freeTierBytesUsed += reclaimed
            }
            history.totalCleanupRuns += 1
            history.lastCleanupISO = ISO8601DateFormatter().string(from: Date())
            saveHistory(history)
        }

        return CleanupExecutionOutcome(
            ok: moved > 0 || skipped.isEmpty,
            movedCount: moved,
            bytesReclaimed: reclaimed,
            hitFreeQuotaPaywall: false,
            skippedReasons: skipped,
            updatedHistory: history
        )
    }
}

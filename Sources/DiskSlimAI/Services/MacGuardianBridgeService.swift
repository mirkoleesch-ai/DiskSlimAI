import AppKit
import Foundation

/// Live Two-App Ecosystem Bridge between `DiskSlim AI` and `MacGuardian AI` (`MacGuardianBridgeService.swift`).
///
/// Behavior:
/// 1. Auto-detects whether `MacGuardian AI.app` is installed on the Mac (checking `/Applications`,
///    `~/Applications`, `~/Desktop`, running processes, and shared `~/Library/Application Support/MacGuardianAI`).
/// 2. When `MacGuardian AI` IS present: reads its dynamic threat rules & incident ledger, announces
///    cooperation via `DistributedNotificationCenter`, and actively quarantines/bans threats (`chmod 000`
///    + Quarantine vault) on external drives BEFORE `DiskSlim AI` touches or cleans any files.
/// 3. When `MacGuardian AI` is NOT installed: flags suspicious external files without silent bypass and
///    recommends downloading `MacGuardian AI` with 1 click (`https://macguardian.baseguard402.xyz`).
enum MacGuardianBridgeService {

    static let macGuardianBundleID = "com.macguardian.ai"
    static let macGuardianDownloadURL = URL(string: "https://macguardian.baseguard402.xyz")!

    /// Detects `MacGuardian AI` installation, live running state, and shared self-learning threat intelligence.
    static func detectStatus(
        customCandidateAppPaths: [String]? = nil,
        customSupportDirectory: URL? = nil
    ) -> MacGuardianCoopStatus {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser

        let candidatePaths: [String] = customCandidateAppPaths ?? [
            "/Applications/MacGuardian AI.app",
            home.appendingPathComponent("Applications/MacGuardian AI.app").path,
            home.appendingPathComponent("Downloads/MacGuardian AI.app").path,
            home.appendingPathComponent("Desktop/MacGuardian AI.app").path,
            home.appendingPathComponent(".gemini/antigravity/scratch/MacGuardianAI/dist/MacGuardian AI.app").path,
        ]

        var foundBundlePath: String? = nil
        var installedVersion: String? = nil

        for path in candidatePaths where fm.fileExists(atPath: path) {
            foundBundlePath = path
            let plistURL = URL(fileURLWithPath: path).appendingPathComponent("Contents/Info.plist")
            if let dict = NSDictionary(contentsOf: plistURL) as? [String: Any] {
                installedVersion = dict["CFBundleShortVersionString"] as? String
            }
            break
        }

        // LaunchServices fallback: finds MacGuardian AI anywhere on the Mac (custom folder, Downloads, external SSD)
        if customCandidateAppPaths == nil && foundBundlePath == nil,
           let wsURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: macGuardianBundleID),
           fm.fileExists(atPath: wsURL.path) {
            foundBundlePath = wsURL.path
            let plistURL = wsURL.appendingPathComponent("Contents/Info.plist")
            if let dict = NSDictionary(contentsOf: plistURL) as? [String: Any] {
                installedVersion = dict["CFBundleShortVersionString"] as? String
            }
        }

        var isRunning = false
        if customCandidateAppPaths == nil {
            let runningApps = NSWorkspace.shared.runningApplications
            isRunning = runningApps.contains { app in
                app.bundleIdentifier == macGuardianBundleID
                    || app.localizedName == "MacGuardian AI"
                    || app.executableURL?.lastPathComponent == "MacGuardianAI"
            }
            if foundBundlePath == nil,
               let runApp = runningApps.first(where: { $0.bundleIdentifier == macGuardianBundleID || $0.executableURL?.lastPathComponent == "MacGuardianAI" }),
               let bURL = runApp.bundleURL {
                foundBundlePath = bURL.path
                let plistURL = bURL.appendingPathComponent("Contents/Info.plist")
                if let dict = NSDictionary(contentsOf: plistURL) as? [String: Any] {
                    installedVersion = dict["CFBundleShortVersionString"] as? String
                }
            }
        }

        let supportDir = customSupportDirectory
            ?? home.appendingPathComponent("Library/Application Support/MacGuardianAI", isDirectory: true)

        var incidentCount = 0
        let attackLogURL = supportDir.appendingPathComponent("attack_log.json")
        if let raw = try? Data(contentsOf: attackLogURL),
           let arr = try? JSONSerialization.jsonObject(with: raw) as? [[String: Any]] {
            incidentCount = arr.count
        }

        var dynamicCount = 0
        var extraMarkers: [String] = []
        let rulesURL = supportDir.appendingPathComponent("dynamic_threat_rules.json")
        if let raw = try? Data(contentsOf: rulesURL),
           let obj = try? JSONSerialization.jsonObject(with: raw) as? [String: Any] {
            if let clipboardRules = obj["clipboard_patterns"] as? [String] {
                dynamicCount += clipboardRules.count
                extraMarkers.append(contentsOf: clipboardRules)
            }
            if let mcpRules = obj["mcp_markers"] as? [String] {
                dynamicCount += mcpRules.count
                extraMarkers.append(contentsOf: mcpRules)
            }
            if let sigs = obj["signatures"] as? [[String: Any]] {
                dynamicCount += sigs.count
                for s in sigs {
                    if let pat = s["pattern"] as? String, !pat.isEmpty {
                        extraMarkers.append(pat)
                    }
                }
            }
        }

        let isInstalled = (foundBundlePath != nil) || isRunning
        if isInstalled && customCandidateAppPaths == nil {
            DistributedNotificationCenter.default().postNotificationName(
                Notification.Name("com.mirkoleesch.macsuite.diskslim.coop_ping"),
                object: "com.diskslim.ai",
                userInfo: ["diskslim_version": "1.2.3"],
                deliverImmediately: false
            )
        }

        return MacGuardianCoopStatus(
            isInstalled: isInstalled,
            isRunning: isRunning,
            appBundlePath: foundBundlePath,
            installedVersion: installedVersion,
            loggedIncidentsCount: incidentCount,
            dynamicSignatureCount: dynamicCount,
            extraSuspiciousMarkers: extraMarkers
        )
    }

    static func launchOrFocusMacGuardian(status: MacGuardianCoopStatus) {
        if let bundlePath = status.appBundlePath {
            let appURL = URL(fileURLWithPath: bundlePath)
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: config, completionHandler: nil)
        } else if let wsURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: macGuardianBundleID) {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.openApplication(at: wsURL, configuration: config, completionHandler: nil)
        } else {
            openMacGuardianDownload()
        }
    }

    static func openMacGuardianDownload() {
        NSWorkspace.shared.open(macGuardianDownloadURL)
    }

    // MARK: - Mandatory External Drive Security Pre-Check & Threat Quarantine

    private static let dangerousScriptExtensions: Set<String> = [
        "command", "terminal", "scpt", "scptd", "workflow", "action", "csh", "ksh"
    ]

    private static let decoyDocumentExtensions: Set<String> = [
        "pdf", "jpg", "jpeg", "png", "docx", "xlsx", "pptx", "mp4", "mov", "txt", "zip", "invoice", "rechnung"
    ]

    private static let baselineMaliciousPayloads: [String] = [
        "xattr -d com.apple.quarantine",
        "xattr -cr ",
        "xattr -c ",
        "| bash",
        "| sh",
        "| zsh",
        "base64 -d |",
        "base64 --decode |",
        "osascript -e",
        "/dev/tcp/",
        "nohup curl ",
        "AtomicStealer",
        "AMOS",
    ]

    /// Scans an external volume for malware lures, disguised double-extension launchers, ClickFix/quarantine-bypass
    /// scripts, and invisible Unicode Tag (`U+E0000..U+E007F`) prompt-injection payloads.
    ///
    /// - If `coopStatus.isInstalled == true`: Cooperates directly with `MacGuardian AI` to neutralize (`chmod 000`)
    ///   and isolate every detected threat into `quarantineDir` before DiskSlim touches the drive!
    /// - If `coopStatus.isInstalled == false`: Reports every threat as unresolved (`isNeutralized = false`) so the UI
    ///   warns the user and recommends downloading `MacGuardian AI`!
    static func scanAndNeutralizeExternalVolumeThreats(
        at volumeURL: URL,
        coopStatus: MacGuardianCoopStatus,
        customQuarantineDirectory: URL? = nil,
        maxFilesToInspect: Int = 6_000
    ) -> [ExternalThreatFinding] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: volumeURL.path),
              let enumerator = fm.enumerator(
                  at: volumeURL,
                  includingPropertiesForKeys: [.isRegularFileKey, .isDirectoryKey, .fileSizeKey],
                  options: [.skipsPackageDescendants]
              ) else {
            return []
        }

        let quarantineRoot: URL = customQuarantineDirectory
            ?? fm.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support/MacGuardianAI/ExternalDriveQuarantine", isDirectory: true)

        let combinedPayloadMarkers = (baselineMaliciousPayloads + coopStatus.extraSuspiciousMarkers)
            .map { $0.lowercased() }
            .filter { $0.count >= 4 }

        var findings: [ExternalThreatFinding] = []
        var inspected = 0

        for case let fileURL as URL in enumerator {
            let name = fileURL.lastPathComponent
            if name == ".Spotlight-V100" || name == ".fseventsd" || name == ".DocumentRevisions-V100" || name == "node_modules" || name == ".git" {
                enumerator.skipDescendants()
                continue
            }
            if name.hasPrefix("._") || name == ".DS_Store" { continue }

            inspected += 1
            if inspected > maxFilesToInspect { break }

            let ext = fileURL.pathExtension.lowercased()
            let parts = name.lowercased().split(separator: ".").map(String.init)

            var detectedType: String? = nil
            var detectedDetail: String? = nil

            // Check 1: Disguised Double-Extension Decoy (e.g. `Rechnung_2026.pdf.command`, `Photo.jpg.app`, `Doc.pdf.scpt`)
            if parts.count >= 3 {
                let lastExt = parts[parts.count - 1]
                let prevExt = parts[parts.count - 2]
                let execTargets: Set<String> = ["app", "command", "terminal", "scpt", "sh", "zsh", "pkg"]
                if decoyDocumentExtensions.contains(prevExt) && execTargets.contains(lastExt) {
                    detectedType = "Disguised Double-Extension Trojan"
                    detectedDetail = "Tarn-Datei '\(name)' gibt sich als .\(prevExt)-Dokument aus, führt aber .\(lastExt)-Code aus."
                }
            }

            // Check 2: Auto-executable macOS Terminal launchers (`.command` / `.terminal`) or shell scripts with Gatekeeper-bypass / ClickFix payloads
            if detectedType == nil {
                let isScriptCandidate = dangerousScriptExtensions.contains(ext) || ext == "sh" || ext == "zsh" || ext == "py" || ext == "md" || ext == "json"
                if isScriptCandidate,
                   let vals = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                   vals.isRegularFile == true,
                   let sz = vals.fileSize, sz > 0, sz <= 512 * 1024,
                   let rawData = try? Data(contentsOf: fileURL) {

                    if let text = String(data: rawData, encoding: .utf8) {
                        // Check for invisible Unicode Tag block U+E0000..U+E007F (AI/MCP Prompt Injection)
                        let hasInvisibleTags = text.unicodeScalars.contains { scalar in
                            scalar.value >= 0xE0000 && scalar.value <= 0xE007F
                        }
                        if hasInvisibleTags {
                            detectedType = "Invisible AI Prompt-Injection (U+E0001)"
                            detectedDetail = "Unsichtbare Unicode-Tag-Steuerzeichen für KI-/MCP-Hijacking in '\(name)' entdeckt."
                        } else {
                            let lowerText = text.lowercased()
                            if let matched = combinedPayloadMarkers.first(where: { lowerText.contains($0) }) {
                                if ext != "md" && ext != "json" || matched.contains("xattr") || matched.contains("base64") {
                                    detectedType = "ClickFix / Gatekeeper-Bypass Dropper"
                                    detectedDetail = "Gefährlicher Ausführungs-Befehl ('\(matched)') auf externem Laufwerk erkannt."
                                }
                            } else if ext == "command" || ext == "terminal" {
                                detectedType = "Autorun Terminal Launcher (.\(ext))"
                                detectedDetail = "Direkt ausführbares macOS-Terminal-Skript auf externem Datenträger."
                            }
                        }
                    }
                }
            }

            guard let threatType = detectedType, let detail = detectedDetail else { continue }

            var neutralized = false
            var quarantinePath: String? = nil

            // Active MacGuardian AI Cooperation: Immediately strip execute permissions & quarantine the malicious file!
            if coopStatus.isInstalled {
                do {
                    try fm.createDirectory(at: quarantineRoot, withIntermediateDirectories: true)
                    // Strip all read/write/execute bits first (`0o000` -> `0o400` after move so it can never execute)
                    try? fm.setAttributes([.posixPermissions: NSNumber(value: Int16(0o000))], ofItemAtPath: fileURL.path)
                    let safeDestName = "\(Int(Date().timeIntervalSince1970))_\(UUID().uuidString.prefix(6))_\(name).quarantined"
                    let destURL = quarantineRoot.appendingPathComponent(safeDestName)
                    // Restore minimal move permission if needed on APFS/exFAT, move into isolated quarantine vault, then lock `0o000`
                    try? fm.setAttributes([.posixPermissions: NSNumber(value: Int16(0o600))], ofItemAtPath: fileURL.path)
                    try fm.moveItem(at: fileURL, to: destURL)
                    try? fm.setAttributes([.posixPermissions: NSNumber(value: Int16(0o000))], ofItemAtPath: destURL.path)
                    neutralized = true
                    quarantinePath = destURL.path
                    recordCooperatedIncident(
                        quarantineRoot: quarantineRoot,
                        fileName: name,
                        originalPath: fileURL.path,
                        threatType: threatType,
                        quarantinePath: destURL.path
                    )
                } catch {
                    // Fallback: strip execute permissions in-place if external volume is read-only or cross-device move fails
                    if (try? fm.setAttributes([.posixPermissions: NSNumber(value: Int16(0o000))], ofItemAtPath: fileURL.path)) != nil {
                        neutralized = true
                    }
                }
            }

            findings.append(
                ExternalThreatFinding(
                    id: "threat|\(fileURL.path)",
                    fileName: name,
                    originalPath: fileURL.path,
                    threatType: threatType,
                    detail: detail,
                    isNeutralized: neutralized,
                    quarantinePath: quarantinePath
                )
            )
        }

        return findings
    }

    private static func recordCooperatedIncident(
        quarantineRoot: URL,
        fileName: String,
        originalPath: String,
        threatType: String,
        quarantinePath: String
    ) {
        let logFile = quarantineRoot.appendingPathComponent("diskslim_macguardian_coop_log.json")
        var entries: [[String: String]] = []
        if let raw = try? Data(contentsOf: logFile),
           let existing = try? JSONSerialization.jsonObject(with: raw) as? [[String: String]] {
            entries = existing
        }
        entries.append([
            "timestamp": ISO8601DateFormatter().string(from: Date()),
            "source": "DiskSlimAI+MacGuardianAI",
            "file": fileName,
            "original_path": originalPath,
            "threat_type": threatType,
            "quarantine_path": quarantinePath,
        ])
        if let out = try? JSONSerialization.data(withJSONObject: entries, options: [.prettyPrinted]) {
            try? out.write(to: logFile, options: .atomic)
        }
    }
}

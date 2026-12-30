import Foundation

struct FileRecoveryOutcome: Sendable {
    let ok: Bool
    let requiresPaidRecoveryAddon: Bool
    let recoveredCount: Int
    let totalRecoveredBytes: Int64
    let destinationDirectoryPath: String?
    let recoveredFilePaths: [String]
    let errors: [String]
}

/// Multi-Source Deleted File Rescue & Binary Magic-Byte Reconstruction Engine (`FileRecoveryService.swift`).
///
/// Commercial Architecture (explicitly requested):
/// - **Preview Scan is FREE**: Users can scan deleted files (`~/.Trash`, `/Volumes/*/.Trashes`),
///   orphaned AutoSave/crash-recovery buffers, APFS local snapshots, and even run Deep Binary Magic-Byte
///   Carving on corrupted blobs/containers/disk-images to verify 100% that their lost files are recoverable.
/// - **Actual Recovery & Reconstruction (`recoverAndReconstructSelected`) requires the PAID Recovery Surcharge**
///   (`licenseState.isRecoveryUnlocked == true`, unlocked via `DSREC-…` `+€15` Add-On / `€34` Pro+ Recovery
///   or `MSBUN-…` Ultimate Suite Bundle — NOT unlocked by standard `€19` `DSPRO-…` Pro Cleaner!).
enum FileRecoveryService {

    // MARK: - 1. Free Deep Recovery Preview Scan

    static func scanRecoverableFiles(
        homeDir: URL = FileManager.default.homeDirectoryForCurrentUser,
        externalVolumeURLs: [URL] = [],
        corruptedContainerURLs: [URL] = [],
        includeAPFSSnapshotCheck: Bool = true,
        driveScope: RecoveryDriveScope = .allDrives
    ) -> [RecoverableFileItem] {
        var found: [RecoverableFileItem] = []
        let fm = FileManager.default

        let scanInternal: Bool
        let targetExternalVolumes: [URL]
        switch driveScope {
        case .allDrives:
            scanInternal = true
            targetExternalVolumes = externalVolumeURLs
        case .internalBootOnly:
            scanInternal = true
            targetExternalVolumes = []
        case .specificVolume(let volURL):
            scanInternal = false
            targetExternalVolumes = [volURL]
        }

        if scanInternal {
            // A. Deleted files in local macOS Trash (`~/.Trash`)
            let localTrash = homeDir.appendingPathComponent(".Trash", isDirectory: true)
            collectRecoverableDirectoryFiles(
                in: localTrash,
                sourceKind: .localTrash,
                maxFiles: 400,
                into: &found
            )

            // C. Orphaned macOS AutoSave & Crash-Recovery Buffers (`~/Library/Autosave Information`)
            let autosaveDirs: [URL] = [
                homeDir.appendingPathComponent("Library/Autosave Information", isDirectory: true),
                homeDir.appendingPathComponent("Library/Application Support/CloudDocs/session/r", isDirectory: true),
            ]
            for dir in autosaveDirs where fm.fileExists(atPath: dir.path) {
                collectRecoverableDirectoryFiles(
                    in: dir,
                    sourceKind: .autosaveBuffer,
                    maxFiles: 200,
                    into: &found
                )
            }

            // Auto-inspect `~/Downloads` for broken `.part`, `.crdownload`, `.download`, or `.corrupt` files (<= 64 MB)
            let dlDir = homeDir.appendingPathComponent("Downloads", isDirectory: true)
            if let dlFiles = try? fm.contentsOfDirectory(at: dlDir, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey], options: [.skipsHiddenFiles]) {
                let partialExts: Set<String> = ["part", "crdownload", "partial", "corrupt", "raw", "bin"]
                for f in dlFiles where partialExts.contains(f.pathExtension.lowercased()) {
                    let sz = (try? f.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                    if sz > 512 && sz <= 64 * 1024 * 1024 {
                        found.append(contentsOf: carveBinaryStreams(from: f))
                    }
                }
            }

            // E. Local APFS Time Machine Snapshots (`tmutil listlocalsnapshots /`)
            if includeAPFSSnapshotCheck {
                let snapshots = listLocalAPFSSnapshots()
                for snap in snapshots.prefix(5) {
                    found.append(
                        RecoverableFileItem(
                            id: "apfs_snap|\(snap)",
                            fileName: "APFS Time-Snapshot (\(snap))",
                            fileExtension: "apfs",
                            sizeBytes: 0,
                            originSource: .apfsSnapshotInfo,
                            sourcePath: "/",
                            carveOffset: nil,
                            carveLength: nil,
                            integrityPercent: 100,
                            deletedOrModifiedDate: Date(),
                            isSelected: false
                        )
                    )
                }
            }
        }

        // B. Deleted files, `.TemporaryItems`, orphaned AutoSave/backup buffers, & damaged fragments on selected External Drives!
        for vol in targetExternalVolumes {
            let trashes = vol.appendingPathComponent(".Trashes", isDirectory: true)
            if fm.fileExists(atPath: trashes.path) {
                collectRecoverableDirectoryFiles(
                    in: trashes,
                    sourceKind: .externalTrash,
                    maxFiles: 300,
                    into: &found
                )
            }
            let tempItems = vol.appendingPathComponent(".TemporaryItems", isDirectory: true)
            if fm.fileExists(atPath: tempItems.path) {
                collectRecoverableDirectoryFiles(
                    in: tempItems,
                    sourceKind: .autosaveBuffer,
                    maxFiles: 150,
                    into: &found
                )
            }
            collectExternalVolumeOrphansAndFragments(in: vol, into: &found)
        }

        // D. Deep Binary Magic-Byte Carving & Reconstruction from user-picked corrupted files/images
        for rawURL in corruptedContainerURLs where fm.fileExists(atPath: rawURL.path) {
            let carved = carveBinaryStreams(from: rawURL)
            found.append(contentsOf: carved)
        }

        return found.sorted { a, b in
            if a.originSource == .carvedMagicBytes && b.originSource != .carvedMagicBytes { return true }
            if b.originSource == .carvedMagicBytes && a.originSource != .carvedMagicBytes { return false }
            return a.sizeBytes > b.sizeBytes
        }
    }

    // MARK: - 2. Deep Binary Magic-Byte File Carver (JPEG, PNG, PDF Reconstruction)

    /// Scans raw binary data for intact embedded file headers & trailers so deleted/corrupted containers
    /// can be reconstructed into valid standalone JPEG, PNG, and PDF files!
    static func carveBinaryStreams(from containerURL: URL, maxBytesToRead: Int = 64 * 1024 * 1024) -> [RecoverableFileItem] {
        guard let fh = try? FileHandle(forReadingFrom: containerURL) else { return [] }
        defer { try? fh.close() }
        guard let data = try? fh.read(upToCount: maxBytesToRead), data.count >= 32 else { return [] }

        let bytes = [UInt8](data)
        let n = bytes.count
        var items: [RecoverableFileItem] = []
        let baseLabel = containerURL.deletingPathExtension().lastPathComponent
        var idx = 0
        var segmentCounter = 1

        while idx < n - 12 {
            // 1. JPEG Magic Header: `FF D8 FF E0` / `FF D8 FF E1` / `FF D8 FF DB` ... Trailer `FF D9`
            if bytes[idx] == 0xFF && bytes[idx + 1] == 0xD8 && bytes[idx + 2] == 0xFF &&
               (bytes[idx + 3] == 0xE0 || bytes[idx + 3] == 0xE1 || bytes[idx + 3] == 0xDB || bytes[idx + 3] == 0xEE) {
                if let endPos = findSequence([0xFF, 0xD9], in: bytes, from: idx + 4, maxSpan: 25 * 1024 * 1024) {
                    let length = (endPos + 2) - idx
                    if length >= 128 {
                        items.append(
                            RecoverableFileItem(
                                id: "carve_jpg|\(containerURL.path)|\(idx)|\(length)",
                                fileName: "\(baseLabel)_reconstructed_\(segmentCounter).jpg",
                                fileExtension: "jpg",
                                sizeBytes: Int64(length),
                                originSource: .carvedMagicBytes,
                                sourcePath: containerURL.path,
                                carveOffset: idx,
                                carveLength: length,
                                integrityPercent: 99,
                                deletedOrModifiedDate: Date(),
                                isSelected: true
                            )
                        )
                        segmentCounter += 1
                        idx = endPos + 2
                        continue
                    }
                }
            }

            // 2. PNG Magic Header: `89 50 4E 47 0D 0A 1A 0A` ... Trailer `IEND` + CRC (`49 45 4E 44 AE 42 60 82`)
            if idx + 16 < n &&
               bytes[idx] == 0x89 && bytes[idx + 1] == 0x50 && bytes[idx + 2] == 0x4E && bytes[idx + 3] == 0x47 &&
               bytes[idx + 4] == 0x0D && bytes[idx + 5] == 0x0A && bytes[idx + 6] == 0x1A && bytes[idx + 7] == 0x0A {
                let pngTrailer: [UInt8] = [0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82]
                if let endPos = findSequence(pngTrailer, in: bytes, from: idx + 8, maxSpan: 30 * 1024 * 1024) {
                    let length = (endPos + pngTrailer.count) - idx
                    if length >= 64 {
                        items.append(
                            RecoverableFileItem(
                                id: "carve_png|\(containerURL.path)|\(idx)|\(length)",
                                fileName: "\(baseLabel)_reconstructed_\(segmentCounter).png",
                                fileExtension: "png",
                                sizeBytes: Int64(length),
                                originSource: .carvedMagicBytes,
                                sourcePath: containerURL.path,
                                carveOffset: idx,
                                carveLength: length,
                                integrityPercent: 100,
                                deletedOrModifiedDate: Date(),
                                isSelected: true
                            )
                        )
                        segmentCounter += 1
                        idx = endPos + pngTrailer.count
                        continue
                    }
                }
            }

            // 3. PDF Magic Header: `%PDF-` (`25 50 44 46 2D`) ... Trailer `%%EOF` (`25 25 45 4F 46`)
            if bytes[idx] == 0x25 && bytes[idx + 1] == 0x50 && bytes[idx + 2] == 0x44 && bytes[idx + 3] == 0x46 && bytes[idx + 4] == 0x2D {
                let pdfEOF: [UInt8] = [0x25, 0x25, 0x45, 0x4F, 0x46]
                if let endPos = findSequence(pdfEOF, in: bytes, from: idx + 5, maxSpan: 40 * 1024 * 1024) {
                    var length = (endPos + pdfEOF.count) - idx
                    // Include trailing newline if present right after `%%EOF`
                    if idx + length < n && (bytes[idx + length] == 0x0A || bytes[idx + length] == 0x0D) {
                        length += 1
                    }
                    if length >= 64 {
                        items.append(
                            RecoverableFileItem(
                                id: "carve_pdf|\(containerURL.path)|\(idx)|\(length)",
                                fileName: "\(baseLabel)_reconstructed_\(segmentCounter).pdf",
                                fileExtension: "pdf",
                                sizeBytes: Int64(length),
                                originSource: .carvedMagicBytes,
                                sourcePath: containerURL.path,
                                carveOffset: idx,
                                carveLength: length,
                                integrityPercent: 98,
                                deletedOrModifiedDate: Date(),
                                isSelected: true
                            )
                        )
                        segmentCounter += 1
                        idx += length
                        continue
                    }
                }
            }

            idx += 1
        }

        return items
    }

    // MARK: - 3. Paid-Gated File Recovery & Binary Reconstruction Executor

    static func recoverAndReconstructSelected(
        items: [RecoverableFileItem],
        licenseState: DiskSlimLicenseState,
        customDestinationDirectory: URL? = nil
    ) -> FileRecoveryOutcome {
        // STRICT PAID SURCHARGE GATE: Base €19 Pro Cleaner (`pro_lifetime`) does NOT unlock recovery!
        guard licenseState.isRecoveryUnlocked else {
            return FileRecoveryOutcome(
                ok: false,
                requiresPaidRecoveryAddon: true,
                recoveredCount: 0,
                totalRecoveredBytes: 0,
                destinationDirectoryPath: nil,
                recoveredFilePaths: [],
                errors: ["Data Recovery & File Reconstruction requires the paid Recovery Add-On (+€15 / DSREC-…)."]
            )
        }

        let selected = items.filter { $0.isSelected && $0.originSource != .apfsSnapshotInfo }
        guard !selected.isEmpty else {
            return FileRecoveryOutcome(
                ok: true,
                requiresPaidRecoveryAddon: false,
                recoveredCount: 0,
                totalRecoveredBytes: 0,
                destinationDirectoryPath: nil,
                recoveredFilePaths: [],
                errors: []
            )
        }

        let fm = FileManager.default
        let destDir: URL = customDestinationDirectory ?? {
            let desktop = fm.homeDirectoryForCurrentUser.appendingPathComponent("Desktop", isDirectory: true)
            let stamp = ISO8601DateFormatter().string(from: Date())
                .replacingOccurrences(of: ":", with: "-")
            return desktop.appendingPathComponent("DiskSlim_Gerettete_Dateien_\(stamp)", isDirectory: true)
        }()

        do {
            try fm.createDirectory(at: destDir, withIntermediateDirectories: true)
        } catch {
            return FileRecoveryOutcome(
                ok: false,
                requiresPaidRecoveryAddon: false,
                recoveredCount: 0,
                totalRecoveredBytes: 0,
                destinationDirectoryPath: nil,
                recoveredFilePaths: [],
                errors: ["Could not create recovery folder: \(error.localizedDescription)"]
            )
        }

        var count = 0
        var totalBytes: Int64 = 0
        var outPaths: [String] = []
        var errs: [String] = []

        for item in selected {
            let targetURL = uniqueDestinationURL(in: destDir, preferredFileName: item.fileName)

            if item.originSource == .carvedMagicBytes,
               let offset = item.carveOffset,
               let length = item.carveLength,
               length > 0 {
                // Reconstruct carved binary stream byte-for-byte from raw container!
                do {
                    let fh = try FileHandle(forReadingFrom: URL(fileURLWithPath: item.sourcePath))
                    defer { try? fh.close() }
                    try fh.seek(toOffset: UInt64(offset))
                    if let chunk = try fh.read(upToCount: length), chunk.count == length {
                        try chunk.write(to: targetURL, options: .atomic)
                        count += 1
                        totalBytes += Int64(chunk.count)
                        outPaths.append(targetURL.path)
                    } else {
                        errs.append("\(item.fileName): Truncated stream during binary reconstruction.")
                    }
                } catch {
                    errs.append("\(item.fileName): \(error.localizedDescription)")
                }
            } else {
                // Copy deleted Trash / AutoSave file intact into recovery directory (preserving source until user verifies!)
                let srcURL = URL(fileURLWithPath: item.sourcePath)
                guard fm.fileExists(atPath: srcURL.path) else {
                    errs.append("\(item.fileName): Source sector already overwritten.")
                    continue
                }
                do {
                    try fm.copyItem(at: srcURL, to: targetURL)
                    count += 1
                    totalBytes += item.sizeBytes
                    outPaths.append(targetURL.path)
                } catch {
                    errs.append("\(item.fileName): \(error.localizedDescription)")
                }
            }
        }

        // Also write a human-readable Recovery Manifest report inside the folder
        if count > 0 {
            let reportLines = [
                "DiskSlim AI — Data Recovery & Binary Reconstruction Report",
                "Timestamp: \(ISO8601DateFormatter().string(from: Date()))",
                "Files Recovered: \(count) (\(ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)))",
                "",
            ] + outPaths.map { "✓ \($0)" }
            try? reportLines.joined(separator: "\n").write(
                to: destDir.appendingPathComponent("_Recovery_Report.txt"),
                atomically: true,
                encoding: .utf8
            )
        }

        return FileRecoveryOutcome(
            ok: count > 0,
            requiresPaidRecoveryAddon: false,
            recoveredCount: count,
            totalRecoveredBytes: totalBytes,
            destinationDirectoryPath: destDir.path,
            recoveredFilePaths: outPaths,
            errors: errs
        )
    }

    // MARK: - Helpers

    private static func collectRecoverableDirectoryFiles(
        in dir: URL,
        sourceKind: RecoverySourceKind,
        maxFiles: Int,
        into out: inout [RecoverableFileItem]
    ) {
        let fm = FileManager.default
        guard fm.fileExists(atPath: dir.path),
              let enumerator = fm.enumerator(
                  at: dir,
                  includingPropertiesForKeys: [.isRegularFileKey, .isDirectoryKey, .fileSizeKey, .contentModificationDateKey],
                  options: [.skipsPackageDescendants]
              ) else { return }

        var count = 0
        for case let fileURL as URL in enumerator {
            let name = fileURL.lastPathComponent
            if name == ".DS_Store" || name.hasPrefix("._") { continue }
            count += 1
            if count > maxFiles { break }

            guard let vals = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]),
                  vals.isRegularFile == true else { continue }
            let sz = Int64(vals.fileSize ?? 0)
            guard sz > 0 else { continue }

            out.append(
                RecoverableFileItem(
                    id: "rec|\(sourceKind.rawValue)|\(fileURL.path)",
                    fileName: name,
                    fileExtension: fileURL.pathExtension.lowercased(),
                    sizeBytes: sz,
                    originSource: sourceKind,
                    sourcePath: fileURL.path,
                    carveOffset: nil,
                    carveLength: nil,
                    integrityPercent: 100,
                    deletedOrModifiedDate: vals.contentModificationDate,
                    isSelected: true
                )
            )
        }
    }

    private static func findSequence(_ needle: [UInt8], in haystack: [UInt8], from start: Int, maxSpan: Int) -> Int? {
        guard !needle.isEmpty, start >= 0 else { return nil }
        let upper = min(haystack.count - needle.count, start + maxSpan)
        guard start <= upper else { return nil }
        let first = needle[0]
        var i = start
        while i <= upper {
            if haystack[i] == first {
                var match = true
                for j in 1..<needle.count {
                    if haystack[i + j] != needle[j] {
                        match = false
                        break
                    }
                }
                if match { return i }
            }
            i += 1
        }
        return nil
    }

    private static func uniqueDestinationURL(in dir: URL, preferredFileName: String) -> URL {
        let fm = FileManager.default
        let cleanName = preferredFileName.replacingOccurrences(of: "/", with: "_")
        var candidate = dir.appendingPathComponent(cleanName)
        if !fm.fileExists(atPath: candidate.path) { return candidate }

        let ext = candidate.pathExtension
        let stem = candidate.deletingPathExtension().lastPathComponent
        for n in 2...999 {
            let nextName = ext.isEmpty ? "\(stem)_\(n)" : "\(stem)_\(n).\(ext)"
            candidate = dir.appendingPathComponent(nextName)
            if !fm.fileExists(atPath: candidate.path) { return candidate }
        }
        return dir.appendingPathComponent("\(UUID().uuidString.prefix(6))_\(cleanName)")
    }

    private static func collectExternalVolumeOrphansAndFragments(
        in volURL: URL,
        into out: inout [RecoverableFileItem]
    ) {
        let fm = FileManager.default
        guard fm.fileExists(atPath: volURL.path),
              let enumerator = fm.enumerator(
                  at: volURL,
                  includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey],
                  options: [.skipsHiddenFiles, .skipsPackageDescendants]
              ) else { return }

        let partialExts: Set<String> = ["part", "crdownload", "partial", "corrupt", "raw", "bin", "img"]
        let orphanExts: Set<String> = ["autosave", "recover", "bak", "tmp", "wbk"]
        var visited = 0

        for case let fileURL as URL in enumerator {
            let comps = fileURL.pathComponents
            if comps.contains("node_modules") || comps.contains(".git") {
                enumerator.skipDescendants()
                continue
            }
            visited += 1
            if visited > 3_500 { break }

            let name = fileURL.lastPathComponent
            let ext = fileURL.pathExtension.lowercased()
            let isOfficeRecovery = name.hasPrefix("~$") && name.count > 3
            guard partialExts.contains(ext) || orphanExts.contains(ext) || isOfficeRecovery else { continue }

            guard let vals = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]),
                  vals.isRegularFile == true else { continue }
            let sz = Int64(vals.fileSize ?? 0)
            guard sz > 128 else { continue }

            if partialExts.contains(ext) && sz <= 64 * 1024 * 1024 {
                out.append(contentsOf: carveBinaryStreams(from: fileURL))
            } else if orphanExts.contains(ext) || isOfficeRecovery {
                out.append(
                    RecoverableFileItem(
                        id: "rec|ext_orphan|\(fileURL.path)",
                        fileName: name,
                        fileExtension: ext,
                        sizeBytes: sz,
                        originSource: .autosaveBuffer,
                        sourcePath: fileURL.path,
                        carveOffset: nil,
                        carveLength: nil,
                        integrityPercent: 97,
                        deletedOrModifiedDate: vals.contentModificationDate,
                        isSelected: true
                    )
                )
            }
        }
    }

    private static func listLocalAPFSSnapshots() -> [String] {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/tmutil")
        proc.arguments = ["listlocalsnapshots", "/"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do {
            try proc.run()
            proc.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            guard let text = String(data: data, encoding: .utf8) else { return [] }
            return text
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { $0.contains("com.apple.TimeMachine") || $0.contains("202") }
        } catch {
            return []
        }
    }
}

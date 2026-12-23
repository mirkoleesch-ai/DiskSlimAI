import AppKit
import Foundation
import SwiftUI

enum TopBarHealthTone: Sendable {
    case optimal
    case attention
    case lowDisk
}

enum SidebarSection: String, CaseIterable, Identifiable {
    case overview
    case cleaner
    case smartSearch
    case externalDrives
    case recovery
    case proLicense

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .overview: return "internaldrive.fill"
        case .cleaner: return "sparkles.rectangle.stack.fill"
        case .smartSearch: return "magnifyingglass.circle.fill"
        case .externalDrives: return "externaldrive.connected.to.line.below.fill"
        case .recovery: return "lifepreserver.fill"
        case .proLicense: return "checkmark.seal.fill"
        }
    }
}

@MainActor
final class DiskSlimViewModel: ObservableObject {
    @Published var selectedSection: SidebarSection = .overview
    @Published var selectedCleanerCategoryFilter: CleanupCategory? = nil

    @Published var volumeOverview: DiskVolumeOverview = DiskScannerService.readBootVolumeOverview()
    @Published var items: [ReclaimableItem] = []
    @Published var isScanning: Bool = false
    @Published var isCleaning: Bool = false

    // MacGuardian AI Ecosystem Cooperation State
    @Published var macGuardianStatus: MacGuardianCoopStatus = MacGuardianBridgeService.detectStatus()

    // Intelligent Search State
    @Published var smartSearchQuery: String = ""
    @Published var smartSearchResults: [SmartSearchResultItem] = []
    @Published var isSearching: Bool = false

    // External Drive Security + Cleanup State
    @Published var externalVolumes: [ExternalVolumeInfo] = []
    @Published var selectedExternalVolumePath: String? = nil
    @Published var externalReport: ExternalDriveScanReport? = nil
    @Published var isScanningExternal: Bool = false

    // Paid-Surcharge File Recovery & Binary Reconstruction State
    @Published var recoverableItems: [RecoverableFileItem] = []
    @Published var customCarveFiles: [URL] = []
    @Published var isScanningRecovery: Bool = false
    @Published var isRecoveringFiles: Bool = false
    @Published var lastRecoveredFolderPath: String? = nil

    // Sheets & Banners
    @Published var showTrashConfirmation: Bool = false
    @Published var showProPaywallSheet: Bool = false
    @Published var showRecoveryAddonPaywallSheet: Bool = false
    @Published var statusBanner: String? = nil

    @Published var history: CleanupHistoryState = CleanupHistoryState()
    @Published var licenseState: DiskSlimLicenseState = DiskSlimLicenseState()
    @Published var languagePreference: AppLanguagePreference = {
        let raw = UserDefaults.standard.string(forKey: "ds_lang_pref") ?? "auto"
        return AppLanguagePreference(rawValue: raw) ?? .auto
    }() {
        didSet {
            UserDefaults.standard.set(languagePreference.rawValue, forKey: "ds_lang_pref")
            notifyTopBar()
        }
    }

    var onTopBarUpdate: ((TopBarHealthTone, String, String) -> Void)?
    var onOpenDetachedWindow: (() -> Void)?

    private let executor = SafeCleanupExecutor()
    private var volumeTimer: Timer?
    private var didBootstrap = false

    var lang: AppLanguage {
        languagePreference.resolved()
    }

    var totalReclaimableBytes: Int64 {
        items.reduce(0) { $0 + $1.sizeBytes }
    }

    var selectedBytes: Int64 {
        items.filter(\.isSelected).reduce(0) { $0 + $1.sizeBytes }
    }

    var selectedCount: Int {
        items.filter(\.isSelected).count
    }

    var filteredCleanerItems: [ReclaimableItem] {
        guard let cat = selectedCleanerCategoryFilter else { return items }
        return items.filter { $0.category == cat }
    }

    var selectedRecoverableCount: Int {
        recoverableItems.filter { $0.isSelected && $0.originSource != .apfsSnapshotInfo }.count
    }

    var selectedRecoverableBytes: Int64 {
        recoverableItems.filter { $0.isSelected && $0.originSource != .apfsSnapshotInfo }.reduce(0) { $0 + $1.sizeBytes }
    }

    func formattedBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    func compactGB(_ bytes: Int64) -> String {
        let gb = Double(bytes) / 1_000_000_000.0
        if gb >= 100 {
            return String(format: "%.0f GB", gb)
        } else if gb >= 1.0 {
            return String(format: "%.1f GB", gb)
        } else {
            let mb = max(1, Int(Double(bytes) / 1_000_000.0))
            return "\(mb) MB"
        }
    }

    func bytes(for category: CleanupCategory) -> Int64 {
        items.filter { $0.category == category }.reduce(0) { $0 + $1.sizeBytes }
    }

    func openCategoryInCleaner(_ cat: CleanupCategory) {
        selectedCleanerCategoryFilter = cat
        selectedSection = .cleaner
    }

    func startTopBarMonitoring() {
        guard !didBootstrap else { return }
        didBootstrap = true
        refreshMacGuardianCoop()
        refreshExternalVolumes()
        notifyTopBar()

        Task {
            let loaded = await executor.loadHistory()
            self.history = loaded
            self.licenseState = LicenseService.currentState(freeBytesUsed: loaded.freeTierBytesUsed)
            await runDeepScan()
        }

        volumeTimer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, !self.isScanning else { return }
                self.volumeOverview = DiskScannerService.readBootVolumeOverview()
                self.refreshMacGuardianCoop()
                self.refreshExternalVolumes()
                self.notifyTopBar()
            }
        }
    }

    func refreshMacGuardianCoop() {
        self.macGuardianStatus = MacGuardianBridgeService.detectStatus()
    }

    func handleMacGuardianAction() {
        refreshMacGuardianCoop()
        if macGuardianStatus.isInstalled {
            MacGuardianBridgeService.launchOrFocusMacGuardian(status: macGuardianStatus)
            statusBanner = lang == .de
                ? "🛡️ MacGuardian AI Co-Pilot geöffnet & Regeln synchronisiert."
                : "🛡️ Opened MacGuardian AI Co-Pilot & synced live protection rules."
        } else {
            MacGuardianBridgeService.openMacGuardianDownload()
        }
    }

    func notifyTopBar() {
        let freeWord = (lang == .de) ? "frei" : "free"
        let freeCompact = compactGB(volumeOverview.availableBytes)
        let reclaim = totalReclaimableBytes

        let tone: TopBarHealthTone
        if volumeOverview.availableBytes < 18_000_000_000 {
            tone = .lowDisk
        } else if reclaim >= 4_000_000_000 {
            tone = .attention
        } else {
            tone = .optimal
        }

        let shieldTag = macGuardianStatus.isInstalled ? "🛡️ " : ""
        let barText: String
        if isScanning {
            barText = " \(shieldTag)\(freeCompact) \(freeWord) • ⟳"
        } else if reclaim >= 50_000_000 {
            barText = " \(shieldTag)\(freeCompact) \(freeWord) • ♻︎ \(compactGB(reclaim))"
        } else {
            barText = " \(shieldTag)\(freeCompact) \(freeWord)"
        }

        let coopNote = macGuardianStatus.isInstalled
            ? (lang == .de ? " • MacGuardian AI aktiv verbunden" : " • MacGuardian AI Co-Pilot active")
            : ""
        let tip: String
        if lang == .de {
            tip = "DiskSlim AI — \(volumeOverview.formattedAvailable) frei auf \(volumeOverview.volumeName) • \(formattedBytes(reclaim)) sicher freigebbar\(coopNote)"
        } else {
            tip = "DiskSlim AI — \(volumeOverview.formattedAvailable) free on \(volumeOverview.volumeName) • \(formattedBytes(reclaim)) safely reclaimable\(coopNote)"
        }

        onTopBarUpdate?(tone, barText, tip)
    }

    func runDeepScan() async {
        guard !isScanning else { return }
        isScanning = true
        refreshMacGuardianCoop()
        refreshExternalVolumes()
        volumeOverview = DiskScannerService.readBootVolumeOverview()
        notifyTopBar()

        let scanned = await DiskScannerService.performFullScan()
        self.items = scanned
        volumeOverview = DiskScannerService.readBootVolumeOverview()
        isScanning = false
        notifyTopBar()

        // Refresh smart search automatically if user already entered a query
        if !smartSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !smartSearchResults.isEmpty {
            await performSmartSearch()
        }
    }

    // MARK: - Cleaner Selection & Safe Trash Execution

    func toggleItem(_ itemID: String) {
        guard let idx = items.firstIndex(where: { $0.id == itemID }) else { return }
        items[idx].isSelected.toggle()
    }

    func selectRecommended(in category: CleanupCategory?) {
        for idx in items.indices {
            if let category, items[idx].category != category { continue }
            // Login cookies (`.manualOptIn`) are NEVER auto-selected by "Select Recommended"!
            items[idx].isSelected = (items[idx].safety == .safeCache || items[idx].category == .duplicates)
        }
    }

    func clearSelection(in category: CleanupCategory?) {
        for idx in items.indices {
            if let category, items[idx].category != category { continue }
            items[idx].isSelected = false
        }
    }

    func fitSelectionToRemainingFreeQuota() {
        var budget = licenseState.freeBytesRemaining
        for idx in items.indices {
            if items[idx].safety != .manualOptIn && items[idx].sizeBytes <= budget && items[idx].sizeBytes > 0 {
                items[idx].isSelected = true
                budget -= items[idx].sizeBytes
            } else {
                items[idx].isSelected = false
            }
        }
    }

    func requestMoveSelectedToTrash() {
        guard selectedCount > 0 else { return }
        if !licenseState.isPaidPro && selectedBytes > licenseState.freeBytesRemaining {
            showProPaywallSheet = true
            return
        }
        showTrashConfirmation = true
    }

    func confirmMoveSelectedToTrash() async {
        showTrashConfirmation = false
        isCleaning = true
        let snapshot = items
        let outcome = await executor.moveSelectedItemsToTrash(
            snapshot,
            isProUnlocked: licenseState.isPaidPro
        )
        isCleaning = false

        if outcome.hitFreeQuotaPaywall {
            showProPaywallSheet = true
            return
        }

        self.history = outcome.updatedHistory
        self.licenseState = LicenseService.currentState(freeBytesUsed: outcome.updatedHistory.freeTierBytesUsed)

        let freedStr = formattedBytes(outcome.bytesReclaimed)
        statusBanner = lang == .de
            ? "✓ \(outcome.movedCount) Elemente (\(freedStr)) sicher in den macOS-Papierkorb verschoben."
            : "✓ Moved \(outcome.movedCount) item(s) (\(freedStr)) safely to macOS Trash."

        await runDeepScan()
    }

    // MARK: - Intelligent Search (`SmartSearchEngine`)

    func applyQuickSearchChip(_ query: String) {
        smartSearchQuery = query
        Task { await performSmartSearch() }
    }

    func performSmartSearch() async {
        isSearching = true
        let q = smartSearchQuery
        let snapshotItems = items
        let extURLs = externalVolumes.map { URL(fileURLWithPath: $0.path, isDirectory: true) }

        let results = await Task.detached(priority: .userInitiated) {
            SmartSearchEngine.executeSearch(
                rawQuery: q,
                scannedBloatItems: snapshotItems,
                externalVolumeURLs: extURLs
            )
        }.value

        self.smartSearchResults = results
        isSearching = false
    }

    func moveSearchResultToTrash(_ item: SmartSearchResultItem) async {
        let single = ReclaimableItem(
            id: item.id,
            category: .everydayMac,
            title: item.title,
            subtitle: item.locationLabel,
            path: item.path,
            sizeBytes: item.sizeBytes,
            lastAccessedDate: Date(),
            daysSinceAccess: item.daysOld,
            safety: item.safety,
            isSelected: true,
            duplicateGroupHash: nil
        )
        if !licenseState.isPaidPro && single.sizeBytes > licenseState.freeBytesRemaining {
            showProPaywallSheet = true
            return
        }
        let outcome = await executor.moveSelectedItemsToTrash([single], isProUnlocked: licenseState.isPaidPro)
        if outcome.hitFreeQuotaPaywall {
            showProPaywallSheet = true
            return
        }
        if outcome.movedCount > 0 {
            self.history = outcome.updatedHistory
            self.licenseState = LicenseService.currentState(freeBytesUsed: outcome.updatedHistory.freeTierBytesUsed)
            self.smartSearchResults.removeAll { $0.id == item.id }
            self.items.removeAll { $0.path == item.path }
            statusBanner = lang == .de
                ? "✓ '\(item.title)' (\(item.formattedSize)) sicher in den Papierkorb verschoben."
                : "✓ Moved '\(item.title)' (\(item.formattedSize)) safely to macOS Trash."
            notifyTopBar()
        } else if let reason = outcome.skippedReasons.first {
            statusBanner = "⚠️ \(reason)"
        }
    }

    // MARK: - External Drives (Mandatory MacGuardian AI Threat Pre-Check + Cleanup)

    func refreshExternalVolumes() {
        let mounted = ExternalDriveService.listMountedExternalVolumes()
        self.externalVolumes = mounted
        if selectedExternalVolumePath == nil, let first = mounted.first {
            selectedExternalVolumePath = first.path
        }
    }

    func chooseCustomExternalFolderForAudit() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: "/Volumes")
        panel.prompt = lang == .de ? "Laufwerk / Ordner prüfen" : "Audit Drive / Folder"
        if panel.runModal() == .OK, let url = panel.url {
            let vals = try? url.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityKey, .volumeLocalizedFormatDescriptionKey])
            let customVol = ExternalVolumeInfo(
                name: url.lastPathComponent,
                path: url.path,
                totalBytes: Int64(vals?.volumeTotalCapacity ?? 0),
                availableBytes: Int64(vals?.volumeAvailableCapacity ?? 0),
                fileSystemType: vals?.volumeLocalizedFormatDescription ?? "External / Custom Directory"
            )
            if !externalVolumes.contains(where: { $0.path == customVol.path }) {
                externalVolumes.append(customVol)
            }
            selectedExternalVolumePath = customVol.path
            Task { await scanSelectedExternalDrive() }
        }
    }

    func scanSelectedExternalDrive() async {
        refreshMacGuardianCoop()
        guard let selPath = selectedExternalVolumePath,
              let vol = externalVolumes.first(where: { $0.path == selPath }) else { return }

        isScanningExternal = true
        let coop = macGuardianStatus
        let report = await Task.detached(priority: .userInitiated) {
            ExternalDriveService.performGuardedExternalDriveCheck(volume: vol, coopStatus: coop)
        }.value

        self.externalReport = report
        isScanningExternal = false

        if !report.threats.isEmpty {
            if report.cooperatedWithMacGuardian {
                statusBanner = lang == .de
                    ? "🛡️ MacGuardian AI hat \(report.threatsNeutralizedCount) Gefahr(en) auf '\(vol.name)' erkannt & in Quarantäne gebannt!"
                    : "🛡️ MacGuardian AI detected & quarantined \(report.threatsNeutralizedCount) threat(s) on '\(vol.name)'!"
            } else {
                statusBanner = lang == .de
                    ? "⚠️ \(report.threats.count) verdächtige Datei(en) auf '\(vol.name)' entdeckt — bitte MacGuardian AI installieren!"
                    : "⚠️ \(report.threats.count) threat(s) found on '\(vol.name)' — install MacGuardian AI to quarantine!"
            }
        }
    }

    func toggleExternalItem(_ id: String) {
        guard var rep = externalReport,
              let idx = rep.reclaimableItems.firstIndex(where: { $0.id == id }) else { return }
        rep.reclaimableItems[idx].isSelected.toggle()
        externalReport = rep
    }

    func cleanSelectedExternalDriveItems() async {
        guard let rep = externalReport else { return }
        let selected = rep.reclaimableItems.filter(\.isSelected)
        guard !selected.isEmpty else { return }
        let reqBytes = selected.reduce(Int64(0)) { $0 + $1.sizeBytes }
        if !licenseState.isPaidPro && reqBytes > licenseState.freeBytesRemaining {
            showProPaywallSheet = true
            return
        }

        isCleaning = true
        let outcome = await executor.moveSelectedItemsToTrash(selected, isProUnlocked: licenseState.isPaidPro)
        isCleaning = false
        if outcome.hitFreeQuotaPaywall {
            showProPaywallSheet = true
            return
        }
        self.history = outcome.updatedHistory
        self.licenseState = LicenseService.currentState(freeBytesUsed: outcome.updatedHistory.freeTierBytesUsed)
        statusBanner = lang == .de
            ? "✓ \(outcome.movedCount) Elemente (\(formattedBytes(outcome.bytesReclaimed))) vom Laufwerk '\(rep.volume.name)' bereinigt."
            : "✓ Cleaned \(outcome.movedCount) item(s) (\(formattedBytes(outcome.bytesReclaimed))) on '\(rep.volume.name)'."
        await scanSelectedExternalDrive()
    }

    // MARK: - Paid-Surcharge Data Recovery & Binary Reconstruction (`+15 €` `DSREC-…`)

    func runRecoveryPreviewScan() async {
        guard !isScanningRecovery else { return }
        isScanningRecovery = true
        let extURLs = externalVolumes.map { URL(fileURLWithPath: $0.path, isDirectory: true) }
        let containers = customCarveFiles

        let found = await Task.detached(priority: .userInitiated) {
            FileRecoveryService.scanRecoverableFiles(
                externalVolumeURLs: extURLs,
                corruptedContainerURLs: containers
            )
        }.value

        self.recoverableItems = found
        isScanningRecovery = false
    }

    func pickCorruptedFileForBinaryReconstruction() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.prompt = lang == .de ? "Auf Fragmente analysieren" : "Scan for File Signatures"
        if panel.runModal() == .OK, !panel.urls.isEmpty {
            for u in panel.urls where !customCarveFiles.contains(u) {
                customCarveFiles.append(u)
            }
            Task { await runRecoveryPreviewScan() }
        }
    }

    func toggleRecoverableItem(_ id: String) {
        guard let idx = recoverableItems.firstIndex(where: { $0.id == id }) else { return }
        recoverableItems[idx].isSelected.toggle()
    }

    func executeFileRecoveryAndReconstruction() async {
        // Hard paid add-on check: even €19 Pro Cleaner users see the +€15 Recovery Add-On paywall!
        guard licenseState.isRecoveryUnlocked else {
            showRecoveryAddonPaywallSheet = true
            return
        }
        guard selectedRecoverableCount > 0 else { return }

        isRecoveringFiles = true
        let snapshot = recoverableItems
        let lic = licenseState

        let outcome = await Task.detached(priority: .userInitiated) {
            FileRecoveryService.recoverAndReconstructSelected(items: snapshot, licenseState: lic)
        }.value
        isRecoveringFiles = false

        if outcome.requiresPaidRecoveryAddon {
            showRecoveryAddonPaywallSheet = true
            return
        }

        if outcome.ok, let dest = outcome.destinationDirectoryPath {
            self.lastRecoveredFolderPath = dest
            let recSize = formattedBytes(outcome.totalRecoveredBytes)
            statusBanner = lang == .de
                ? "🛟 \(outcome.recoveredCount) Datei(en) (\(recSize)) erfolgreich gerettet & rekonstruiert!"
                : "🛟 Successfully recovered & reconstructed \(outcome.recoveredCount) file(s) (\(recSize))!"
        } else if let err = outcome.errors.first {
            statusBanner = "⚠️ \(err)"
        }
    }

    // MARK: - Licensing & External Links

    func activateLicense(_ rawKey: String) async -> String {
        let res = await LicenseService.activateLicenseKeyAsync(rawKey, freeBytesUsed: history.freeTierBytesUsed)
        self.licenseState = res.state
        if res.ok {
            showProPaywallSheet = false
            if res.state.isRecoveryUnlocked {
                showRecoveryAddonPaywallSheet = false
            }
            statusBanner = "✓ \(res.message)"
        }
        return res.message
    }

    func deactivateLicense() {
        self.licenseState = LicenseService.deactivateLicense(freeBytesUsed: history.freeTierBytesUsed)
    }

    func revealInFinder(_ path: String) {
        let url = URL(fileURLWithPath: path)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func openProCheckout() {
        NSWorkspace.shared.open(LicenseService.purchaseCheckoutURL)
    }

    func openRecoveryAddonCheckout() {
        NSWorkspace.shared.open(LicenseService.recoveryAddonCheckoutURL)
    }

    func openMacGuardianCompanion() {
        MacGuardianBridgeService.openMacGuardianDownload()
    }
}

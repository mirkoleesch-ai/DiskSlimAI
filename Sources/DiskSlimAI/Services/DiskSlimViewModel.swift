import AppKit
import Combine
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

    // MacGuardian AI Ecosystem Cooperation & macOS Full Disk Access (`Festplattenvollzugriff`) State
    @Published var macGuardianStatus: MacGuardianCoopStatus = MacGuardianBridgeService.detectStatus()
    @Published var hasFullDiskAccess: Bool = false
    @Published var paywallReasonOverride: String? = nil

    // Intelligent Search & Interactive Space Lens State
    @Published var smartSearchQuery: String = ""
    @Published var smartSearchResults: [SmartSearchResultItem] = []
    @Published var isSearching: Bool = false
    @Published var showSpaceLensInSearchTab: Bool = false
    @Published var spaceLensPath: String = FileManager.default.homeDirectoryForCurrentUser.path
    @Published var spaceLensNodes: [SpaceLensNode] = []
    @Published var isScanningSpaceLens: Bool = false

    // Unified Drive Selection for Bereinigung (`Cleaner`) & Datenrettung (`Recovery`)
    @Published var selectedCleanerDrivePath: String = SelectableDriveInfo.internalBootID
    @Published var cleanerExternalReport: ExternalDriveScanReport? = nil
    @Published var isScanningCleanerDrive: Bool = false
    @Published var selectedRecoveryDrivePath: String = SelectableDriveInfo.allDrivesID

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
    @Published var expandedCleanerItemIDs: Set<String> = []
    @Published var copiedPreviewPathsToast: Bool = false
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
    private var storeKitCancellable: AnyCancellable?
    @Published var sandboxGrantedHomeURL: URL? = nil

    var lang: AppLanguage {
        languagePreference.resolved()
    }

    var isCleanerOnExternalDrive: Bool {
        selectedCleanerDrivePath != SelectableDriveInfo.internalBootID
    }

    var availableCleanerDrives: [SelectableDriveInfo] {
        var list: [SelectableDriveInfo] = [
            SelectableDriveInfo(
                id: SelectableDriveInfo.internalBootID,
                name: volumeOverview.volumeName,
                path: "/",
                isInternalBoot: true,
                isAllDrivesAggregate: false,
                totalBytes: volumeOverview.totalBytes,
                availableBytes: volumeOverview.availableBytes,
                fileSystemType: "APFS (Intern)"
            )
        ]
        for ext in externalVolumes {
            list.append(
                SelectableDriveInfo(
                    id: ext.path,
                    name: ext.name,
                    path: ext.path,
                    isInternalBoot: false,
                    isAllDrivesAggregate: false,
                    totalBytes: ext.totalBytes,
                    availableBytes: ext.availableBytes,
                    fileSystemType: ext.fileSystemType
                )
            )
        }
        return list
    }

    var availableRecoveryDrives: [SelectableDriveInfo] {
        let cleanerList = availableCleanerDrives
        let totalCap = cleanerList.reduce(Int64(0)) { $0 + $1.totalBytes }
        let availCap = cleanerList.reduce(Int64(0)) { $0 + $1.availableBytes }
        let allOption = SelectableDriveInfo(
            id: SelectableDriveInfo.allDrivesID,
            name: lang == .de ? "Alle Festplatten (\(cleanerList.count))" : "All Drives (\(cleanerList.count))",
            path: SelectableDriveInfo.allDrivesID,
            isInternalBoot: false,
            isAllDrivesAggregate: true,
            totalBytes: totalCap,
            availableBytes: availCap,
            fileSystemType: lang == .de ? "Mac + Externe" : "Mac + External"
        )
        return [allOption] + cleanerList
    }

    var activeSelectedCleanerDrive: SelectableDriveInfo {
        availableCleanerDrives.first(where: { $0.id == selectedCleanerDrivePath }) ?? availableCleanerDrives[0]
    }

    var activeSelectedRecoveryDrive: SelectableDriveInfo {
        availableRecoveryDrives.first(where: { $0.id == selectedRecoveryDrivePath }) ?? availableRecoveryDrives[0]
    }

    var activeCleanerItems: [ReclaimableItem] {
        if isCleanerOnExternalDrive {
            return cleanerExternalReport?.reclaimableItems ?? []
        }
        return items
    }

    var totalReclaimableBytes: Int64 {
        items.reduce(0) { $0 + $1.sizeBytes }
    }

    /// Nur Eintraege, die nicht manuell bestaetigt werden muessen (z. B. KEINE lokalen Modelle).
    var safeReclaimableBytes: Int64 {
        items.filter { $0.safety != .manualOptIn }.reduce(0) { $0 + $1.sizeBytes }
    }

    /// Eintraege mit manuellem Opt-In (z. B. installierte Ollama-Modelle), die nie automatisch ausgewaehlt werden.
    var optionalReclaimableBytes: Int64 {
        items.filter { $0.safety == .manualOptIn }.reduce(0) { $0 + $1.sizeBytes }
    }

    var selectedBytes: Int64 {
        activeCleanerItems.reduce(0) { $0 + $1.effectiveSelectedBytes }
    }

    var selectedCount: Int {
        activeCleanerItems.reduce(0) { $0 + $1.effectiveSelectedTargetCount }
    }

    var previewTrashTargets: [TrashPreviewTarget] {
        let homePath = (sandboxGrantedHomeURL ?? FileManager.default.homeDirectoryForCurrentUser).path
        return SafeCleanupExecutor.buildPreviewTargets(for: activeCleanerItems, homeDirectory: homePath)
    }

    var filteredCleanerItems: [ReclaimableItem] {
        let pool = activeCleanerItems
        guard let cat = selectedCleanerCategoryFilter else { return pool }
        return pool.filter { $0.category == cat }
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
        restoreSandboxBookmarkIfAvailable()
        refreshMacGuardianCoop()
        refreshFullDiskAccessStatus()
        refreshExternalVolumes()
        notifyTopBar()

        #if MAC_APP_STORE
        storeKitCancellable = DiskSlimStoreKitManager.shared.$activeProductIDs
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.syncMASStoreKitLicense()
            }
        #endif

        Task {
            let loaded = await executor.loadHistory()
            self.history = loaded
            #if MAC_APP_STORE
            await DiskSlimStoreKitManager.shared.refreshEntitlementsAndProducts()
            self.syncMASStoreKitLicense()
            #else
            self.licenseState = LicenseService.currentState(freeBytesUsed: loaded.freeTierBytesUsed)
            #endif
            await runDeepScan()
        }

        volumeTimer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, !self.isScanning else { return }
                self.volumeOverview = DiskScannerService.readBootVolumeOverview()
                self.refreshMacGuardianCoop()
                self.refreshFullDiskAccessStatus()
                self.refreshExternalVolumes()
                self.notifyTopBar()
            }
        }
    }

    func refreshMacGuardianCoop() {
        self.macGuardianStatus = MacGuardianBridgeService.detectStatus()
    }

    func syncMASStoreKitLicense() {
        if DiskSlimStoreKitManager.shared.isProUnlocked {
            self.licenseState = DiskSlimLicenseState(
                plan: .macSuiteBundle,
                trialDaysRemaining: 0,
                licensedEmail: "Apple ID",
                licenseKeyMasked: DiskSlimStoreKitManager.shared.activePlanBadge,
                freeBytesUsed: history.freeTierBytesUsed,
                validationMessage: "DiskSlim AI Universal Pro (\(DiskSlimStoreKitManager.shared.activePlanBadge)) über den Apple App Store aktiv (Mac, iPhone & iPad)."
            )
        } else {
            self.licenseState = LicenseService.currentState(freeBytesUsed: history.freeTierBytesUsed)
        }
    }

    func restoreSandboxBookmarkIfAvailable() {
        #if MAC_APP_STORE
        if let bm = UserDefaults.standard.data(forKey: "ds_mas_home_bookmark") {
            var stale = false
            if let url = try? URL(resolvingBookmarkData: bm, options: [.withSecurityScope], relativeTo: nil, bookmarkDataIsStale: &stale) {
                if url.startAccessingSecurityScopedResource() {
                    self.sandboxGrantedHomeURL = url
                    self.hasFullDiskAccess = true
                }
            }
        }
        #endif
    }

    /// Probes macOS TCC protected directories (`~/Library/Safari` & `~/.Trash`) to check Full Disk Access.
    func refreshFullDiskAccessStatus() {
        #if MAC_APP_STORE
        self.hasFullDiskAccess = (sandboxGrantedHomeURL != nil)
        #else
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let safariDir = home.appendingPathComponent("Library/Safari")
        let trashDir = home.appendingPathComponent(".Trash")
        let canReadSafari = (try? fm.contentsOfDirectory(atPath: safariDir.path)) != nil
        let canReadTrash = (try? fm.contentsOfDirectory(atPath: trashDir.path)) != nil
        self.hasFullDiskAccess = canReadSafari || canReadTrash
        #endif
    }

    func openFullDiskAccessSettings() {
        #if MAC_APP_STORE
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: "/Users")
        panel.message = lang == .de
            ? "Wähle deinen Benutzerordner (oder eine Festplatte) aus, um DiskSlim AI den sicheren Scan-Zugriff zu erlauben."
            : "Select your Home folder (or drive) to grant DiskSlim AI safe scan access."
        panel.prompt = lang == .de ? "Ordner freigeben" : "Grant Folder Access"
        if panel.runModal() == .OK, let url = panel.url {
            if let bm = try? url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil) {
                UserDefaults.standard.set(bm, forKey: "ds_mas_home_bookmark")
            }
            _ = url.startAccessingSecurityScopedResource()
            self.sandboxGrantedHomeURL = url
            self.hasFullDiskAccess = true
            Task { await runDeepScan() }
        }
        #else
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
        #endif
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
        let freeG = Int((Double(volumeOverview.availableBytes) / 1_000_000_000.0).rounded())
        let reclaim = totalReclaimableBytes

        let tone: TopBarHealthTone
        if volumeOverview.availableBytes < 18_000_000_000 {
            tone = .lowDisk
        } else if reclaim >= 4_000_000_000 {
            tone = .attention
        } else {
            tone = .optimal
        }

        // Notch-Safe Ultra-Compact Top-Bar Label (~48px wide so MacBook Pro Camera Notch NEVER hides DiskSlim AI!)
        let barText: String
        if isScanning {
            barText = " \(freeG)G•⟳"
        } else if reclaim >= 100_000_000 {
            let recG = Double(reclaim) / 1_000_000_000.0
            let recShort = recG >= 1.0 ? String(format: "%.0fG", recG) : "\(max(1, Int(Double(reclaim) / 1_000_000.0)))M"
            barText = " \(freeG)G•\(recShort)"
        } else {
            barText = " \(freeG)G"
        }

        let coopNote = macGuardianStatus.isInstalled
            ? (lang == .de ? " • 🛡️ MacGuardian AI aktiv" : " • 🛡️ MacGuardian AI active")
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
        refreshFullDiskAccessStatus()
        refreshExternalVolumes()
        volumeOverview = DiskScannerService.readBootVolumeOverview()
        notifyTopBar()

        let scanHome = sandboxGrantedHomeURL ?? FileManager.default.homeDirectoryForCurrentUser
        let scanned = await DiskScannerService.performFullScan(homeDir: scanHome)
        // In Restricted 5-Day Free Trial, only pre-select categories permitted in Trial (`everydayMac` & `cookiesAndBrowser` safe caches)
        let adjusted = scanned.map { item -> ReclaimableItem in
            if !self.licenseState.isPaidPro && !self.licenseState.canCleanCategory(item.category) {
                var copy = item
                copy.isSelected = false
                return copy
            }
            return item
        }
        self.items = adjusted
        volumeOverview = DiskScannerService.readBootVolumeOverview()
        isScanning = false
        notifyTopBar()

        // Refresh smart search automatically if user already entered a query
        if !smartSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !smartSearchResults.isEmpty {
            await performSmartSearch()
        }
    }

    func selectCleanerDrive(_ driveID: String) {
        selectedCleanerDrivePath = driveID
        if driveID == SelectableDriveInfo.internalBootID {
            if items.isEmpty && !isScanning {
                Task { await runDeepScan() }
            }
        } else {
            selectedExternalVolumePath = driveID
            Task { await scanCleanerSelectedDrive() }
        }
    }

    func chooseCustomDriveForCleaner() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: "/Volumes")
        panel.prompt = lang == .de ? "Festplatte / Ordner wählen" : "Select Drive / Folder"
        if panel.runModal() == .OK, let url = panel.url {
            let stdPath = url.standardizedFileURL.path
            if stdPath == "/" {
                selectCleanerDrive(SelectableDriveInfo.internalBootID)
                return
            }
            let vals = try? url.resourceValues(forKeys: [.volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityKey, .volumeLocalizedFormatDescriptionKey])
            let customVol = ExternalVolumeInfo(
                name: url.lastPathComponent.isEmpty ? (vals?.volumeName ?? "Drive") : url.lastPathComponent,
                path: stdPath,
                totalBytes: Int64(vals?.volumeTotalCapacity ?? 0),
                availableBytes: Int64(vals?.volumeAvailableCapacity ?? 0),
                fileSystemType: vals?.volumeLocalizedFormatDescription ?? "Volume / Ordner"
            )
            if !externalVolumes.contains(where: { $0.path == customVol.path }) {
                externalVolumes.append(customVol)
            }
            selectCleanerDrive(customVol.path)
        }
    }

    func scanCleanerSelectedDrive() async {
        guard isCleanerOnExternalDrive else {
            await runDeepScan()
            return
        }
        refreshMacGuardianCoop()
        guard let vol = externalVolumes.first(where: { $0.path == selectedCleanerDrivePath }) else { return }
        isScanningCleanerDrive = true
        let coop = macGuardianStatus
        let report = await Task.detached(priority: .userInitiated) {
            ExternalDriveService.performGuardedExternalDriveCheck(volume: vol, coopStatus: coop)
        }.value
        self.cleanerExternalReport = report
        if selectedExternalVolumePath == vol.path {
            self.externalReport = report
        }
        isScanningCleanerDrive = false
    }

    // MARK: - Cleaner Selection & Safe Trash Execution

    func isItemExpanded(_ itemID: String) -> Bool {
        expandedCleanerItemIDs.contains(itemID)
    }

    func toggleExpandItem(_ itemID: String) {
        if expandedCleanerItemIDs.contains(itemID) {
            expandedCleanerItemIDs.remove(itemID)
        } else {
            expandedCleanerItemIDs.insert(itemID)
        }
    }

    func toggleItem(_ itemID: String) {
        if isCleanerOnExternalDrive {
            guard var rep = cleanerExternalReport,
                  let idx = rep.reclaimableItems.firstIndex(where: { $0.id == itemID }) else { return }
            rep.reclaimableItems[idx].isSelected.toggle()
            cleanerExternalReport = rep
            if externalReport?.volume.path == rep.volume.path {
                externalReport = rep
            }
            return
        }
        guard let idx = items.firstIndex(where: { $0.id == itemID }) else { return }
        if items[idx].hasSubItems {
            let turnOn = items[idx].effectiveSelectedTargetCount == 0
            for sIdx in items[idx].subItems.indices {
                items[idx].subItems[sIdx].isSelected = turnOn
            }
            items[idx].isSelected = turnOn
        } else {
            items[idx].isSelected.toggle()
        }
    }

    func toggleSubItem(parentID: String, subItemID: String) {
        guard !isCleanerOnExternalDrive,
              let pIdx = items.firstIndex(where: { $0.id == parentID }),
              let sIdx = items[pIdx].subItems.firstIndex(where: { $0.id == subItemID }) else { return }
        items[pIdx].subItems[sIdx].isSelected.toggle()
        items[pIdx].isSelected = items[pIdx].subItems.contains(where: \.isSelected)
    }

    func applySubItemPreset(parentID: String, onlyStaleKeepRecentWarm: Bool, selectAll: Bool) {
        guard !isCleanerOnExternalDrive,
              let pIdx = items.firstIndex(where: { $0.id == parentID }),
              items[pIdx].hasSubItems else { return }
        for sIdx in items[pIdx].subItems.indices {
            if onlyStaleKeepRecentWarm {
                items[pIdx].subItems[sIdx].isSelected = !items[pIdx].subItems[sIdx].isActiveRecentBuild
            } else {
                items[pIdx].subItems[sIdx].isSelected = selectAll
            }
        }
        items[pIdx].isSelected = items[pIdx].subItems.contains(where: \.isSelected)
    }

    func copyTrashPreviewPathsToClipboard() {
        let lines = previewTrashTargets.flatMap { target -> [String] in
            var arr = ["\(target.rawPath)  (\(target.formattedSize))"]
            for assoc in target.associatedExclusivePaths {
                arr.append("  + \(assoc)")
            }
            return arr
        }
        guard !lines.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
        copiedPreviewPathsToast = true
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            self.copiedPreviewPathsToast = false
        }
    }

    func selectRecommended(in category: CleanupCategory?) {
        if isCleanerOnExternalDrive {
            guard var rep = cleanerExternalReport else { return }
            for idx in rep.reclaimableItems.indices {
                if let category, rep.reclaimableItems[idx].category != category { continue }
                rep.reclaimableItems[idx].isSelected = (rep.reclaimableItems[idx].safety == .safeCache || rep.reclaimableItems[idx].category == .duplicates)
            }
            cleanerExternalReport = rep
            return
        }
        for idx in items.indices {
            if let category, items[idx].category != category { continue }
            if !licenseState.isPaidPro && !licenseState.canCleanCategory(items[idx].category) {
                items[idx].isSelected = false
                for sIdx in items[idx].subItems.indices {
                    items[idx].subItems[sIdx].isSelected = false
                }
                continue
            }
            if items[idx].hasSubItems {
                for sIdx in items[idx].subItems.indices {
                    items[idx].subItems[sIdx].isSelected = !items[idx].subItems[sIdx].isActiveRecentBuild
                }
                items[idx].isSelected = items[idx].subItems.contains(where: \.isSelected)
            } else {
                // Login cookies (`.manualOptIn`) are NEVER auto-selected by "Select Recommended"!
                items[idx].isSelected = (items[idx].safety == .safeCache || items[idx].category == .duplicates)
            }
        }
    }

    func clearSelection(in category: CleanupCategory?) {
        if isCleanerOnExternalDrive {
            guard var rep = cleanerExternalReport else { return }
            for idx in rep.reclaimableItems.indices {
                if let category, rep.reclaimableItems[idx].category != category { continue }
                rep.reclaimableItems[idx].isSelected = false
            }
            cleanerExternalReport = rep
            return
        }
        for idx in items.indices {
            if let category, items[idx].category != category { continue }
            items[idx].isSelected = false
            for sIdx in items[idx].subItems.indices {
                items[idx].subItems[sIdx].isSelected = false
            }
        }
    }

    func fitSelectionToRemainingFreeQuota() {
        var budget = licenseState.freeBytesRemaining
        for idx in items.indices {
            let allowedInTrial = licenseState.canCleanCategory(items[idx].category)
            if items[idx].hasSubItems {
                for sIdx in items[idx].subItems.indices {
                    let subSz = items[idx].subItems[sIdx].sizeBytes
                    if allowedInTrial && !items[idx].subItems[sIdx].isActiveRecentBuild && subSz <= budget && subSz > 0 {
                        items[idx].subItems[sIdx].isSelected = true
                        budget -= subSz
                    } else {
                        items[idx].subItems[sIdx].isSelected = false
                    }
                }
                items[idx].isSelected = items[idx].subItems.contains(where: \.isSelected)
            } else if allowedInTrial && items[idx].safety != .manualOptIn && items[idx].sizeBytes <= budget && items[idx].sizeBytes > 0 {
                items[idx].isSelected = true
                budget -= items[idx].sizeBytes
            } else {
                items[idx].isSelected = false
            }
        }
    }

    func requestMoveSelectedToTrash() {
        guard selectedCount > 0 else { return }
        if isCleanerOnExternalDrive && !licenseState.isPaidPro {
            paywallReasonOverride = lang == .de
                ? "Die MacGuardian-Sicherheitsprüfung für externe Festplatten ist kostenlos. Die 1-Klick-Bereinigung externer Laufwerke erfordert DiskSlim AI Pro (19 €)."
                : "External drive threat screening is free. Cleaning external drives requires DiskSlim AI Pro (€19)."
            showProPaywallSheet = true
            return
        }
        if !licenseState.isPaidPro {
            if licenseState.isTrialExpired {
                paywallReasonOverride = lang == .de
                    ? "Dein 5-Tage-Testzeitraum ist abgelaufen. Schalte DiskSlim AI Pro Cleaner (19 € Einmalkauf) für unbegrenzte Bereinigung frei."
                    : "Your 5-day trial has ended. Unlock DiskSlim AI Pro Cleaner (€19 one-time) for unlimited cleanup."
                showProPaywallSheet = true
                return
            }
            let hasLockedCat = items.contains { $0.effectiveSelectedTargetCount > 0 && !licenseState.canCleanCategory($0.category) }
            if hasLockedCat {
                paywallReasonOverride = lang == .de
                    ? "Im kostenlosen 5-Tage-Trial sind Alltags- & Browser-Caches (bis 2,0 GB) freigeschaltet. KI-Modelle (Ollama/HF), Xcode/Dev-Caches & SHA-256-Duplikate erfordern DiskSlim AI Pro (19 €)."
                    : "The 5-day trial includes Everyday & Browser Caches (up to 2.0 GB). Cleaning AI Models, Xcode/Dev Bloat & SHA-256 Duplicates requires DiskSlim AI Pro (€19)."
                showProPaywallSheet = true
                return
            }
            if selectedBytes > licenseState.freeBytesRemaining {
                paywallReasonOverride = nil
                showProPaywallSheet = true
                return
            }
        }
        copiedPreviewPathsToast = false
        showTrashConfirmation = true
    }

    func confirmMoveSelectedToTrash() async {
        showTrashConfirmation = false
        isCleaning = true
        let onExternal = isCleanerOnExternalDrive
        let snapshot = activeCleanerItems
        let outcome = await executor.moveSelectedItemsToTrash(
            snapshot,
            licenseState: licenseState,
            isExternalDriveCleanup: onExternal
        )
        isCleaning = false

        if outcome.hitFreeQuotaPaywall {
            showProPaywallSheet = true
            return
        }

        self.history = outcome.updatedHistory
        self.licenseState = LicenseService.currentState(freeBytesUsed: outcome.updatedHistory.freeTierBytesUsed)

        let freedStr = formattedBytes(outcome.bytesReclaimed)
        let driveLabel = activeSelectedCleanerDrive.name
        statusBanner = lang == .de
            ? "✓ \(outcome.movedCount) Elemente (\(freedStr)) auf '\(driveLabel)' sicher in den Papierkorb verschoben."
            : "✓ Moved \(outcome.movedCount) item(s) (\(freedStr)) on '\(driveLabel)' safely to macOS Trash."

        if onExternal {
            await scanCleanerSelectedDrive()
        } else {
            await runDeepScan()
        }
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
        if !licenseState.isPaidPro {
            paywallReasonOverride = lang == .de
                ? "Direktes Löschen aus der intelligenten Tiefensuche ist eine Pro-Cleaner-Funktion (19 €)."
                : "Direct cleanup from Smart Deep Search requires DiskSlim AI Pro (€19)."
            showProPaywallSheet = true
            return
        }
        let outcome = await executor.moveSelectedItemsToTrash([single], licenseState: licenseState)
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
        var merged = mounted
        for existing in externalVolumes where !merged.contains(where: { $0.path == existing.path }) {
            if FileManager.default.fileExists(atPath: existing.path) {
                merged.append(existing)
            }
        }
        self.externalVolumes = merged
        if selectedExternalVolumePath == nil, let first = merged.first {
            selectedExternalVolumePath = first.path
        }
        if isCleanerOnExternalDrive && !merged.contains(where: { $0.path == selectedCleanerDrivePath }) {
            selectedCleanerDrivePath = SelectableDriveInfo.internalBootID
        }
        if selectedRecoveryDrivePath != SelectableDriveInfo.allDrivesID &&
           selectedRecoveryDrivePath != SelectableDriveInfo.internalBootID &&
           !merged.contains(where: { $0.path == selectedRecoveryDrivePath }) {
            selectedRecoveryDrivePath = SelectableDriveInfo.allDrivesID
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
        if !licenseState.isPaidPro {
            paywallReasonOverride = lang == .de
                ? "Im 5-Tage-Trial ist die MacGuardian-Sicherheitsprüfung für externe Laufwerke kostenlos. Die 1-Klick-Speicherbereinigung externer Festplatten erfordert DiskSlim AI Pro (19 €)."
                : "External drive threat screening is free in the 5-day trial. Cleaning external drives requires DiskSlim AI Pro (€19)."
            showProPaywallSheet = true
            return
        }

        isCleaning = true
        let outcome = await executor.moveSelectedItemsToTrash(
            selected,
            licenseState: licenseState,
            isExternalDriveCleanup: true
        )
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

    func selectRecoveryDrive(_ driveID: String) {
        selectedRecoveryDrivePath = driveID
        Task { await runRecoveryPreviewScan() }
    }

    func chooseCustomDriveForRecovery() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: "/Volumes")
        panel.prompt = lang == .de ? "Festplatte / Ordner für Rettung wählen" : "Select Drive / Folder for Recovery"
        if panel.runModal() == .OK, let url = panel.url {
            let stdPath = url.standardizedFileURL.path
            if stdPath == "/" {
                selectRecoveryDrive(SelectableDriveInfo.internalBootID)
                return
            }
            let vals = try? url.resourceValues(forKeys: [.volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityKey, .volumeLocalizedFormatDescriptionKey])
            let customVol = ExternalVolumeInfo(
                name: url.lastPathComponent.isEmpty ? (vals?.volumeName ?? "Drive") : url.lastPathComponent,
                path: stdPath,
                totalBytes: Int64(vals?.volumeTotalCapacity ?? 0),
                availableBytes: Int64(vals?.volumeAvailableCapacity ?? 0),
                fileSystemType: vals?.volumeLocalizedFormatDescription ?? "Volume / Ordner"
            )
            if !externalVolumes.contains(where: { $0.path == customVol.path }) {
                externalVolumes.append(customVol)
            }
            selectRecoveryDrive(customVol.path)
        }
    }

    func driveBadgeForSourcePath(_ sourcePath: String) -> String {
        for ext in externalVolumes where sourcePath.hasPrefix(ext.path) {
            return "💽 \(ext.name)"
        }
        return "🖥 \(volumeOverview.volumeName)"
    }

    func runRecoveryPreviewScan() async {
        guard !isScanningRecovery else { return }
        isScanningRecovery = true
        refreshExternalVolumes()
        let extURLs = externalVolumes.map { URL(fileURLWithPath: $0.path, isDirectory: true) }
        let containers = customCarveFiles
        let scope: RecoveryDriveScope
        if selectedRecoveryDrivePath == SelectableDriveInfo.allDrivesID {
            scope = .allDrives
        } else if selectedRecoveryDrivePath == SelectableDriveInfo.internalBootID {
            scope = .internalBootOnly
        } else {
            scope = .specificVolume(URL(fileURLWithPath: selectedRecoveryDrivePath, isDirectory: true))
        }

        let found = await Task.detached(priority: .userInitiated) {
            FileRecoveryService.scanRecoverableFiles(
                externalVolumeURLs: extURLs,
                corruptedContainerURLs: containers,
                driveScope: scope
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

    /// Instant macOS QuickLook preview (`qlmanage -p`) so users can visually inspect any duplicate, large file, or deleted Trash file before trashing/recovering!
    func quickPreviewFile(_ path: String) {
        guard FileManager.default.fileExists(atPath: path) else {
            statusBanner = lang == .de ? "⚠️ Vorschau nicht verfügbar (Datei existiert nicht mehr)." : "⚠️ Preview unavailable (file no longer exists)."
            return
        }
        Task.detached(priority: .userInitiated) {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/qlmanage")
            p.arguments = ["-p", path]
            p.standardOutput = Pipe()
            p.standardError = Pipe()
            try? p.run()
        }
    }

    // MARK: - Interactive Visual Space Lens (DaisyDisk-Style Folder Size Drill-Down)

    func loadSpaceLens(at targetPath: String) async {
        guard !isScanningSpaceLens else { return }
        isScanningSpaceLens = true
        spaceLensPath = targetPath
        let url = URL(fileURLWithPath: targetPath, isDirectory: true)
        let scanned = await Task.detached(priority: .userInitiated) {
            DiskScannerService.scanSpaceLensChildren(at: url)
        }.value
        spaceLensNodes = scanned
        isScanningSpaceLens = false
    }

    func navigateSpaceLensUp() {
        let current = URL(fileURLWithPath: spaceLensPath).standardizedFileURL
        let parent = current.deletingLastPathComponent()
        guard parent.path != current.path, !parent.path.isEmpty else { return }
        Task { await loadSpaceLens(at: parent.path) }
    }

    func trashSpaceLensNode(_ node: SpaceLensNode) async {
        if !licenseState.isPaidPro {
            paywallReasonOverride = lang == .de
                ? "Direktes Bereinigen aus der visuellen Space Lens ist in DiskSlim AI Pro (19 € Einmalkauf) enthalten."
                : "Direct cleanup from Visual Space Lens requires DiskSlim AI Pro (€19)."
            showProPaywallSheet = true
            return
        }
        let item = ReclaimableItem(
            id: "spacelens|\(node.path)",
            category: .everydayMac,
            title: node.name,
            subtitle: "Space Lens • \(node.path)",
            path: node.path,
            sizeBytes: node.sizeBytes,
            lastAccessedDate: Date(),
            daysSinceAccess: 0,
            safety: .manualOptIn,
            isSelected: true,
            duplicateGroupHash: nil
        )
        let outcome = await executor.moveSelectedItemsToTrash([item], licenseState: licenseState)
        if outcome.movedCount > 0 {
            self.history = outcome.updatedHistory
            self.licenseState = LicenseService.currentState(freeBytesUsed: outcome.updatedHistory.freeTierBytesUsed)
            spaceLensNodes.removeAll { $0.path == node.path }
            statusBanner = lang == .de
                ? "✓ '\(node.name)' (\(node.formattedSize)) sicher in den Papierkorb verschoben."
                : "✓ Moved '\(node.name)' (\(node.formattedSize)) safely to macOS Trash."
            notifyTopBar()
        } else if let skip = outcome.skippedReasons.first {
            statusBanner = "⚠️ \(skip)"
        }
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

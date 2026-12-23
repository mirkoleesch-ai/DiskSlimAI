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
    case everydayMac
    case aiModels
    case devCaches
    case duplicates
    case proLicense

    var id: String { rawValue }

    var matchingCategory: CleanupCategory? {
        switch self {
        case .everydayMac: return .everydayMac
        case .aiModels: return .aiModels
        case .devCaches: return .devCaches
        case .duplicates: return .duplicates
        case .overview, .proLicense: return nil
        }
    }

    var symbolName: String {
        switch self {
        case .overview: return "internaldrive.fill"
        case .everydayMac: return CleanupCategory.everydayMac.symbolName
        case .aiModels: return CleanupCategory.aiModels.symbolName
        case .devCaches: return CleanupCategory.devCaches.symbolName
        case .duplicates: return CleanupCategory.duplicates.symbolName
        case .proLicense: return "checkmark.seal.fill"
        }
    }

    func title(lang: AppLanguage) -> String {
        switch self {
        case .overview: return L10n.tr("overview", lang: lang)
        case .everydayMac: return L10n.tr("everyday", lang: lang)
        case .aiModels: return L10n.tr("ai_models", lang: lang)
        case .devCaches: return L10n.tr("dev_caches", lang: lang)
        case .duplicates: return L10n.tr("duplicates", lang: lang)
        case .proLicense: return L10n.tr("license_settings", lang: lang)
        }
    }
}

@MainActor
final class DiskSlimViewModel: ObservableObject {
    @Published var selectedSection: SidebarSection = .overview
    @Published var volumeOverview: DiskVolumeOverview = DiskScannerService.readBootVolumeOverview()
    @Published var items: [ReclaimableItem] = []
    @Published var isScanning: Bool = false
    @Published var isCleaning: Bool = false
    @Published var showTrashConfirmation: Bool = false
    @Published var showProPaywallSheet: Bool = false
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

    /// Callback invoked whenever top-bar status text, tone, or tooltip changes.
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

    func items(for section: SidebarSection) -> [ReclaimableItem] {
        guard let cat = section.matchingCategory else { return items }
        return items.filter { $0.category == cat }
    }

    func startTopBarMonitoring() {
        guard !didBootstrap else { return }
        didBootstrap = true
        notifyTopBar()

        Task {
            let loaded = await executor.loadHistory()
            self.history = loaded
            self.licenseState = LicenseService.currentState(freeBytesUsed: loaded.freeTierBytesUsed)
            await runDeepScan()
        }

        // Feather-light volume free-space refresh every 60s (0.0% CPU — single statfs syscall)
        volumeTimer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, !self.isScanning else { return }
                self.volumeOverview = DiskScannerService.readBootVolumeOverview()
                self.notifyTopBar()
            }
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

        let barText: String
        if isScanning {
            barText = " \(freeCompact) \(freeWord) • ⟳"
        } else if reclaim >= 50_000_000 {
            barText = " \(freeCompact) \(freeWord) • ♻︎ \(compactGB(reclaim))"
        } else {
            barText = " \(freeCompact) \(freeWord)"
        }

        let tip: String
        if lang == .de {
            tip = "DiskSlim AI — \(volumeOverview.formattedAvailable) frei auf \(volumeOverview.volumeName) • \(formattedBytes(reclaim)) sicher freigebbar"
        } else {
            tip = "DiskSlim AI — \(volumeOverview.formattedAvailable) free on \(volumeOverview.volumeName) • \(formattedBytes(reclaim)) safely reclaimable"
        }

        onTopBarUpdate?(tone, barText, tip)
    }

    func runDeepScan() async {
        guard !isScanning else { return }
        isScanning = true
        statusBanner = nil
        volumeOverview = DiskScannerService.readBootVolumeOverview()
        notifyTopBar()

        let scanned = await DiskScannerService.performFullScan()
        self.items = scanned
        volumeOverview = DiskScannerService.readBootVolumeOverview()
        isScanning = false
        notifyTopBar()
    }

    func toggleItem(_ itemID: String) {
        guard let idx = items.firstIndex(where: { $0.id == itemID }) else { return }
        items[idx].isSelected.toggle()
    }

    func selectRecommended(in category: CleanupCategory?) {
        for idx in items.indices {
            if let category, items[idx].category != category { continue }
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

    func activateLicense(_ rawKey: String) -> String {
        let res = LicenseService.activateLicenseKey(rawKey, freeBytesUsed: history.freeTierBytesUsed)
        self.licenseState = res.state
        if res.ok {
            showProPaywallSheet = false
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

    func openMacGuardianCompanion() {
        if let url = URL(string: "https://macguardian.baseguard402.xyz") {
            NSWorkspace.shared.open(url)
        }
    }
}

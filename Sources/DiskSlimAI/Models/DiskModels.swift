import Foundation
import SwiftUI

// MARK: - DiskSlim AI Signature Studio Palette (Arctic Glacier Cyan `#0EA5E9` -> Deep Ocean `#0284C7`)

extension Color {
    static let dsIndigo  = Color(red: 0x0E / 255.0, green: 0xA5 / 255.0, blue: 0xE9 / 255.0) // Arctic Glacier Primary
    static let dsBlue    = Color(red: 0x02 / 255.0, green: 0x84 / 255.0, blue: 0xC7 / 255.0) // Deep Glacier Blue
    static let dsCyan    = Color(red: 0x38 / 255.0, green: 0xBD / 255.0, blue: 0xF8 / 255.0) // Frost Mist Accent
    static let dsEmerald = Color(red: 0x10 / 255.0, green: 0xB9 / 255.0, blue: 0x81 / 255.0)
}

// MARK: - Unified Drive Target Selection (For Bereinigung & Recovery Tabs)

struct SelectableDriveInfo: Identifiable, Hashable, Sendable {
    static let internalBootID = "/"
    static let allDrivesID = "__ALL_DRIVES__"

    let id: String
    let name: String
    let path: String
    let isInternalBoot: Bool
    let isAllDrivesAggregate: Bool
    let totalBytes: Int64
    let availableBytes: Int64
    let fileSystemType: String

    var usedBytes: Int64 {
        max(0, totalBytes - availableBytes)
    }

    var usedFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1.0, max(0.0, Double(usedBytes) / Double(totalBytes)))
    }

    var formattedAvailable: String {
        ByteCountFormatter.string(fromByteCount: availableBytes, countStyle: .file)
    }

    var formattedTotal: String {
        ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
    }

    var symbolName: String {
        if isAllDrivesAggregate { return "square.stack.3d.up.fill" }
        return isInternalBoot ? "internaldrive.fill" : "externaldrive.fill"
    }
}

enum RecoveryDriveScope: Equatable, Sendable {
    case allDrives
    case internalBootOnly
    case specificVolume(URL)
}

// MARK: - Storage Categories & Reclaimable Item Models

enum CleanupCategory: String, CaseIterable, Identifiable, Codable, Sendable {
    case everydayMac = "everyday"
    case cookiesAndBrowser = "cookies_browser"
    case aiModels = "ai_models"
    case devCaches = "dev_caches"
    case duplicates = "duplicates"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .everydayMac: return "sparkles.rectangle.stack.fill"
        case .cookiesAndBrowser: return "globe.badge.chevron.backward"
        case .aiModels: return "brain.head.profile"
        case .devCaches: return "hammer.circle.fill"
        case .duplicates: return "doc.on.doc.fill"
        }
    }

    func localizedTitle(lang: AppLanguage) -> String {
        L10n.tr(rawValue, lang: lang)
    }

    func localizedSubtitle(lang: AppLanguage) -> String {
        switch self {
        case .everydayMac: return L10n.tr("sub_everyday", lang: lang)
        case .cookiesAndBrowser: return L10n.tr("sub_cookies", lang: lang)
        case .aiModels: return L10n.tr("sub_ai", lang: lang)
        case .devCaches: return L10n.tr("sub_dev", lang: lang)
        case .duplicates: return L10n.tr("sub_dup", lang: lang)
        }
    }
}

enum SafetyConfidence: String, Codable, Sendable {
    case safeCache = "Safe Cache"
    case reviewUnused = "Review Age"
    case manualOptIn = "Manual Opt-In"
}

struct ReclaimableSubItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let path: String
    let sizeBytes: Int64
    let lastAccessedDate: Date?
    let daysSinceAccess: Int
    let isActiveRecentBuild: Bool
    var isSelected: Bool

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

struct TrashPreviewTarget: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let displayPath: String
    let rawPath: String
    let sizeBytes: Int64
    let category: CleanupCategory
    let associatedExclusivePaths: [String]

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

struct ReclaimableItem: Identifiable, Hashable, Sendable {
    let id: String
    let category: CleanupCategory
    let title: String
    let subtitle: String
    let path: String
    let sizeBytes: Int64
    let lastAccessedDate: Date?
    let daysSinceAccess: Int
    let safety: SafetyConfidence
    var isSelected: Bool
    let duplicateGroupHash: String?
    var associatedPaths: [String] = []
    var subItems: [ReclaimableSubItem] = []

    var hasSubItems: Bool {
        !subItems.isEmpty
    }

    var selectedSubItems: [ReclaimableSubItem] {
        subItems.filter(\.isSelected)
    }

    var effectiveSelectedBytes: Int64 {
        if subItems.isEmpty {
            return isSelected ? sizeBytes : 0
        }
        return selectedSubItems.reduce(0) { $0 + $1.sizeBytes }
    }

    var effectiveSelectedTargetCount: Int {
        if subItems.isEmpty {
            return isSelected ? 1 : 0
        }
        return selectedSubItems.count
    }

    var isPartiallySelected: Bool {
        !subItems.isEmpty && !selectedSubItems.isEmpty && selectedSubItems.count < subItems.count
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }

    var formattedDisplaySize: String {
        guard !subItems.isEmpty else { return formattedSize }
        let sel = selectedSubItems
        if sel.isEmpty || sel.count == subItems.count {
            return formattedSize
        }
        let selStr = ByteCountFormatter.string(fromByteCount: effectiveSelectedBytes, countStyle: .file)
        return "\(selStr) / \(formattedSize)"
    }
}

struct SpaceLensNode: Identifiable, Hashable, Sendable {
    var id: String { path }
    let name: String
    let path: String
    let isDirectory: Bool
    let sizeBytes: Int64
    let fractionOfParent: Double

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

struct DiskVolumeOverview: Sendable, Equatable {
    var volumeName: String = "Macintosh HD"
    var totalBytes: Int64 = 500_000_000_000
    var availableBytes: Int64 = 120_000_000_000

    var usedBytes: Int64 {
        max(0, totalBytes - availableBytes)
    }

    var usedFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1.0, max(0.0, Double(usedBytes) / Double(totalBytes)))
    }

    var formattedTotal: String {
        ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
    }

    var formattedAvailable: String {
        ByteCountFormatter.string(fromByteCount: availableBytes, countStyle: .file)
    }

    var formattedUsed: String {
        ByteCountFormatter.string(fromByteCount: usedBytes, countStyle: .file)
    }
}

struct CleanupHistoryState: Codable, Sendable {
    var totalBytesReclaimedLifetime: Int64 = 0
    var freeTierBytesUsed: Int64 = 0
    var totalCleanupRuns: Int = 0
    var lastCleanupISO: String? = nil
}

// MARK: - MacGuardian AI Two-App Ecosystem Cooperation Models

struct MacGuardianCoopStatus: Sendable, Equatable {
    var isInstalled: Bool = false
    var isRunning: Bool = false
    var appBundlePath: String? = nil
    var installedVersion: String? = nil
    var loggedIncidentsCount: Int = 0
    var dynamicSignatureCount: Int = 0
    var extraSuspiciousMarkers: [String] = []

    var shouldRecommendDownload: Bool {
        !isInstalled
    }
}

// MARK: - Intelligent Search Models (`SmartSearchEngine`)

struct SmartSearchResultItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let locationLabel: String
    let path: String
    let sizeBytes: Int64
    let daysOld: Int
    let kindBadge: String
    let safety: SafetyConfidence
    var isSelected: Bool

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

// MARK: - External Hard Drive / USB / SD Security + Cleanup Models

struct ExternalVolumeInfo: Identifiable, Hashable, Sendable {
    var id: String { path }
    let name: String
    let path: String
    let totalBytes: Int64
    let availableBytes: Int64
    let fileSystemType: String

    var formattedAvailable: String {
        ByteCountFormatter.string(fromByteCount: availableBytes, countStyle: .file)
    }

    var formattedTotal: String {
        ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
    }
}

struct ExternalThreatFinding: Identifiable, Hashable, Sendable {
    let id: String
    let fileName: String
    let originalPath: String
    let threatType: String
    let detail: String
    var isNeutralized: Bool
    var quarantinePath: String?
}

struct ExternalDriveScanReport: Sendable, Equatable {
    let volume: ExternalVolumeInfo
    let scannedAt: Date
    let cooperatedWithMacGuardian: Bool
    let recommendMacGuardianDownload: Bool
    var securityPrecheckCompleted: Bool
    var threats: [ExternalThreatFinding]
    var threatsNeutralizedCount: Int
    var reclaimableItems: [ReclaimableItem]

    var totalReclaimableBytes: Int64 {
        reclaimableItems.reduce(0) { $0 + $1.sizeBytes }
    }

    var hasUnresolvedThreats: Bool {
        threats.contains { !$0.isNeutralized }
    }
}

// MARK: - Paid-Surcharge File Recovery & Binary Reconstruction Models

enum RecoverySourceKind: String, Codable, Sendable {
    case localTrash = "macOS Trash"
    case externalTrash = "External Drive .Trashes"
    case autosaveBuffer = "Orphaned AutoSave / Temp"
    case carvedMagicBytes = "Deep Binary Reconstruction"
    case apfsSnapshotInfo = "APFS Local Snapshot"

    func localizedLabel(lang: AppLanguage) -> String {
        switch self {
        case .localTrash:
            return lang == .de ? "Gelöscht (Papierkorb)" : "Deleted (macOS Trash)"
        case .externalTrash:
            return lang == .de ? "Externe Festplatte (.Trashes)" : "External Drive (.Trashes)"
        case .autosaveBuffer:
            return lang == .de ? "Verwaister AutoSave / Crash-Puffer" : "Orphaned AutoSave / Crash Buffer"
        case .carvedMagicBytes:
            return lang == .de ? "Binär-Rekonstruktion (Magic-Bytes)" : "Binary Reconstruction (Magic-Bytes)"
        case .apfsSnapshotInfo:
            return lang == .de ? "Lokaler APFS-Snapshot" : "Local APFS Snapshot"
        }
    }
}

struct RecoverableFileItem: Identifiable, Hashable, Sendable {
    let id: String
    let fileName: String
    let fileExtension: String
    let sizeBytes: Int64
    let originSource: RecoverySourceKind
    let sourcePath: String
    let carveOffset: Int?
    let carveLength: Int?
    let integrityPercent: Int
    let deletedOrModifiedDate: Date?
    var isSelected: Bool

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

// MARK: - Commercial License Models (5-Day Restricted Free Trial • €19 Pro Cleaner • €34 Pro+ Recovery • €49 Suite Bundle)

enum DiskSlimPlan: String, Codable, Sendable {
    case restrictedTrial = "5-Day Free Trial (Limited)"
    case trialExpired = "Free Read-Only (Trial Ended)"
    case proLifetime = "Pro Cleaner"
    case proTeam = "Pro Cleaner Team (3 Macs)"
    case proPlusRecovery = "Pro+ Data Recovery"
    case proTeamRecovery = "Pro Team + Recovery (3 Macs)"
    case macSuiteBundle = "Mac Power-Suite Bundle"
}

struct DiskSlimLicenseState: Sendable, Equatable {
    static let freeQuotaBytes: Int64 = 2 * 1024 * 1024 * 1024 // 2.0 GiB cap during 5-day restricted trial
    static let trialDurationDays: Int = 5

    /// Categories unlocked during the 5-day restricted trial (AI Models, Dev/Build, Duplicates & External Drives require Pro!)
    static let trialAllowedCategories: Set<CleanupCategory> = [.everydayMac, .cookiesAndBrowser]

    var plan: DiskSlimPlan = .restrictedTrial
    var trialDaysRemaining: Int = 5
    var licensedEmail: String? = nil
    var licenseKeyMasked: String? = nil
    var freeBytesUsed: Int64 = 0
    var validationMessage: String = "5-Day Free Trial (Limited: Everyday & Browser Caches up to 2.0 GB). Unlock AI Models, Xcode, Duplicates & External Drives with Pro (€19)."

    /// Unlocks all 5 cleanup categories without 2 GB cap + external drive cleanup.
    var isPaidPro: Bool {
        switch plan {
        case .restrictedTrial, .trialExpired:
            return false
        case .proLifetime, .proTeam, .proPlusRecovery, .proTeamRecovery, .macSuiteBundle:
            return true
        }
    }

    var isTrialExpired: Bool {
        plan == .trialExpired
    }

    /// Checks whether cleaning items in a specific category is permitted under the current plan.
    func canCleanCategory(_ category: CleanupCategory) -> Bool {
        if isPaidPro { return true }
        if plan == .trialExpired { return false }
        return Self.trialAllowedCategories.contains(category)
    }

    /// Strictly requires the paid Recovery surcharge tier (`DSREC-…` / `pro_recovery` / `MSBUN-…` Ultimate Suite).
    var isRecoveryUnlocked: Bool {
        switch plan {
        case .proPlusRecovery, .proTeamRecovery, .macSuiteBundle:
            return true
        case .restrictedTrial, .trialExpired, .proLifetime, .proTeam:
            return false
        }
    }

    var freeBytesRemaining: Int64 {
        if plan == .trialExpired { return 0 }
        return max(0, Self.freeQuotaBytes - freeBytesUsed)
    }

    var formattedFreeRemaining: String {
        ByteCountFormatter.string(fromByteCount: freeBytesRemaining, countStyle: .file)
    }
}

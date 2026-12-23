import Foundation

// MARK: - Storage Categories & Reclaimable Item Models

enum CleanupCategory: String, CaseIterable, Identifiable, Codable, Sendable {
    case everydayMac = "everyday"
    case aiModels = "ai_models"
    case devCaches = "dev_caches"
    case duplicates = "duplicates"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .everydayMac: return "sparkles.rectangle.stack.fill"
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
        case .everydayMac:
            return lang == .de
                ? "App-Caches, alte .dmg/.pkg-Installer, Logs & Browser-Ballast"
                : "Safe app caches, old .dmg/.pkg installers, crash logs & browser bloat"
        case .aiModels:
            return lang == .de
                ? "Ollama, HuggingFace, LM Studio, MLX & Whisper/PyTorch-Modelle"
                : "Ollama blobs, HuggingFace Hub, LM Studio, MLX & Whisper/PyTorch caches"
        case .devCaches:
            return lang == .de
                ? "Xcode DerivedData, alte node_modules, SwiftPM, Homebrew & pip/uv"
                : "Xcode DerivedData, stale node_modules, SwiftPM, Homebrew & pip/uv caches"
        case .duplicates:
            return lang == .de
                ? "Exakte SHA-256-Duplikate ≥ 15 MB (Original bleibt immer geschützt)"
                : "Exact SHA-256 duplicate files ≥ 15 MB (original copy stays locked & safe)"
        }
    }
}

enum SafetyConfidence: String, Codable, Sendable {
    case safeCache = "Safe Cache"
    case reviewUnused = "Review Age"
    case manualOptIn = "Manual Opt-In"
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

// MARK: - Commercial License Models (2 GB Free Cleanup + €19 Lifetime Pro)

enum DiskSlimPlan: String, Codable, Sendable {
    case freeStarter = "Free (2 GB Quota)"
    case proLifetime = "Pro Lifetime"
    case proTeam = "Pro Team (3 Macs)"
    case macSuiteBundle = "Mac Power-Suite Bundle"
}

struct DiskSlimLicenseState: Sendable, Equatable {
    static let freeQuotaBytes: Int64 = 2 * 1024 * 1024 * 1024 // 2.0 GiB free real cleanup out of the box!

    var plan: DiskSlimPlan = .freeStarter
    var licensedEmail: String? = nil
    var licenseKeyMasked: String? = nil
    var freeBytesUsed: Int64 = 0
    var validationMessage: String = "2.0 GB free cleanup included — unlock unlimited 1-click cleanup for €19 one-time (no subscription)."

    var isPaidPro: Bool {
        plan == .proLifetime || plan == .proTeam || plan == .macSuiteBundle
    }

    var freeBytesRemaining: Int64 {
        max(0, Self.freeQuotaBytes - freeBytesUsed)
    }

    var formattedFreeRemaining: String {
        ByteCountFormatter.string(fromByteCount: freeBytesRemaining, countStyle: .file)
    }
}

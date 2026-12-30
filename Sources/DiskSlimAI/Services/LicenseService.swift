import CryptoKit
import Foundation

/// Cryptographic Copy-Protected Ed25519 License Engine for DiskSlim AI (`LicenseService.swift`):
/// - Zero plaintext public key in Mach-O binary (`CopyProtectionGuard.assembledPublisherPublicKeyData()`).
/// - Hardware-bound `ThisDeviceOnly` Keychain sealing (`IOPlatformUUID` HMAC) + runtime Mach-O code-signature integrity check.
/// - Optional air-gapped hardware-locked keys (`payload.hw` pinned to Mac Device Code).
/// - Online seat-limit (`1` Mac vs `3` Macs) & piracy-revocation enforcement with graceful offline fallback.
enum LicenseService {
    static let productID = "com.diskslim.ai"
    private static let trialDefaultsKey = "ds_trial_started_at_ts"
    static let purchaseCheckoutURL = URL(string: "https://macguardian.baseguard402.xyz/diskslim#pricing")!
    static let recoveryAddonCheckoutURL = URL(string: "https://macguardian.baseguard402.xyz/diskslim#recovery-addon")!

    private struct SignedPayload: Codable {
        let v: Int
        let product: String
        let email: String
        let plan: String
        let seats: Int?
        let hw: String?
        let issued_at: String
        let expires_at: String?
    }

    static func currentState(freeBytesUsed: Int64) -> DiskSlimLicenseState {
        #if MAC_APP_STORE
        let remStr = ByteCountFormatter.string(
            fromByteCount: max(0, DiskSlimLicenseState.freeQuotaBytes - freeBytesUsed),
            countStyle: .file
        )
        return DiskSlimLicenseState(
            plan: .restrictedTrial,
            trialDaysRemaining: 5,
            licensedEmail: nil,
            licenseKeyMasked: nil,
            freeBytesUsed: freeBytesUsed,
            validationMessage: "Free Basis-Kontingent (\(remStr) von 2,0 GB frei). Schalte DiskSlim AI Universal Pro für Mac, iPhone & iPad im App Store frei."
        )
        #else
        guard CopyProtectionGuard.verifyRuntimeBundleIntegrity(expectedBundleID: productID) else {
            return DiskSlimLicenseState(
                plan: .trialExpired,
                trialDaysRemaining: 0,
                licensedEmail: nil,
                licenseKeyMasked: nil,
                freeBytesUsed: freeBytesUsed,
                validationMessage: "Bundle signature integrity check failed — modified binary runs in Read-Only mode."
            )
        }

        if let stored = KeychainHelper.loadLicenseToken(),
           let verified = verifyOfflineEd25519Token(stored, freeBytesUsed: freeBytesUsed) {
            return verified
        }

        let remDays = computeRemainingTrialDays()
        if remDays > 0 {
            let remStr = ByteCountFormatter.string(
                fromByteCount: max(0, DiskSlimLicenseState.freeQuotaBytes - freeBytesUsed),
                countStyle: .file
            )
            return DiskSlimLicenseState(
                plan: .restrictedTrial,
                trialDaysRemaining: remDays,
                licensedEmail: nil,
                licenseKeyMasked: nil,
                freeBytesUsed: freeBytesUsed,
                validationMessage: "\(remDays)d Restricted Free Trial (\(remStr) of 2.0 GB Basic Cache cleanup left). AI Models, Xcode, Duplicates & External Drives require Pro (€19) • Recovery +€15."
            )
        } else {
            return DiskSlimLicenseState(
                plan: .trialExpired,
                trialDaysRemaining: 0,
                licensedEmail: nil,
                licenseKeyMasked: nil,
                freeBytesUsed: freeBytesUsed,
                validationMessage: "5-Day Free Trial ended (Read-Only Scanner active). Unlock unlimited Pro Cleaner (€19) or Pro+ Data Recovery (€34) — no subscription."
            )
        }
        #endif
    }

    private static func computeRemainingTrialDays() -> Int {
        let nowTS = Date().timeIntervalSince1970
        let defaultsTS = UserDefaults.standard.double(forKey: trialDefaultsKey)
        let synced = KeychainHelper.syncMonotonicTrialTimestamps(defaultsStartTS: defaultsTS, nowTS: nowTS)
        if defaultsTS <= 0 || synced.firstSeen < defaultsTS {
            UserDefaults.standard.set(synced.firstSeen, forKey: trialDefaultsKey)
        }
        let elapsedDays = Int(max(0, synced.effectiveNow - synced.firstSeen)) / 86_400
        return max(0, DiskSlimLicenseState.trialDurationDays - elapsedDays)
    }

    static func activateLicenseKeyAsync(_ rawInput: String, freeBytesUsed: Int64) async -> (ok: Bool, state: DiskSlimLicenseState, message: String) {
        let cleaned = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else {
            return (false, currentState(freeBytesUsed: freeBytesUsed), "Please enter a valid license key (DSPRO-…, DSREC-…, or MSBUN-…).")
        }
        guard CopyProtectionGuard.verifyRuntimeBundleIntegrity(expectedBundleID: productID) else {
            return (false, currentState(freeBytesUsed: freeBytesUsed), "Binary integrity violation detected.")
        }
        guard let verified = verifyOfflineEd25519Token(cleaned, freeBytesUsed: freeBytesUsed) else {
            return (
                false,
                currentState(freeBytesUsed: freeBytesUsed),
                "Invalid signature or hardware mismatch. Expected a genuine key for this Mac (DSPRO-…, DSREC-…, or MSBUN-…)."
            )
        }

        // Enforce online seat cap (1 Mac / 3 Macs) & piracy revocation list (gracefully allows air-gapped offline Macs)
        let seatDecision = await CopyProtectionGuard.verifyOnlineSeatAndRevocation(
            token: cleaned,
            productID: productID
        )
        switch seatDecision {
        case .deniedRevoked(let reason):
            return (false, currentState(freeBytesUsed: freeBytesUsed), "Copy Protection: \(reason)")
        case .deniedSeatLimitReached(let active, let maxSeats):
            return (
                false,
                currentState(freeBytesUsed: freeBytesUsed),
                "Copy Protection: Seat limit reached (\(active)/\(maxSeats) Macs already activated for this key)."
            )
        case .allowedOnline, .offlineGraceAllowed:
            break
        }

        do {
            try KeychainHelper.saveLicenseToken(cleaned)
            let recNote = verified.isRecoveryUnlocked ? " (incl. Data Recovery & Reconstruction ✓)" : " (Cleaner Pro ✓)"
            return (true, verified, "DiskSlim AI \(verified.plan.rawValue)\(recNote) hardware-bound to this Mac (\(verified.licensedEmail ?? "Pro")).")
        } catch {
            return (false, currentState(freeBytesUsed: freeBytesUsed), "Keychain error: \(error.localizedDescription)")
        }
    }

    static func deactivateLicense(freeBytesUsed: Int64) -> DiskSlimLicenseState {
        KeychainHelper.deleteLicenseToken()
        return currentState(freeBytesUsed: freeBytesUsed)
    }

    static func verifyOfflineEd25519Token(
        _ rawToken: String,
        freeBytesUsed: Int64 = 0,
        overrideMachineUUID: String? = nil
    ) -> DiskSlimLicenseState? {
        let trimmed = rawToken.trimmingCharacters(in: .whitespacesAndNewlines)
        let upper = trimmed.uppercased()
        let isRecoveryPrefix = upper.hasPrefix("DSREC-")
        let body: String
        if upper.hasPrefix("DSPRO-") || isRecoveryPrefix || upper.hasPrefix("MSBUN-") {
            body = String(trimmed.dropFirst(6))
        } else {
            return nil
        }

        let pubKeyData = CopyProtectionGuard.assembledPublisherPublicKeyData()
        let parts = body.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2,
              let payloadData = decodeBase64URL(parts[0]),
              let sigData = decodeBase64URL(parts[1]),
              sigData.count == 64,
              let pubKey = try? Curve25519.Signing.PublicKey(rawRepresentation: pubKeyData),
              pubKey.isValidSignature(sigData, for: payloadData),
              let payload = try? JSONDecoder().decode(SignedPayload.self, from: payloadData) else {
            return nil
        }

        let isSingleProduct = (payload.product == "com.diskslim.ai")
        let isRecoveryProduct = (payload.product == "com.diskslim.ai.recovery")
        let isSuiteBundle = (payload.product == "com.mirkoleesch.macsuite.bundle")
        guard isSingleProduct || isRecoveryProduct || isSuiteBundle else {
            return nil
        }

        // Enforce optional hardware-lock pin (`payload.hw`) if issued for a specific Device Code
        guard CopyProtectionGuard.matchesOptionalHardwarePin(
            payloadHardwareClaim: payload.hw,
            productID: productID,
            overrideMachineUUID: overrideMachineUUID
        ) else {
            return nil
        }

        let signedHasRecovery = isSuiteBundle
            || isRecoveryProduct
            || payload.plan == "pro_recovery"
            || payload.plan == "pro_team_recovery"
            || payload.plan == "suite_ultimate"
        if isRecoveryPrefix && !signedHasRecovery {
            return nil
        }

        if let expISO = payload.expires_at, !expISO.isEmpty {
            let fmt = ISO8601DateFormatter()
            if let expDate = fmt.date(from: expISO), expDate < Date() {
                return nil
            }
        }

        let isTeam = payload.plan.contains("team") || (payload.seats ?? 1) >= 3
        let resolvedPlan: DiskSlimPlan
        if isSuiteBundle {
            resolvedPlan = .macSuiteBundle
        } else if signedHasRecovery {
            resolvedPlan = isTeam ? .proTeamRecovery : .proPlusRecovery
        } else if isTeam {
            resolvedPlan = .proTeam
        } else {
            resolvedPlan = .proLifetime
        }

        let seats = payload.seats ?? (isTeam ? 3 : 1)
        let recoveryBadge = resolvedPlan == .proPlusRecovery || resolvedPlan == .proTeamRecovery || resolvedPlan == .macSuiteBundle
            ? " • Data Recovery Unlocked ✓"
            : " • File Recovery Add-On optional (+€15)"
        return DiskSlimLicenseState(
            plan: resolvedPlan,
            trialDaysRemaining: 0,
            licensedEmail: payload.email,
            licenseKeyMasked: maskKey(trimmed),
            freeBytesUsed: freeBytesUsed,
            validationMessage: "Hardware-bound Ed25519 license (\(seats) Mac\(seats == 1 ? "" : "s") • Lifetime\(recoveryBadge))."
        )
    }

    private static func maskKey(_ s: String) -> String {
        guard s.count > 18 else { return s }
        return "\(s.prefix(12))…\(s.suffix(6))"
    }

    private static func decodeBase64URL(_ input: String) -> Data? {
        var b64 = input.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        let rem = b64.count % 4
        if rem > 0 { b64.append(String(repeating: "=", count: 4 - rem)) }
        return Data(base64Encoded: b64)
    }
}

import CryptoKit
import Foundation

/// Cryptographic Offline Ed25519 License Engine for DiskSlim AI (`DSPRO-…` & `MSBUN-…` Bundle).
enum LicenseService {
    /// Mirko Leesch Publisher 32-byte Ed25519 public key (shared across MacGuardian & DiskSlim Suite;
    /// signed JSON `product` claim strictly isolates single-app vs. suite bundle licenses).
    static let publicKeyHex = "a6fed468d9c4f4f74d2a594db0cbf5ad6aa09c4e49aedd1ac7273923c5ec69bb"

    static let purchaseCheckoutURL = URL(string: "https://macguardian.baseguard402.xyz/diskslim#pricing")!

    private struct SignedPayload: Codable {
        let v: Int
        let product: String
        let email: String
        let plan: String
        let seats: Int?
        let issued_at: String
        let expires_at: String?
    }

    static func currentState(freeBytesUsed: Int64) -> DiskSlimLicenseState {
        if let stored = KeychainHelper.loadLicenseToken(),
           let verified = verifyOfflineEd25519Token(stored, freeBytesUsed: freeBytesUsed) {
            return verified
        }
        let remStr = ByteCountFormatter.string(
            fromByteCount: max(0, DiskSlimLicenseState.freeQuotaBytes - freeBytesUsed),
            countStyle: .file
        )
        return DiskSlimLicenseState(
            plan: .freeStarter,
            licensedEmail: nil,
            licenseKeyMasked: nil,
            freeBytesUsed: freeBytesUsed,
            validationMessage: "Free Starter active (\(remStr) of 2.0 GB free cleanup left). Unlock unlimited lifetime cleanup for €19 — no subscription."
        )
    }

    static func activateLicenseKey(_ rawInput: String, freeBytesUsed: Int64) -> (ok: Bool, state: DiskSlimLicenseState, message: String) {
        let cleaned = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else {
            return (false, currentState(freeBytesUsed: freeBytesUsed), "Please enter a valid license key (DSPRO-… or MSBUN-…).")
        }
        guard let verified = verifyOfflineEd25519Token(cleaned, freeBytesUsed: freeBytesUsed) else {
            return (
                false,
                currentState(freeBytesUsed: freeBytesUsed),
                "Invalid or mismatched signature. Expected a DiskSlim AI key (DSPRO-…) or Mac Suite Bundle key (MSBUN-…)."
            )
        }
        do {
            try KeychainHelper.saveLicenseToken(cleaned)
            return (true, verified, "DiskSlim AI \(verified.plan.rawValue) activated offline (\(verified.licensedEmail ?? "Pro")).")
        } catch {
            return (false, currentState(freeBytesUsed: freeBytesUsed), "Keychain error: \(error.localizedDescription)")
        }
    }

    static func deactivateLicense(freeBytesUsed: Int64) -> DiskSlimLicenseState {
        KeychainHelper.deleteLicenseToken()
        return currentState(freeBytesUsed: freeBytesUsed)
    }

    static func verifyOfflineEd25519Token(_ rawToken: String, freeBytesUsed: Int64 = 0) -> DiskSlimLicenseState? {
        let trimmed = rawToken.trimmingCharacters(in: .whitespacesAndNewlines)
        let upper = trimmed.uppercased()
        let body: String
        if upper.hasPrefix("DSPRO-") {
            body = String(trimmed.dropFirst(6))
        } else if upper.hasPrefix("MSBUN-") {
            body = String(trimmed.dropFirst(6))
        } else {
            return nil
        }

        let parts = body.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2,
              let payloadData = decodeBase64URL(parts[0]),
              let sigData = decodeBase64URL(parts[1]),
              sigData.count == 64,
              let pubKeyData = hexToData(publicKeyHex),
              let pubKey = try? Curve25519.Signing.PublicKey(rawRepresentation: pubKeyData),
              pubKey.isValidSignature(sigData, for: payloadData),
              let payload = try? JSONDecoder().decode(SignedPayload.self, from: payloadData) else {
            return nil
        }

        // Strict product scope check: only DiskSlim AI or Mac Power-Suite Bundle keys are accepted
        let isSingleProduct = (payload.product == "com.diskslim.ai")
        let isSuiteBundle = (payload.product == "com.mirkoleesch.macsuite.bundle")
        guard isSingleProduct || isSuiteBundle else {
            return nil
        }

        if let expISO = payload.expires_at, !expISO.isEmpty {
            let fmt = ISO8601DateFormatter()
            if let expDate = fmt.date(from: expISO), expDate < Date() {
                return nil
            }
        }

        let resolvedPlan: DiskSlimPlan
        if isSuiteBundle {
            resolvedPlan = .macSuiteBundle
        } else if payload.plan == "pro_team" || (payload.seats ?? 1) >= 3 {
            resolvedPlan = .proTeam
        } else {
            resolvedPlan = .proLifetime
        }

        let seats = payload.seats ?? (resolvedPlan == .proTeam ? 3 : 1)
        return DiskSlimLicenseState(
            plan: resolvedPlan,
            licensedEmail: payload.email,
            licenseKeyMasked: maskKey(trimmed),
            freeBytesUsed: freeBytesUsed,
            validationMessage: "Verified offline via Apple CryptoKit Ed25519 (\(seats) Mac\(seats == 1 ? "" : "s") • Lifetime • Zero Telemetry)."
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

    private static func hexToData(_ hex: String) -> Data? {
        let clean = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count % 2 == 0 else { return nil }
        var out = Data(capacity: clean.count / 2)
        var idx = clean.startIndex
        while idx < clean.endIndex {
            let nxt = clean.index(idx, offsetBy: 2)
            guard let byte = UInt8(clean[idx..<nxt], radix: 16) else { return nil }
            out.append(byte)
            idx = nxt
        }
        return out
    }
}

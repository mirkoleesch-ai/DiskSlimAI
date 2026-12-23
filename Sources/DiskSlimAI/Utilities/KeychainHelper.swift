import Foundation
import Security

enum KeychainHelper {
    private static let service = "com.diskslim.ai"
    private static let productID = "com.diskslim.ai"
    private static let sealedLicenseAccount = "dspro_hw_sealed_license_v2"
    private static let legacyLicenseAccount = "dspro_ed25519_license"
    private static let freeQuotaHighWaterAccount = "ds_hw_free_quota_hwm_v2"
    private static let trialAnchorAccount = "ds_hw_trial_anchor_v2"

    // MARK: - Hardware-Sealed License Storage (`ThisDeviceOnly` + `IOPlatformUUID` HMAC)

    static func saveLicenseToken(_ token: String) throws {
        guard let sealed = CopyProtectionGuard.sealStringForThisMachine(
            token,
            slot: "license",
            productID: productID
        ) else {
            throw NSError(domain: "KeychainHelper", code: -1)
        }
        try writeThisDeviceOnlyItem(data: sealed, account: sealedLicenseAccount)
        // Clean up any legacy non-device-bound item
        deleteItem(account: legacyLicenseAccount)
    }

    static func loadLicenseToken() -> String? {
        if let sealedData = readItem(account: sealedLicenseAccount) {
            // If copied from another Mac, `unsealStringForThisMachine` returns `nil`!
            return CopyProtectionGuard.unsealStringForThisMachine(
                sealedData,
                slot: "license",
                productID: productID
            )
        }
        // Seamless one-time upgrade for an honest existing install on THIS Mac
        if let legacyData = readItem(account: legacyLicenseAccount),
           let legacyTok = String(data: legacyData, encoding: .utf8),
           !legacyTok.isEmpty {
            try? saveLicenseToken(legacyTok)
            return legacyTok
        }
        return nil
    }

    static func deleteLicenseToken() {
        deleteItem(account: sealedLicenseAccount)
        deleteItem(account: legacyLicenseAccount)
    }

    // MARK: - Anti-Reset Free-Quota High-Water Mark (Defeats deleting `cleanup_history.json`)

    static func recordFreeQuotaHighWaterMark(_ bytesUsed: Int64) {
        let current = loadFreeQuotaHighWaterMark()
        let monotonic = max(current, max(0, bytesUsed))
        guard let sealed = CopyProtectionGuard.sealStringForThisMachine(
            String(monotonic),
            slot: "free_quota_hwm",
            productID: productID
        ) else { return }
        try? writeThisDeviceOnlyItem(data: sealed, account: freeQuotaHighWaterAccount)
    }

    static func loadFreeQuotaHighWaterMark() -> Int64 {
        guard let raw = readItem(account: freeQuotaHighWaterAccount),
              let str = CopyProtectionGuard.unsealStringForThisMachine(
                  raw,
                  slot: "free_quota_hwm",
                  productID: productID
              ),
              let val = Int64(str) else {
            return 0
        }
        return max(0, val)
    }

    // MARK: - Anti-Reset 5-Day Restricted Trial Anchor (Defeats `defaults delete` & Clock Rollback)

    static func syncMonotonicTrialTimestamps(defaultsStartTS: TimeInterval, nowTS: TimeInterval) -> (firstSeen: TimeInterval, effectiveNow: TimeInterval) {
        var firstSeen = defaultsStartTS > 1_000_000_000 ? defaultsStartTS : nowTS
        var highWaterNow = nowTS

        if let raw = readItem(account: trialAnchorAccount),
           let unsealed = CopyProtectionGuard.unsealStringForThisMachine(
               raw,
               slot: "trial_anchor",
               productID: productID
           ) {
            let parts = unsealed.split(separator: "|").compactMap { Double($0) }
            if parts.count == 2 {
                if parts[0] > 1_000_000_000 {
                    firstSeen = min(firstSeen, parts[0])
                }
                highWaterNow = max(highWaterNow, parts[1])
            }
        }

        let payload = "\(Int64(firstSeen))|\(Int64(highWaterNow))"
        if let sealed = CopyProtectionGuard.sealStringForThisMachine(
            payload,
            slot: "trial_anchor",
            productID: productID
        ) {
            try? writeThisDeviceOnlyItem(data: sealed, account: trialAnchorAccount)
        }
        return (firstSeen, highWaterNow)
    }

    // MARK: - Low-Level `ThisDeviceOnly` Keychain Operations

    private static func writeThisDeviceOnlyItem(data: Data, account: String) throws {
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(baseQuery as CFDictionary)

        var addQuery = baseQuery
        addQuery[kSecValueData as String] = data
        // `ThisDeviceOnly` prevents Keychain export / iCloud Keychain sync / Migration Assistant cloning!
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(addQuery as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw NSError(domain: "KeychainHelper", code: Int(status))
        }
    }

    private static func readItem(account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return data
    }

    private static func deleteItem(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

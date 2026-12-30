import CryptoKit
import Darwin
import Foundation
import IOKit
import Security

enum SeatCheckDecision: Sendable, Equatable {
    case allowedOnline(activeSeats: Int, maxSeats: Int)
    case offlineGraceAllowed
    case deniedRevoked(reason: String)
    case deniedSeatLimitReached(activeSeats: Int, maxSeats: Int)
}

/// Commercial 5-Layer Copy-Protection, Hardware-Binding & Anti-Tamper Engine (`CopyProtectionGuard.swift`).
///
/// Protections:
/// 1. **Zero-Plaintext Ed25519 Public Key**: Reconstructs the 32-byte publisher public key at runtime
///    from split XOR shards + positional keystream so `strings` and hex-scanners find zero key literals.
/// 2. **Hardware Machine Sealing (`IOPlatformUUID` + `ThisDeviceOnly` Keychain + `HMAC-SHA256`)**:
///    Activated licenses, free-trial start timestamps, and free-tier byte quotas are cryptographically
///    bound to the Mac's immutable `IOPlatformUUID` — copying `.plist`, `Application Support`, or
///    Keychain items to another Mac immediately invalidates the HMAC seal.
/// 3. **Optional Air-Gapped Hardware-Pinned Keys (`payload.hw`)**: Supports pinning a signed key
///    directly to a Mac's `shortDeviceCode`.
/// 4. **Runtime Mach-O Code-Signature Integrity & `PT_DENY_ATTACH` Anti-Debugger**: Detects post-build
///    binary hex-patching via `SecCodeCheckValidity` and blocks `lldb`/`gdb` attachment in release `.app` bundles.
/// 5. **Online Seat-Limit & Leaked-Key Revocation Check** (with graceful offline fallback for air-gapped buyers).
enum CopyProtectionGuard {

    private static let seatVerifyEndpoint = URL(string: "https://macguardian.baseguard402.xyz/api/v1/suite/license/activate-seat")!

    // Split XOR-masked shards of the 32-byte Ed25519 publisher public key (no contiguous hex/raw key in binary!)
    private static let pubShardA: [UInt8] = [
        0xD3, 0xC1, 0x45, 0xEB, 0x76, 0x9E, 0x81, 0x8C,
        0xBE, 0xB1, 0x70, 0x5D, 0x94, 0xF8, 0xF3, 0x12,
        0x6B, 0xDC, 0x51, 0x9D, 0x77, 0xC6, 0x93, 0x29,
        0x34, 0x18, 0x9E, 0x9B, 0x54, 0x89, 0x3E, 0x7B,
    ]

    private static let pubShardB: [UInt8] = [
        0x28, 0xBD, 0x36, 0x4F, 0x5E, 0x4C, 0x4E, 0x1B,
        0x76, 0x31, 0xE6, 0xE4, 0x3D, 0x0D, 0x65, 0x37,
        0xAC, 0xAE, 0x3A, 0xCF, 0x7F, 0x0E, 0xC5, 0x83,
        0x26, 0xC5, 0xB8, 0xFC, 0xF8, 0xEB, 0xE4, 0x18,
    ]

    // MARK: - 1. Obfuscated Publisher Key Reconstruction

    static func assembledPublisherPublicKeyData() -> Data {
        var raw = [UInt8](repeating: 0, count: 32)
        for i in 0..<32 {
            let rot = UInt8(((i &* 37) &+ 0x5D) & 0xFF)
            raw[i] = pubShardA[i] ^ pubShardB[i] ^ rot
        }
        return Data(raw)
    }

    // MARK: - 2. Immutable Mac Hardware Identity (`IOPlatformUUID`)

    static func hardwareMachineUUID() -> String {
        // 1. Primary: Kernel `gethostuuid` syscall (returns hardware IOPlatformUUID reliably even inside App Sandbox!)
        var uuidBytes = [UInt8](repeating: 0, count: 16)
        var wait = timespec(tv_sec: 1, tv_nsec: 0)
        if Darwin.gethostuuid(&uuidBytes, &wait) == 0 {
            let str = NSUUID(uuidBytes: uuidBytes).uuidString.uppercased()
            if !str.isEmpty && str != "00000000-0000-0000-0000-000000000000" {
                return str
            }
        }
        // 2. Fallback: IORegistry `IOPlatformExpertDevice`
        let expert = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPlatformExpertDevice"))
        guard expert != 0 else { return "FALLBACK-MAC-HW" }
        defer { IOObjectRelease(expert) }

        if let cfProp = IORegistryEntryCreateCFProperty(expert, "IOPlatformUUID" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue(),
           let uuid = cfProp as? String,
           !uuid.isEmpty {
            return uuid.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        }
        return "FALLBACK-MAC-HW"
    }

    /// Non-reversible SHA-256 seat identifier (`64` hex chars) — zero PII leaves the Mac.
    static func anonymizedSeatHardwareHash(productID: String, overrideMachineUUID: String? = nil) -> String {
        let hw = (overrideMachineUUID ?? hardwareMachineUUID()).uppercased()
        let material = "mirkoleesch.seat.v1|\(productID)|\(hw)"
        let digest = SHA256.hash(data: Data(material.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// Human-readable 12-char Device Code (`XXXX-XXXX-XXXX`) for optional offline hardware-locked licenses (`payload.hw`).
    static func shortDeviceCode(productID: String, overrideMachineUUID: String? = nil) -> String {
        let full = anonymizedSeatHardwareHash(productID: productID, overrideMachineUUID: overrideMachineUUID).uppercased()
        let p1 = full.prefix(4)
        let p2 = full.dropFirst(4).prefix(4)
        let p3 = full.dropFirst(8).prefix(4)
        return "\(p1)-\(p2)-\(p3)"
    }

    /// Checks optional `hw` hardware-lock field inside a signed Ed25519 license payload.
    static func matchesOptionalHardwarePin(
        payloadHardwareClaim: String?,
        productID: String,
        overrideMachineUUID: String? = nil
    ) -> Bool {
        guard let pin = payloadHardwareClaim?.trimmingCharacters(in: .whitespacesAndNewlines),
              !pin.isEmpty else {
            return true // Standard non-pinned single/team seat key
        }
        let cleanPin = pin.replacingOccurrences(of: "-", with: "").lowercased()
        let localHash = anonymizedSeatHardwareHash(productID: productID, overrideMachineUUID: overrideMachineUUID).lowercased()
        return cleanPin.count >= 8 && localHash.hasPrefix(cleanPin)
    }

    // MARK: - 3. Hardware-Bound HMAC Envelopes (Defeats Plist / Keychain / AppSupport Copying Across Macs)

    private struct SealedEnvelope: Codable {
        let v: Int
        let val: String
        let mac: String
    }

    private static func machineSymmetricKey(productID: String, overrideMachineUUID: String?) -> SymmetricKey {
        let hw = (overrideMachineUUID ?? hardwareMachineUUID()).uppercased()
        let seed = SHA256.hash(data: Data("mirkoleesch.hwseal.v1|\(productID)|\(hw)".utf8))
        return SymmetricKey(data: Data(seed))
    }

    static func sealStringForThisMachine(
        _ value: String,
        slot: String,
        productID: String,
        overrideMachineUUID: String? = nil
    ) -> Data? {
        let key = machineSymmetricKey(productID: productID, overrideMachineUUID: overrideMachineUUID)
        let msg = Data("\(slot)|\(value)".utf8)
        let mac = HMAC<SHA256>.authenticationCode(for: msg, using: key)
        let macHex = Data(mac).map { String(format: "%02x", $0) }.joined()
        let env = SealedEnvelope(v: 1, val: value, mac: macHex)
        return try? JSONEncoder().encode(env)
    }

    static func unsealStringForThisMachine(
        _ envelopeData: Data,
        slot: String,
        productID: String,
        overrideMachineUUID: String? = nil
    ) -> String? {
        guard let env = try? JSONDecoder().decode(SealedEnvelope.self, from: envelopeData),
              env.v == 1 else {
            return nil
        }
        let key = machineSymmetricKey(productID: productID, overrideMachineUUID: overrideMachineUUID)
        let msg = Data("\(slot)|\(env.val)".utf8)
        let expectedMac = HMAC<SHA256>.authenticationCode(for: msg, using: key)
        let expectedHex = Data(expectedMac).map { String(format: "%02x", $0) }.joined()
        guard constantTimeEquals(env.mac, expectedHex) else {
            return nil // Copied from a different Mac or tampered!
        }
        return env.val
    }

    // MARK: - 4. Runtime Mach-O Code-Signature Self-Check & Anti-Debugger (`PT_DENY_ATTACH`)

    /// Verifies that the packaged `.app` binary has not been hex-patched or stripped of its bundle signature.
    static func verifyRuntimeBundleIntegrity(expectedBundleID: String) -> Bool {
        let bundleURL = Bundle.main.bundleURL
        // Standalone unit-test runners in `/tmp` are not `.app` bundles
        guard bundleURL.pathExtension.lowercased() == "app" else {
            return true
        }
        guard Bundle.main.bundleIdentifier == expectedBundleID else {
            return false
        }
        var selfCode: SecCode?
        let copyStatus = SecCodeCopySelf(SecCSFlags(), &selfCode)
        guard copyStatus == errSecSuccess, let code = selfCode else {
            return false
        }
        let validStatus = SecCodeCheckValidity(code, SecCSFlags(), nil)
        return validStatus == errSecSuccess
    }

    /// Blocks runtime `lldb` / `gdb` memory patching of `isPaidPro` / `isRecoveryUnlocked` in shipped `.app` bundles.
    static func engageRuntimeAntiDebuggerIfPackaged() {
        guard Bundle.main.bundleURL.pathExtension.lowercased() == "app" else { return }
        if ProcessInfo.processInfo.environment["ML_ALLOW_DEV_DEBUG"] == "1" { return }

        typealias PtraceFn = @convention(c) (CInt, pid_t, UnsafeMutablePointer<CChar>?, CInt) -> CInt
        let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2)
        if let sym = dlsym(rtldDefault, "ptrace") {
            let fn = unsafeBitCast(sym, to: PtraceFn.self)
            let ptDenyAttach: CInt = 31
            _ = fn(ptDenyAttach, 0, nil, 0)
        }
    }

    // MARK: - 5. Online Seat-Limit & Leaked-Key Revocation Check (Graceful Offline Fallback)

    static func verifyOnlineSeatAndRevocation(
        token: String,
        productID: String,
        overrideMachineUUID: String? = nil,
        endpoint: URL? = nil
    ) async -> SeatCheckDecision {
        if endpoint == nil && UserDefaults.standard.bool(forKey: "suite_strict_offline_mode") {
            return .offlineGraceAllowed
        }
        let targetURL = endpoint ?? seatVerifyEndpoint
        var req = URLRequest(url: targetURL)
        req.httpMethod = "POST"
        req.timeoutInterval = 4.5
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")

        let hwHash = anonymizedSeatHardwareHash(productID: productID, overrideMachineUUID: overrideMachineUUID)
        let bodyObj: [String: Any] = [
            "license_token": token.trimmingCharacters(in: .whitespacesAndNewlines),
            "product": productID,
            "hw_hash": hwHash,
        ]
        guard let bodyData = try? JSONSerialization.data(withJSONObject: bodyObj) else {
            return .offlineGraceAllowed
        }
        req.httpBody = bodyData

        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse else {
                return .offlineGraceAllowed
            }
            let json = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
            if (200...299).contains(http.statusCode) {
                let active = (json["active_seats"] as? Int) ?? 1
                let maxSeats = (json["max_seats"] as? Int) ?? 1
                return .allowedOnline(activeSeats: active, maxSeats: maxSeats)
            }
            if http.statusCode == 403 {
                let errCode = (json["error"] as? String) ?? ""
                if errCode == "LICENSE_REVOKED" {
                    let msg = (json["message"] as? String) ?? "This license key has been revoked due to piracy or refund."
                    return .deniedRevoked(reason: msg)
                }
                if errCode == "SEAT_LIMIT_EXCEEDED" {
                    let active = (json["active_seats"] as? Int) ?? 1
                    let maxSeats = (json["max_seats"] as? Int) ?? 1
                    return .deniedSeatLimitReached(activeSeats: active, maxSeats: maxSeats)
                }
            }
            return .offlineGraceAllowed
        } catch {
            // Honest customer is offline / behind firewall -> offline Ed25519 + ThisDeviceOnly HMAC still protects!
            return .offlineGraceAllowed
        }
    }

    // MARK: - Constant-Time String Compare

    private static func constantTimeEquals(_ a: String, _ b: String) -> Bool {
        let ab = Array(a.utf8)
        let bb = Array(b.utf8)
        guard ab.count == bb.count else { return false }
        var diff: UInt8 = 0
        for i in 0..<ab.count {
            diff |= (ab[i] ^ bb[i])
        }
        return diff == 0
    }
}

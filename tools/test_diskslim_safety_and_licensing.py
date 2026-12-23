#!/usr/bin/env python3
"""
Automated Safety, Scanner, Duplicate-Protection & Ed25519 License Test Suite for DiskSlim AI v1.0.0.
"""

from __future__ import annotations

import hashlib
import os
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile
import unittest

TOOLS_DIR = Path(__file__).resolve().parent
ROOT_DIR = TOOLS_DIR.parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import generate_license as ds_lic  # noqa: E402

MG_TOOLS = ROOT_DIR.parent / "MacGuardianAI" / "tools"
if MG_TOOLS.is_dir() and str(MG_TOOLS) not in sys.path:
    sys.path.insert(0, str(MG_TOOLS))


class DiskSlimSafetyAndCommercialTests(unittest.TestCase):
    def test_swift_scanner_duplicate_protection_and_license_isolation(self) -> None:
        token_ds, pub_hex = ds_lic.sign_diskslim_license("buyer@macuser.de", plan="pro_lifetime", bundle=False)
        token_bundle, _ = ds_lic.sign_diskslim_license("vip@macuser.de", plan="pro_team", bundle=True, seats=3)

        # Also sign a MacGuardian-only token using the same publisher seed to prove cross-product isolation!
        seed = ds_lic.load_seed()
        mg_msg = b'{"email":"mg@only.io","expires_at":null,"issued_at":"2026-12-23T20:00:00Z","plan":"pro_lifetime","product":"com.macguardian.ai","seats":1,"v":1}'
        _, mg_sig = ds_lic._sign_via_swift(seed, mg_msg)
        forged_cross_product = f"DSPRO-{ds_lic._b64url(mg_msg)}.{ds_lic._b64url(mg_sig)}"

        swift_src = (ROOT_DIR / "Sources/DiskSlimAI/Services/LicenseService.swift").read_text(encoding="utf-8")
        self.assertIn(pub_hex, swift_src)

        harness = f"""
import Foundation

func check(_ cond: Bool, _ msg: String, line: Int = #line) {{
    if !cond {{
        fputs("TEST FAILED (line \\(line)): \\(msg)\\n", stderr)
        exit(1)
    }}
}}

@main
struct DiskSlimTestRunner {{
    static func main() async throws {{
        // 1. License Verification & Cross-Product Isolation
        let pro = LicenseService.verifyOfflineEd25519Token("{token_ds}")
        check(pro?.plan == .proLifetime && pro?.isPaidPro == true, "DSPRO token must verify as proLifetime")

        let bun = LicenseService.verifyOfflineEd25519Token("{token_bundle}")
        check(bun?.plan == .macSuiteBundle && bun?.isPaidPro == true, "MSBUN bundle token must verify as macSuiteBundle")

        let tampered = LicenseService.verifyOfflineEd25519Token("{token_ds}A")
        check(tampered == nil, "Tampered signature must fail")

        let crossSpoof = LicenseService.verifyOfflineEd25519Token("{forged_cross_product}")
        check(crossSpoof == nil, "MacGuardian com.macguardian.ai payload wrapped in DSPRO- prefix must be rejected!")

        // 2. Ironclad Path Safety Guardrails (`SafeCleanupExecutor.isPathSafeToTrash`)
        let fakeHome = "/Users/testmac"
        check(!SafeCleanupExecutor.isPathSafeToTrash("/System/Library/Caches", homeDirectory: fakeHome), "Must block /System")
        check(!SafeCleanupExecutor.isPathSafeToTrash(fakeHome, homeDirectory: fakeHome), "Must block home root")
        check(!SafeCleanupExecutor.isPathSafeToTrash("\\(fakeHome)/Desktop", homeDirectory: fakeHome), "Must block top-level Desktop")
        check(!SafeCleanupExecutor.isPathSafeToTrash("\\(fakeHome)/Downloads", homeDirectory: fakeHome), "Must block top-level Downloads")
        check(!SafeCleanupExecutor.isPathSafeToTrash("\\(fakeHome)/.ssh/id_ed25519", homeDirectory: fakeHome), "Must block ~/.ssh")
        check(!SafeCleanupExecutor.isPathSafeToTrash("\\(fakeHome)/.gemini/antigravity/scratch", homeDirectory: fakeHome), "Must block ~/.gemini agent workspace")
        check(!SafeCleanupExecutor.isPathSafeToTrash("\\(fakeHome)/Library/Keychains/login.keychain-db", homeDirectory: fakeHome), "Must block Keychains")
        check(!SafeCleanupExecutor.isPathSafeToTrash("\\(fakeHome)/Projects/app/.git/objects", homeDirectory: fakeHome), "Must block .git internals")
        check(!SafeCleanupExecutor.isPathSafeToTrash("\\(fakeHome)/Projects/app/.env", homeDirectory: fakeHome), "Must block .env secrets")
        check(SafeCleanupExecutor.isPathSafeToTrash("\\(fakeHome)/Library/Caches/com.spotify.client", homeDirectory: fakeHome), "Must allow safe third-party app cache")
        check(SafeCleanupExecutor.isPathSafeToTrash("\\(fakeHome)/.ollama/models/blobs/sha256-orphan", homeDirectory: fakeHome), "Must allow orphaned Ollama blob")

        // 3. Mock Home Directory Deep Scan: Ollama Orphan vs Active Layer, Apple Cache Protection, SHA-256 Duplicates
        let fm = FileManager.default
        let rawMock = URL(fileURLWithPath: "/private/tmp").appendingPathComponent("ds_mock_home_\\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: rawMock, withIntermediateDirectories: true)
        let mockHome = rawMock.resolvingSymlinksInPath()
        defer {{ try? fm.removeItem(at: mockHome) }}

        // Create protected Apple cache (must NOT be flagged!) + Spotify cache (MUST be flagged!)
        let appleCache = mockHome.appendingPathComponent("Library/Caches/com.apple.Safari", isDirectory: true)
        let spotifyCache = mockHome.appendingPathComponent("Library/Caches/com.spotify.client", isDirectory: true)
        try fm.createDirectory(at: appleCache, withIntermediateDirectories: true)
        try fm.createDirectory(at: spotifyCache, withIntermediateDirectories: true)
        let sixMB = Data(repeating: 0x41, count: 6 * 1024 * 1024)
        try sixMB.write(to: appleCache.appendingPathComponent("webkit.bin"))
        try sixMB.write(to: spotifyCache.appendingPathComponent("tracks.bin"))

        // Create Ollama manifest referencing `sha256:active111` + orphan blob `sha256-orphan222`
        let manifestDir = mockHome.appendingPathComponent(".ollama/models/manifests/registry.ollama.ai/library/qwen2.5", isDirectory: true)
        let blobsDir = mockHome.appendingPathComponent(".ollama/models/blobs", isDirectory: true)
        try fm.createDirectory(at: manifestDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        let manifestJSON = \"\"\"
        {{"config":{{"digest":"sha256:cfg000"}},"layers":[{{"digest":"sha256:active111"}}]}}
        \"\"\".data(using: .utf8)!
        try manifestJSON.write(to: manifestDir.appendingPathComponent("7b"))
        try sixMB.write(to: blobsDir.appendingPathComponent("sha256-active111"))
        try sixMB.write(to: blobsDir.appendingPathComponent("sha256-orphan222"))

        // Create 2 exact SHA-256 duplicate files (2 MB threshold in test) -> ONLY 1 must appear as removable duplicate, original stays protected!
        let dlDir = mockHome.appendingPathComponent("Downloads", isDirectory: true)
        try fm.createDirectory(at: dlDir, withIntermediateDirectories: true)
        let dupPayload = Data((0..<(2 * 1024 * 1024)).map {{ UInt8($0 & 0xFF) }})
        let origFile = dlDir.appendingPathComponent("video_original.mp4")
        let copyFile = dlDir.appendingPathComponent("video_original_copy_1.mp4")
        try dupPayload.write(to: origFile)
        try await Task.sleep(nanoseconds: 50_000_000)
        try dupPayload.write(to: copyFile)

        let results = await DiskScannerService.performFullScan(homeDir: mockHome, minDuplicateSizeBytes: 1 * 1024 * 1024)
        func norm(_ p: String) -> String {{
            p.replacingOccurrences(of: "/private/tmp/", with: "/tmp/")
             .replacingOccurrences(of: "/private/var/", with: "/var/")
        }}
        let paths = Set(results.map {{ norm($0.path) }})

        check(!paths.contains(norm(appleCache.path)), "Protected com.apple.* cache must NEVER be flagged")
        check(paths.contains(norm(spotifyCache.path)), "Third-party Spotify cache must be detected. Expected: \\(spotifyCache.path), got: \\(paths)")
        check(!paths.contains(norm(blobsDir.appendingPathComponent("sha256-active111").path)), "Active manifest-referenced Ollama blob must NEVER be flagged as orphan")
        check(paths.contains(norm(blobsDir.appendingPathComponent("sha256-orphan222").path)), "Unreferenced orphaned Ollama blob must be detected")

        let dupResults = results.filter {{ $0.category == .duplicates }}
        check(dupResults.count == 1, "Exactly 1 duplicate must be selectable while the original stays protected (got \\(dupResults.count))")
        check(norm(dupResults.first?.path ?? "") == norm(copyFile.path), "Newer duplicate copy must be selected, keeping oldest original untouched")

        // 4. 2.0 GiB Free Quota Paywall Check
        let execDir = mockHome.appendingPathComponent("exec_state", isDirectory: true)
        let executor = SafeCleanupExecutor(customStorageDirectory: execDir)
        let hugeItem = ReclaimableItem(
            id: "huge", category: .aiModels, title: "Huge Blob", subtitle: "",
            path: blobsDir.appendingPathComponent("sha256-orphan222").path,
            sizeBytes: 3 * 1024 * 1024 * 1024, // 3 GiB > 2 GiB free limit
            lastAccessedDate: Date(), daysSinceAccess: 10, safety: .safeCache, isSelected: true, duplicateGroupHash: nil
        )
        let freeBlocked = await executor.moveSelectedItemsToTrash([hugeItem], isProUnlocked: false, homeDirectory: mockHome.path)
        check(freeBlocked.hitFreeQuotaPaywall == true && freeBlocked.movedCount == 0, "Unlicensed >2 GiB batch must trigger Pro paywall cleanly")

        // 5. 8-Language Localization Check
        check(AppLanguage.detectFromSystem(preferredLanguages: ["de-DE"]) == .de, "German locale detection")
        check(AppLanguage.detectFromSystem(preferredLanguages: ["ja-JP"]) == .ja, "Japanese locale detection")
        check(L10n.tr("move_to_trash", lang: .de).contains("Papierkorb"), "German Trash label translation")

        print("ALL_DISKSLIM_TESTS_PASSED")
    }}
}}
"""
        src = ROOT_DIR / "Sources" / "DiskSlimAI"
        swift_files = [
            str(src / "Models" / "DiskModels.swift"),
            str(src / "Utilities" / "KeychainHelper.swift"),
            str(src / "Utilities" / "LocalizationService.swift"),
            str(src / "Services" / "LicenseService.swift"),
            str(src / "Services" / "DiskScannerService.swift"),
            str(src / "Services" / "SafeCleanupExecutor.swift"),
        ]
        os.environ["TMPDIR"] = "/tmp"
        with tempfile.TemporaryDirectory(prefix="ds_test_", dir="/tmp") as td:
            hp = Path(td) / "Runner.swift"
            bp = Path(td) / "ds_runner"
            hp.write_text(harness, encoding="utf-8")
            c_res = subprocess.run(
                ["/usr/bin/swiftc", "-module-cache-path", "/tmp/swift-modcache", "-parse-as-library", *swift_files, str(hp), "-o", str(bp)],
                capture_output=True, text=True,
            )
            self.assertEqual(c_res.returncode, 0, f"swiftc error:\n{c_res.stderr}")
            r_res = subprocess.run([str(bp)], capture_output=True, text=True, timeout=20)
            self.assertEqual(r_res.returncode, 0, f"test runner failed:\n{r_res.stderr}")
            self.assertIn("ALL_DISKSLIM_TESTS_PASSED", r_res.stdout)

    def test_packaged_app_bundle_and_codesign(self) -> None:
        app_dir = ROOT_DIR / "dist" / "DiskSlim AI.app"
        zip_path = ROOT_DIR / "dist" / "DiskSlim-AI-1.0.0-macOS-arm64.zip"
        sha_path = ROOT_DIR / "dist" / "DiskSlim-AI-1.0.0-macOS-arm64.zip.sha256"
        self.assertTrue(app_dir.is_dir(), "dist/DiskSlim AI.app missing")
        self.assertTrue(zip_path.is_file(), "Release ZIP missing")
        self.assertTrue(sha_path.is_file(), "SHA256 missing")

        actual_sha = hashlib.sha256(zip_path.read_bytes()).hexdigest()
        self.assertEqual(sha_path.read_text(encoding="utf-8").strip(), f"{actual_sha}  DiskSlim-AI-1.0.0-macOS-arm64.zip")

        with (app_dir / "Contents" / "Info.plist").open("rb") as fp:
            pl = plistlib.load(fp)
        self.assertEqual(pl.get("CFBundleShortVersionString"), "1.0.0")
        self.assertEqual(pl.get("CFBundleIdentifier"), "com.diskslim.ai")

        cs = subprocess.run(["/usr/bin/codesign", "-v", "--deep", str(app_dir)], capture_output=True, text=True)
        self.assertEqual(cs.returncode, 0, cs.stderr)


if __name__ == "__main__":
    unittest.main(verbosity=2)

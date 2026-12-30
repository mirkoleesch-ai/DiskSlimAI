# Security Policy — DiskSlim AI

## Supported Versions

| Version | Supported |
| :--- | :---: |
| `1.2.x` | ✅ |
| `< 1.2.0` | ❌ |

## Safety & Verification Guarantees

1. **100% Trash-Safe Cleanup:** DiskSlim AI moves files exclusively to macOS Trash (`FileManager.trashItem` / `NSWorkspace.recycle`) and never executes `rm -rf` or unrecoverable background deletions.
2. **SHA-256 Release Integrity:** Every official `.zip` release publishes a companion `.sha256` checksum file on GitHub Releases and `https://macguardian.baseguard402.xyz/diskslim`.
3. **Zero Cloud Telemetry & Strict 100% Offline Toggle (Little Snitch / LuLu Friendly):** All storage scans, Ollama manifest checks, SHA-256 duplicate hashes, and Ed25519 license validations run 100% locally on your Mac. Direct-download editions optionally fetch a static JSON update/promo feed (`GET https://macguardian.baseguard402.xyz/api/v1/suite/promo-config`, transmitting zero user or file data); enabling **Strict 100% Offline Mode** in Settings disables all outbound network sockets completely.

## Reporting a Vulnerability

Please report security issues privately via email to **hello@baseguard402.xyz** (Founder: Mirko Leesch). You will receive an acknowledgement within 48 hours.

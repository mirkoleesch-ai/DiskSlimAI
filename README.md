# DiskSlim AI v1.2.2 — Apple Silicon Storage Cleaner, AI Model Diet & File Recovery

Native 1.1 MB Swift & SwiftUI menu-bar storage saver for macOS 14+ (Sonoma / Sequoia, 8 native languages: `EN, DE, JA, ES, FR, 简体中文, PT, 한국어`), built to pair seamlessly with **[MacGuardian AI](https://macguardian.baseguard402.xyz)**.

- **🌐 Official Website, 5-Day Free Trial & Lifetime Pro Checkout (`19 €` / `34 €` Pro+ Recovery):** [https://macguardian.baseguard402.xyz/diskslim](https://macguardian.baseguard402.xyz/diskslim)
- **🚀 Featured on Product Hunt (20% Launch Code `LAUNCH20` → `15.20 €`):** [https://www.producthunt.com/products/diskslim-ai?launch=diskslim-ai](https://www.producthunt.com/products/diskslim-ai?launch=diskslim-ai)
- **⬇ Direct Signed macOS 14+ Download (`v1.2.2`, `.zip`):** [`DiskSlim-AI-1.2.2-macOS-arm64.zip`](https://github.com/mirkoleesch-ai/DiskSlimAI/releases/download/v1.2.2/DiskSlim-AI-1.2.2-macOS-arm64.zip) ([SHA-256](https://github.com/mirkoleesch-ai/DiskSlimAI/releases/download/v1.2.2/DiskSlim-AI-1.2.2-macOS-arm64.zip.sha256))
- **🍺 Install in 1 Line via Homebrew:**
  ```bash
  brew install --cask mirkoleesch-ai/macguardian/diskslim-ai
  ```

| Local AI Manifest Diet, Xcode & Safe Browser Cleaner | Magic-Byte File Recovery & MacGuardian USB Co-Pilot |
| :---: | :---: |
| ![DiskSlim AI — 46.8 GB Reclaimable Space](landing/diskslim-ph-slide1-ai-cleaner.png) | ![DiskSlim AI — File Recovery & USB Shield](landing/diskslim-ph-slide2-recovery-coop.png) |

## Highlights
- **Local AI & Per-Project Xcode Bloat Diet:** Reference-counts `~/.ollama/models/manifests` so active and shared model weights remain untouched, expands Xcode `DerivedData/<Project-Hash>` per project (keeping active `<18h` workspace indexes warm by default), and previews every exact file path before moving cleanly to macOS Trash.
- **Safe Browser & Cookie Control:** Clears gigabytes of Chrome, Safari/WebKit, Brave, Arc, Edge & Firefox ServiceWorker/HTTP caches while keeping active login cookie stores unselected by default (`Manual Opt-In`).
- **MacGuardian AI Co-Pilot & External Drive Pre-Check:** Automatically pairs with `MacGuardian AI.app` to quarantine disguised double-extension trojans (`.pdf.command`), ClickFix scripts, and invisible `U+E0001` AI prompt injections on external USB/SSD drives *before* cleaning hidden `.Trashes` and `._*` AppleDouble ghost files.
- **Natural-Language Smart Search:** Instant queries like `videos > 500mb`, `dmg older than 30 days`, `cookies`, or `ollama`.
- **Optional Magic-Byte File Recovery (`Pro+ Recovery`):** Rescues deleted files and reconstructs intact `JPEG`, `PNG`, and `PDF` byte streams from corrupted fragments.
- **100% Trash-Safe:** Moves exclusively via `FileManager.trashItem` — never executes `rm -rf`.

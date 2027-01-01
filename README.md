# DiskSlim AI v1.2.4 — Apple Silicon Storage Cleaner, AI Model Diet & File Recovery

Small native Swift & SwiftUI menu-bar storage saver for macOS 14+ (Sonoma / Sequoia, 8 native languages: `EN, DE, JA, ES, FR, 简体中文, PT, 한국어`), built to pair seamlessly with **[MacGuardian AI](https://macguardian.baseguard402.xyz)**.

- **🌐 Official Website, 5-Day Free Trial & Lifetime Pro Checkout (`19 €` / `34 €` Pro+ Recovery):** [https://macguardian.baseguard402.xyz/diskslim](https://macguardian.baseguard402.xyz/diskslim)
- **🚀 Featured on Product Hunt (20% Launch Code `LAUNCH20` → `15.20 €`):** [https://www.producthunt.com/products/diskslim-ai?launch=diskslim-ai](https://www.producthunt.com/products/diskslim-ai?launch=diskslim-ai)
- **⬇ Direct Signed macOS 14+ Download (`v1.2.4`, `.zip`):** [`DiskSlim-AI-1.2.4-macOS-arm64.zip`](https://github.com/mirkoleesch-ai/DiskSlimAI/releases/download/v1.2.4/DiskSlim-AI-1.2.4-macOS-arm64.zip) ([SHA-256](https://github.com/mirkoleesch-ai/DiskSlimAI/releases/download/v1.2.4/DiskSlim-AI-1.2.4-macOS-arm64.zip.sha256))
- **Check your own Ollama folder (read-only script, MIT):** [How Ollama stores models + orphaned-blob checker](docs/ollama-orphaned-blobs.md)
- **🍺 Install in 1 Line via Homebrew:**
  ```bash
  brew install --cask mirkoleesch-ai/macguardian/diskslim-ai
  ```

| Local AI Manifest Diet, Xcode & Safe Browser Cleaner | Magic-Byte File Recovery & MacGuardian USB Co-Pilot |
| :---: | :---: |
| ![DiskSlim AI — example mockup: 46.8 GB reclaimable](landing/diskslim-ph-slide1-ai-cleaner.png) | ![DiskSlim AI — File Recovery & USB Shield](landing/diskslim-ph-slide2-recovery-coop.png) |

*The two slides above are marketing mockups; the numbers and file names are illustrative examples. Actual results depend on your Mac: the app only counts items as "Safely Reclaimable" that are pre-selected, and shows installed AI models separately as optional.*

## Demo

![DiskSlim AI screen recording: Overview tab with live rescan](landing/diskslim-demo-real.gif)

*Real screen recording of the Overview tab with a live rescan (German UI). It only shows size totals per category, no file names. See the [illustrative workflow preview](landing/diskslim-demo.gif) for the full flow with example numbers.*

## Highlights
- **Local AI & Per-Project Xcode Bloat Diet:** Reference-counts `~/.ollama/models/manifests` so active and shared model weights remain untouched, expands Xcode `DerivedData/<Project-Hash>` per project (keeping active `<18h` workspace indexes warm by default), and previews every exact file path before moving cleanly to macOS Trash.
- **Safe Browser & Cookie Control:** Clears gigabytes of Chrome, Safari/WebKit, Brave, Arc, Edge & Firefox ServiceWorker/HTTP caches while keeping active login cookie stores unselected by default (`Manual Opt-In`).
- **MacGuardian AI Co-Pilot & External Drive Pre-Check:** Automatically pairs with `MacGuardian AI.app` to quarantine disguised double-extension trojans (`.pdf.command`), ClickFix scripts, and invisible `U+E0001` AI prompt injections on external USB/SSD drives *before* cleaning hidden `.Trashes` and `._*` AppleDouble ghost files.
- **Natural-Language Smart Search:** Instant queries like `videos > 500mb`, `dmg older than 30 days`, `cookies`, or `ollama`.
- **Optional Magic-Byte File Recovery (`Pro+ Recovery`):** Restores files that are still in the Trash, external `.Trashes` or AutoSave buffers, and extracts `JPEG`, `PNG` and `PDF` data from damaged files. Files from an already emptied Trash cannot be recovered.
- **100% Trash-Safe & Little-Snitch-Ready:** Moves exclusively via `FileManager.trashItem` (never executes `rm -rf`). By default the app contacts our server for offers and license checks; the **Strict Offline Mode** switch turns this off.

## Explore the Full Apple-Notarized 4-App Mac AI Suite (`brew tap mirkoleesch-ai/macguardian`)
- 🛡️ **[MacGuardian AI v1.2.5](https://macguardian.baseguard402.xyz)** (`brew install --cask mirkoleesch-ai/macguardian/macguardian-ai`): Unprivileged Apple Silicon watts/temp telemetry, ClickFix clipboard guard, MCP `U+E0001` scanner & local LLM port shield.
- 🎙️ **[DictateBar AI v1.4.0](https://macguardian.baseguard402.xyz/dictatebar)** (`brew install --cask mirkoleesch-ai/macguardian/dictatebar-ai`): Hold `Fn` to dictate 4× faster into any Mac app with a 60fps Dynamic-Notch HUD, Magic Edit & 13 languages.
- 🗜️ **[ShrinkDrop Pro v1.3.0](https://macguardian.baseguard402.xyz/shrinkdrop)** (`brew install --cask mirkoleesch-ai/macguardian/shrinkdrop-pro`): 100% offline Dynamic-Notch PDF, image & HEVC video compressor (up to 85% smaller) + GPS/EXIF metadata stripper.

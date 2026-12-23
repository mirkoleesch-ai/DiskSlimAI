# DiskSlim AI v1.0.0 — Native Apple Silicon & AI Storage Saver for macOS

**100% Native Swift & SwiftUI Disk & AI-Bloat Cleaner (`macOS 14+`, Zero Dependencies, 8 Languages, Trash-Only Safety Guarantee, Offline Ed25519 Licensing).**

## Core Highlights
1. **4-Engine Deep Storage Scanner:**
   - **Everyday Mac Bloat:** Safe third-party app caches (`~/Library/Caches`, strictly protecting `com.apple.*` & system daemons), old `.dmg`/`.pkg` installers in Downloads, diagnostic logs, and manual-opt-in local iOS backups.
   - **Local AI & LLM Models:** Parses `~/.ollama/models` manifests vs. blobs to detect **orphaned dead Ollama weight layers**, cached HuggingFace Hub models (`~/.cache/huggingface/hub`), LM Studio, MLX, Whisper & PyTorch caches.
   - **Developer & Build Bloat:** Xcode `DerivedData`, SwiftPM, Homebrew, `pip`, `uv`, `npm`, `cargo` caches, plus stale `node_modules` untouched for ≥ 21 days.
   - **2-Stage Streaming SHA-256 Duplicate Finder:** Detects exact large duplicate files (≥ 15 MB) while keeping the oldest original copy **100% locked & protected**.
2. **100% Trash-Only Safety (`FileManager.trashItem`):**
   Never calls `rm -rf` or permanent `removeItem`. Every cleaned item moves safely to the macOS Trash for 1-click Undo, backed by hardcoded path guardrails protecting `/System`, `~/.ssh`, `Keychains`, `.git`, `.env`, and `~/.gemini`.
3. **High-Converting Freemium & Suite Bundle Licensing:**
   - **Free Starter:** Unlimited scanning + **2.0 GB real cleanup completely free** (no account).
   - **Pro Lifetime (€19 one-time, no subscription):** Offline Ed25519 `DSPRO-…` key (or `MSBUN-…` **Mac Power-Suite Bundle** key unlocking both **DiskSlim AI** and **MacGuardian AI**!).

## Build, Package & Test
```bash
./package_release.sh
python3 tools/test_diskslim_safety_and_licensing.py
```

# DiskSlim AI v1.2.1 — Verkaufs- & Launch-Kit (`r/macapps` + `r/LocalLLaMA` + `Show HN` + Social)

- **Live Sales & Download Landing Page:** https://macguardian.baseguard402.xyz/diskslim
- **Direct macOS 14+ Signed App Download (`.zip`):** https://macguardian.baseguard402.xyz/diskslim/DiskSlim-AI-1.2.1-macOS-arm64.zip
- **SHA-256 Checksum:** https://macguardian.baseguard402.xyz/diskslim/DiskSlim-AI-1.2.1-macOS-arm64.zip.sha256
- **Homebrew Cask:** `brew install --cask mirkoleesch-ai/macguardian/diskslim-ai`
- **GitHub Repository:** https://github.com/mirkoleesch-ai/DiskSlimAI

---

## 1. Schnellbefehle für Lizenz-Giveaways & Live-Deploy

### Kostenlosen Giveaway-Key (`DSPRO-…` oder `DSREC-…`) für Reddit-Kommentare erzeugen
```bash
cd /Users/mike/.gemini/antigravity/scratch/DiskSlimAI
python3 tools/generate_license.py --email winner@reddit.com --plan pro_lifetime
# Oder inkl. Magic-Byte Recovery Add-On (DSREC-…):
python3 tools/generate_license.py --email winner@reddit.com --plan pro_recovery
```

### Komplettes DiskSlim-Verkaufs-Deploy auf die Cloud-VM (1 Befehl)
```bash
cd /Users/mike/.gemini/antigravity/scratch/DiskSlimAI
/Users/mike/.gemini/antigravity/scratch/survival-agent/.venv/bin/python tools/deploy_diskslim_sales.py
```

---

## 2. Commercial Pricing & Restricted 5-Day Trial Architecture
1. **5-Day Free Trial (`0 €`, Restricted Features):**
   - Full 5-category Deep Scan & Preview + MacGuardian External Threat Pre-Check + File Recovery Preview Scan.
   - Real safe cleanup restricted to **Everyday Mac & Safe Browser Caches up to `2.0 GB`** (AI/Ollama Models, Xcode/Dev Bloat, SHA-256 Duplicates, External Drive Cleanup & File Recovery are locked).
2. **DiskSlim AI Pro Cleaner (`19 €` instead of `35 €`, Lifetime, 1 Mac — `DSPRO-…`):**
   - Unlocks unlimited cleanup across AI Models (Ollama, HuggingFace, LM Studio, MLX), Xcode/Dev caches, exact SHA-256 Duplicates, Smart Search & External USB/SSD Drives.
3. **DiskSlim AI Pro+ Data Recovery (`34 €` instead of `59 €`, Lifetime, 1 Mac — `DSREC-…`, incl. `+15 €` Recovery Add-On):**
   - Unlocks Pro Cleaner **PLUS** Deleted File Rescue & Binary Magic-Byte File Reconstruction (`JPEG`, `PNG`, `PDF`).
4. **Mac Power-Suite Bundle (`49 €` instead of `88 €`, Lifetime, 3 Macs — `MSBUN-…`):**
   - Unlocks **BOTH** `MacGuardian AI Pro` + `DiskSlim AI Pro+ Data Recovery` on up to 3 Macs!

---

## 3. Launch-Post für Reddit: `r/macapps`

**Flair:** `[Self-Promotion]` oder `[Developer]`

**Title:**
> **[Launch] DiskSlim AI v1.2.1 — 1.1 MB native Swift/SwiftUI menu bar cleaner for Apple Silicon: reclaims orphaned Ollama/HuggingFace blobs & Xcode bloat, protects browser logins, 100% Trash-safe + Magic-Byte File Recovery (€19 one-time, no subscription)**

**Body (Markdown für Reddit):**
```markdown
Hey r/macapps! 👋

After launching **MacGuardian AI** recently, several developers running local AI models and Xcode on 256 GB / 512 GB Apple Silicon MacBooks asked me for a cleaner that actually understands **modern AI & developer storage bloat** — without Electron bloat, root daemons, or dark-pattern subscriptions.

So I built **DiskSlim AI v1.2.1** — a **1.1 MB native Swift & SwiftUI** menu bar utility for macOS 14+ (Apple Silicon, zero third-party dependencies, 8 native languages).

### What makes DiskSlim AI different from generic Mac cleaners:
* **🧠 Local AI Manifest Protection (`~/.ollama`, HuggingFace, LM Studio, MLX):** Parses active Ollama model manifests first so your working LLMs stay 100% intact, while dead orphaned multi-GB layer blobs, stale HuggingFace snapshots, Xcode `DerivedData`, and inactive `node_modules` move safely to macOS Trash.
* **🍪 Browser Cache Diet Without Session Loss:** Reclaims gigabytes of Chrome, Safari/WebKit, Brave, Arc, Edge & Firefox ServiceWorker/CacheStorage bloat while keeping active login cookie stores unselected by default so you never get logged out everywhere.
* **🧬 2-Stage Streaming SHA-256 Duplicate Lock:** Verifies byte-identical duplicates via streaming SHA-256 and permanently locks the oldest original file so it's impossible to accidentally delete both copies.
* **🛡️ Co-Pilots with MacGuardian AI on External USB/SSD Drives:** Pre-screens external drives for disguised `.pdf.command` trojans, ClickFix scripts, and hidden `U+E0001` prompt injections *before* cleaning `.Trashes` and `._*` AppleDouble ghost files.
* **🛟 Optional Data Rescue & Magic-Byte Reconstruction (`+15 €` in Pro+):** Free preview scan shows recoverable deleted items & AutoSave buffers with integrity %; Pro+ carves intact `JPEG`, `PNG`, and `PDF` streams out of corrupted containers.
* **🗑️ 100% Trash-Safe (`NSWorkspace.recycle`):** Never calls `rm -rf` — every single cleanup can be restored from macOS Trash in one click.

### Install in 1 Line (Homebrew) or Direct Signed ZIP
```bash
brew install --cask mirkoleesch-ai/macguardian/diskslim-ai
```

### Pricing (One-Time Lifetime, Offline Ed25519 Key, Zero Telemetry)
* **5-Day Free Trial (`0 €`):** Full 5-category storage scan + Recovery preview + up to **2.0 GB** safe Everyday & Browser Cache cleanup. No account, no credit card.
* **Pro Cleaner Lifetime:** **19 € (~$20) one-time** (`DSPRO-…`, 1 Mac).
* **Pro+ Data Recovery Lifetime:** **34 € (~$35) one-time** (`DSREC-…`, Cleaner + Magic-Byte File Recovery).
* **2-App Mac Power-Suite (3 Macs):** **49 € (~$50) one-time** (`MSBUN-…`, unlocks *both* MacGuardian AI Pro + DiskSlim AI Pro+ Recovery on up to 3 Macs).

🔗 **Download & Details:** [https://macguardian.baseguard402.xyz/diskslim](https://macguardian.baseguard402.xyz/diskslim) *(Tip: To avoid Reddit's automatic `.xyz` domain filter, you can swap this URL for `https://github.com/mirkoleesch-ai/DiskSlimAI` — the direct `.zip`, Homebrew Cask & €19 checkout link are right at the top!)*

🎁 **r/macapps Launch Deal (`LAUNCH20`):** Use code **`LAUNCH20`** at checkout for **20% off** any lifetime tier (**€15.20** Pro Cleaner / **€27.20** Pro+ Data Recovery / **€39.20** 2-App Mac Power-Suite for 3 Macs via  Apple Pay or Card) — plus comment below how much space Ollama / Xcode / browser caches are eating on your Mac and I'll pick **2 early commenters** for a free `DSPRO-…` key!
```

---

## 4. Launch-Post für Hacker News: `Show HN`

**Title:**
> `Show HN: DiskSlim AI – 1.1MB native Swift tool to prune orphaned Ollama blobs and Xcode caches`

**URL:**
> `https://macguardian.baseguard402.xyz/diskslim`

**First Comment:**
```text
Hi HN,

I built DiskSlim AI (v1.2.1), a 1.1 MB zero-dependency native Swift/SwiftUI menu bar utility for macOS 14+ (Apple Silicon) focused on reclaiming the 20–80 GB of hidden local AI and dev caches that pile up on 256/512 GB Macs without risking active models or browser logins.

A few technical details on how it works under the hood:

1. Ollama & local LLM manifest graph parsing: Simply deleting large files inside `~/.ollama/models/blobs` breaks active models. DiskSlim parses every manifest under `~/.ollama/models/manifests/**`, collects all referenced config/layer `sha256-*` digests into a protected set, and only flags unreferenced orphaned blobs (plus stale HuggingFace hub snapshots, MLX caches, Xcode DerivedData, and aged node_modules).

2. Trash-only safety & SHA-256 duplicate lock: Every cleanup goes strictly through macOS Trash APIs (never `rm -rf` or `unlink`). Duplicate detection runs a size-bucket pass followed by streaming SHA-256 verification and locks the oldest creation-date original in the UI/engine so at least one copy always survives.

3. Browser cache separation: Separates high-volume Chromium/WebKit/Gecko cache & ServiceWorker directories from SQLite cookie/session stores, leaving login cookies unchecked by default.

4. Binary Magic-Byte carving (optional Pro+ module): Scans Trash, external `.Trashes`, and AutoSave buffers, and implements header/trailer stream carving for JPEG (`FF D8 FF`..`FF D9`), PNG (`89 50 4E 47`..`IEND`), and PDF (`%PDF-`..`%%EOF`) streams.

5. Offline Ed25519 licensing: Like its sister app MacGuardian AI, licenses (`DSPRO-…` / `DSREC-…`) are signed Ed25519 payloads verified locally in <1ms via Apple CryptoKit with zero telemetry. There's a free 5-day trial (full scan + 2 GB basic cache cleanup); Pro Cleaner is a €19 one-time purchase ( Apple Pay / Card via Polar.sh or Base USDC).

Happy to answer questions about Swift file scanning performance on APFS or local LLM storage layouts!
```

---

## 5. Spezial-Post für KI-Communities: `r/LocalLLaMA` / `r/ollama`

**Title:**
> **Built a 1.1 MB native Swift macOS tool that parses `~/.ollama/models/manifests` to safely move orphaned multi-GB LLM blobs & stale HuggingFace snapshots to Trash**

**Body:**
```markdown
If you pull, quantize, or swap models frequently in **Ollama, HuggingFace, LM Studio, or MLX** on an Apple Silicon Mac, interrupted pulls and old tags often leave 15–60 GB of unreferenced `sha256-*` blobs sitting on your SSD.

Manually deleting files in `~/.ollama/models/blobs` is risky because layers are shared across manifests. I built **DiskSlim AI v1.2.1** (1.1 MB native Swift/SwiftUI, macOS 14+, zero dependencies) to solve this cleanly:

* Parses `~/.ollama/models/manifests/**` first and marks every active layer & config digest as **protected**
* Flags only dead orphaned Ollama blobs + stale HuggingFace/LM Studio/MLX caches, Xcode `DerivedData`, and browser ServiceWorker bloat (without touching login cookies)
* **100% Trash-safe** (never `rm -rf` — everything moves to macOS Trash)
* Free 5-day scan/preview (`brew install --cask mirkoleesch-ai/macguardian/diskslim-ai`), €19 one-time lifetime unlock (code **`LAUNCH20`** takes **20% off → €15.20** via  Apple Pay / Card, zero subscription, 0% telemetry):
  https://github.com/mirkoleesch-ai/DiskSlimAI
```

---

## 6. X / Twitter & LinkedIn Launch Copy (`v1.2.1`)

### X / Twitter Launch Post
> Shipped **DiskSlim AI v1.2.1** for Apple Silicon Macs 💾⚡
>
> • Reclaims orphaned Ollama/HuggingFace model blobs without breaking active manifests
> • Clears browser caches while keeping active login cookies protected
> • Co-pilots with MacGuardian AI to quarantine USB trojans before cleaning external drives
> • Optional Magic-Byte File Recovery (`JPEG`/`PNG`/`PDF`)
>
> 1.1 MB native Swift/SwiftUI • 100% Trash-safe (never `rm -rf`) • 5-day free trial, €19 lifetime ( Apple Pay / Card or Base USDC — no subscription):
> https://macguardian.baseguard402.xyz/diskslim

### LinkedIn Launch Post
> Neues Schwester-Tool zu MacGuardian AI veröffentlicht: **DiskSlim AI v1.2.1** für Apple Silicon Macs 💾🛡️
>
> Wer lokal mit Ollama, HuggingFace, Xcode oder mehreren Browsern arbeitet, verliert schnell 20–80 GB SSD-Speicher durch verwaiste Modell-Layer, ServiceWorker-Caches und vergessene Build-Artefakte.
>
> Was DiskSlim AI (1,1 MB natives Swift/SwiftUI, 8 Sprachen, 0 % Cloud-Telemetrie) anders macht:
> • **KI-Manifest-Schutz:** Erkennt aktive Ollama-Layer und räumt nur verwaiste Multi-GB-Blobs auf
> • **Cookie-Login-Schutz:** Leert Browser-Caches, lässt aktive Login-Cookies aber standardmäßig unangetastet
> • **2-App-Kooperation mit MacGuardian AI:** Prüft externe USB-/SSD-Festplatten vor der Bereinigung automatisch auf Tarn-Trojaner & ClickFix-Skripte
> • **Magic-Byte-Datenrettung (Pro+ Add-On):** Rekonstruiert gelöschte Dateien sowie JPEG-, PNG- und PDF-Streams aus beschädigten Containern
>
> 5-Tage-Trial + Einmalkauf ab 19 € via  Apple Pay / Karte oder Base USDC (kein Abo):
> https://macguardian.baseguard402.xyz/diskslim

#!/usr/bin/env python3
"""Web-only deploy for the DiskSlim AI landing page (tools/deploy_diskslim_web_only.py).

Uploads ONLY three files to the VM directory /home/mike/diskslim-web/:
  - landing/index.html            (from this repository)
  - DiskSlim-AI-<ver>-macOS-arm64.zip and .sha256  (downloaded from the GitHub release,
    checksum verified before anything is uploaded)

It does NOT restart services, does NOT deploy the x402 server and does NOT touch
the MacGuardian landing page. Older ZIPs on the server stay in place.

DRY-RUN by default. Pass --execute to really upload.
Requires: gh CLI (logged in) and ../survival-agent/tools/ssh_fast.py for the upload.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
import tempfile
from pathlib import Path

DS_ROOT = Path(__file__).resolve().parent.parent
SURV_TOOLS = DS_ROOT.parent / "survival-agent" / "tools"
REMOTE_DS_DIR = "/home/mike/diskslim-web"
VERSION = "1.2.3"
ZIP_NAME = f"DiskSlim-AI-{VERSION}-macOS-arm64.zip"
SHA_NAME = f"{ZIP_NAME}.sha256"
REPO = "mirkoleesch-ai/DiskSlimAI"
SITE = "https://macguardian.baseguard402.xyz/diskslim"


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--execute", action="store_true", help="really upload (default: dry-run)")
    args = ap.parse_args()

    html = DS_ROOT / "landing" / "index.html"
    if not html.is_file():
        print(json.dumps({"ok": False, "error": f"missing {html}"}))
        return 1
    if f"{VERSION}" not in html.read_text(encoding="utf-8"):
        print(json.dumps({"ok": False, "error": f"landing/index.html does not mention {VERSION}; pull the latest repo first"}))
        return 1

    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        subprocess.run(
            ["gh", "release", "download", f"v{VERSION}", "-R", REPO, "-p", ZIP_NAME, "-p", SHA_NAME, "-D", str(tmp)],
            check=True,
        )
        zip_path, sha_path = tmp / ZIP_NAME, tmp / SHA_NAME
        expected = sha_path.read_text().split()[0]
        actual = sha256(zip_path)
        if expected != actual:
            print(json.dumps({"ok": False, "error": "checksum mismatch", "expected": expected, "actual": actual}))
            return 1

        uploads = [
            (html, f"{REMOTE_DS_DIR}/index.html"),
            (zip_path, f"{REMOTE_DS_DIR}/{ZIP_NAME}"),
            (sha_path, f"{REMOTE_DS_DIR}/{SHA_NAME}"),
        ]
        print(json.dumps({"mode": "EXECUTE" if args.execute else "DRY-RUN", "sha256_ok": actual,
                          "uploads": [[str(s), d] for s, d in uploads]}, indent=2))
        if not args.execute:
            print("Dry-run only. Re-run with --execute to upload.")
            return 0

        if str(SURV_TOOLS) not in sys.path:
            sys.path.insert(0, str(SURV_TOOLS))
        import ssh_fast  # type: ignore

        # Reihenfolge: erst ZIP + SHA, dann pruefen, ob der Server das ZIP wirklich ausliefert,
        # erst danach die HTML-Seite (sonst zeigen die Download-Links ins Leere).
        ordered = [uploads[1], uploads[2], uploads[0]]
        import urllib.error
        import urllib.request

        for src, dst in ordered:
            if src == html:
                try:
                    req = urllib.request.Request(f"{SITE}/{ZIP_NAME}", method="HEAD")
                    code = urllib.request.urlopen(req, timeout=20).status
                except urllib.error.HTTPError as e:
                    code = e.code
                if code != 200:
                    print(json.dumps({"ok": False, "stage": "verify_zip", "http": code,
                                      "error": "Server does not serve the new ZIP (route/version in x402_server.py?). index.html NOT uploaded."}))
                    return 1
            res = ssh_fast.scp_upload(src, dst, timeout=60)
            if res.returncode != 0:
                print(json.dumps({"ok": False, "file": src.name, "error": res.stderr[:200]}))
                return 1
        print(json.dumps({"ok": True, "check": [f"{SITE}", f"{SITE}/{ZIP_NAME}"]}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

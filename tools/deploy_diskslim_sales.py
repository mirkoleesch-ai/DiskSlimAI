#!/usr/bin/env python3
"""
1-Click Commercial Deploy Pipeline for DiskSlim AI (`tools/deploy_diskslim_sales.py`):
  1. Uploads `landing/index.html`, `dist/DiskSlim-AI-1.2.0-macOS-arm64.zip` & `.sha256` to `survival-bot-vm:/home/mike/diskslim-web/`
  2. Updates `MacGuardianAI/landing/index.html` cross-sell banner on `survival-bot-vm:/home/mike/macguardian-web/`
  3. Deploys `survival-x402.service` (`x402_server.py`) so `https://macguardian.baseguard402.xyz/diskslim` + Checkout + Seat Guard are live!
"""

from __future__ import annotations

import json
from pathlib import Path
import sys

DS_ROOT = Path(__file__).resolve().parent.parent
MG_ROOT = DS_ROOT.parent / "MacGuardianAI"
SURV_TOOLS = DS_ROOT.parent / "survival-agent" / "tools"
if str(SURV_TOOLS) not in sys.path:
    sys.path.insert(0, str(SURV_TOOLS))

import deploy_all  # type: ignore  # noqa: E402
import ssh_fast  # type: ignore  # noqa: E402

REMOTE_DS_DIR = "/home/mike/diskslim-web"
REMOTE_MG_DIR = "/home/mike/macguardian-web"
ZIP_NAME = "DiskSlim-AI-1.2.0-macOS-arm64.zip"


def main() -> int:
    mk = ssh_fast.ssh_exec(f"mkdir -p {REMOTE_DS_DIR} {REMOTE_MG_DIR}", timeout=15)
    if mk.returncode != 0:
        print(json.dumps({"ok": False, "stage": "mkdir", "error": mk.stderr[:200]}))
        return 1

    uploads = [
        (DS_ROOT / "landing" / "index.html", f"{REMOTE_DS_DIR}/index.html"),
        (DS_ROOT / "dist" / ZIP_NAME, f"{REMOTE_DS_DIR}/{ZIP_NAME}"),
        (DS_ROOT / "dist" / f"{ZIP_NAME}.sha256", f"{REMOTE_DS_DIR}/{ZIP_NAME}.sha256"),
        (MG_ROOT / "landing" / "index.html", f"{REMOTE_MG_DIR}/index.html"),
    ]
    for src, dst in uploads:
        if not src.is_file():
            print(json.dumps({"ok": False, "stage": "check_local", "error": f"Missing {src}"}))
            return 1
        res = ssh_fast.scp_upload(src, dst, timeout=45)
        if res.returncode != 0:
            print(json.dumps({"ok": False, "stage": "scp", "file": src.name, "error": res.stderr[:200]}))
            return 1

    x402_res = deploy_all.deploy_target("x402", skip_tests=True)
    ok = bool(x402_res.get("ok"))
    print(json.dumps({"ok": ok, "zip": ZIP_NAME, "x402_deploy": x402_res}, indent=2))
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())

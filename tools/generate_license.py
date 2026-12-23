#!/usr/bin/env python3
"""
Offline Ed25519 License Key Generator for DiskSlim AI:
- `DSPRO-…` (`pro_lifetime` €19 / `pro_team` €29): Unlimited Pro Cleaner (without File Recovery)
- `DSREC-…` (`pro_recovery` +€15 Add-On / €34 Complete, or `pro_team_recovery`): Pro Cleaner + File Recovery & Binary Reconstruction
- `MSBUN-…` (`--bundle`): MacGuardian AI + DiskSlim AI + File Recovery Ultimate Suite Bundle
"""

from __future__ import annotations

import argparse
import base64
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import secrets
import subprocess

ROOT_DIR = Path(__file__).resolve().parent.parent
SHARED_MG_KEYS = ROOT_DIR.parent / "MacGuardianAI" / ".license_keys"
LOCAL_KEYS = ROOT_DIR / ".license_keys"


def _b64url(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).decode("ascii").rstrip("=")


def _sign_via_swift(seed_32: bytes, msg: bytes) -> tuple[str, bytes]:
    code = (
        "import Foundation\nimport CryptoKit\n"
        "let s = Data(base64Encoded: CommandLine.arguments[1])!\n"
        "let m = Data(base64Encoded: CommandLine.arguments[2])!\n"
        "let k = try Curve25519.Signing.PrivateKey(rawRepresentation: s)\n"
        "let pub = k.publicKey.rawRepresentation.map { String(format: \"%02x\", $0) }.joined()\n"
        "let sig = try k.signature(for: m).base64EncodedString()\n"
        "print(\"\\(pub)|\\(sig)\")\n"
    )
    res = subprocess.run(
        ["/usr/bin/swift", "-module-cache-path", "/tmp/swift-modcache", "-e", code,
         base64.b64encode(seed_32).decode("ascii"), base64.b64encode(msg).decode("ascii")],
        check=True, capture_output=True, text=True,
    )
    pub_hex, sig_b64 = res.stdout.strip().split("|", 1)
    return pub_hex, base64.b64decode(sig_b64)


def load_seed() -> bytes:
    for d in (SHARED_MG_KEYS, LOCAL_KEYS):
        p = d / "ed25519_private_seed.hex"
        if p.is_file():
            return bytes.fromhex(p.read_text(encoding="utf-8").strip())
    LOCAL_KEYS.mkdir(parents=True, exist_ok=True)
    os.chmod(LOCAL_KEYS, 0o700)
    seed = secrets.token_bytes(32)
    p = LOCAL_KEYS / "ed25519_private_seed.hex"
    p.write_text(seed.hex() + "\n", encoding="utf-8")
    os.chmod(p, 0o600)
    return seed


def sign_diskslim_license(
    email: str,
    plan: str = "pro_lifetime",
    bundle: bool = False,
    seats: int = 1,
    hw_code: str | None = None,
) -> tuple[str, str]:
    seed = load_seed()
    is_recovery = plan in ("pro_recovery", "pro_team_recovery")
    if bundle:
        product = "com.mirkoleesch.macsuite.bundle"
        prefix = "MSBUN-"
    elif is_recovery:
        product = "com.diskslim.ai.recovery"
        prefix = "DSREC-"
    else:
        product = "com.diskslim.ai"
        prefix = "DSPRO-"

    payload: dict[str, object] = {
        "v": 1,
        "product": product,
        "email": email.strip().lower(),
        "plan": plan,
        "seats": seats,
        "issued_at": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "expires_at": None,
    }
    if hw_code and hw_code.strip():
        payload["hw"] = hw_code.strip().replace("-", "").lower()
    msg = json.dumps(payload, separators=(",", ":"), sort_keys=True).encode("utf-8")
    pub_hex, sig = _sign_via_swift(seed, msg)
    return f"{prefix}{_b64url(msg)}.{_b64url(sig)}", pub_hex


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--email", required=True)
    ap.add_argument(
        "--plan",
        default="pro_lifetime",
        choices=["pro_lifetime", "pro_team", "pro_recovery", "pro_team_recovery"],
    )
    ap.add_argument("--bundle", action="store_true", help="Issue MSBUN-… Mac Power-Suite Bundle key")
    ap.add_argument("--hw-code", default="", help="Optional 12-char Mac Device Code (XXXX-XXXX-XXXX) to hardware-pin offline")
    args = ap.parse_args()
    seats = 3 if "team" in args.plan else 1
    token, pub = sign_diskslim_license(
        args.email, plan=args.plan, bundle=args.bundle, seats=seats, hw_code=args.hw_code or None
    )
    print(json.dumps({"license_key": token, "public_key_hex": pub, "plan": args.plan, "bundle": args.bundle}, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

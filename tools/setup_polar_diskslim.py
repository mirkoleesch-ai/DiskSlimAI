#!/usr/bin/env python3
"""
1-Command Polar.sh Product & Checkout-Link Provisioner for DiskSlim AI (`tools/setup_polar_diskslim.py`).

Supports TWO fast activation modes (never stores or logs tokens in Git):
  Mode A — Direct URLs (if you created the 3 links in Polar.sh Dashboard):
    python3 tools/setup_polar_diskslim.py \
      --pro-url https://buy.polar.sh/polar_cl_... \
      --recovery-url https://buy.polar.sh/polar_cl_... \
      --suite-url https://buy.polar.sh/polar_cl_...

  Mode B — Automatic via Polar API (`POLAR_ACCESS_TOKEN` env var or `--token polar_oat_...`):
    Automatically creates the 3 One-Time EUR/USD products + 3 Checkout Links on Polar.sh
    (with `success_url=https://macguardian.baseguard402.xyz/diskslim?polar_checkout_id={CHECKOUT_ID}`
    and `metadata={product, plan}`) and deploys the resulting `https://buy.polar.sh/polar_cl_...`
    URLs encrypted via SSH to `/home/mike/survival-agent/.env` on `survival-bot-vm`!
"""

from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import sys
from typing import Any
import urllib.error
import urllib.request

DS_ROOT = Path(__file__).resolve().parent.parent
MG_TOOLS = DS_ROOT.parent / "MacGuardianAI" / "tools"
if str(MG_TOOLS) not in sys.path:
    sys.path.insert(0, str(MG_TOOLS))

import configure_fiat_sepa  # type: ignore  # noqa: E402

SUCCESS_URL = "https://macguardian.baseguard402.xyz/diskslim?polar_checkout_id={CHECKOUT_ID}"

PRODUCTS_SPEC: list[dict[str, Any]] = [
    {
        "env_key": "DISKSLIM_FIAT_URL_PRO_LIFETIME",
        "plan": "pro_lifetime",
        "product_id_meta": "com.diskslim.ai",
        "name": "DiskSlim AI Pro Cleaner (1 Mac, Lifetime)",
        "description": (
            "One-time lifetime license for DiskSlim AI Pro Cleaner on 1 Apple Silicon Mac (macOS 14+). "
            "Unlocks unlimited Ollama/HuggingFace model diet, Xcode/dev cache cleanup, SHA-256 duplicate removal "
            "& guarded external drive cleanup. Instant offline Ed25519 key (DSPRO-…). Zero subscription."
        ),
        "price_cents": 1900,
    },
    {
        "env_key": "DISKSLIM_FIAT_URL_PRO_RECOVERY",
        "plan": "pro_recovery",
        "product_id_meta": "com.diskslim.ai.recovery",
        "name": "DiskSlim AI Pro+ Data Recovery (1 Mac, Lifetime)",
        "description": (
            "One-time lifetime license for DiskSlim AI Pro Cleaner + Deleted File Rescue & Binary Magic-Byte "
            "File Reconstruction (JPEG, PNG, PDF) on 1 Apple Silicon Mac (macOS 14+). Instant offline Ed25519 key "
            "(DSREC-…). Zero subscription."
        ),
        "price_cents": 3400,
    },
    {
        "env_key": "DISKSLIM_FIAT_URL_SUITE_BUNDLE",
        "plan": "suite_bundle",
        "product_id_meta": "com.mirkoleesch.macsuite.bundle",
        "name": "Mac Power-Suite Bundle (MacGuardian Pro + DiskSlim Pro+ Recovery, 3 Macs)",
        "description": (
            "2-App Lifetime Bundle for up to 3 Apple Silicon Macs: unlocks BOTH MacGuardian AI Pro (Real-Time AI "
            "Attack Shield) AND DiskSlim AI Pro+ Data Recovery with one offline Ed25519 Master Key (MSBUN-…). "
            "Zero subscription."
        ),
        "price_cents": 4900,
    },
]


def _polar_api(method: str, path: str, token: str, payload: dict[str, Any] | None = None) -> dict[str, Any]:
    url = f"https://api.polar.sh/v1/{path.lstrip('/')}"
    body = json.dumps(payload).encode("utf-8") if payload is not None else None
    headers = {
        "Authorization": f"Bearer {token.strip()}",
        "Accept": "application/json",
        "User-Agent": "DiskSlimAI-PolarProvisioner/1.2.1",
    }
    if body is not None:
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=body, headers=headers, method=method.upper())
    try:
        with urllib.request.urlopen(req, timeout=20) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode("utf-8", errors="replace")[:400]
        raise RuntimeError(f"Polar API {method} {path} failed (HTTP {exc.code}): {detail}") from exc


def provision_via_polar_api(token: str, currency: str = "eur") -> dict[str, str]:
    # 1. List existing products to detect organization_id & avoid duplicates
    existing_resp = _polar_api("GET", "products/?limit=100", token)
    items = existing_resp.get("items") or []
    org_id = ""
    by_name: dict[str, dict[str, Any]] = {}
    detected_currency = currency.lower()
    for it in items:
        if not org_id and it.get("organization_id"):
            org_id = str(it["organization_id"])
        nm = str(it.get("name") or "").strip()
        if nm and not it.get("is_archived"):
            by_name[nm.lower()] = it
        for pr in it.get("prices") or []:
            c = str(pr.get("price_currency") or "").lower()
            if c in ("eur", "usd") and "macguardian" in nm.lower():
                detected_currency = c

    if not org_id:
        orgs = (_polar_api("GET", "organizations/?limit=10", token).get("items") or [])
        if orgs:
            org_id = str(orgs[0]["id"])

    existing_links = (_polar_api("GET", "checkout-links/?limit=100", token).get("items") or [])
    links_by_product: dict[str, str] = {}
    for lnk in existing_links:
        u = str(lnk.get("url") or "").strip()
        pids = lnk.get("products") or []
        prod_id = str(lnk.get("product_id") or (pids[0].get("id") if pids and isinstance(pids[0], dict) else "") or "")
        if prod_id and u.startswith("https://"):
            links_by_product[prod_id] = u

    env_updates: dict[str, str] = {}
    for spec in PRODUCTS_SPEC:
        prod = by_name.get(spec["name"].lower())
        if prod is None:
            create_body: dict[str, Any] = {
                "name": spec["name"],
                "description": spec["description"],
                "recurring_interval": None,
                "prices": [
                    {
                        "amount_type": "fixed",
                        "price_amount": spec["price_cents"],
                        "price_currency": detected_currency,
                    }
                ],
                "metadata": {
                    "product": spec["product_id_meta"],
                    "plan": spec["plan"],
                },
            }
            if org_id:
                create_body["organization_id"] = org_id
            prod = _polar_api("POST", "products/", token, create_body)

        prod_uuid = str(prod["id"])
        chk_url = links_by_product.get(prod_uuid, "")
        if not chk_url:
            link_body: dict[str, Any] = {
                "payment_processor": "stripe",
                "products": [prod_uuid],
                "allow_discount_codes": True,
                "success_url": SUCCESS_URL,
                "metadata": {
                    "product": spec["product_id_meta"],
                    "plan": spec["plan"],
                },
            }
            lnk_obj = _polar_api("POST", "checkout-links/", token, link_body)
            chk_url = str(lnk_obj.get("url") or "").strip()
        if not chk_url.startswith("https://"):
            raise RuntimeError(f"Missing checkout link URL for {spec['name']}")
        env_updates[spec["env_key"]] = chk_url

    return env_updates


def main() -> int:
    ap = argparse.ArgumentParser(description="Activate Polar.sh Apple Pay / Card Checkout for DiskSlim AI")
    ap.add_argument("--token", default=os.environ.get("POLAR_ACCESS_TOKEN", ""), help="Polar Access Token (polar_oat_... / polar_pat_...)")
    ap.add_argument("--currency", default="eur", choices=["eur", "usd"], help="Fallback currency if no existing product detected")
    ap.add_argument("--pro-url", default="", help="Direct Polar Checkout Link for DiskSlim Pro Cleaner (19 €)")
    ap.add_argument("--recovery-url", default="", help="Direct Polar Checkout Link for DiskSlim Pro+ Recovery (34 €)")
    ap.add_argument("--suite-url", default="", help="Direct Polar Checkout Link for Mac Power-Suite Bundle (49 €)")
    args = ap.parse_args()

    updates: dict[str, str] = {}
    if args.token.strip():
        updates.update(provision_via_polar_api(args.token.strip(), currency=args.currency))
    if args.pro_url.strip():
        updates["DISKSLIM_FIAT_URL_PRO_LIFETIME"] = args.pro_url.strip()
    if args.recovery_url.strip():
        updates["DISKSLIM_FIAT_URL_PRO_RECOVERY"] = args.recovery_url.strip()
    if args.suite_url.strip():
        updates["DISKSLIM_FIAT_URL_SUITE_BUNDLE"] = args.suite_url.strip()

    if not updates:
        print(json.dumps({"ok": False, "error": "Provide --token (or POLAR_ACCESS_TOKEN) OR --pro-url/--recovery-url/--suite-url."}))
        return 1

    vm_res = configure_fiat_sepa.update_remote_env(updates)
    print(json.dumps({"ok": bool(vm_res.get("ok")), "checkout_links": updates, "vm_env": vm_res}, indent=2))
    return 0 if vm_res.get("ok") else 1


if __name__ == "__main__":
    raise SystemExit(main())

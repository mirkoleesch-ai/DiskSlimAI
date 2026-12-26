#!/usr/bin/env python3
"""
1-Command Polar.sh Product & Checkout-Link Provisioner for DiskSlim AI (`tools/setup_polar_diskslim.py`).

Modes:
  1. Guided Local Browser Wizard (`--wizard`):
     Opens `https://polar.sh/dashboard/macguardian-ai/settings` alongside a local `127.0.0.1`
     1-click German setup page where the user pastes their `polar_oat_...` token into a masked
     field (never logged or printed to stdout), automatically creates the 3 EUR products &
     checkout links, deploys them via SSH to `survival-bot-vm`, and exits cleanly.
  2. Automatic CLI (`--token` or `.license_keys/.env` `POLAR_ACCESS_TOKEN`).
  3. Direct URLs (`--pro-url`, `--recovery-url`, `--suite-url`).
"""

from __future__ import annotations

import argparse
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import os
from pathlib import Path
import secrets
import subprocess
import sys
import threading
from typing import Any
import urllib.error
import urllib.parse
import urllib.request

DS_ROOT = Path(__file__).resolve().parent.parent
MG_ROOT = DS_ROOT.parent / "MacGuardianAI"
LOCAL_KEY_ENV = MG_ROOT / ".license_keys" / ".env"
MG_TOOLS = MG_ROOT / "tools"
if str(MG_TOOLS) not in sys.path:
    sys.path.insert(0, str(MG_TOOLS))

import configure_fiat_sepa  # type: ignore  # noqa: E402

POLAR_SETTINGS_URL = "https://polar.sh/dashboard/macguardian-ai/settings"
KNOWN_ORG_ID = "da60edee-695b-422c-bb99-9305b1f0fa4f"
SUCCESS_URL = "https://macguardian.baseguard402.xyz/diskslim?polar_checkout_id={CHECKOUT_ID}"
RETURN_URL = "https://macguardian.baseguard402.xyz/diskslim#pricing"

# Note: Polar enforces `maxLength: 64` on `ProductCreateOneTime.name`!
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
        "name": "Mac Power-Suite Bundle (2 Apps, 3 Macs, Lifetime)",
        "description": (
            "2-App Lifetime Bundle for up to 3 Apple Silicon Macs: unlocks BOTH MacGuardian AI Pro (Real-Time AI "
            "Attack Shield) AND DiskSlim AI Pro+ Data Recovery with one offline Ed25519 Master Key (MSBUN-…). "
            "Zero subscription."
        ),
        "price_cents": 4900,
    },
]


def _load_saved_polar_token() -> str:
    env_val = os.environ.get("POLAR_ACCESS_TOKEN", "").strip()
    if env_val:
        return env_val
    candidates = [
        LOCAL_KEY_ENV,
        DS_ROOT.parent / "survival-agent" / ".env",
        Path.home() / ".env",
    ]
    for p in candidates:
        try:
            if not p.is_file():
                continue
            for line in p.read_text(encoding="utf-8").splitlines():
                s = line.strip()
                if s.startswith("POLAR_ACCESS_TOKEN="):
                    val = s.split("=", 1)[1].strip().strip('"').strip("'")
                    if val:
                        return val
        except OSError:
            continue
    return ""


def _save_polar_token_locally(token: str) -> None:
    clean = token.strip()
    if not clean:
        return
    LOCAL_KEY_ENV.parent.mkdir(parents=True, exist_ok=True)
    lines = LOCAL_KEY_ENV.read_text(encoding="utf-8").splitlines() if LOCAL_KEY_ENV.is_file() else []
    out: list[str] = []
    replaced = False
    for line in lines:
        if line.strip().startswith("POLAR_ACCESS_TOKEN="):
            out.append(f"POLAR_ACCESS_TOKEN={clean}")
            replaced = True
        else:
            out.append(line)
    if not replaced:
        out.append(f"POLAR_ACCESS_TOKEN={clean}")
    LOCAL_KEY_ENV.write_text("\n".join(out) + "\n", encoding="utf-8")
    os.chmod(LOCAL_KEY_ENV, 0o600)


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
        with urllib.request.urlopen(req, timeout=25) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode("utf-8", errors="replace")[:450]
        raise RuntimeError(f"Polar API {method} {path} failed (HTTP {exc.code}): {detail}") from exc


def provision_via_polar_api(token: str, currency: str = "eur") -> dict[str, str]:
    clean_tok = token.strip()
    is_org_token = clean_tok.startswith("polar_oat_")
    q_org = "" if is_org_token else f"&organization_id={KNOWN_ORG_ID}"

    existing_resp = _polar_api("GET", f"products/?limit=100{q_org}", clean_tok)
    items = existing_resp.get("items") or []
    org_id = KNOWN_ORG_ID
    by_name: dict[str, dict[str, Any]] = {}
    by_meta_plan: dict[str, dict[str, Any]] = {}
    detected_currency = currency.lower()

    for it in items:
        if it.get("organization_id"):
            org_id = str(it["organization_id"])
        if it.get("is_archived"):
            continue
        nm = str(it.get("name") or "").strip()
        if nm:
            by_name[nm.lower()] = it
        meta = it.get("metadata") or {}
        if meta.get("plan") and meta.get("product"):
            by_meta_plan[f"{meta['product']}:{meta['plan']}"] = it
        for pr in it.get("prices") or []:
            c = str(pr.get("price_currency") or "").lower()
            if c in ("eur", "usd") and "macguardian" in nm.lower():
                detected_currency = c

    existing_links = (_polar_api("GET", f"checkout-links/?limit=100{q_org}", clean_tok).get("items") or [])
    links_by_product: dict[str, str] = {}
    for lnk in existing_links:
        u = str(lnk.get("url") or "").strip()
        pids = lnk.get("products") or []
        prod_id = str(
            lnk.get("product_id")
            or (pids[0].get("id") if pids and isinstance(pids[0], dict) else (pids[0] if pids and isinstance(pids[0], str) else ""))
            or ""
        )
        if prod_id and u.startswith("https://"):
            links_by_product[prod_id] = u

    env_updates: dict[str, str] = {}
    for spec in PRODUCTS_SPEC:
        meta_key = f"{spec['product_id_meta']}:{spec['plan']}"
        prod = by_meta_plan.get(meta_key) or by_name.get(spec["name"].lower())
        if prod is None:
            create_body: dict[str, Any] = {
                "name": spec["name"][:64],
                "description": spec["description"],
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
            if not is_org_token and org_id:
                create_body["organization_id"] = org_id
            try:
                prod = _polar_api("POST", "products/", clean_tok, create_body)
            except RuntimeError as err:
                if "organization_id" in str(err) and "organization_id" in create_body:
                    create_body.pop("organization_id", None)
                    prod = _polar_api("POST", "products/", clean_tok, create_body)
                else:
                    raise

        prod_uuid = str(prod["id"])
        chk_url = links_by_product.get(prod_uuid, "")
        if not chk_url:
            link_body: dict[str, Any] = {
                "payment_processor": "stripe",
                "products": [prod_uuid],
                "label": spec["name"][:64],
                "allow_discount_codes": True,
                "success_url": SUCCESS_URL,
                "return_url": RETURN_URL,
                "metadata": {
                    "product": spec["product_id_meta"],
                    "plan": spec["plan"],
                },
            }
            lnk_obj = _polar_api("POST", "checkout-links/", clean_tok, link_body)
            chk_url = str(lnk_obj.get("url") or "").strip()
        if not chk_url.startswith("https://"):
            raise RuntimeError(f"Missing checkout link URL for {spec['name']}")
        env_updates[spec["env_key"]] = chk_url

    return env_updates


def run_browser_wizard() -> int:
    nonce = secrets.token_urlsafe(16)
    result_box: dict[str, Any] = {"done": False, "exit_code": 1, "summary": {}}

    html_page = f"""<!DOCTYPE html>
<html lang="de">
<head>
  <meta charset="utf-8" />
  <title>DiskSlim AI — Polar.sh 1-Klick-Einrichtung</title>
  <style>
    body {{
      margin: 0; padding: 36px 18px;
      font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", sans-serif;
      background: #070d14; color: #f1f5f9;
    }}
    .card {{
      max-width: 640px; margin: 0 auto; background: #0e1722;
      border: 1px solid rgba(20,184,166,0.35); border-radius: 18px; padding: 28px;
      box-shadow: 0 18px 48px rgba(0,0,0,0.45);
    }}
    h1 {{ margin: 0 0 8px; font-size: 1.45rem; }}
    .sub {{ color: #94a3b8; font-size: 0.94rem; margin-bottom: 20px; }}
    .steps {{
      background: #09111b; border: 1px solid rgba(56,189,248,0.2);
      border-radius: 12px; padding: 16px 18px; font-size: 0.92rem; line-height: 1.6;
    }}
    .steps ol {{ margin: 6px 0 0; padding-left: 20px; }}
    .steps code {{
      background: rgba(20,184,166,0.15); color: #5eead4;
      padding: 2px 6px; border-radius: 5px; font-size: 0.85rem;
    }}
    .btn {{
      display: inline-flex; align-items: center; justify-content: center; gap: 8px;
      padding: 12px 18px; border-radius: 11px; font-weight: 700; font-size: 0.96rem;
      border: none; cursor: pointer; text-decoration: none;
    }}
    .btn-open {{ background: #1e293b; color: #7dd3fc; border: 1px solid rgba(56,189,248,0.35); margin-top: 10px; }}
    .btn-go {{
      width: 100%; margin-top: 16px; color: #fff;
      background: linear-gradient(135deg, #14b8a6, #0284c7);
      box-shadow: 0 8px 24px rgba(20,184,166,0.3);
    }}
    input {{
      width: 100%; box-sizing: border-box; padding: 12px 14px; margin-top: 8px;
      border-radius: 10px; border: 1px solid rgba(56,189,248,0.3);
      background: #060b12; color: #fff; font-size: 0.96rem; font-family: ui-monospace, monospace;
    }}
    #status {{
      display: none; margin-top: 16px; padding: 14px; border-radius: 11px;
      font-size: 0.9rem; line-height: 1.5; word-break: break-word;
    }}
  </style>
</head>
<body>
  <div class="card">
    <h1> Polar.sh Sofortkauf für DiskSlim AI freischalten</h1>
    <div class="sub">Dein Token bleibt 100 % lokal auf deinem Mac (<code>.license_keys/.env</code>, <code>chmod 600</code>) und taucht in keinem Chat oder Log auf.</div>

    <div class="steps">
      <strong>In 30 Sekunden erledigt:</strong>
      <ol>
        <li>Im Polar-Tab (wurde eben geöffnet) links unten auf <strong>Settings</strong> klicken und zu <strong>Developers → Organization Access Tokens</strong> scrollen → <strong>New Token</strong>.</li>
        <li>Name z. B. <code>DiskSlim</code> eingeben und diese Scopes anhaken:<br/>
            <code>products:read</code> • <code>products:write</code> • <code>checkout_links:read</code> • <code>checkout_links:write</code></li>
        <li>Erstelltes Token (<code>polar_oat_…</code>) kopieren, unten einfügen und auf den grünen Button klicken:</li>
      </ol>
      <a class="btn btn-open" href="{POLAR_SETTINGS_URL}" target="_blank" rel="noopener">↗ Polar-Settings erneut öffnen ({POLAR_SETTINGS_URL})</a>
    </div>

    <div style="margin-top:18px;">
      <label style="font-size:0.88rem;color:#cbd5e1;font-weight:600;">Polar Organization Access Token (verdeckt):</label>
      <input type="password" id="tok" placeholder="polar_oat_..." autocomplete="off" autofocus />
    </div>

    <details style="margin-top:12px;font-size:0.84rem;color:#94a3b8;">
      <summary style="cursor:pointer;">Alternativ: Du hast die 3 Checkout-Links schon manuell in Polar kopiert?</summary>
      <input type="url" id="u1" placeholder="19 € Pro Cleaner URL (https://buy.polar.sh/polar_cl_...)" />
      <input type="url" id="u2" placeholder="34 € Pro+ Recovery URL (https://buy.polar.sh/polar_cl_...)" />
      <input type="url" id="u3" placeholder="49 € Mac Power-Suite URL (https://buy.polar.sh/polar_cl_...)" />
    </details>

    <button class="btn btn-go" id="goBtn" onclick="submitSetup()">⚡ Jetzt alle 3 Tarife (19 € / 34 € / 49 €) automatisch anlegen &amp; auf Cloud-VM aktivieren</button>
    <div id="status"></div>
  </div>

  <script>
    async function submitSetup() {{
      const tok = document.getElementById('tok').value.trim();
      const u1 = document.getElementById('u1').value.trim();
      const u2 = document.getElementById('u2').value.trim();
      const u3 = document.getElementById('u3').value.trim();
      const st = document.getElementById('status');
      const btn = document.getElementById('goBtn');
      if (!tok && !u1) {{
        st.style.display = 'block';
        st.style.background = 'rgba(245,158,11,0.16)';
        st.style.border = '1px solid #f59e0b';
        st.textContent = 'Bitte füge zuerst dein Polar-Token (polar_oat_...) oben ein.';
        return;
      }}
      btn.disabled = true;
      st.style.display = 'block';
      st.style.background = 'rgba(56,189,248,0.14)';
      st.style.border = '1px solid #38bdf8';
      st.textContent = '⏳ Lege die 3 EUR-Produkte + Checkout-Links auf Polar.sh an und aktiviere sie per SSH auf deiner Cloud-VM (~5 Sek.)…';
      try {{
        const r = await fetch('/{nonce}/submit', {{
          method: 'POST',
          headers: {{'Content-Type': 'application/json'}},
          body: JSON.stringify({{ token: tok, pro_url: u1, recovery_url: u2, suite_url: u3 }})
        }});
        const d = await r.json();
        if (r.ok && d.ok) {{
          st.style.background = 'rgba(34,197,94,0.16)';
          st.style.border = '1px solid #22c55e';
          st.innerHTML = '<strong>✅ Fertig! Alle 3 Apple-Pay-/Karten-Checkouts sind jetzt live geschaltet:</strong><br/><pre style="margin:8px 0 0;white-space:pre-wrap;color:#5eead4;font-size:0.82rem;">' + JSON.stringify(d.checkout_links, null, 2) + '</pre><br/>Du kannst diesen Tab jetzt schließen – Antigravity prüft gerade automatisch den Live-Checkout.';
        }} else {{
          btn.disabled = false;
          st.style.background = 'rgba(239,68,68,0.16)';
          st.style.border = '1px solid #ef4444';
          st.textContent = 'Fehler: ' + (d.error || 'Unbekannter Fehler');
        }}
      }} catch (e) {{
        btn.disabled = false;
        st.style.background = 'rgba(239,68,68,0.16)';
        st.style.border = '1px solid #ef4444';
        st.textContent = 'Netzwerkfehler: ' + e.message;
      }}
    }}
  </script>
</body>
</html>"""

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, fmt: str, *args: Any) -> None:
            return  # suppress access logs completely

        def do_GET(self) -> None:
            if self.path.split("?", 1)[0] != f"/{nonce}":
                self.send_response(404)
                self.end_headers()
                return
            body = html_page.encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_POST(self) -> None:
            if self.path != f"/{nonce}/submit":
                self.send_response(404)
                self.end_headers()
                return
            length = int(self.headers.get("Content-Length") or "0")
            raw = self.rfile.read(length)
            try:
                data = json.loads(raw.decode("utf-8"))
                tok = str(data.get("token") or "").strip()
                updates: dict[str, str] = {}
                if tok:
                    updates.update(provision_via_polar_api(tok, currency="eur"))
                    _save_polar_token_locally(tok)
                if str(data.get("pro_url") or "").strip():
                    updates["DISKSLIM_FIAT_URL_PRO_LIFETIME"] = str(data["pro_url"]).strip()
                if str(data.get("recovery_url") or "").strip():
                    updates["DISKSLIM_FIAT_URL_PRO_RECOVERY"] = str(data["recovery_url"]).strip()
                if str(data.get("suite_url") or "").strip():
                    updates["DISKSLIM_FIAT_URL_SUITE_BUNDLE"] = str(data["suite_url"]).strip()
                if not updates:
                    raise RuntimeError("Kein Token und keine Checkout-URLs angegeben.")

                vm_res = configure_fiat_sepa.update_remote_env(updates)
                if not vm_res.get("ok"):
                    raise RuntimeError(f"VM-Update fehlgeschlagen: {vm_res.get('error')}")

                resp_obj = {"ok": True, "checkout_links": updates, "vm_env": vm_res}
                resp_bytes = json.dumps(resp_obj).encode("utf-8")
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(resp_bytes)))
                self.end_headers()
                self.wfile.write(resp_bytes)

                result_box["done"] = True
                result_box["exit_code"] = 0
                result_box["summary"] = resp_obj
                threading.Thread(target=self.server.shutdown, daemon=True).start()
            except Exception as exc:  # noqa: BLE001
                err_bytes = json.dumps({"ok": False, "error": str(exc)[:380]}).encode("utf-8")
                self.send_response(400)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(err_bytes)))
                self.end_headers()
                self.wfile.write(err_bytes)

    srv = HTTPServer(("127.0.0.1", 0), Handler)
    port = srv.server_address[1]
    wizard_url = f"http://127.0.0.1:{port}/{nonce}"
    try:
        subprocess.run(["open", POLAR_SETTINGS_URL], check=False)
        subprocess.run(["open", wizard_url], check=False)
    except Exception:
        pass
    print(f"WIZARD_READY_ON http://127.0.0.1:{port}/<redacted> (opened Polar Settings + Local Setup Tab)", flush=True)
    srv.serve_forever()
    print(json.dumps(result_box["summary"], indent=2, ensure_ascii=False), flush=True)
    return int(result_box["exit_code"])


def main() -> int:
    ap = argparse.ArgumentParser(description="Activate Polar.sh Apple Pay / Card Checkout for DiskSlim AI")
    ap.add_argument("--wizard", action="store_true", help="Open guided 1-click browser setup tab + Polar settings")
    ap.add_argument("--token", default="", help="Polar Access Token (loaded automatically from .license_keys/.env if omitted)")
    ap.add_argument("--currency", default="eur", choices=["eur", "usd"], help="Fallback currency if no existing product detected")
    ap.add_argument("--pro-url", default="", help="Direct Polar Checkout Link for DiskSlim Pro Cleaner (19 €)")
    ap.add_argument("--recovery-url", default="", help="Direct Polar Checkout Link for DiskSlim Pro+ Recovery (34 €)")
    ap.add_argument("--suite-url", default="", help="Direct Polar Checkout Link for Mac Power-Suite Bundle (49 €)")
    args = ap.parse_args()

    if args.wizard:
        return run_browser_wizard()

    updates: dict[str, str] = {}
    resolved_token = (args.token or _load_saved_polar_token()).strip()
    if resolved_token:
        updates.update(provision_via_polar_api(resolved_token, currency=args.currency))
    if args.pro_url.strip():
        updates["DISKSLIM_FIAT_URL_PRO_LIFETIME"] = args.pro_url.strip()
    if args.recovery_url.strip():
        updates["DISKSLIM_FIAT_URL_PRO_RECOVERY"] = args.recovery_url.strip()
    if args.suite_url.strip():
        updates["DISKSLIM_FIAT_URL_SUITE_BUNDLE"] = args.suite_url.strip()

    if not updates:
        print(json.dumps({"ok": False, "error": "Provide --wizard, --token (or POLAR_ACCESS_TOKEN), OR --pro-url/--recovery-url/--suite-url."}))
        return 1

    vm_res = configure_fiat_sepa.update_remote_env(updates)
    print(json.dumps({"ok": bool(vm_res.get("ok")), "checkout_links": updates, "vm_env": vm_res}, indent=2))
    return 0 if vm_res.get("ok") else 1


if __name__ == "__main__":
    raise SystemExit(main())

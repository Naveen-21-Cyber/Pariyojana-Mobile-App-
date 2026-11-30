#!/usr/bin/env python3
"""
sync_play_store_website.py
=============================================================================
Automated Dynamic Metadata Sync for Pariyojana Website
Fetches live data from Google Play Store:
  https://play.google.com/store/apps/details?id=com.navii.pariyojana
And local sources (pubspec.yaml, fastlane changelogs) to generate:
  website/app_data.json
=============================================================================
"""

import os
import sys
import re
import json
import subprocess
import html
from datetime import datetime, timezone

PACKAGE_NAME = "com.navii.pariyojana"
PLAY_STORE_URL = f"https://play.google.com/store/apps/details?id={PACKAGE_NAME}&hl=en&gl=US"
ROOT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
WEBSITE_DIR = os.path.join(ROOT_DIR, "website")
OUTPUT_JSON = os.path.join(WEBSITE_DIR, "app_data.json")
PUBSPEC_PATH = os.path.join(ROOT_DIR, "pubspec.yaml")
CHANGELOG_DIR = os.path.join(ROOT_DIR, "fastlane", "metadata", "android", "en-US", "changelogs")

def clean_play_store_text(text: str) -> str:
    """Cleans up escaped characters and HTML tags from Play Store strings."""
    if not text:
        return ""
    # Common JS / Google Play escapes
    t = text.replace(r"\u003cbr\u003e", "\n")
    t = t.replace(r"\u003cbr/\u003e", "\n")
    t = t.replace(r"\u003c/p\u003e", "\n")
    t = t.replace(r"\u003cp\u003e", "")
    t = t.replace(r"\u0026amp;", "&")
    t = t.replace(r"\u0026#39;", "'")
    t = t.replace(r"\u0026quot;", '"')
    t = t.replace(r"\u003c", "<").replace(r"\u003e", ">")
    t = t.replace("<br>", "\n").replace("<br/>", "\n").replace("<br />", "\n")
    t = html.unescape(t)
    # Strip any remaining raw HTML tags
    t = re.sub(r'<[^>]+>', '', t)
    return t.strip()

def get_local_version_info():
    """Reads pubspec.yaml for the current build version."""
    version = "1.2.3"
    build_num = 57
    if os.path.exists(PUBSPEC_PATH):
        try:
            with open(PUBSPEC_PATH, "r", encoding="utf-8") as f:
                for line in f:
                    if line.startswith("version:"):
                        raw = line.split(":", 1)[1].strip()
                        if "+" in raw:
                            version, b_num = raw.split("+", 1)
                            build_num = int(b_num.strip())
                        else:
                            version = raw
                        break
        except Exception as e:
            print(f"[WARN] Error reading pubspec.yaml: {e}")
    return version, build_num

def get_local_changelogs():
    """Reads fastlane changelog files sorted by version code."""
    history = []
    if os.path.exists(CHANGELOG_DIR):
        files = sorted(os.listdir(CHANGELOG_DIR), reverse=True)
        for fname in files:
            fpath = os.path.join(CHANGELOG_DIR, fname)
            if os.path.isfile(fpath) and fname.endswith(".txt"):
                try:
                    with open(fpath, "r", encoding="utf-8") as f:
                        content = f.read().strip()
                        if not content:
                            continue
                        lines = [l.strip() for l in content.splitlines() if l.strip()]
                        title = lines[0] if lines else f"Release {fname[:-4]}"
                        items = lines[1:] if len(lines) > 1 else [title]
                        history.append({
                            "file": fname,
                            "title": title,
                            "items": items
                        })
                except Exception as e:
                    print(f"[WARN] Error reading changelog {fname}: {e}")
    return history

def fetch_play_store_html():
    """Fetches the Google Play Store page using curl.exe or urllib."""
    try:
        res = subprocess.run(
            ["curl.exe", "-s", "-L", "--max-time", "15",
             "-H", "User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
             PLAY_STORE_URL],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="ignore",
            timeout=18
        )
        if res.returncode == 0 and res.stdout and ("Pariyojana" in res.stdout or "com.navii.pariyojana" in res.stdout):
            print("[INFO] Successfully fetched Google Play HTML via curl.")
            return res.stdout
    except Exception as e:
        print(f"[WARN] curl failed: {e}")

    try:
        import urllib.request
        import ssl
        ctx = ssl.create_default_context()
        ctx.check_hostname = False
        ctx.verify_mode = ssl.CERT_NONE
        req = urllib.request.Request(
            PLAY_STORE_URL,
            headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"}
        )
        with urllib.request.urlopen(req, context=ctx, timeout=15) as resp:
            content = resp.read().decode("utf-8", errors="ignore")
            if "Pariyojana" in content:
                print("[INFO] Successfully fetched Google Play HTML via urllib.")
                return content
    except Exception as e:
        print(f"[WARN] urllib failed: {e}")

    return None

def parse_play_store_data(html_content, local_version, local_build):
    """Extracts live store data from Google Play HTML."""
    data = {
        "packageName": PACKAGE_NAME,
        "appName": "Pariyojana",
        "currentVersion": local_version,
        "versionCode": local_build,
        "updatedDate": "Latest Release",
        "lastSynced": datetime.now(timezone.utc).isoformat(),
        "fetchIntervalHours": 4,
        "status": "LIVE",
        "rating": "5.0",
        "downloads": "10+",
        "minAndroid": "Android 10+ (API 29+)",
        "storeUrl": f"https://play.google.com/store/apps/details?id={PACKAGE_NAME}",
        "whatsNew": [],
        "source": "fallback"
    }

    if not html_content:
        print("[WARN] No HTML content provided, using local metadata.")
        return data

    data["source"] = "google_play_live"

    # 1. Version extraction
    v_match = re.search(r'"141":\s*\[\[\["([^"]+)"\]\]', html_content)
    if v_match:
        data["currentVersion"] = v_match.group(1).strip()
    else:
        v_matches = re.findall(r'\[\[\["(\d+\.\d+\.\d+)"\]\]', html_content)
        if v_matches:
            data["currentVersion"] = v_matches[0]

    # 2. What's new extraction
    wn_match = re.search(r'"145":\s*\[null,\s*\[null,\s*"([^"]+)"\]\]', html_content)
    if wn_match:
        raw_wn = clean_play_store_text(wn_match.group(1))
        lines = [l.strip() for l in raw_wn.splitlines() if l.strip()]
        cleaned_items = []
        for l in lines:
            if l.lower().startswith("what's new") or l.lower().startswith("what&#39;s new"):
                data["whatsNewTitle"] = l
                continue
            cleaned_items.append(l)
        if cleaned_items:
            data["whatsNew"] = cleaned_items

    # 3. Updated Date
    date_match = re.search(r'<div class="lXlx5">Updated on</div><div class="xg1aie">([^<]+)</div>', html_content)
    if date_match:
        data["updatedDate"] = clean_play_store_text(date_match.group(1))
    else:
        d_match2 = re.search(r'"146":\s*\[\["([^"]+)"', html_content)
        if d_match2:
            data["updatedDate"] = clean_play_store_text(d_match2.group(1))

    # 4. Downloads
    dl_match = re.search(r'<div class="ClM7O">([^<]+)</div><div class="g1rdde">Downloads</div>', html_content)
    if dl_match:
        data["downloads"] = clean_play_store_text(dl_match.group(1))

    # 5. Rating
    rating_match = re.search(r'<div class="TT9eCd">([^<]+)</div>', html_content)
    if rating_match:
        data["rating"] = rating_match.group(1).replace("★", "").strip()

    return data

def main():
    print("=" * 60)
    print("  PARIYOJANA — Dynamic Google Play & Website Auto-Sync")
    print("=" * 60)

    local_ver, local_build = get_local_version_info()
    print(f"[INFO] Local codebase version: v{local_ver} (build {local_build})")

    local_changelogs = get_local_changelogs()
    print(f"[INFO] Found {len(local_changelogs)} local changelog entries.")

    html_content = fetch_play_store_html()
    data = parse_play_store_data(html_content, local_ver, local_build)

    # Attach historical changelogs
    data["changelogHistory"] = local_changelogs

    # Never downgrade below local pubspec.yaml version while a Play Store release is in review
    def _ver_tuple(v):
        try:
            return tuple(int(x) for x in str(v).lstrip("v").split(".")[:3])
        except Exception:
            return (0, 0, 0)

    if _ver_tuple(local_ver) > _ver_tuple(data.get("currentVersion", "0.0.0")):
        data["currentVersion"] = local_ver
        data["versionCode"] = local_build
        data["updatedDate"] = datetime.now(timezone.utc).strftime("%b %d, %Y").replace(" 0", " ")
        if local_changelogs:
            data["whatsNew"] = local_changelogs[0]["items"]
            if "title" in local_changelogs[0]:
                data["whatsNewTitle"] = local_changelogs[0]["title"]

    # Fallback to local changelog if whatsNew is empty
    if not data.get("whatsNew") and local_changelogs:
        data["whatsNew"] = local_changelogs[0]["items"]
        if "title" in local_changelogs[0]:
            data["whatsNewTitle"] = local_changelogs[0]["title"]

    os.makedirs(WEBSITE_DIR, exist_ok=True)
    with open(OUTPUT_JSON, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)

    print(f"[SUCCESS] Wrote dynamic metadata to: {OUTPUT_JSON}")
    print(f"  • Version: {data.get('currentVersion')}")
    print(f"  • Updated Date: {data.get('updatedDate')}")
    print(f"  • Downloads: {data.get('downloads')}")
    print(f"  • Rating: {data.get('rating')}")
    print(f"  • What's New items: {len(data.get('whatsNew', []))}")
    print(f"  • Status: {data.get('status')} ({data.get('source')})")
    print("=" * 60)

if __name__ == "__main__":
    main()

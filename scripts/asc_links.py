"""Point the store page (VERSION) at the new site: support, marketing and privacy links in every language. Submits nothing."""
import os, sys, requests
from asc_common import *

VERSION = os.environ["VERSION"]
OLD = "https://claude.ai/artifact/31eMMGW1pU9G7c1zyDPjWL"
BASE = "https://mnapp.pages.dev/"


def links(code):
    root = BASE + ("ar/" if code.startswith("ar") else "") + "babymeter"
    return root, root + "/support", root + "/privacy"


for code in ("en-US", "ar-SA"):
    for u in links(code):
        r = requests.get(u, timeout=30)
        print("page", r.status_code, u, "BabyMeter" in r.text, flush=True)
        if r.status_code != 200 or "BabyMeter" not in r.text:
            sys.exit("a page is missing: stopping")


def pages(path, **params):
    out, url, first = [], path, True
    while url:
        r = get(url, **params) if first else get(url)
        first = False
        if not r:
            break
        out += r.get("data", [])
        url = (r.get("links") or {}).get("next")
    return out


AID = app()["id"]
ver = next(v for v in pages(f"/v1/apps/{AID}/appStoreVersions", limit="10") if v["attributes"]["versionString"] == VERSION)
print("version", VERSION, ver["attributes"].get("appStoreState"), flush=True)
for loc in pages(f"/v1/appStoreVersions/{ver['id']}/appStoreVersionLocalizations", limit="50"):
    a = loc["attributes"]
    root, support, _ = links(a["locale"])
    attrs = {"supportUrl": support, "marketingUrl": root}
    for k in ("description", "promotionalText"):
        t = a.get(k) or ""
        if OLD in t:
            for line in t.splitlines():
                if OLD in line:
                    print("  was:", line, flush=True)
            for tail, new in (("#privacy", _), ("#support", support), ("", root)):
                t = t.replace(OLD + tail, new)
            attrs[k] = t
            print("  now:", [x for x in t.splitlines() if "mnapp" in x], flush=True)
    r = patch(f"/v1/appStoreVersionLocalizations/{loc['id']}", {"data": {"type": "appStoreVersionLocalizations",
              "id": loc["id"], "attributes": attrs}})
    n = (r or {}).get("data", {}).get("attributes", {})
    print("store", a["locale"], n.get("supportUrl"), n.get("marketingUrl"),
          "| OLD LINK IN TEXT" if "claude.ai" in ((n.get("description") or "") + (n.get("promotionalText") or "")) else "", flush=True)
infos = pages(f"/v1/apps/{AID}/appInfos")
for i in infos:
    print("info", i["attributes"].get("appStoreState"), i["attributes"].get("state"), flush=True)
info = next((i for i in infos if (i["attributes"].get("appStoreState") or i["attributes"].get("state"))
             not in ("READY_FOR_SALE", "READY_FOR_DISTRIBUTION")), None)
if not info:
    sys.exit("no editable app info")
for loc in pages(f"/v1/appInfos/{info['id']}/appInfoLocalizations", limit="50"):
    r = patch(f"/v1/appInfoLocalizations/{loc['id']}", {"data": {"type": "appInfoLocalizations", "id": loc["id"],
              "attributes": {"privacyPolicyUrl": links(loc["attributes"]["locale"])[2]}}})
    print("privacy", loc["attributes"]["locale"], (r or {}).get("data", {}).get("attributes", {}).get("privacyPolicyUrl"), flush=True)
print("done; nothing was submitted", flush=True)

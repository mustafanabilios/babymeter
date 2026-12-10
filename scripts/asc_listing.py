"""Read-only report of the App Store listing, plus a no-op write to test permissions."""
from asc_common import *

a = app(); aid = a["id"]
print("APP", aid, a["attributes"].get("name"), a["attributes"].get("primaryLocale"), a["attributes"].get("sku"))

infos = get(f"/v1/apps/{aid}/appInfos", include="primaryCategory,secondaryCategory") or {}
for info in infos.get("data", []):
    at = info["attributes"]
    rel = info["relationships"]
    print("\nAPPINFO", info["id"], at.get("appStoreState") or at.get("state"), "ageRating:", at.get("appStoreAgeRating"),
          "primary:", (rel.get("primaryCategory", {}).get("data") or {}).get("id"),
          "secondary:", (rel.get("secondaryCategory", {}).get("data") or {}).get("id"))
    locs = get(f"/v1/appInfos/{info['id']}/appInfoLocalizations") or {}
    for l in locs.get("data", []):
        la = l["attributes"]
        print("  INFO-LOC", l["id"], la.get("locale"), "| name:", la.get("name"), "| subtitle:", la.get("subtitle"),
              "| privacyUrl:", la.get("privacyPolicyUrl"))

vers = get(f"/v1/apps/{aid}/appStoreVersions", limit="10") or {}
for v in vers.get("data", []):
    va = v["attributes"]
    print("\nVERSION", v["id"], va.get("platform"), va.get("versionString"), va.get("appStoreState"), va.get("appVersionState"),
          "release:", va.get("releaseType"), "copyright:", va.get("copyright"))
    locs = get(f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations") or {}
    for l in locs.get("data", []):
        la = l["attributes"]
        print("  VER-LOC", l["id"], la.get("locale"), "| keywords:", la.get("keywords"),
              "| promo:", (la.get("promotionalText") or "")[:80], "| desc chars:", len(la.get("description") or ""),
              "| support:", la.get("supportUrl"), "| marketing:", la.get("marketingUrl"))
        sets = get(f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets") or {}
        for s in sets.get("data", []):
            shots = get(f"/v1/appScreenshotSets/{s['id']}/appScreenshots") or {}
            print("    SHOTS", s["attributes"].get("screenshotDisplayType"), len(shots.get("data", [])))

subs = get(f"/v1/apps/{aid}/subscriptionGroups", include="subscriptions") or {}
for g in subs.get("data", []):
    print("\nSUB-GROUP", g["id"], g["attributes"].get("referenceName"))
for s in subs.get("included", []) or []:
    sa = s["attributes"]
    print("  SUB", s["id"], sa.get("productId"), sa.get("name"), sa.get("subscriptionPeriod"), sa.get("state"))
iaps = get(f"/v2/apps/{aid}/inAppPurchases") or get(f"/v1/apps/{aid}/inAppPurchasesV2") or {}
for p in iaps.get("data", []):
    pa = p["attributes"]
    print("IAP", p["id"], pa.get("productId"), pa.get("name"), pa.get("inAppPurchaseType"), pa.get("state"))

# Permission test: write the live promotional text back unchanged.
live = next((v for v in vers.get("data", []) if v["attributes"].get("appStoreState") == "READY_FOR_SALE"), None)
if live:
    locs = get(f"/v1/appStoreVersions/{live['id']}/appStoreVersionLocalizations") or {}
    for l in locs.get("data", [])[:1]:
        same = l["attributes"].get("promotionalText")
        r = patch(f"/v1/appStoreVersionLocalizations/{l['id']}",
                  {"data": {"type": "appStoreVersionLocalizations", "id": l["id"], "attributes": {"promotionalText": same}}})
        print("\nWRITE TEST (promo text unchanged):", "OK" if r is not None else "DENIED")

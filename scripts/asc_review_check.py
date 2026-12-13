"""Read-only pre-submission check of everything App Review looks at in App Store Connect."""
import json
from asc_common import *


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


def show(title, obj):
    print(f"== {title}", flush=True)
    print(json.dumps(obj, indent=1, ensure_ascii=False)[:3000], flush=True)


a = app()
AID = a["id"]
show("app", {k: a["attributes"].get(k) for k in ("name", "bundleId", "primaryLocale", "contentRightsDeclaration", "isOrEverWasMadeForKids")})

vers = pages(f"/v1/apps/{AID}/appStoreVersions", limit="10")
for v in vers[:4]:
    print("version", v["attributes"].get("versionString"), v["attributes"].get("appStoreState"), v["attributes"].get("appVersionState"),
          "copyright:", v["attributes"].get("copyright"), "release:", v["attributes"].get("releaseType"), flush=True)
ver = next(v for v in vers if v["attributes"]["versionString"] == "2.0.0")
VID = ver["id"]

b = get(f"/v1/appStoreVersions/{VID}/build")
if b and b.get("data"):
    ba = b["data"]["attributes"]
    show("attached build", {k: ba.get(k) for k in ("version", "processingState", "usesNonExemptEncryption", "expired", "minOsVersion")})

rd = get(f"/v1/appStoreVersions/{VID}/appStoreReviewDetail")
show("review detail", (rd or {}).get("data", {}).get("attributes") if rd else None)

infos = pages(f"/v1/apps/{AID}/appInfos")
for info in infos:
    ia = info["attributes"]
    print("appInfo", info["id"], ia.get("appStoreState") or ia.get("state"), "ageRating:", ia.get("appStoreAgeRating"), "kids:", ia.get("kidsAgeBand"), flush=True)
    for rel in ("primaryCategory", "secondaryCategory"):
        c = get(f"/v1/appInfos/{info['id']}/{rel}")
        print(" ", rel, (c or {}).get("data", {}) and c["data"]["id"], flush=True)
    ar = get(f"/v1/appInfos/{info['id']}/ageRatingDeclaration")
    if ar and ar.get("data"):
        show("age rating declaration", ar["data"]["attributes"])

for loc in pages(f"/v1/appStoreVersions/{VID}/appStoreVersionLocalizations"):
    la = loc["attributes"]
    print("loc", la["locale"], "desc", len(la.get("description") or ""), "kw", len(la.get("keywords") or ""), "whatsNew", len(la.get("whatsNew") or ""),
          "support", la.get("supportUrl"), "marketing", la.get("marketingUrl"), flush=True)
for loc in pages(f"/v1/appInfos/{infos[0]['id']}/appInfoLocalizations"):
    la = loc["attributes"]
    print("info loc", la["locale"], la.get("name"), "|", la.get("subtitle"), "| privacy:", la.get("privacyPolicyUrl"), flush=True)

groups = pages(f"/v1/apps/{AID}/subscriptionGroups")
for g in groups:
    print("group", g["attributes"].get("referenceName"), flush=True)
    for s in pages(f"/v1/subscriptionGroups/{g['id']}/subscriptions"):
        sa = s["attributes"]
        locs = pages(f"/v1/subscriptions/{s['id']}/subscriptionLocalizations")
        shot = get(f"/v1/subscriptions/{s['id']}/appStoreReviewScreenshot")
        print(" sub", sa.get("productId"), sa.get("state"), sa.get("subscriptionPeriod"), "group level", sa.get("groupLevel"),
              "locs", [(l["attributes"]["locale"], l["attributes"].get("state")) for l in locs],
              "review shot", bool(shot and shot.get("data")), flush=True)
    gl = pages(f"/v1/subscriptionGroups/{g['id']}/subscriptionGroupLocalizations")
    print("  group locs", [(l["attributes"]["locale"], l["attributes"].get("state")) for l in gl], flush=True)

iaps = pages(f"/v1/apps/{AID}/inAppPurchasesV2")
for p in iaps:
    pa = p["attributes"]
    print("iap", pa.get("productId"), pa.get("inAppPurchaseType"), pa.get("state"), flush=True)

av = get(f"/v2/appAvailabilities/{AID}") or get(f"/v1/apps/{AID}/appAvailabilityV2")
print("availability", json.dumps((av or {}).get("data", {}).get("attributes"))[:300], flush=True)

subs = pages(f"/v1/apps/{AID}/reviewSubmissions", limit="10")
for s in subs:
    print("review submission", s["id"], s["attributes"].get("state"), s["attributes"].get("submittedDate"), flush=True)

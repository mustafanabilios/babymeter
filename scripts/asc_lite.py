"""Create the lower-priced yearly plan used by paywall B: premium_annual_lite at US $9.99,
with Apple's equalized prices in every other territory. Idempotent. Submits nothing for review."""
import hashlib, os, sys, time
import requests
from asc_common import *

PRODUCT = "premium_annual_lite"
USD = "9.99"
HERE = os.path.dirname(os.path.abspath(__file__))
SHOT = os.path.join(HERE, "..", "store", "review", "paywall-b.png")


def all_pages(path, **params):
    out, url, first = [], path, True
    while url:
        r = get(url, **params) if first else get(url)
        first = False
        if not r:
            break
        out += r.get("data", [])
        url = (r.get("links") or {}).get("next")
    return out


a = app()
groups = all_pages(f"/v1/apps/{a['id']}/subscriptionGroups")
group = groups[0]
subs = all_pages(f"/v1/subscriptionGroups/{group['id']}/subscriptions")
sub = next((x for x in subs if x["attributes"]["productId"] == PRODUCT), None)
if not sub:
    r = post("/v1/subscriptions", {"data": {"type": "subscriptions", "attributes": {
        "name": "Plus Yearly (B)", "productId": PRODUCT, "subscriptionPeriod": "ONE_YEAR", "familySharable": False,
        "reviewNote": "Yearly BabyMeter Plus plan shown on the second paywall design (A/B test). Same features as premium_annual."},
        "relationships": {"group": {"data": {"type": "subscriptionGroups", "id": group["id"]}}}}})
    if not r:
        sys.exit("could not create subscription")
    sub = r["data"]
print("subscription", sub["id"], sub["attributes"].get("state"))
SID = sub["id"]

# Localizations
locs = {l["attributes"]["locale"]: l for l in all_pages(f"/v1/subscriptions/{SID}/subscriptionLocalizations")}
for loc, name, desc in [("en-US", "Plus Yearly", "Everything in BabyMeter Plus, billed yearly."),
                        ("ar-SA", "بلس سنوي", "كل ميزات بيبي ميتر بلس، تُدفع سنويًا.")]:
    if loc not in locs:
        r = post("/v1/subscriptionLocalizations", {"data": {"type": "subscriptionLocalizations",
                 "attributes": {"locale": loc, "name": name, "description": desc},
                 "relationships": {"subscription": {"data": {"type": "subscriptions", "id": SID}}}}})
        print("localization", loc, "OK" if r else "FAILED")

# Availability in every territory
territories = [t["id"] for t in all_pages("/v1/territories", limit="200")]
avail = get(f"/v1/subscriptions/{SID}/subscriptionAvailability")
if not (avail or {}).get("data"):
    r = post("/v1/subscriptionAvailabilities", {"data": {"type": "subscriptionAvailabilities",
             "attributes": {"availableInNewTerritories": True},
             "relationships": {"subscription": {"data": {"type": "subscriptions", "id": SID}},
                               "availableTerritories": {"data": [{"type": "territories", "id": t} for t in territories]}}}})
    print("availability", len(territories), "OK" if r else "FAILED")

# Prices: USD 9.99 and Apple's equalized price everywhere else
existing = all_pages(f"/v1/subscriptions/{SID}/prices", include="territory", limit="200")
priced = {p["relationships"]["territory"]["data"]["id"] for p in existing if p.get("relationships", {}).get("territory", {}).get("data")}
if len(priced) < 150:
    points = all_pages(f"/v1/subscriptions/{SID}/pricePoints", **{"filter[territory]": "USA", "limit": "200"})
    usa = next(p for p in points if p["attributes"]["customerPrice"] == USD)
    eq = all_pages(f"/v1/subscriptionPricePoints/{usa['id']}/equalizations", include="territory", limit="200")
    plan = [("USA", usa["id"])] + [(p["relationships"]["territory"]["data"]["id"], p["id"]) for p in eq]
    ok = 0
    for terr, pp in plan:
        if terr in priced:
            continue
        r = post("/v1/subscriptionPrices", {"data": {"type": "subscriptionPrices",
                 "attributes": {"preserveCurrentPrice": False},
                 "relationships": {"subscription": {"data": {"type": "subscriptions", "id": SID}},
                                   "subscriptionPricePoint": {"data": {"type": "subscriptionPricePoints", "id": pp}},
                                   "territory": {"data": {"type": "territories", "id": terr}}}}})
        ok += bool(r)
    print("prices set", ok, "of", len(plan))
else:
    print("prices already set", len(priced))

# Review screenshot
shot = get(f"/v1/subscriptions/{SID}/appStoreReviewScreenshot")
if not (shot or {}).get("data") and os.path.exists(SHOT):
    blob = open(SHOT, "rb").read()
    r = post("/v1/subscriptionAppStoreReviewScreenshots", {"data": {"type": "subscriptionAppStoreReviewScreenshots",
             "attributes": {"fileName": "paywall-b.png", "fileSize": len(blob)},
             "relationships": {"subscription": {"data": {"type": "subscriptions", "id": SID}}}}})
    if r:
        d = r["data"]
        for op in d["attributes"]["uploadOperations"]:
            hdrs = {h["name"]: h["value"] for h in op.get("requestHeaders") or []}
            requests.request(op["method"], op["url"], headers=hdrs, data=blob[op["offset"]:op["offset"] + op["length"]], timeout=120)
        c = patch(f"/v1/subscriptionAppStoreReviewScreenshots/{d['id']}", {"data": {"type": "subscriptionAppStoreReviewScreenshots", "id": d["id"],
                  "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(blob).hexdigest()}}})
        print("review screenshot", "OK" if c else "FAILED")

time.sleep(3)
final = get(f"/v1/subscriptions/{SID}")
print("STATE", final["data"]["attributes"].get("state"))
print("Nothing was submitted for review.")

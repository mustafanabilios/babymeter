"""Read-only: subscription prices and introductory offers for a few key territories."""
from asc_common import *
a = app()
groups = get(f"/v1/apps/{a['id']}/subscriptionGroups") or {}
for g in groups.get("data", []):
    subs = get(f"/v1/subscriptionGroups/{g['id']}/subscriptions") or {}
    for s in subs.get("data", []):
        at = s["attributes"]
        print("SUB", at.get("productId"), at.get("subscriptionPeriod"), at.get("state"))
        offers = get(f"/v1/subscriptions/{s['id']}/introductoryOffers", include="territory", limit="200") or {}
        seen = {}
        for o in offers.get("data", []):
            oa = o["attributes"]
            k = (oa.get("offerMode"), oa.get("duration"), oa.get("numberOfPeriods"))
            seen[k] = seen.get(k, 0) + 1
        print("  INTRO", seen)
        prices = get(f"/v1/subscriptions/{s['id']}/prices", include="subscriptionPricePoint,territory", limit="200") or {}
        inc = {i["id"]: i for i in prices.get("included", [])}
        out = []
        for p in prices.get("data", []):
            r = p["relationships"]
            terr = r.get("territory", {}).get("data", {}).get("id")
            pp = inc.get(r.get("subscriptionPricePoint", {}).get("data", {}).get("id"), {})
            if terr in ("USA", "ISR", "SAU", "ARE", "GBR", "EGY", "JOR"):
                out.append((terr, pp.get("attributes", {}).get("customerPrice")))
        print("  PRICES", sorted(set(out)))
iaps = get(f"/v1/apps/{a['id']}/inAppPurchasesV2") or {}
for i in iaps.get("data", []):
    print("IAP", i["attributes"].get("productId"), i["attributes"].get("state"))
    pts = get(f"/v2/inAppPurchases/{i['id']}/iapPriceSchedule/manualPrices", include="inAppPurchasePricePoint,territory") or {}
    inc = {x["id"]: x for x in pts.get("included", [])}
    for p in pts.get("data", []):
        r = p["relationships"]; pp = inc.get(r.get("inAppPurchasePricePoint", {}).get("data", {}).get("id"), {})
        print("  PRICE", r.get("territory", {}).get("data", {}).get("id"), pp.get("attributes", {}).get("customerPrice"))

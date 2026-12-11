"""Change the premium_annual introductory offer from a 3-day to a 1-week free trial in every territory.
Per territory: delete the old offer, create FREE_TRIAL ONE_WEEK; if creating fails, put the old one back.
Idempotent (territories already on ONE_WEEK are skipped). Submits nothing for review."""
import sys
from asc_common import *

PRODUCT = "premium_annual"
NEW = "ONE_WEEK"


def all_pages(path, **params):
    out, inc, url, first = [], [], path, True
    while url:
        r = get(url, **params) if first else get(url)
        first = False
        if not r:
            break
        out += r.get("data", [])
        inc += r.get("included", [])
        url = (r.get("links") or {}).get("next")
    return out, inc


def offer(sid, terr, duration):
    return post("/v1/subscriptionIntroductoryOffers", {"data": {"type": "subscriptionIntroductoryOffers",
        "attributes": {"duration": duration, "offerMode": "FREE_TRIAL", "numberOfPeriods": 1},
        "relationships": {"subscription": {"data": {"type": "subscriptions", "id": sid}},
                          "territory": {"data": {"type": "territories", "id": terr}}}}})


a = app()
groups, _ = all_pages(f"/v1/apps/{a['id']}/subscriptionGroups")
sub = None
for g in groups:
    subs, _ = all_pages(f"/v1/subscriptionGroups/{g['id']}/subscriptions")
    sub = next((s for s in subs if s["attributes"]["productId"] == PRODUCT), sub)
if not sub:
    sys.exit("premium_annual not found")
SID = sub["id"]
print("subscription", SID, sub["attributes"].get("state"), flush=True)

offers, _ = all_pages(f"/v1/subscriptions/{SID}/introductoryOffers", include="territory", limit="200")
by_terr = {}
for o in offers:
    t = ((o.get("relationships") or {}).get("territory") or {}).get("data")
    by_terr.setdefault(t["id"] if t else None, []).append(o)
print("existing offers", len(offers), {k: [x["attributes"]["duration"] for x in v] for k, v in list(by_terr.items())[:5]}, flush=True)

priced, _ = all_pages(f"/v1/subscriptions/{SID}/prices", include="territory", limit="200")
territories = sorted({p["relationships"]["territory"]["data"]["id"] for p in priced
                      if (p.get("relationships") or {}).get("territory", {}).get("data")} | {k for k in by_terr if k})
print("territories", len(territories), flush=True)

done = skipped = failed = 0
for terr in territories:
    cur = by_terr.get(terr, [])
    if any(o["attributes"].get("duration") == NEW and o["attributes"].get("offerMode") == "FREE_TRIAL" for o in cur):
        skipped += 1
        continue
    old = cur[0]["attributes"]["duration"] if cur else None
    for o in cur:
        call("DELETE", f"/v1/subscriptionIntroductoryOffers/{o['id']}")
    if offer(SID, terr, NEW):
        done += 1
    else:
        failed += 1
        if old:
            print(terr, "restoring", old, "OK" if offer(SID, terr, old) else "RESTORE FAILED", flush=True)

offers, _ = all_pages(f"/v1/subscriptions/{SID}/introductoryOffers", limit="200")
summary = {}
for o in offers:
    k = (o["attributes"].get("offerMode"), o["attributes"].get("duration"))
    summary[k] = summary.get(k, 0) + 1
print(f"changed {done}, already {skipped}, failed {failed}; now {summary}", flush=True)
if failed:
    sys.exit(1)

"""Prepare BabyMeter 2.0.1 on App Store Connect, and the New Year poster in-app event.

- Creates version 2.0.1 (metadata and screenshots carry over from 2.0.0).
- Writes What's New in every listing locale.
- Waits for the newest 2.0.1 build to finish processing and attaches it.
- Creates the in-app event "Your Baby's Year in a Poster" with its text and images per locale.
Never submits anything for review.
"""
import os, sys, time, requests
from asc_common import *
from copy_201 import WHATS_NEW, EVENT

VERSION = "2.0.1"
MIN_BUILD = int(os.environ.get("MIN_BUILD", "131"))
EVENT_REF = "Year in a Poster (New Year 2027)"
SCHEDULE = {"publishStart": "2026-12-21T08:00:00Z", "eventStart": "2026-12-24T00:00:00Z", "eventEnd": "2027-01-23T22:00:00Z"}
IMG = os.path.join(os.path.dirname(__file__), "..", "store", "event")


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


def delete(path):
    requests.delete(API + path, headers=headers(), timeout=60)


AID = app()["id"]

# 1. The version
ver = next((v for v in pages(f"/v1/apps/{AID}/appStoreVersions", limit="20") if v["attributes"]["versionString"] == VERSION), None)
if not ver:
    r = post("/v1/appStoreVersions", {"data": {"type": "appStoreVersions",
             "attributes": {"platform": "IOS", "versionString": VERSION, "releaseType": "AFTER_APPROVAL"},
             "relationships": {"app": {"data": {"type": "apps", "id": AID}}}}})
    if not r:
        sys.exit("could not create version " + VERSION)
    ver = r["data"]
    print("created version", VERSION, flush=True)
VID = ver["id"]
print("version", VERSION, ver["attributes"].get("appStoreState"), flush=True)

# 2. What's New
for loc in pages(f"/v1/appStoreVersions/{VID}/appStoreVersionLocalizations", limit="50"):
    code = loc["attributes"]["locale"]
    text = WHATS_NEW.get(code)
    if not text:
        print("no What's New for", code, flush=True)
        continue
    ok = patch(f"/v1/appStoreVersionLocalizations/{loc['id']}", {"data": {"type": "appStoreVersionLocalizations",
               "id": loc["id"], "attributes": {"whatsNew": text}}})
    print("whatsNew", code, "OK" if ok else "FAIL", flush=True)

# 3. The build
build = None
for attempt in range(45):
    builds = pages("/v1/builds", **{"filter[app]": AID, "filter[preReleaseVersion.version]": VERSION,
                                     "sort": "-uploadedDate", "limit": "10"})
    fresh = [b for b in builds if int(b["attributes"]["version"]) >= MIN_BUILD]
    if fresh:
        newest = max(fresh, key=lambda b: int(b["attributes"]["version"]))
        state = newest["attributes"].get("processingState")
        print("build", newest["attributes"]["version"], state, flush=True)
        if state == "VALID":
            build = newest
            break
        if state in ("FAILED", "INVALID"):
            break
    else:
        print("waiting for build", MIN_BUILD, "or newer", flush=True)
    time.sleep(60)
if build:
    BID = build["id"]
    if build["attributes"].get("usesNonExemptEncryption") is None:
        patch(f"/v1/builds/{BID}", {"data": {"type": "builds", "id": BID, "attributes": {"usesNonExemptEncryption": False}}})
    ok = patch(f"/v1/appStoreVersions/{VID}/relationships/build", {"data": {"type": "builds", "id": BID}})
    print("attached build", build["attributes"]["version"], "OK" if ok else "FAIL", flush=True)
else:
    print("no processed build to attach yet", flush=True)

# 4. The in-app event
territories = [t["id"] for t in pages("/v1/territories", limit="200")]
event = next((e for e in pages(f"/v1/apps/{AID}/appEvents", limit="50") if e["attributes"].get("referenceName") == EVENT_REF), None)
attrs = {"referenceName": EVENT_REF, "badge": "SPECIAL_EVENT", "deepLink": "babymeter://poster",
         "purchaseRequirement": "NO_COST_ASSOCIATED", "primaryLocale": "en-US", "priority": "HIGH",
         "purpose": "APPROPRIATE_FOR_ALL_USERS",
         "territorySchedules": [dict(SCHEDULE, territories=territories)]}
if not event:
    r = post("/v1/appEvents", {"data": {"type": "appEvents", "attributes": attrs,
             "relationships": {"app": {"data": {"type": "apps", "id": AID}}}}})
    if not r:
        sys.exit("could not create the event (see the error above)")
    event = r["data"]
    print("created event", event["id"], flush=True)
else:
    a = dict(attrs); a.pop("referenceName")
    patch(f"/v1/appEvents/{event['id']}", {"data": {"type": "appEvents", "id": event["id"], "attributes": a}})
    print("updated event", event["id"], event["attributes"].get("eventState"), flush=True)
EID = event["id"]

existing = {l["attributes"]["locale"]: l for l in pages(f"/v1/appEvents/{EID}/localizations", limit="50")}


def upload_shot(loc_id, kind, path):
    size = os.path.getsize(path)
    r = post("/v1/appEventScreenshots", {"data": {"type": "appEventScreenshots",
             "attributes": {"fileName": os.path.basename(path), "fileSize": size, "appEventAssetType": kind},
             "relationships": {"appEventLocalization": {"data": {"type": "appEventLocalizations", "id": loc_id}}}}})
    if not r:
        return False
    d = r["data"]
    blob = open(path, "rb").read()
    for op in d["attributes"].get("uploadOperations") or []:
        hdrs = {h["name"]: h["value"] for h in op.get("requestHeaders") or []}
        part = blob[op["offset"]:op["offset"] + op["length"]]
        resp = requests.request(op["method"], op["url"], headers=hdrs, data=part, timeout=300)
        if resp.status_code >= 300:
            print("upload part failed", resp.status_code, flush=True)
            return False
    return bool(patch(f"/v1/appEventScreenshots/{d['id']}", {"data": {"type": "appEventScreenshots", "id": d["id"],
                      "attributes": {"uploaded": True}}}))


for code, (name, short, long_) in EVENT.items():
    text = {"name": name, "shortDescription": short, "longDescription": long_}
    loc = existing.get(code)
    if loc:
        ok = patch(f"/v1/appEventLocalizations/{loc['id']}", {"data": {"type": "appEventLocalizations", "id": loc["id"], "attributes": text}})
    else:
        r = post("/v1/appEventLocalizations", {"data": {"type": "appEventLocalizations", "attributes": dict(text, locale=code),
                 "relationships": {"appEvent": {"data": {"type": "appEvents", "id": EID}}}}})
        ok = r
        loc = r["data"] if r else None
    print("event text", code, "OK" if ok else "FAIL", flush=True)
    if not loc:
        continue
    lang = "ar" if code.startswith("ar") else "en"
    have = {s["attributes"].get("appEventAssetType"): s for s in pages(f"/v1/appEventLocalizations/{loc['id']}/appEventScreenshots")}
    for kind, file in (("EVENT_CARD", f"card_{lang}.png"), ("EVENT_DETAILS_PAGE", f"detail_{lang}.png")):
        old = have.get(kind)
        if old and (old["attributes"].get("assetDeliveryState") or {}).get("state") in ("COMPLETE", "UPLOAD_COMPLETE"):
            print("  image", kind, "already there", flush=True)
            continue
        if old:
            delete(f"/v1/appEventScreenshots/{old['id']}")
        print("  image", kind, "OK" if upload_shot(loc["id"], kind, os.path.join(IMG, file)) else "FAIL", flush=True)

print("event", EID, "ready to submit with the version. Nothing was submitted.", flush=True)

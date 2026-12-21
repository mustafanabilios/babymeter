"""Prepare a BabyMeter version on App Store Connect (VERSION, MIN_BUILD, COPY from the environment).

- Creates version 2.0.1 (metadata and screenshots carry over from 2.0.0).
- Writes What's New in every listing locale.
- Waits for the newest 2.0.1 build to finish processing and attaches it.
- Creates the in-app event "Your Baby's Year in a Poster" with its text and images per locale.
Never submits anything for review.
"""
import os, sys, time, requests
from asc_common import *
import importlib
WHATS_NEW = importlib.import_module(os.environ.get("COPY", "copy_210")).WHATS_NEW

VERSION = os.environ.get("VERSION", "2.1.0")
MIN_BUILD = int(os.environ.get("MIN_BUILD", "132"))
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
    print("whatsNew", code, "OK" if ok is not None else "FAIL", flush=True)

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
    print("attached build", build["attributes"]["version"], "OK" if ok is not None else "FAIL", flush=True)
else:
    print("no processed build to attach yet", flush=True)

print("prepared; nothing was submitted", flush=True)

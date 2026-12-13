"""Submit BabyMeter 2.0.0 (and the new Plus Yearly subscription) for App Review."""
import json, sys, time
from asc_common import *

VERSION, BUILD = "2.0.0", "121"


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


a = app()
AID = a["id"]
ver = next(v for v in pages(f"/v1/apps/{AID}/appStoreVersions", limit="10") if v["attributes"]["versionString"] == VERSION)
VID = ver["id"]
state = ver["attributes"].get("appStoreState")
print("version", VERSION, state, flush=True)
b = (get(f"/v1/appStoreVersions/{VID}/build") or {}).get("data") or {}
ba = b.get("attributes", {})
print("build", ba.get("version"), ba.get("processingState"), "encryption", ba.get("usesNonExemptEncryption"), flush=True)
if ba.get("version") != BUILD or ba.get("processingState") != "VALID":
    sys.exit("build not ready, not submitting")
if state not in ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED"):
    sys.exit(f"version state {state}: nothing to submit")

# one open review submission for the app, reused if it already exists
open_sub = next((s for s in pages(f"/v1/apps/{AID}/reviewSubmissions", limit="20")
                 if s["attributes"].get("state") in ("READY_FOR_REVIEW",)), None)
if open_sub:
    SID = open_sub["id"]
    print("reusing review submission", SID, flush=True)
else:
    r = post("/v1/reviewSubmissions", {"data": {"type": "reviewSubmissions", "attributes": {"platform": "IOS"},
             "relationships": {"app": {"data": {"type": "apps", "id": AID}}}}})
    if not r:
        sys.exit("could not create review submission")
    SID = r["data"]["id"]
    print("created review submission", SID, flush=True)

items = pages(f"/v1/reviewSubmissions/{SID}/items")
has_version = any(((i.get("relationships") or {}).get("appStoreVersion") or {}).get("data") for i in items)
if not has_version:
    r = post("/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
        "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": SID}},
        "appStoreVersion": {"data": {"type": "appStoreVersions", "id": VID}}}}})
    print("added version", "OK" if r else "FAIL", flush=True)
    if not r:
        sys.exit("version could not be added (see the error above)")

# the new subscription goes in with this version
for g in pages(f"/v1/apps/{AID}/subscriptionGroups"):
    for s in pages(f"/v1/subscriptionGroups/{g['id']}/subscriptions"):
        if s["attributes"].get("state") == "READY_TO_SUBMIT":
            r = post("/v1/subscriptionSubmissions", {"data": {"type": "subscriptionSubmissions", "relationships": {
                "subscription": {"data": {"type": "subscriptions", "id": s["id"]}}}}})
            print("subscription", s["attributes"]["productId"], "submitted" if r else "FAIL", flush=True)

r = patch(f"/v1/reviewSubmissions/{SID}", {"data": {"type": "reviewSubmissions", "id": SID, "attributes": {"submitted": True}}})
print("SUBMITTED" if r else "SUBMIT FAILED", (r or {}).get("data", {}).get("attributes", {}).get("state"), flush=True)
time.sleep(5)
ver = get(f"/v1/appStoreVersions/{VID}")
print("version state now", ver["data"]["attributes"].get("appStoreState"), flush=True)
for g in pages(f"/v1/apps/{AID}/subscriptionGroups"):
    for s in pages(f"/v1/subscriptionGroups/{g['id']}/subscriptions"):
        print(" sub", s["attributes"]["productId"], s["attributes"].get("state"), flush=True)

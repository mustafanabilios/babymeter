"""Submit the product page test "Night shift vs story" for review (as Mustafa asked). Read state first."""
import sys, time
from asc_common import *

NAME = "Night shift vs story"


def pages(path, **params):
    out, url, first = [], path, True
    while url:
        r = get(url, **params) if first else get(url)
        first = False
        if not r: break
        out += r.get("data", [])
        url = (r.get("links") or {}).get("next")
    return out


AID = app()["id"]
for v in pages(f"/v1/apps/{AID}/appStoreVersions", limit="5"):
    print("version", v["attributes"]["versionString"], v["attributes"].get("appStoreState"), flush=True)
for e in pages(f"/v1/apps/{AID}/appEvents", limit="5"):
    print("event", e["attributes"].get("referenceName"), e["attributes"].get("eventState"), flush=True)
subs = pages(f"/v1/apps/{AID}/reviewSubmissions", limit="20")
for s in subs[:6]:
    print("submission", s["id"], s["attributes"].get("state"), s["attributes"].get("submittedDate"), flush=True)
exp = next(e for e in pages(f"/v1/apps/{AID}/appStoreVersionExperimentsV2", limit="20") if e["attributes"]["name"] == NAME)
print("test", exp["id"], exp["attributes"].get("state"), flush=True)
if exp["attributes"].get("state") != "PREPARE_FOR_SUBMISSION":
    sys.exit("test is not a draft; nothing to do")

r = post("/v1/reviewSubmissions", {"data": {"type": "reviewSubmissions", "attributes": {"platform": "IOS"},
         "relationships": {"app": {"data": {"type": "apps", "id": AID}}}}})
if not r:
    sys.exit("could not open a review submission (see the error above)")
SID = r["data"]["id"]
print("opened submission", SID, flush=True)
r = post("/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
    "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": SID}},
    "appStoreVersionExperimentV2": {"data": {"type": "appStoreVersionExperiments", "id": exp["id"]}}}}})
print("added test", "OK" if r else "FAIL", flush=True)
if r:
    r = patch(f"/v1/reviewSubmissions/{SID}", {"data": {"type": "reviewSubmissions", "id": SID, "attributes": {"submitted": True}}})
    print("SUBMITTED" if r else "SUBMIT FAILED", flush=True)
    time.sleep(6)
print("test now", get(f"/v2/appStoreVersionExperiments/{exp['id']}")["data"]["attributes"].get("state"), flush=True)

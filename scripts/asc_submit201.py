"""Submit BabyMeter 2.0.1 (build 131) together with the New Year poster event for App Review."""
import sys, time
from asc_common import *


VERSION, BUILD = "2.0.1", "131"
EVENT_REF = "Year in a Poster (New Year 2027)"

NOTES = """Thank you for reviewing BabyMeter 2.0.1.

NO LOGIN NEEDED. Open the app, add a baby (any name and birth date) and everything works. Sign in with Apple is optional. Settings → Account → Delete account removes the account and, if chosen, all data.

WHAT'S NEW
• Search: the round search button beside the tab bar searches moments, firsts, milestones, guide answers and play ideas, in English, Arabic and five more languages, and by age ("6 months"). Words that point to an emergency sign show a "Get help right away" card with the emergency signs.
• Spotlight: moments, firsts and guide questions are indexed on the device; the index is cleared when the account is deleted.
• Memories: pull down to sync family changes from iCloud now.
• Performance improvements.

IN-APP EVENT "Your Baby's Year in a Poster" is submitted with this version. Its deep link babymeter://poster opens the Memories tab and the poster maker (Memories → Poster). Making a poster is free; some poster styles are part of BabyMeter Plus.

SUBSCRIPTIONS (BabyMeter Plus), FAMILY SHARING, HEALTH CONTENT and PRIVACY are unchanged from 2.0: general information from CDC, AAP and WHO with sources in Settings → About → Medical sources; not a medical device; data stays on the device and in the user's private iCloud database; RevenueCat only processes purchases. The app is written by a pediatrician."""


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
versions = pages(f"/v1/apps/{AID}/appStoreVersions", limit="10")
ver = next(v for v in versions if v["attributes"]["versionString"] == VERSION)
VID = ver["id"]
state = ver["attributes"].get("appStoreState")
b = ((get(f"/v1/appStoreVersions/{VID}/build") or {}).get("data") or {}).get("attributes", {})
print("version", VERSION, state, "build", b.get("version"), b.get("processingState"), flush=True)
if b.get("version") != BUILD or b.get("processingState") != "VALID":
    sys.exit("build not ready, not submitting")
if state not in ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED"):
    sys.exit(f"version state {state}: nothing to submit")

# Review contact and notes (copied from 2.0.0 when the new version has none)
rd = (get(f"/v1/appStoreVersions/{VID}/appStoreReviewDetail") or {}).get("data")
if rd:
    r = patch(f"/v1/appStoreReviewDetails/{rd['id']}", {"data": {"type": "appStoreReviewDetails", "id": rd["id"],
              "attributes": {"notes": NOTES, "demoAccountRequired": False}}})
    print("review notes updated", flush=True)
else:
    old = next(v for v in versions if v["attributes"]["versionString"] == "2.0.0")
    src = ((get(f"/v1/appStoreVersions/{old['id']}/appStoreReviewDetail") or {}).get("data") or {}).get("attributes", {})
    keep = {k: src.get(k) for k in ("contactFirstName", "contactLastName", "contactPhone", "contactEmail") if src.get(k)}
    r = post("/v1/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails",
             "attributes": dict(keep, notes=NOTES, demoAccountRequired=False),
             "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": VID}}}}})
    print("review details", "created" if r else "FAIL", sorted(keep), flush=True)

event = next((e for e in pages(f"/v1/apps/{AID}/appEvents", limit="20") if e["attributes"].get("referenceName") == EVENT_REF), None)
print("event", event and event["attributes"].get("eventState"), flush=True)

open_sub = next((s for s in pages(f"/v1/apps/{AID}/reviewSubmissions", limit="20")
                 if s["attributes"].get("state") == "READY_FOR_REVIEW"), None)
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
rel = lambda i, k: ((i.get("relationships") or {}).get(k) or {}).get("data")
if not any(rel(i, "appStoreVersion") for i in items):
    r = post("/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
        "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": SID}},
        "appStoreVersion": {"data": {"type": "appStoreVersions", "id": VID}}}}})
    print("added version", "OK" if r else "FAIL", flush=True)
    if not r:
        sys.exit("version could not be added (see the error above)")
if event and not any(rel(i, "appEvent") for i in items):
    r = post("/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
        "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": SID}},
        "appEvent": {"data": {"type": "appEvents", "id": event["id"]}}}}})
    print("added event", "OK" if r else "FAIL", flush=True)

r = patch(f"/v1/reviewSubmissions/{SID}", {"data": {"type": "reviewSubmissions", "id": SID, "attributes": {"submitted": True}}})
print("SUBMITTED" if r else "SUBMIT FAILED", (r or {}).get("data", {}).get("attributes", {}).get("state"), flush=True)
time.sleep(8)
print("version state now", get(f"/v1/appStoreVersions/{VID}")["data"]["attributes"].get("appStoreState"), flush=True)
if event:
    print("event state now", get(f"/v1/appEvents/{event['id']}")["data"]["attributes"].get("eventState"), flush=True)

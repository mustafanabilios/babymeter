"""Submit BabyMeter 2.2.0 (build 135) for App Review, on Mustafa's instruction of 2026-12-23."""
import sys, time
from asc_common import *


VERSION, BUILD = "2.2.0", "135"

NOTES = """Thank you for reviewing BabyMeter 2.2.0.

NO LOGIN NEEDED. Open the app, add a baby (any name and birth date) and everything works. Sign in with Apple is optional. Settings → Account → Delete account removes the account and, if chosen, all data.

WHAT'S NEW
• Baby's film (Memories → the middle tab): add at least three photos to Memories, then open the tab. The app makes a short film from them on the device, with music composed for the app. Without BabyMeter Plus the opening plays and the subscription screen follows; the full film, saving and sharing are part of Plus. Nothing is uploaded.
• Family updates (the bell on the Today tab): lists what other members of the family added to a baby they share through iCloud (CloudKit sharing). The same updates arrive as local notifications, with a badge for the ones not opened yet. On a single device with no shared baby the list is empty.
• Doctor visit (Today): next check-up, questions to ask, and a one-page report to share or print (the report is part of Plus). It also opens with babymeter://visit.
• Sick day log: the parent records temperatures, medicines they gave and symptoms. The app gives no doses and no dosing advice.
• Background modes: remote-notification for CloudKit changes; fetch as a fallback to look for the family's changes.
• Performance improvements, and a "What's new" sheet shown once after the update.

SUBSCRIPTIONS (BabyMeter Plus), HEALTH CONTENT and PRIVACY are unchanged: general information from CDC, AAP and WHO with sources in Settings → About → Medical sources; not a medical device; data stays on the device and in the user's private iCloud database; RevenueCat only processes purchases. The app is written by a pediatrician."""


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

# Review contact and notes (copied from 2.0.1 when the new version has none)
rd = (get(f"/v1/appStoreVersions/{VID}/appStoreReviewDetail") or {}).get("data")
if rd:
    r = patch(f"/v1/appStoreReviewDetails/{rd['id']}", {"data": {"type": "appStoreReviewDetails", "id": rd["id"],
              "attributes": {"notes": NOTES, "demoAccountRequired": False}}})
    print("review notes updated", flush=True)
else:
    old = next(v for v in versions if v["attributes"]["versionString"] == "2.0.1")
    src = ((get(f"/v1/appStoreVersions/{old['id']}/appStoreReviewDetail") or {}).get("data") or {}).get("attributes", {})
    keep = {k: src.get(k) for k in ("contactFirstName", "contactLastName", "contactPhone", "contactEmail") if src.get(k)}
    r = post("/v1/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails",
             "attributes": dict(keep, notes=NOTES, demoAccountRequired=False),
             "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": VID}}}}})
    print("review details", "created" if r else "FAIL", sorted(keep), flush=True)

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
print("already in this submission:", len(items), flush=True)
rel = lambda i, k: ((i.get("relationships") or {}).get(k) or {}).get("data")
if not any(rel(i, "appStoreVersion") for i in items):
    r = post("/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
        "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": SID}},
        "appStoreVersion": {"data": {"type": "appStoreVersions", "id": VID}}}}})
    print("added version", "OK" if r else "FAIL", flush=True)
    if not r:
        sys.exit("version could not be added (see the error above)")
r = patch(f"/v1/reviewSubmissions/{SID}", {"data": {"type": "reviewSubmissions", "id": SID, "attributes": {"submitted": True}}})
print("SUBMITTED" if r else "SUBMIT FAILED", (r or {}).get("data", {}).get("attributes", {}).get("state"), flush=True)
time.sleep(8)
print("version state now", get(f"/v1/appStoreVersions/{VID}")["data"]["attributes"].get("appStoreState"), flush=True)
for v in pages(f"/v1/apps/{AID}/appStoreVersions", limit="5"):
    print("page", v["attributes"]["versionString"], v["attributes"].get("appStoreState"), flush=True)
for x in pages(f"/v1/apps/{AID}/appStoreVersionExperimentsV2", limit="10"):
    print("test", x["attributes"].get("name"), x["attributes"].get("state"), flush=True)

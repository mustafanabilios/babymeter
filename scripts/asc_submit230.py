"""Submit BabyMeter 2.3.0 for App Review, 48 h after TestFlight, unless Mustafa objects. BUILD comes from MIN_BUILD."""
import os, sys, time
from asc_common import *


VERSION, BUILD = "2.3.0", os.environ["MIN_BUILD"]

NOTES = """Thank you for reviewing BabyMeter 2.3.0.

NO LOGIN NEEDED. Open the app, add a baby (any name and birth date) and everything works. Sign in with Apple is optional. Settings → Account → Delete account removes the account and, if chosen, all data.

WHAT CHANGED
• First tastes: a guide to starting solid foods, with a diary of the foods a baby has tried. It opens from Today when the baby is 4.5 months or older (a birth date 7 months ago shows it well), and from Search. It covers signs of readiness, safe ways to serve foods by age, foods to avoid, and the nine common allergens. After a new food it suggests watching for 3 days. If a parent marks signs of a severe reaction, the app tells them to call their local emergency number.
• The guide, safety notes and allergens are free. Saving more than 12 other foods needs BabyMeter Plus.
• Growth percentiles for babies born early now use the corrected age until 24 months.
• Support and privacy links now open the developer's new site, in the app's language.
• The "What's new" sheet, shown once after the update, and small fixes.

HEALTH CONTENT is general information from CDC, AAP, NIAID and WHO, with sources in the app; the app gives no diagnosis and no dosing advice, and is not a medical device. The app is written by a pediatrician. Data stays on the device and in the family's private iCloud database; RevenueCat only processes purchases. Products and prices are the same as 2.2.2."""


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
    old = next(v for v in versions if v["attributes"]["versionString"] == "2.2.2")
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

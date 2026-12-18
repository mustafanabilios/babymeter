"""Set up the product page test "Night shift" (treatment B) against the current page (A).

Uploads set B (7 iPhone + 7 iPad screenshots per market, and the search/header banner) to the
App Asset Library, creates the test and its treatment with a localization for every listing
locale, and places the images. It does not start the test or submit anything for review.
"""
import json, os, sys, time
import requests
from asc_common import *

HERE = os.path.dirname(os.path.abspath(__file__))
STORE = os.path.join(HERE, "..", "store")
L = json.load(open(os.path.join(STORE, "listing.json")))
SHOTS = os.path.join(STORE, "shotsB")
NAME, TREATMENT, TRAFFIC = "Night shift vs story", "Night shift", 50
FRAMES = ["01-pediatrician", "02-search", "03-safety", "04-guide", "05-memories", "06-teething", "07-poster"]
GROUPS = {"iphone": "IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE", "ipad": "IPAD_13_PROFILE"}
CREATIVE = ["PRODUCT_PAGE_HEADER_ASSET", "APP_STORE_SEARCH_RESULTS_ASSET"]
problems = []


def note(m): print(m, flush=True)
def fail(m): problems.append(m); note("PROBLEM: " + m)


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
LIB = get(f"/v1/apps/{AID}/assetLibrary")["data"]["id"]
existing = {}
for img in pages(f"/v1/appAssetLibraries/{LIB}/images", limit="200"):
    existing.setdefault(img["attributes"].get("referenceName"), []).append(img)


def upload(path, category, ref):
    for img in existing.get(ref, []):
        if img["attributes"].get("state") not in ("FAILED", "AWAITING_UPLOAD"):
            return img["id"]
        call("DELETE", f"/v1/appAssetLibraryImages/{img['id']}")
    r = post("/v1/appAssetLibraryImages", {"data": {"type": "appAssetLibraryImages",
             "attributes": {"fileName": os.path.basename(path), "fileSize": os.path.getsize(path), "category": category, "referenceName": ref},
             "relationships": {"assetLibrary": {"data": {"type": "appAssetLibraries", "id": LIB}}}}})
    if not r:
        fail(f"reserve {ref}"); return None
    d = r["data"]; blob = open(path, "rb").read()
    for op in d["attributes"]["uploadOperations"]:
        hdrs = {h["name"]: h["value"] for h in op.get("requestHeaders") or []}
        part = blob[op["offset"]:op["offset"] + op["length"]]
        for _ in range(3):
            resp = requests.request(op["method"], op["url"], headers=hdrs, data=part, timeout=300)
            if resp.status_code < 300: break
            time.sleep(3)
        else:
            fail(f"upload {ref}"); return None
    if not patch(f"/v1/appAssetLibraryImages/{d['id']}", {"data": {"type": "appAssetLibraryImages", "id": d["id"], "attributes": {"uploaded": True}}}):
        fail(f"commit {ref}"); return None
    return d["id"]


# ---------------------------------------------------------------- images
ids = {}
for m in sorted({v["shots"] for v in L["locales"].values()}):
    for dev in GROUPS:
        for fr in FRAMES:
            n = f"{m}-{dev}-{fr}"
            ids[n] = upload(os.path.join(SHOTS, n + ".jpg"), "APP_SCREENSHOTS_AND_PREVIEWS", f"B1 {n}")
    n = f"creative-b-{m}"
    ids[n] = upload(os.path.join(SHOTS, n + ".jpg"), "CREATIVE_ASSETS", f"B1 {n}")
note(f"uploaded or reused {sum(1 for v in ids.values() if v)} of {len(ids)} images")
pending, deadline = {k: v for k, v in ids.items() if v}, time.time() + 1800
while pending and time.time() < deadline:
    for k, iid in list(pending.items()):
        st = ((get(f"/v1/appAssetLibraryImages/{iid}") or {}).get("data") or {}).get("attributes", {})
        if st.get("state") == "FAILED":
            fail(f"processing {k}: {st.get('stateDetails')}"); pending.pop(k); ids[k] = None
        elif st.get("state") not in ("AWAITING_UPLOAD", "UPLOAD_COMPLETE"):
            pending.pop(k)
    if pending: time.sleep(15)
note("processing done")

# ---------------------------------------------------------------- the test and its treatment
exp = next((e for e in pages(f"/v1/apps/{AID}/appStoreVersionExperimentsV2", limit="20") if e["attributes"]["name"] == NAME), None)
if not exp:
    r = post("/v2/appStoreVersionExperiments", {"data": {"type": "appStoreVersionExperiments",
             "attributes": {"name": NAME, "trafficProportion": TRAFFIC, "platform": "IOS"},
             "relationships": {"app": {"data": {"type": "apps", "id": AID}}}}})
    if not r: sys.exit("could not create the test (see the error above)")
    exp = r["data"]; note(f"created test {exp['id']}")
EID = exp["id"]
note(f"test {NAME}: {exp['attributes'].get('state')}")
tr = next((t for t in pages(f"/v2/appStoreVersionExperiments/{EID}/appStoreVersionExperimentTreatments", limit="10")
           if t["attributes"]["name"] == TREATMENT), None)
if not tr:
    r = post("/v1/appStoreVersionExperimentTreatments", {"data": {"type": "appStoreVersionExperimentTreatments",
             "attributes": {"name": TREATMENT},
             "relationships": {"appStoreVersionExperimentV2": {"data": {"type": "appStoreVersionExperiments", "id": EID}}}}})
    if not r: sys.exit("could not create the treatment")
    tr = r["data"]; note(f"created treatment {tr['id']}")
TID = tr["id"]
tlocs = {l["attributes"]["locale"]: l for l in pages(f"/v1/appStoreVersionExperimentTreatments/{TID}/appStoreVersionExperimentTreatmentLocalizations", limit="50")}

REL = "appStoreVersionExperimentTreatmentLocalization"
for loc, v in L["locales"].items():
    if loc not in tlocs:
        r = post("/v1/appStoreVersionExperimentTreatmentLocalizations", {"data": {"type": "appStoreVersionExperimentTreatmentLocalizations",
                 "attributes": {"locale": loc},
                 "relationships": {"appStoreVersionExperimentTreatment": {"data": {"type": "appStoreVersionExperimentTreatments", "id": TID}}}}})
        if not r: fail(f"treatment locale {loc}"); continue
        tlocs[loc] = r["data"]
    lid = tlocs[loc]["id"]; m = v["shots"]
    for p in pages(f"/v1/appStoreVersionExperimentTreatmentLocalizations/{lid}/placements", limit="100"):
        call("DELETE", f"/v1/appAssetLibraryPlacements/{p['id']}")

    def place(iid, ptype, group):
        if not iid: return None
        r = post("/v1/appAssetLibraryPlacements", {"data": {"type": "appAssetLibraryPlacements",
                 "attributes": {"placementType": ptype, "placementGroup": group},
                 "relationships": {"image": {"data": {"type": "appAssetLibraryImages", "id": iid}},
                                   REL: {"data": {"type": "appStoreVersionExperimentTreatmentLocalizations", "id": lid}}}}})
        return r["data"]["id"] if r else None

    for dev, group in GROUPS.items():
        order = [o for o in (place(ids.get(f"{m}-{dev}-{fr}"), "APP_SCREENSHOT", group) for fr in FRAMES) if o]
        if order:
            post("/v1/appAssetLibraryPlacementOrderingRequests", {"data": {"type": "appAssetLibraryPlacementOrderingRequests",
                 "attributes": {"placementGroup": group},
                 "relationships": {"orderedPlacements": {"data": [{"type": "appAssetLibraryPlacements", "id": o} for o in order]},
                                   REL: {"data": {"type": "appStoreVersionExperimentTreatmentLocalizations", "id": lid}}}}})
        note(f"{loc} {dev}: {len(order)} screenshots")
        if len(order) != len(FRAMES): fail(f"{loc} {dev} {len(order)}/{len(FRAMES)}")
    for ptype in CREATIVE:
        r = place(ids.get(f"creative-b-{m}"), ptype, "DEFAULT_PROFILE")
        note(f"{loc} {ptype}: {'OK' if r else 'not accepted for a test'}")

note(f"\nDONE. Test '{NAME}' is a draft: not started, nothing submitted. Problems: {problems or 'none'}")

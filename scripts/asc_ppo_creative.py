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



ids = {}
for m in sorted({v["shots"] for v in L["locales"].values()}):
    n = f"creative-b-{m}"
    ids[n] = upload(os.path.join(SHOTS, n + ".png"), "CREATIVE_ASSETS", f"B1 {n} png")
pending, deadline = {k: v for k, v in ids.items() if v}, time.time() + 900
while pending and time.time() < deadline:
    for k, iid in list(pending.items()):
        st = ((get(f"/v1/appAssetLibraryImages/{iid}") or {}).get("data") or {}).get("attributes", {})
        if st.get("state") not in ("AWAITING_UPLOAD", "UPLOAD_COMPLETE"):
            note(f"{k}: {st.get('state')} {st.get('stateDetails')}"); pending.pop(k)
    if pending: time.sleep(15)
exp = next(e for e in pages(f"/v1/apps/{AID}/appStoreVersionExperimentsV2", limit="20") if e["attributes"]["name"] == NAME)
tr = next(t for t in pages(f"/v2/appStoreVersionExperiments/{exp['id']}/appStoreVersionExperimentTreatments", limit="10") if t["attributes"]["name"] == TREATMENT)
for l in pages(f"/v1/appStoreVersionExperimentTreatments/{tr['id']}/appStoreVersionExperimentTreatmentLocalizations", limit="50"):
    loc = l["attributes"]["locale"]; m = L["locales"][loc]["shots"]
    for ptype in CREATIVE:
        r = post("/v1/appAssetLibraryPlacements", {"data": {"type": "appAssetLibraryPlacements",
                 "attributes": {"placementType": ptype, "placementGroup": "DEFAULT_PROFILE"},
                 "relationships": {"image": {"data": {"type": "appAssetLibraryImages", "id": ids.get(f"creative-b-{m}")}},
                                   "appStoreVersionExperimentTreatmentLocalization": {"data": {"type": "appStoreVersionExperimentTreatmentLocalizations", "id": l["id"]}}}}})
        note(f"{loc} {ptype}: {'OK' if r else 'refused'}")

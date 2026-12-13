"""Apply the v2.0 store listing to the draft App Store version.

Sets names, subtitles, keywords, descriptions, promotional text and What's New per locale,
adds ar-SA and es-MX, removes ja and de-DE, attaches the build, and replaces the screenshots
and the new header / search results assets through the App Asset Library.
It never submits anything for App Review. Safe to run again.
"""
import json, os, sys, time
import requests
from asc_common import *

HERE = os.path.dirname(os.path.abspath(__file__))
STORE = os.path.join(HERE, "..", "store")
L = json.load(open(os.path.join(STORE, "listing.json")))
SHOTS = os.path.join(STORE, "shots")
FRAMES = {"iphone": ["01-moments", "02-poster", "03-guide", "04-today", "05-play", "06-teething", "07-milestones"],
          "ipad": ["01-moments", "02-poster", "03-guide", "04-today", "05-play", "06-teething", "07-milestones"]}
GROUPS = {"iphone": "IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE", "ipad": "IPAD_13_PROFILE"}
CREATIVE = ["PRODUCT_PAGE_HEADER_ASSET", "APP_STORE_SEARCH_RESULTS_ASSET"]
problems = []


def delete(path):
    return call("DELETE", path)


def note(msg):
    print(msg, flush=True)


def fail(msg):
    problems.append(msg)
    print("!!", msg, flush=True)


def all_pages(path, **params):
    out, url = [], path
    while url:
        r = get(url, **params) if url == path else get(url)
        if not r:
            break
        out += r.get("data", [])
        url = (r.get("links") or {}).get("next")
    return out


# ---------------------------------------------------------------- find the draft
a = app()
AID = a["id"]
infos = all_pages(f"/v1/apps/{AID}/appInfos")
EDITABLE = ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED")
info = next((i for i in infos if i["attributes"].get("appStoreState") in EDITABLE
             or i["attributes"].get("state") in EDITABLE), None)
vers = all_pages(f"/v1/apps/{AID}/appStoreVersions", **{"filter[platform]": "IOS"})
ver = next((v for v in vers if v["attributes"].get("appStoreState") in EDITABLE), None)
if not info or not ver:
    sys.exit("No editable app info / version found")
note(f"appInfo {info['id']}  version {ver['id']} {ver['attributes']['versionString']}")

# ---------------------------------------------------------------- version + build
if ver["attributes"]["versionString"] != L["versionString"]:
    r = patch(f"/v1/appStoreVersions/{ver['id']}",
              {"data": {"type": "appStoreVersions", "id": ver["id"], "attributes": {"versionString": L["versionString"]}}})
    note(f"versionString -> {L['versionString']}: {'OK' if r else 'FAILED'}")
    if not r:
        fail("versionString")

builds = get("/v1/builds", **{"filter[app]": AID, "filter[version]": L["build"],
                              "filter[preReleaseVersion.version]": L["versionString"]}) or {}
b = (builds.get("data") or [None])[0]
if b and b["attributes"].get("processingState") == "VALID":
    r = patch(f"/v1/appStoreVersions/{ver['id']}/relationships/build", {"data": {"type": "builds", "id": b["id"]}})
    note(f"build {L['build']} attached: {'OK' if r is not None else 'FAILED'}")
else:
    fail(f"build {L['build']} not found or not valid")

# ---------------------------------------------------------------- app info localizations
ilocs = {x["attributes"]["locale"]: x for x in all_pages(f"/v1/appInfos/{info['id']}/appInfoLocalizations")}
for loc, v in L["locales"].items():
    attrs = {"name": v["name"], "subtitle": v["subtitle"]}
    if loc in ilocs:
        x = ilocs[loc]
        if not x["attributes"].get("privacyPolicyUrl"):
            attrs["privacyPolicyUrl"] = L["privacyPolicyUrl"]
        r = patch(f"/v1/appInfoLocalizations/{x['id']}", {"data": {"type": "appInfoLocalizations", "id": x["id"], "attributes": attrs}})
    else:
        attrs.update(locale=loc, privacyPolicyUrl=L["privacyPolicyUrl"])
        r = post("/v1/appInfoLocalizations", {"data": {"type": "appInfoLocalizations", "attributes": attrs,
                 "relationships": {"appInfo": {"data": {"type": "appInfos", "id": info["id"]}}}}})
    note(f"name/subtitle {loc}: {'OK' if r else 'FAILED'}")
    if not r:
        fail(f"appInfo {loc}")

# ---------------------------------------------------------------- version localizations
def vlocs():
    return {x["attributes"]["locale"]: x for x in all_pages(f"/v1/appStoreVersions/{ver['id']}/appStoreVersionLocalizations")}

current = vlocs()
for loc in L["delete"]:
    if loc in current:
        for p in all_pages(f"/v1/appStoreVersionLocalizations/{current[loc]['id']}/placements"):
            delete(f"/v1/appAssetLibraryPlacements/{p['id']}")
        r = delete(f"/v1/appStoreVersionLocalizations/{current[loc]['id']}")
        note(f"removed version locale {loc}: {'OK' if r is not None else 'FAILED'}")
    if loc in ilocs:
        r = delete(f"/v1/appInfoLocalizations/{ilocs[loc]['id']}")
        note(f"removed app info locale {loc}: {'OK' if r is not None else 'FAILED'}")

support = (current.get("en-US") or {}).get("attributes", {}).get("supportUrl") or L["supportUrl"]
marketing = (current.get("en-US") or {}).get("attributes", {}).get("marketingUrl")
for loc, v in L["locales"].items():
    attrs = {k: v[k] for k in ("description", "keywords", "promotionalText", "whatsNew")}
    if loc in current:
        x = current[loc]
        r = patch(f"/v1/appStoreVersionLocalizations/{x['id']}",
                  {"data": {"type": "appStoreVersionLocalizations", "id": x["id"], "attributes": attrs}})
    else:
        attrs.update(locale=loc, supportUrl=support)
        if marketing:
            attrs["marketingUrl"] = marketing
        r = post("/v1/appStoreVersionLocalizations", {"data": {"type": "appStoreVersionLocalizations", "attributes": attrs,
                 "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": ver["id"]}}}}})
    note(f"copy {loc}: {'OK' if r else 'FAILED'}")
    if not r:
        fail(f"version copy {loc}")
current = vlocs()
if os.environ.get("ONLY") == "copy":
    note("copy only: done. Nothing was submitted for review.")
    sys.exit(1 if problems else 0)

# ---------------------------------------------------------------- asset library uploads
LIB = get(f"/v1/apps/{AID}/assetLibrary")["data"]["id"]
existing = {}
for img in all_pages(f"/v1/appAssetLibraries/{LIB}/images", limit="200"):
    existing.setdefault(img["attributes"].get("referenceName"), []).append(img)


def upload(path, category, ref):
    for img in existing.get(ref, []):
        st = img["attributes"].get("state")
        if st in ("PREPARE_FOR_SUBMISSION", "UPLOAD_COMPLETE", "APPROVED", "READY_FOR_REVIEW", "WAITING_FOR_REVIEW", "ACCEPTED"):
            return img["id"]
        delete(f"/v1/appAssetLibraryImages/{img['id']}")
    size = os.path.getsize(path)
    r = post("/v1/appAssetLibraryImages", {"data": {"type": "appAssetLibraryImages",
             "attributes": {"fileName": os.path.basename(path), "fileSize": size, "category": category, "referenceName": ref},
             "relationships": {"assetLibrary": {"data": {"type": "appAssetLibraries", "id": LIB}}}}})
    if not r:
        fail(f"reserve {ref}")
        return None
    d = r["data"]
    blob = open(path, "rb").read()
    for op in d["attributes"]["uploadOperations"]:
        hdrs = {h["name"]: h["value"] for h in op.get("requestHeaders") or []}
        part = blob[op["offset"]:op["offset"] + op["length"]]
        for attempt in range(3):
            resp = requests.request(op["method"], op["url"], headers=hdrs, data=part, timeout=300)
            if resp.status_code < 300:
                break
            time.sleep(3)
        else:
            fail(f"upload {ref} part {op['offset']}: {resp.status_code}")
            return None
    c = patch(f"/v1/appAssetLibraryImages/{d['id']}", {"data": {"type": "appAssetLibraryImages", "id": d["id"], "attributes": {"uploaded": True}}})
    if not c:
        fail(f"commit {ref}")
        return None
    return d["id"]


ids = {}
MARKETS = sorted({v["shots"] for v in L["locales"].values()})
for lang in MARKETS:
    for dev in ("iphone", "ipad"):
        for fr in FRAMES[dev]:
            name = f"{lang}-{dev}-{fr}"
            ids[name] = upload(os.path.join(SHOTS, name + ".png"), "APP_SCREENSHOTS_AND_PREVIEWS", f"v6 {name}")
    name = f"creative-universal-16x9-{lang}"
    ids[name] = upload(os.path.join(SHOTS, name + ".png"), "CREATIVE_ASSETS", f"v6 {name}")
note(f"uploaded or reused {sum(1 for v in ids.values() if v)} of {len(ids)} images")

deadline = time.time() + 1800
pending = {k: v for k, v in ids.items() if v}
while pending and time.time() < deadline:
    for k, iid in list(pending.items()):
        st = ((get(f"/v1/appAssetLibraryImages/{iid}") or {}).get("data") or {}).get("attributes", {})
        if st.get("state") == "FAILED":
            fail(f"processing {k}: {st.get('stateDetails')}")
            pending.pop(k)
            ids[k] = None
        elif st.get("state") not in ("AWAITING_UPLOAD", "UPLOAD_COMPLETE"):
            pending.pop(k)
    if pending:
        time.sleep(15)
if pending:
    fail(f"still processing: {sorted(pending)}")
note("processing done")

# ---------------------------------------------------------------- placements
def place(iid, ptype, group, loc_id):
    if not iid:
        return None
    r = post("/v1/appAssetLibraryPlacements", {"data": {"type": "appAssetLibraryPlacements",
             "attributes": {"placementType": ptype, "placementGroup": group},
             "relationships": {"image": {"data": {"type": "appAssetLibraryImages", "id": iid}},
                               "appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": loc_id}}}}})
    return r["data"]["id"] if r else None


for loc, v in L["locales"].items():
    if loc not in current:
        fail(f"locale {loc} missing for placements")
        continue
    lid = current[loc]["id"]
    for p in all_pages(f"/v1/appStoreVersionLocalizations/{lid}/placements"):
        if p["attributes"].get("placementType") in ["APP_SCREENSHOT"] + CREATIVE:
            delete(f"/v1/appAssetLibraryPlacements/{p['id']}")
    lang = v["shots"]
    for dev, group in GROUPS.items():
        order = [place(ids.get(f"{lang}-{dev}-{fr}"), "APP_SCREENSHOT", group, lid) for fr in FRAMES[dev]]
        order = [o for o in order if o]
        if order:
            post("/v1/appAssetLibraryPlacementOrderingRequests", {"data": {"type": "appAssetLibraryPlacementOrderingRequests",
                 "attributes": {"placementGroup": group},
                 "relationships": {"orderedPlacements": {"data": [{"type": "appAssetLibraryPlacements", "id": o} for o in order]},
                                   "appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": lid}}}}})
        note(f"{loc} {dev}: {len(order)} screenshots")
        if len(order) != len(FRAMES[dev]):
            fail(f"{loc} {dev} screenshots {len(order)}/{len(FRAMES[dev])}")
    for ptype in CREATIVE:
        r = place(ids.get(f"creative-universal-16x9-{lang}"), ptype, "DEFAULT_PROFILE", lid)
        note(f"{loc} {ptype}: {'OK' if r else 'FAILED'}")
        if not r:
            fail(f"{loc} {ptype}")

# ---------------------------------------------------------------- summary
note("\nFINAL STATE")
for loc, x in sorted(vlocs().items()):
    ps = all_pages(f"/v1/appStoreVersionLocalizations/{x['id']}/placements")
    kinds = {}
    for p in ps:
        key = (p["attributes"].get("placementType"), p["attributes"].get("placementGroup"))
        kinds[key] = kinds.get(key, 0) + 1
    note(f"  {loc}: kw={len(x['attributes'].get('keywords') or '')} promo={len(x['attributes'].get('promotionalText') or '')} placements={kinds}")
for loc, x in sorted({y["attributes"]["locale"]: y for y in all_pages(f"/v1/appInfos/{info['id']}/appInfoLocalizations")}.items()):
    note(f"  {loc}: {x['attributes'].get('name')} | {x['attributes'].get('subtitle')}")
v2 = get(f"/v1/appStoreVersions/{ver['id']}", include="build")
note(f"  version {v2['data']['attributes']['versionString']} state {v2['data']['attributes'].get('appStoreState')} "
     f"build {[i['attributes'].get('version') for i in v2.get('included', [])]}")
note("Nothing was submitted for review.")
if problems:
    note("PROBLEMS: " + "; ".join(problems))
    sys.exit(1)

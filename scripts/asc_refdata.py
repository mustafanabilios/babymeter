"""Dump the asset library reference data and the draft version's current placements."""
import json
from asc_common import *

ref = get("/v1/appAssetLibraryRefData") or {}
print("REFDATA keys:", list(ref.keys()))
data = ref.get("data")
blob = json.dumps(ref)[:200]
print("first:", blob)
items = [i for i in (data if isinstance(data, list) else [data]) if i]
for item in items:
    at = (item or {}).get("attributes", {})
    print("\nITEM", item.get("type"), item.get("id"), "attr keys:", list(at.keys()))
    for k, v in at.items():
        s = json.dumps(v)
        print(" ", k, ":", s[:20000])

a = app(); aid = a["id"]
lib = get(f"/v1/apps/{aid}/assetLibrary") or {}
print("\nLIBRARY", json.dumps(lib)[:400])
vers = get(f"/v1/apps/{aid}/appStoreVersions", **{"filter[appStoreState]": "PREPARE_FOR_SUBMISSION"}) or {}
for v in vers.get("data", []):
    locs = get(f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations") or {}
    for l in locs.get("data", []):
        pl = get(f"/v1/appStoreVersionLocalizations/{l['id']}/placements", limit="50") or {}
        print("PLACEMENTS", l["attributes"]["locale"], [(p["attributes"].get("placementType"), p["attributes"].get("placementGroup")) for p in pl.get("data", [])])

"""Read-only: 2.0.1 placements per locale, and what the experiments API offers."""
import json
from asc_common import *
AID = app()["id"]
v = next(v for v in get(f"/v1/apps/{AID}/appStoreVersions", limit="10")["data"] if v["attributes"]["versionString"] == "2.0.1")
for l in get(f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations", limit="20")["data"]:
    ps = get(f"/v1/appStoreVersionLocalizations/{l['id']}/placements", limit="100") or {"data": []}
    kinds = {}
    for p in ps["data"]:
        k = (p["attributes"].get("placementType"), p["attributes"].get("placementGroup"))
        kinds[k] = kinds.get(k, 0) + 1
    print(l["attributes"]["locale"], kinds, flush=True)
for path in [f"/v2/apps/{AID}/appStoreVersionExperimentsV2", f"/v1/apps/{AID}/appStoreVersionExperimentsV2"]:
    r = call("GET", path) if "call" in globals() else get(path)
    print(path, json.dumps(r)[:600] if r else r, flush=True)

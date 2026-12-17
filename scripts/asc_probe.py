"""Read-only: how a product page test's treatment holds its screenshots (old stopped test)."""
import json
from asc_common import *
AID = app()["id"]
exps = get(f"/v1/apps/{AID}/appStoreVersionExperimentsV2", limit="10")["data"]
for e in exps:
    print("EXP", e["id"], json.dumps(e["attributes"]), flush=True)
    tr = get(f"/v2/appStoreVersionExperiments/{e['id']}/appStoreVersionExperimentTreatments", limit="10") or {"data": []}
    for t in tr["data"]:
        print(" TREAT", t["id"], json.dumps(t["attributes"]), list((t.get("relationships") or {}).keys()), flush=True)
        ls = get(f"/v1/appStoreVersionExperimentTreatments/{t['id']}/appStoreVersionExperimentTreatmentLocalizations", limit="5") or {"data": []}
        for l in ls["data"][:2]:
            print("  LOC", json.dumps(l)[:1500], flush=True)
            for rel, v in (l.get("relationships") or {}).items():
                link = (v.get("links") or {}).get("related")
                if link:
                    r = get(link, limit="5")
                    print("   REL", rel, json.dumps(r)[:700] if r else r, flush=True)

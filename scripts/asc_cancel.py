"""Withdraw the open App Review submission so the version can be edited again."""
import time
from asc_common import *

a = app()
subs = (get(f"/v1/apps/{a['id']}/reviewSubmissions", limit="20") or {}).get("data", [])
for s in subs:
    st = s["attributes"].get("state")
    if st in ("WAITING_FOR_REVIEW", "IN_REVIEW", "READY_FOR_REVIEW", "UNRESOLVED_ISSUES"):
        r = patch(f"/v1/reviewSubmissions/{s['id']}", {"data": {"type": "reviewSubmissions", "id": s["id"], "attributes": {"canceled": True}}})
        print("cancel", s["id"], st, "->", (r or {}).get("data", {}).get("attributes", {}).get("state") if r else "FAIL", flush=True)
for i in range(20):
    vers = (get(f"/v1/apps/{a['id']}/appStoreVersions", limit="3") or {}).get("data", [])
    v = next(x for x in vers if x["attributes"]["versionString"] == "2.0.0")
    st = v["attributes"].get("appStoreState")
    print("version state", st, flush=True)
    if st in ("DEVELOPER_REJECTED", "PREPARE_FOR_SUBMISSION"):
        break
    time.sleep(15)

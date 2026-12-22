"""Read the crash reports testers shared from TestFlight (read only)."""
import json
from asc_common import app, get
AID = app()["id"]
subs = get(f"/v1/apps/{AID}/betaFeedbackCrashSubmissions", limit="10", sort="-createdDate", include="build") or {"data": []}
print("reports:", len(subs["data"]))
for s in subs["data"][:3]:
    a = s["attributes"]
    print("==", s["id"], a.get("createdDate"), a.get("deviceModel"), a.get("osVersion"), a.get("comment"), s["relationships"].get("build", {}).get("data"))
    log = get(f"/v1/betaFeedbackCrashSubmissions/{s['id']}/crashLog")
    text = ((log or {}).get("data", {}).get("attributes", {}) or {}).get("logText") or json.dumps(log)
    print(text[:9000])

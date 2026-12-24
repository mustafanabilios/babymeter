"""Read only: which App IDs, capabilities and profiles exist (needed for the share extension), and the live version."""
from asc_common import *
AID = app()["id"]
for v in get(f"/v1/apps/{AID}/appStoreVersions", limit="3")["data"]:
    print("page", v["attributes"]["versionString"], v["attributes"].get("appStoreState"), flush=True)
r = get("/v1/bundleIds", **{"filter[identifier]": os.environ["APP_BUNDLE"], "limit": "20"})
for b in (r or {}).get("data", []):
    caps = get(f"/v1/bundleIds/{b['id']}/bundleIdCapabilities") or {"data": []}
    print("id", b["attributes"]["identifier"], b["attributes"]["name"], [c["attributes"]["capabilityType"] for c in caps["data"]], flush=True)
r = get("/v1/profiles", limit="50")
for x in (r or {}).get("data", []):
    a = x["attributes"]
    print("profile", a["name"], a["profileType"], a["profileState"], a["expirationDate"], flush=True)
r = get("/v1/certificates", limit="20")
for x in (r or {}).get("data", []):
    a = x["attributes"]
    print("cert", a["certificateType"], a["displayName"], a["expirationDate"], flush=True)

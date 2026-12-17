"""Read-only: what 2.0.1 and the poster event look like on App Store Connect."""
from asc_common import *
AID = app()["id"]
v = next(v for v in get(f"/v1/apps/{AID}/appStoreVersions", limit="10")["data"] if v["attributes"]["versionString"] == "2.0.1")
b = (get(f"/v1/appStoreVersions/{v['id']}/build") or {}).get("data") or {}
print("version 2.0.1", v["attributes"].get("appStoreState"), "build", (b.get("attributes") or {}).get("version"),
      "encryption", (b.get("attributes") or {}).get("usesNonExemptEncryption"), flush=True)
for e in get(f"/v1/apps/{AID}/appEvents", limit="10")["data"]:
    a = e["attributes"]
    print("event", a.get("referenceName"), a.get("eventState"), a.get("badge"), a.get("deepLink"), a.get("purchaseRequirement"),
          [(s.get("publishStart"), s.get("eventStart"), s.get("eventEnd"), len(s.get("territories") or [])) for s in a.get("territorySchedules") or []], flush=True)
    for l in get(f"/v1/appEvents/{e['id']}/localizations", limit="20")["data"]:
        shots = get(f"/v1/appEventLocalizations/{l['id']}/appEventScreenshots") or {"data": []}
        print("  ", l["attributes"]["locale"], l["attributes"].get("name"), [((s["attributes"].get("assetDeliveryState") or {}).get("state"), s["attributes"].get("appEventAssetType")) for s in shots["data"]], flush=True)

"""Fetch the share extension's App Store profile (BabyMeterShare_gha) through the App Store Connect API.

Usage: asc_share_profile.py <output .mobileprovision> [--create]
Signing stays manual: this only downloads the profile the build is told to use. With --create it makes the profile
once, for the existing App ID and the same distribution certificate as the app's own profile.
"""
import base64, sys
from asc_common import *

APP, NAME, GROUP = os.environ["APP_BUNDLE"], "BabyMeterShare_gha", "group." + os.environ["APP_BUNDLE"]
SHARE = APP + ".share"


def find(name):
    r = get("/v1/profiles", **{"filter[name]": name, "limit": "10"}) or {"data": []}
    return next((p for p in r["data"] if p["attributes"]["name"] == name and p["attributes"]["profileState"] == "ACTIVE"), None)


profile = find(NAME)
if not profile and "--create" in sys.argv:
    ids = get("/v1/bundleIds", **{"filter[identifier]": SHARE, "limit": "10"}) or {"data": []}
    bid = next((b for b in ids["data"] if b["attributes"]["identifier"] == SHARE), None)
    if not bid:
        sys.exit("App ID " + SHARE + " doesn't exist yet: register it in the developer portal")
    caps = [c["attributes"]["capabilityType"] for c in (get(f"/v1/bundleIds/{bid['id']}/bundleIdCapabilities") or {"data": []})["data"]]
    print("App ID found, capabilities", caps, flush=True)
    main = find("BabyMeter_gha")
    certs = get(f"/v1/profiles/{main['id']}/certificates")["data"]
    r = post("/v1/profiles", {"data": {"type": "profiles", "attributes": {"name": NAME, "profileType": "IOS_APP_STORE"},
             "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": bid["id"]}},
                               "certificates": {"data": [{"type": "certificates", "id": c["id"]} for c in certs]}}}})
    if not r:
        sys.exit("the profile could not be created")
    profile = r["data"]
    print("created", NAME, flush=True)
if not profile:
    sys.exit("no active profile named " + NAME)
raw = base64.b64decode(profile["attributes"]["profileContent"])
if GROUP.encode() not in raw:
    sys.exit("the profile has no access to " + GROUP + ": tick that App Group on the App ID, then make the profile again")
open(sys.argv[1], "wb").write(raw)
print("profile", NAME, profile["attributes"]["expirationDate"], "with the App Group", flush=True)

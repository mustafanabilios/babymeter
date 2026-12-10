"""Make a TestFlight build available to the internal tester group(s).

Usage: python scripts/asc_internal_testers.py <build number>
Env:   APP_BUNDLE, ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY

Waits for App Store Connect to finish processing the build and to open it for beta
testing, then adds it to every internal group. Internal testing only: external groups are
never touched and nothing is submitted for review.
"""
import json
import os
import re
import sys
import time

import jwt
import requests

API = "https://api.appstoreconnect.apple.com"
STEP = 30  # seconds between checks


def private_key() -> str:
    s = os.environ["ASC_PRIVATE_KEY"].replace("\r\n", "\n").replace("\\n", "\n").strip()
    m = re.search(r"-----BEGIN ([A-Z ]*PRIVATE KEY)-----(.*)-----END \1-----", s, re.S)
    if not m:
        raise SystemExit("ASC_PRIVATE_KEY is not a PEM private key")
    body = re.sub(r"\s+", "", m.group(2))
    lines = "\n".join(body[i:i + 64] for i in range(0, len(body), 64))
    return "-----BEGIN %s-----\n%s\n-----END %s-----\n" % (m.group(1), lines, m.group(1))


PEM = private_key()


def headers() -> dict:
    now = int(time.time())
    token = jwt.encode(
        {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1100, "aud": "appstoreconnect-v1"},
        PEM, algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})
    return {"Authorization": "Bearer " + token, "Content-Type": "application/json"}


def get(path: str, **params) -> dict:
    r = requests.get(API + path, headers=headers(), params=params, timeout=30)
    r.raise_for_status()
    return r.json()


def main(build_number: str) -> None:
    app = get("/v1/apps", **{"filter[bundleId]": os.environ["APP_BUNDLE"]})["data"][0]

    # 1. Wait for processing.
    build = None
    for _ in range(80):  # ~40 minutes
        res = get("/v1/builds", **{"filter[app]": app["id"], "filter[version]": build_number, "limit": "1"})
        if res["data"]:
            build = res["data"][0]
            state = build["attributes"].get("processingState")
            print("Build", build_number, "processingState:", state, flush=True)
            if state == "VALID":
                break
            if state in ("FAILED", "INVALID"):
                raise SystemExit("Apple could not process build %s; the App Store Connect email has the reason." % build_number)
        else:
            print("Build", build_number, "not visible yet", flush=True)
        time.sleep(STEP)
    else:
        raise SystemExit("Build %s was still processing after 40 minutes." % build_number)

    # 2. Wait until TestFlight opens the build for internal testing.
    for _ in range(40):  # ~20 minutes
        res = get("/v1/builds/%s" % build["id"], include="buildBetaDetail")
        detail = next((i for i in res.get("included", []) if i["type"] == "buildBetaDetails"), None)
        state = (detail or {}).get("attributes", {}).get("internalBuildState")
        print("internalBuildState:", state, flush=True)
        if state == "IN_BETA_TESTING":
            print("Already available to internal testers.")
            return
        if state == "READY_FOR_BETA_TESTING":
            break
        if state in ("MISSING_EXPORT_COMPLIANCE", "PROCESSING_EXCEPTION", "EXPIRED"):
            raise SystemExit("Build %s can't go to testers: %s" % (build_number, state))
        time.sleep(STEP)
    else:
        print("TestFlight still not ready after 20 minutes; trying anyway.", flush=True)

    # 3. Add it to every internal group, retrying while App Store Connect catches up.
    groups = [g for g in get("/v1/betaGroups", **{"filter[app]": app["id"]})["data"]
              if g["attributes"].get("isInternalGroup")]
    if not groups:
        raise SystemExit("No internal TestFlight group found.")
    for group in groups:
        name = group["attributes"]["name"]
        for attempt in range(1, 11):
            r = requests.post(API + "/v1/betaGroups/%s/relationships/builds" % group["id"], headers=headers(),
                              data=json.dumps({"data": [{"type": "builds", "id": build["id"]}]}), timeout=30)
            print("Add build", build_number, "to", name, "attempt", attempt, "->", r.status_code, flush=True)
            if r.status_code < 300:
                break
            if r.status_code not in (404, 409) or attempt == 10:
                raise SystemExit(r.text[:400])
            time.sleep(STEP)


if __name__ == "__main__":
    main(sys.argv[1])

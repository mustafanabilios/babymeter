"""Shared App Store Connect API helpers (token, GET/POST/PATCH)."""
import json, os, re, time
import jwt, requests

API = "https://api.appstoreconnect.apple.com"

def _pem():
    s = os.environ["ASC_PRIVATE_KEY"].replace("\r\n", "\n").replace("\\n", "\n").strip()
    m = re.search(r"-----BEGIN ([A-Z ]*PRIVATE KEY)-----(.*)-----END \1-----", s, re.S)
    body = re.sub(r"\s+", "", m.group(2))
    return "-----BEGIN %s-----\n%s\n-----END %s-----\n" % (m.group(1), "\n".join(body[i:i+64] for i in range(0, len(body), 64)), m.group(1))

PEM = _pem()

def headers():
    now = int(time.time())
    t = jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1100, "aud": "appstoreconnect-v1"},
                   PEM, algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})
    return {"Authorization": "Bearer " + t, "Content-Type": "application/json"}

def call(method, path, payload=None, **params):
    url = path if path.startswith("http") else API + path
    r = requests.request(method, url, headers=headers(), params=params or None,
                         data=json.dumps(payload) if payload is not None else None, timeout=60)
    if r.status_code >= 300:
        print(method, path, r.status_code, r.text[:600], flush=True)
        return None
    return r.json() if r.text else {}

def get(path, **params): return call("GET", path, **params)
def post(path, payload): return call("POST", path, payload)
def patch(path, payload): return call("PATCH", path, payload)

def app():
    return get("/v1/apps", **{"filter[bundleId]": os.environ["APP_BUNDLE"]})["data"][0]

"""Fixes App Review would flag: honest age-rating answers, reviewer notes, support/privacy URLs on every locale."""
from asc_common import *
import json

SUPPORT = "https://claude.ai/artifact/31eMMGW1pU9G7c1zyDPjWL#support"
MARKETING = "https://claude.ai/artifact/31eMMGW1pU9G7c1zyDPjWL"
PRIVACY = "https://claude.ai/artifact/31eMMGW1pU9G7c1zyDPjWL#privacy"

NOTES = """Thank you for reviewing BabyMeter 2.0.

NO LOGIN NEEDED. Open the app, add a baby (any name and birth date) and everything works. Sign in with Apple on the first screen is optional; it only keeps the parent's first name on the device. There is no server account. Settings → Account → Delete account removes it (and, if chosen, every baby and photo).

SUBSCRIPTIONS (BabyMeter Plus). Free users get the daily log, milestones up to the baby's age, the essential guide answers, every warning sign, the teething chart, firsts, 5 photo memories and one poster style. Plus unlocks milestones for every age with notes, the full guide, WHO growth percentiles, family sharing, unlimited photo memories, the rotating photo widget and every poster style.
• premium_annual: yearly with a 1-week free trial. premium_monthly: monthly. lifetime: one-time purchase.
• premium_annual_lite ("Plus Yearly", $9.99) is new in this version and is submitted with it. Each install sees one of two paywall designs at random (an A/B test of design and price). Both show the price, the period, the trial terms, Restore, Terms of Use and Privacy Policy, and can be closed.
• Restore purchases and Redeem a code are in Settings → BabyMeter Plus.

FAMILY SHARING (Plus) uses CloudKit sharing: Settings → Family → Send the invite link. The person who opens the link on another device signed in to a different iCloud account joins the same baby timeline. Each side gets a local notification when the other adds a moment, a first or a tooth.

HEALTH CONTENT. BabyMeter is a parenting journal with general information, not a medical device, and it does not diagnose. The "Is this normal?" guide and milestone lists come from CDC, AAP (HealthyChildren.org) and WHO guidance; the sources, with links, are in Settings → About → Medical sources and at the bottom of the Guide tab. Emergency and warning signs are always free. The app is written by a pediatrician.

PRIVACY. Data stays on the device and in the user's own private iCloud database (CloudKit). There are no ads and no third-party analytics. RevenueCat is used only to process in-app purchases.

Languages: English and Arabic (the app follows the device language)."""


def pages(path, **params):
    out, url, first = [], path, True
    while url:
        r = get(url, **params) if first else get(url)
        first = False
        if not r:
            break
        out += r.get("data", [])
        url = (r.get("links") or {}).get("next")
    return out


a = app()
AID = a["id"]
ver = next(v for v in pages(f"/v1/apps/{AID}/appStoreVersions", limit="10") if v["attributes"]["versionString"] == "2.0.0")
VID = ver["id"]

r = patch(f"/v1/appStoreVersions/{VID}", {"data": {"type": "appStoreVersions", "id": VID,
          "attributes": {"copyright": "2026 Mustafa Nabil"}}})
print("copyright", "OK" if r else "FAIL", flush=True)

for loc in pages(f"/v1/appStoreVersions/{VID}/appStoreVersionLocalizations"):
    r = patch(f"/v1/appStoreVersionLocalizations/{loc['id']}", {"data": {"type": "appStoreVersionLocalizations", "id": loc["id"],
              "attributes": {"supportUrl": SUPPORT, "marketingUrl": MARKETING}}})
    print("urls", loc["attributes"]["locale"], "OK" if r else "FAIL", flush=True)

info = next(i for i in pages(f"/v1/apps/{AID}/appInfos") if (i["attributes"].get("appStoreState") or i["attributes"].get("state")) not in ("READY_FOR_SALE", "READY_FOR_DISTRIBUTION"))
for loc in pages(f"/v1/appInfos/{info['id']}/appInfoLocalizations"):
    la = loc["attributes"]
    if la.get("privacyPolicyUrl") != PRIVACY:
        r = patch(f"/v1/appInfoLocalizations/{loc['id']}", {"data": {"type": "appInfoLocalizations", "id": loc["id"],
                  "attributes": {"privacyPolicyUrl": PRIVACY}}})
        print("privacy url", la["locale"], "OK" if r else "FAIL", flush=True)
    else:
        print("privacy url", la["locale"], "already", la.get("name"), "|", la.get("subtitle"), flush=True)

decl = get(f"/v1/appInfos/{info['id']}/ageRatingDeclaration")
if decl and decl.get("data"):
    did = decl["data"]["id"]
    r = patch(f"/v1/ageRatingDeclarations/{did}", {"data": {"type": "ageRatingDeclarations", "id": did, "attributes": {
        "healthOrWellnessTopics": True,
        "medicalOrTreatmentInformation": "INFREQUENT_OR_MILD",
        "messagingAndChat": False, "userGeneratedContent": False, "advertising": False, "unrestrictedWebAccess": False,
        "socialMedia": False, "sharedLocation": False, "datingAndRelationships": False}}})
    if not r:   # some answers may be typed differently; show what the declaration looks like now
        print(json.dumps(get(f"/v1/ageRatingDeclarations/{did}"), indent=1)[:1500], flush=True)
    print("age rating", "OK" if r else "FAIL", (r or {}).get("data", {}).get("attributes", {}).get("medicalOrTreatmentInformation") if r else "", flush=True)
    after = get(f"/v1/appInfos/{info['id']}")
    print("rating now", (after or {}).get("data", {}).get("attributes", {}).get("appStoreAgeRating"), flush=True)

rd = get(f"/v1/appStoreVersions/{VID}/appStoreReviewDetail")
if rd and rd.get("data"):
    rid = rd["data"]["id"]
    r = patch(f"/v1/appStoreReviewDetails/{rid}", {"data": {"type": "appStoreReviewDetails", "id": rid,
              "attributes": {"notes": NOTES, "demoAccountRequired": False}}})
    print("review notes", "OK" if r else "FAIL", len(NOTES), flush=True)

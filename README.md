# BabyMeter 2.0

**The first year, made clear.** BabyMeter answers the one question every new parent has:
*"Is what's happening with my baby normal?"* — week by week, in English and Arabic — and keeps
every first worth remembering, shared between both parents.

## What the app does

| Tab | What it gives parents |
|---|---|
| **Today** | Baby photo hero, exact age (with corrected age for preemies), "This week" guide, milestones to watch, a firsts prompt, month countdown, an activity to try |
| **Growth** | CDC/AAP 2022 milestone checklists (2 m → 3 y) with "Yes / Not yet", "talk to your doctor" guidance, doctor notes, WHO growth percentiles |
| **Guide** | "Is this normal?" library (34 topics) + emergency signs. Safety signs are always free |
| **Memories** | Firsts Book (20 pages + custom), shareable month cards, everyday moments |
| **Family & settings** | Sign in with Apple, iCloud sync, invite partner (CloudKit sharing), babies, language, units, Plus |
| **Widgets** | Home Screen photo widget (small/medium/large) + Lock Screen widgets |

## Project layout

```
project.yml              XcodeGen spec (source of truth — the .xcodeproj is generated)
BabyMeter/
  App/                   App entry, root routing, tabs, AppState
  Design/                Components (cards, buttons, photo picker, units)
  Data/                  Core Data model (CloudKit-ready), entities, persistence + sharing, v1 importer
  Content/               Medical content (EN + AR): milestones, weekly guide, "is this normal?", firsts, WHO tables
  Features/              Onboarding, Today, Grow, Guide, Memories, Settings, Paywall
  Services/              RevenueCat store, notifications, widget bridge, Sign in with Apple
  Resources/             Assets, en/ar InfoPlist strings
Shared/                  Compiled into app + widget: L10n, BabyAge, Palette, WidgetSnapshot
BabyMeterWidget/         WidgetKit extension
BabyMeterTests/          Logic tests (age, Arabic plurals, WHO maths, content integrity)
cloudkit/schema.ckdb     CloudKit schema for the Core Data model
```

Kept from 1.x so the App Store listing and purchases carry over: bundle ID, App Group, RevenueCat
API key, product IDs (`premium_annual`, `premium_monthly`, `lifetime`) and the `premium` entitlement.
On first launch, 2.0 imports babies and moments from the 1.x SwiftData store.

## Build (no Mac needed)

The repo has no committed `.xcodeproj`; CI generates it with XcodeGen. Add these two workflows
under `.github/workflows/` when you're ready.

**`build.yml`** — compile check on every push:

```yaml
name: Build check
on: { push: { branches: [main, redesign-v2] }, pull_request: {}, workflow_dispatch: {} }
jobs:
  build:
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v4
      - uses: maxim-lobanov/setup-xcode@v1
        with: { xcode-version: latest-stable }
      - run: brew install xcodegen xcbeautify
      - run: xcodegen generate
      - run: |
          set -o pipefail
          xcodebuild build -project BabyMeterBabyGrowthAndMilestoneTracker.xcodeproj \
            -scheme BabyMeterBabyGrowthAndMilestoneTracker -sdk iphonesimulator \
            -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO \
            | xcbeautify --renderer github-actions
```

**`testflight.yml`** — archive and upload (secrets: `TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`,
`ASC_KEY_P8_BASE64`):

```yaml
name: TestFlight
on: workflow_dispatch
jobs:
  upload:
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v4
      - uses: maxim-lobanov/setup-xcode@v1
        with: { xcode-version: latest-stable }
      - run: brew install xcodegen && xcodegen generate
      - name: API key
        run: |
          mkdir -p ~/private_keys
          echo "${{ secrets.ASC_KEY_P8_BASE64 }}" | base64 --decode > ~/private_keys/AuthKey_${{ secrets.ASC_KEY_ID }}.p8
      - name: Archive
        run: |
          xcodebuild archive -project BabyMeterBabyGrowthAndMilestoneTracker.xcodeproj \
            -scheme BabyMeterBabyGrowthAndMilestoneTracker -configuration Release \
            -destination 'generic/platform=iOS' -archivePath build/BabyMeter.xcarchive \
            DEVELOPMENT_TEAM=${{ secrets.TEAM_ID }} CURRENT_PROJECT_VERSION=$((100 + ${{ github.run_number }})) \
            -allowProvisioningUpdates \
            -authenticationKeyPath ~/private_keys/AuthKey_${{ secrets.ASC_KEY_ID }}.p8 \
            -authenticationKeyID ${{ secrets.ASC_KEY_ID }} -authenticationKeyIssuerID ${{ secrets.ASC_ISSUER_ID }}
      - name: Upload
        run: |
          /usr/libexec/PlistBuddy -c "Add :method string app-store-connect" \
            -c "Add :destination string upload" -c "Add :teamID string ${{ secrets.TEAM_ID }}" ExportOptions.plist
          xcodebuild -exportArchive -archivePath build/BabyMeter.xcarchive \
            -exportOptionsPlist ExportOptions.plist -exportPath build/export -allowProvisioningUpdates \
            -authenticationKeyPath ~/private_keys/AuthKey_${{ secrets.ASC_KEY_ID }}.p8 \
            -authenticationKeyID ${{ secrets.ASC_KEY_ID }} -authenticationKeyIssuerID ${{ secrets.ASC_ISSUER_ID }}
```

## One-time setup before shipping 2.0

1. **App ID capabilities** (developer.apple.com → Identifiers → the BabyMeter App ID): enable
   **iCloud** (CloudKit) with container `iCloud.com.superapp.babymeterbabygrowthandmilestonbf0d3`, **Sign in with Apple**,
   **Push Notifications** and keep **App Groups**. Automatic signing usually does this for you; check it once.
2. **CloudKit schema → Production.** Sync and partner sharing only work in TestFlight/App Store
   after the schema exists in Production. Either run any Debug build once on a device (the app calls
   `initializeCloudKitSchema` in Debug), or import `cloudkit/schema.ckdb` into Development with
   `xcrun cktool import-schema` and then press **Deploy Schema Changes** in the CloudKit Console.
   Until then everything still works on-device; sync starts by itself once the schema is deployed.
3. **Prices** (App Store Connect → Subscriptions): Yearly **$39.99** with a **7-day free trial**,
   Monthly **$7.99**, Lifetime **$89.99**. In RevenueCat, the current offering needs the
   `$rc_annual`, `$rc_monthly` and `$rc_lifetime` packages attached to the `premium` entitlement.
4. **Privacy**: update the privacy page and App Privacy answers — 2.0 adds iCloud sync and
   Sign in with Apple (no data reaches our servers).
5. **Medical review**: everything parents read lives in `BabyMeter/Content/`. Review it clinically
   before release.

## Free vs Plus

Free: Today, current-age milestones (and all past checklists), 11 full "is this normal?" answers,
the verdict and "call your doctor if" signs for every topic, emergency signs, Firsts Book with up to
5 photos, month cards (Linen style, small wordmark), name-and-age widget.

Plus: every checklist to age 3 and doctor notes, all guide answers, WHO percentiles and curves,
partner sharing, unlimited photos, rotating photo widget, every card style without wordmark,
more than one baby.

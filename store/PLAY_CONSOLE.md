# Play Console: what to enter

Everything here follows from how the app is built (checked 2026-11-26):
the release manifest has only the CAMERA permission (no INTERNET, no
storage, no location), no analytics/ads/crash SDKs, and all data lives in
app-private storage. If any of that changes, update these answers.

## App content

### Privacy policy
Host `store/privacy_policy.html` at a public HTTPS address and paste the URL.
Easiest: GitHub Pages on a public repo, or any static host. Replace
`SUPPORT_EMAIL` first (Play also needs a public contact email on the listing).

### Data safety
- Does your app collect or share any of the required user data types? **No.**
  - The app cannot transmit anything: it has no INTERNET permission.
  - Photos, results, spray logs and the error log stay in app-private storage.
  - Share buttons (result, field report, error log) hand content to another
    app only when the user picks it in the Android share sheet. Play treats
    user-initiated sharing like this as not "collected" or "shared" by the
    developer.
- Is all data encrypted in transit? Not applicable (no data leaves the device).
- Can users request deletion? Uninstall or Settings > Apps > Clear storage
  (no account exists).

### Content rating (IARC questionnaire)
- Category: **Utility, Productivity, Communication, or Other**.
- Violence, sexual content, language, controlled substances, gambling: **No**.
- Users can interact or exchange content: **No** (sharing goes through other apps).
- Shares user location: **No**. Digital purchases: **No**.
- Expected result: Everyone / PEGI 3.

### Target audience
- Age groups: **18 and over** (farmers, extension officers). Not appealing to children.

### Other declarations
- Ads: **No ads**.
- Government app: No (unless published for AGRITEX).
- Financial features, health, news: None.
- Camera permission: used for the core feature; no special declaration needed.

## Store settings
- App category: **Productivity** (alternative: Tools).
- Tags: Agriculture, Productivity.
- Contact email: required, shown publicly.
- Countries: start with **Zimbabwe**; add neighbours (Zambia, Malawi,
  Mozambique, South Africa) after field testing there.

## Graphics
| Asset | Spec | File |
|---|---|---|
| App icon | 512 x 512 PNG | `store/icon_512.png` |
| Feature graphic | 1024 x 500 PNG/JPG | `store/feature_graphic.png` |
| Phone screenshots | 2-8, 9:16, 1080 x 1920 recommended | `store/screenshots/` (to take) |

Screenshots to take on a real phone, English, light mode, real leaves
(not lab images), in this order:
1. Home: crop picker.
2. Camera with a leaf filling the square.
3. A confident result (e.g. Maize rust, High) with advice open.
4. Field check: "Rust on 3 of 5 leaves".
5. "Not sure, retake" result (shows the app is honest).
6. History with the spray log / follow-up card.
7. Dark mode result.
Take them only once the advice is reviewed (release builds hide
unreviewed advice, and screenshots must show the real app).

## Before the first production release
1. **Closed test first.** New personal developer accounts must run a closed
   test with at least 12 testers opted in for 14 days in a row before
   production access. Extension officers and farmer-group leads are ideal;
   ask them to use the feedback buttons. Check the current rule in Play
   Console, as Google changes it.
2. Release gate green: `flutter test` passes (advice reviewed by the
   agronomist; thresholds calibrated).
3. Bump `version:` in `pubspec.yaml` (build number must always go up).
4. `flutter build appbundle --release` with `android/key.properties`
   present; upload `build/app/outputs/bundle/release/app-release.aab`.
5. Enrol in Play App Signing; keep two offline copies of the upload key.
6. Only describe languages as supported once their strings are translated
   (chiShona and isiNdebele are English fallbacks today).

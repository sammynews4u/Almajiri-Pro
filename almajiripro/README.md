# AlmajiriPro (Flutter)

**Post it. Swipe it. Paid directly to the biller.**

People post bills they can't pay. Sponsors swipe right to pay them. Money goes straight to the biller, never to the requester.
This is the Flutter port of the AlmajiriPro v4 web prototype (originally called BillSwipe).

## Connected user pilot

Run `flutter run --dart-define=AP_PORTAL=https://pilot.example.org` using your own deployed portal origin. This selects the connected user dashboard. The server provides the session, bills and circle balances. Sign in with an enrolled handle, password and fresh authenticator code. Use Refresh to fetch changes from other clients. See the [repository guide](../README.md) for the deployment boundary.

## Standalone demo

- **Mock data only.** No real payments, KYC, SMS, WhatsApp or USSD. Every external service sits behind an interface (see `docs/API_INTEGRATION.md`).
- **Coming soon.** Use made-up details and a throwaway password. Have a Nigerian lawyer review licensing, the payment model and data protection before handling real funds or identity documents.
- Flutter 3.50.3 with Dart 3.14.3 passed analysis and all 54 tests. Native APK and iOS builds still need verification.
- Translations (Pidgin, Yoruba, Hausa, Igbo) are first drafts. Have native speakers review them.
- Biller names are examples. Real integration needs each biller's or an aggregator's API.

## Quick start

Use Flutter 3.50.3 to reproduce this build. The official Material UI package requires Flutter 3.47+ and Dart 3.13+. The Android and iOS projects are already included.

```bash
unzip almajiripro_flutter.zip && cd almajiripro
flutter pub get
flutter analyze
flutter test
flutter devices
flutter run
```

### Native checks still needed

1. Build an APK on a machine with the Android SDK. Build the iOS app with Xcode on macOS.
2. Run the app on a 360 × 640 Android emulator and a small iPhone. Verify text-to-speech, sharing, connectivity changes, persistence and keyboard behaviour.
3. Try Simple Mode and each language. The included widget tests cover the English demo, checkout, receipt, posting and admin overview in light and dark themes at 100%, 115% and 130%.
4. Replace the generated launcher icons and configure release signing before distribution.

Platform queries are in `android/app/src/main/AndroidManifest.xml` and `ios/Runner/Info.plist`.

## Demo login

Phone `08012345678` or email `demo@almajiripro.ng`, password `Demo1234`. The landing page also has "Try the demo".

## Sponsor Circles

Open Profile → Sponsor Circles. Create a circle with a ₦5,000 mock budget. Add `member@almajiripro.ng` (demo password `Demo1234`). New members start with view access. Only owners can change the cap and grant spending access. Select the circle under Pay with when sponsoring a bill. The total includes a 2% fee and any ₦200 tip. Personal matching is excluded. A timeout keeps the full amount reserved until retry or refund.

Without AP_PORTAL, the demo runs independently of the Django portal. Use fictional data. Never point it at real providers. To rebuild the PWA ledger from this folder, run the following command after flutter pub get.

```sh
dart compile js -O2 --no-source-maps -o ../almajiripro-web/circle_core.js tool/circle_web.dart
```

## 7-step demo walkthrough

1. **Rename check.** The landing page shows the AlmajiriPro wordmark and the tagline. Tap "Try the demo".
2. **WhatsApp bot.** Profile, then "WhatsApp bot (simulator)". Tap POST, choose School Fees, type `UNILAG`, then a reference like `STU123456`, amount `15000`, a story line, pick "Grace Chapel, Lekki" and Confirm.
3. **Partner vouches.** Profile, then "Community partner (demo)". Open Awaiting and tap Vouch.
4. **Match tag.** In Discover, tap your bill in the "Matched for you" row. It shows "Vouched by Grace Chapel" and "2x Matched".
5. **Sponsor pays, biller confirms.** Tap "Sponsor this bill" and pay. The receipt shows Payment sent, Biller processing, Confirmed by biller with a token after about 7 seconds. Tick "biller never confirms" to see the escalation, then Admin, Payments for Retry and Refund.
6. **Scheduled plan.** Profile, then "Scheduled sponsoring". Create a plan, tap "Schedule the next payment now", then "Skip 24 hours".
7. **USSD.** Profile, then "USSD simulator". Dial `*123*45#`, then 1 to post a bill or 4 for emergency help.

More demos: Post a Bill, then "Load an emergency example" shows the emergency flow (it jumps to the top of the feed with a countdown). The bell shows notifications, and Profile, then Accessibility turns on Simple Mode.

## What is in the app

- Public landing page, sign in (phone or email, show/hide password), 6-step registration with documents, forgot password.
- Discover: emergency-first feed, swipe cards (PAY and SKIP stamps), countdowns, trust ring, tier badge, vouched and 2x Matched tags, matched-for-you row, filters, pay sheet (full, half, custom, 2% fee, optional tip), receipt with biller-confirmation timeline.
- Post a Bill: urgency, deadline, proof for emergencies, biller directory picker, animated verification pipeline, trust score, vouch request, offline drafts.
- My Impact: stats, charts, badges, history with confirmation chips, emergency tab, scheduled, matched and confirmations cards.
- Profile: requester dashboard (status timeline, edit, withdraw, thank-you, private link), verification tiers, settings.
- Notifications center, biller directory (about 100 examples), referrals, shareable impact cards (share as PNG).
- Accessibility: text size, high contrast, bold, simplified layout, reduce motion, low-data, dark mode, Simple Mode, read aloud, 5 languages.
- Channels: WhatsApp bot simulator and USSD simulator.
- Partners (vouching), sponsor preferences, corporate match funds with a CSR report, scheduled sponsoring.
- Admin: overview KPIs, emergency and standard review queues, reports, users, payments (unconfirmed, retry, refund), billers manager, fraud rules, referrals, partners, match funds, scheduled, channels, audit log.

## Project structure

```
lib/
  main.dart                 app entry: providers, theme, accessibility wiring
  core/                     util (naira, validators), i18n (translations), theme
  models/models.dart        plain data classes (JSON for the ones that are persisted)
  data/
    store.dart              AppStore: ALL business rules and state (ChangeNotifier)
    seed.dart               mock data (replace with API calls)
    services.dart           integration contracts + mocks (OTP, payments, billers, KYC, notifications)
    channels.dart           WhatsApp bot and USSD engines (pure Dart, testable)
  ui/                       screens and widgets (one file per area)
test/store_test.dart        unit tests for the rules
docs/                       ARCHITECTURE, API_INTEGRATION, FEATURE_MAP
```

## Documentation

- `docs/ARCHITECTURE.md`: layers, state, persistence, rules, state machines.
- `docs/API_INTEGRATION.md`: how to swap each mock for Paystack, Flutterwave, VTpass or Baxi, BVN and NIN providers, WhatsApp Business API and a USSD aggregator.
- `docs/FEATURE_MAP.md`: every prototype feature and where it lives in the Dart code.

## Known limitations and next steps

- Demo data stays on the device. The connected pilot uses the Django database.
- Passwords are stored in plain text in the mock. Use server-side hashing and sessions.
- Raw BVN and NIN are not kept after registration. Send them to your KYC provider.
- Expand widget coverage and add golden tests, localisation review, and real analytics and crash reporting.
- Sponsor Circles share the pilot database only when AP_PORTAL is set. Loading skeletons remain on the roadmap.

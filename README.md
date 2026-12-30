# AlmajiriPro

**Post it. Swipe it. Paid directly to the biller.**

Coming soon. This is a private pilot with mock sponsorships. Use fictional details only. We pay the biller directly. We never send money to individuals.

## Choosing a build

| Folder | Purpose | Shared data |
| --- | --- | --- |
| [portal](portal/README.md) | Django and PostgreSQL, installable web app and four role dashboards | The authoritative pilot database |
| [almajiripro](almajiripro/README.md) with AP_PORTAL | Flutter user app with MFA, bill posting, circles, spending permissions, quotes and payment history | Same database via /api/v1/ |
| almajiripro without AP_PORTAL | Standalone Flutter demo | Device only |
| [almajiripro-web](almajiripro-web/DEPLOY.md) | Original offline prototype with local credentials and mock admin tools | Browser only |

Deploy **portal** to a dedicated HTTPS origin. Install the web app from that origin. Never host the standalone demo under the same hostname. The connected web client needs a connection and does not cache private records. Staff operations stay in the browser. Local prototype accounts and data are never imported.

## Connect Flutter

Follow [the pilot runbook](portal/README.md) first. Substitute your actual portal hostname in the command below. No hosted endpoint is included in the source.

```sh
cd almajiripro
flutter pub get
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter run --dart-define=AP_PORTAL=https://pilot.example.org
```

Use the same origin when building Android or iOS. The user signs in with a provisioned account and fresh authenticator code. Flutter keeps credentials and session cookies out of device storage. The server applies all spending permissions, caps and idempotency checks. Actions return the updated records. Use **Refresh** for changes from another device or the confirmation worker. After a connection failure, refresh before retrying.

## Verify the connection

Run each command separately from portal using an isolated PostgreSQL test cluster, AP_DEV=1, Chromium and Playwright. Install Flutter dependencies first and put Dart on PATH. See [the setup instructions](portal/README.md).

```sh
python manage.py test core.tests core.test_paystack -v2
CHROME_EXECUTABLE=/usr/bin/chromium python manage.py test core.checkout_browser -v2
CHROME_EXECUTABLE=/usr/bin/chromium python manage.py test core.browser -v2
CHROME_EXECUTABLE=/usr/bin/chromium python manage.py test core.sync_browser -v2
```

The sync test opens a web session as a circle owner and runs the same Dart HTTP client Flutter uses as a second member. It verifies spending access, a budget edit, duplicate checkout handling, a single web receipt, biller confirmation, privacy and logout. Its plaintext loopback connection is restricted to the test harness.

## Android test build

From `almajiripro/` run `flutter build apk --debug` for the offline demo. The [Android workflow](.github/workflows/android-test.yml) verifies the package and uploads a test APK with a SHA-256 checksum. Select **Just looking? Try the demo** and use fictional details only. Local demo passwords are stored in plaintext. Release builds need a separate signing configuration.

## Providers

[Paystack test checkout](portal/README.md#paystack-test-checkout) is opt-in on the development portal only. The [NIMC NINAuth plan](almajiripro/docs/API_INTEGRATION.md#4-nimc-ninauth) requires authorised onboarding. The Flutter demo skips identity verification and starts new members at Tier 1.

## Release limits

The production device builds, deployment host, production DNS, TLS, backups, key management, notification providers and payment integrations require further work. Native signing and real-device tests are outstanding. Keep debug APKs for testing only. Keep real payments disabled pending Nigerian legal review of licensing, the payment model, privacy obligations and provider arrangements. Obtain independent security review before launch. Translations are drafts.

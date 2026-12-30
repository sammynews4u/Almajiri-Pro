# AlmajiriPro private pilot

Coming soon. All sponsorships are mock. The default configuration makes no provider requests. Use only fictional information. **We pay the biller directly. We never send money to individuals.**

The server application lives in this directory. This server provides the installable pilot web app and the Flutter user API. The original offline PWA and Flutter without AP_PORTAL are isolated demos. Keep those demos off this hostname, including subpaths. No data is imported from them. Users sign in at `/` with an enrolled account and an authenticator code. Access is invite-only. There are no default accounts or public role selectors.

| Route | Server permissions |
| --- | --- |
| `/super-admin/` | Assign admin, moderator or user access to dedicated enrolled accounts. Suspend or reactivate staff and users, inspect the latest 75 audit events, and perform admin operations. The bootstrap account cannot be created or changed from the interface. |
| `/admin/` | Moderate bills, suspend and restore user accounts, pause or resume the seven mock billers, resolve unconfirmed mock payments. |
| `/moderator/` | Review anonymised bills and see recent decisions. No account, contact, payment or role controls. |
| `/user/` | Submit bills, track progress, manage circles and approve spending access. Review a five-minute quote, reserve a mock sponsorship and track confirmation or refund. |

## Deploy an isolated pilot

Use a dedicated Linux x86-64 host with Docker Engine, Compose v2, DNS and inbound TCP 80 and 443. Set a fresh hostname with no existing service worker and no HTTP-only subdomains. The proxy enforces HTTPS with one year of HSTS including subdomains. Keep the service private during testing. Review DNS, host firewall and TLS before exposing it to participants.

Build from source for the Paystack test changes. The previous exported image only supports the earlier mock snapshot. For that snapshot, place its image alongside the matching extracted portal directory. Run `docker load -i ../almajiripro-pilot-connected-linux-amd64.tar.gz` from the portal directory and omit the build step. The image tag is `almajiripro-pilot:connected`. The Compose file and deploy scripts are in the source archive.

The private source archive includes wheelhouse. A Git clone omits dependency binaries. Before a source build on Linux AMD64 with Python 3.12, fetch the hash-locked wheels if needed.

```sh
python3.12 -m pip download --only-binary=:all: --require-hashes -r requirements-linux.txt -d wheelhouse
```

From this folder, substitute your own DNS hostname for the example. The first command generates a mode-0600 .env once. Back it up encrypted outside the host. Do not send it by chat, log it or commit it. The application secret protects sessions, signed quotes and reference matching. Losing the field key makes enrolled authenticators and mock references unreadable.

```sh
python3 deploy/init.py pilot.example.org
docker compose --profile maintenance config --quiet
docker compose build web
docker compose up -d --wait db
docker compose run --rm migrate
docker compose exec -T db psql -U ap_owner -d pilot -v ON_ERROR_STOP=1 < deploy/grants.sql
docker compose run --rm web python manage.py check --deploy --fail-level WARNING
docker compose run --rm web python manage.py provision operator --bootstrap
docker compose up -d --wait web clock
docker compose up -d edge
docker compose ps
curl --fail https://pilot.example.org/health/
```

For subsequent accounts, use `docker compose exec web python manage.py provision handle` at a private terminal. Each person needs a unique lowercase handle, a 14–256 character password and an authenticator app. The terminal displays a one-time setup key. Do not record the terminal. Use a fresh code after setup. An initial account starts as a user. The super admin can promote an unused account before it takes part in bills or circles. Role or suspension changes revoke old sessions. Protect host access since enrolment requires operator assistance. There is no public recovery workflow.

The Dockerfile installs hash-locked CPython 3.12 Linux AMD64 wheels from wheelhouse with the package index disabled. Build with BuildKit. The PostgreSQL and Caddy base images still require a registry or local copies. Pin reviewed image digests before rollout. The proxy is the only public listener. The web and worker containers run unprivileged on a private network. Never publish their ports. The proxy overwrites the client-IP and protocol headers. TLS is disabled only for PostgreSQL inside this single-host private network. Use certificate verification for an external database. The migration role owns the schema. The runtime role can insert and read audit entries but cannot update or delete them.

## Acceptance and recovery

1. Verify health, certificate, host redirects, CSS and sign-out on the intended host. Check that app and clock logs have no startup errors. Keep system clocks synchronised.
2. Enrol separate requester, sponsor, moderator and admin accounts. Post an invented bill using a unique mock reference, approve it from the moderator dashboard and create a ₦5,000 sponsor circle. Review a ₦1,000 bill payment with ₦20 fee. Refresh after seven seconds and expect ₦3,980 available. A simulated timeout enters review after 20 seconds. Request a refund and refresh after four seconds. The reserved total is released once. The worker must run for status transitions.
3. Verify the audit log, session revocation, privacy and staff restrictions with fictional accounts. Check focus, 48px controls, screen readers, dark mode, font sizes and draft translations on real devices. The portal translates selected navigation and payment labels. Some prompts and errors remain in English.
4. Before an update, capture the current image tag, migration level, database and secret versions. Use `docker compose exec -T db pg_dump -U ap_owner -Fc pilot > pilot.dump` in protected storage. Encrypt the backup and rehearse restoration into a separate database. Keep the matching encryption keys. Run migrations and reapply grants on each release. If acceptance fails, restrict access, stop web and clock, restore the last compatible application and database together, reapply grants and reconcile the ledger before reopening. Never delete volumes to fix a failed migration.

## Running checks

Install Python 3.12, create a dedicated virtual environment, and run the following in this folder. For PostgreSQL tests set PGHOST, PGUSER, PGPASSWORD, PGDATABASE, PGPORT and PGSSLMODE to an isolated test cluster with permission to create disposable test databases. Never use a production database for tests. SQLite skips only the concurrent transaction test.

```sh
python -m pip install --no-index --find-links=wheelhouse --require-hashes -r requirements-linux.txt
export AP_DEV=1
python manage.py makemigrations --check --dry-run
python manage.py test core.tests core.test_paystack -v2
python -m pip install playwright
CHROME_EXECUTABLE=/usr/bin/chromium python manage.py test core.browser -v2
CHROME_EXECUTABLE=/usr/bin/chromium python manage.py test core.checkout_browser -v2
# With the sibling Flutter project prepared and dart on PATH
CHROME_EXECUTABLE=/usr/bin/chromium python manage.py test core.sync_browser -v2
```

Local development mode uses temporary random keys unless AP_SECRET and AP_FIELD_KEY are exported consistently across processes. Never enable AP_DEV on a public server.

## Paystack test checkout

The default is mock. The optional test checkout is available only on the development web app. Never expose development mode to the internet. Keep all identities and payment details fictional. The production configuration rejects test credentials and any non-mock AP_PAYMENTS setting.

1. Use an isolated local database and local secret manager. Set AP_DEV=1, AP_SECRET and AP_FIELD_KEY for both local processes. Supply AP_PAYSTACK_TEST_KEY from the Paystack test dashboard to the web process only. Live keys are rejected. No key goes into Git, Flutter or the browser.
2. Run `python manage.py migrate`, then `python manage.py settle_mock --loop` and `python manage.py runserver 127.0.0.1:8000 --noreload` in separate terminals. Use provisioned fictional accounts.
3. Review an approved bill with a circle. Choose **Try Paystack test checkout** and open the hosted checkout. Only an opaque reference, total in kobo, NGN and a synthetic email are sent. Use only provider test instruments. Return to **Payment history** and choose **Check Paystack test**. Abandoned or failed test holds expire after 15 minutes with the worker running.
4. For local webhook fixtures, configure AP_PAYSTACK_WEBHOOK_SECRET from the test dashboard. The POST handler at `/webhooks/paystack/` requires the timestamped Paystack-Signature header. Legacy signatures are unsupported. Manual recheck also works without webhooks. Only matching verified test transactions progress to mock biller confirmation. Late test results cannot restore expired holds. Real settlement, refunds and reconciliation are unimplemented.

The automated checks use fixture responses. Merchant sandbox interoperability and NIMC NINAuth access remain unverified. See [Paystack transactions](https://paystack.com/docs/api/transaction/), [Paystack webhooks](https://paystack.com/docs/payments/webhooks/) and [identity requirements](../almajiripro/docs/API_INTEGRATION.md#4-nimc-ninauth).

## Before real money

Keep real payments disabled. Get Nigerian legal review of the payment model, licensing or licensed partner arrangements, privacy obligations and data retention. Obtain production biller authorisation. Add independently verified invoice lookup, KYC, provider settlement strictly to billers, signed and replay-safe webhooks, reconciliation, disputes, fraud operations and a reviewed incident process. Replace simulated trust, timeouts and refunds. Finish remote enrolment, account recovery, monitoring, backup restoration, dependency and independent security reviews, capacity checks and device testing. Verify the connected clients on the deployed HTTPS origin. The mobile API supports user operations. Staff dashboards use Django web sessions. The server only handles the pilot workflows listed above.

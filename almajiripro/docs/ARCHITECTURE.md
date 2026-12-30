# Architecture

## Layers

| Layer | Folder | Rule |
|---|---|---|
| UI | `lib/ui` | Widgets only. Read state with `context.watch<AppStore>()`, change it by calling store methods. No business rules here. |
| State and rules | `lib/data/store.dart` | One `AppStore` (ChangeNotifier). Every rule from the prototype lives here, so it is unit-testable without UI. |
| Channels | `lib/data/channels.dart` | WhatsApp and USSD state machines. Pure Dart, they call the store. |
| Seams | `lib/data/services.dart` | Interfaces for OTP, payments, billers, KYC, notifications, plus mocks. |
| Data | `lib/models`, `lib/data/seed.dart` | Plain classes and mock data. |

State management is `provider` with a single `ChangeNotifier`. This keeps the port close to the prototype (one central store) and easy to read. If the app grows, split `AppStore` by area (feed, payments, admin) or move to Riverpod or Bloc without touching the UI contracts.

## Persistence

`AppStore.snapshot()` writes JSON to `SharedPreferences` under the key `ap4`, debounced 400 ms after every `touch()`.
Persisted: accounts, session, settings and accessibility, bills, receipts, notifications, notification preferences, drafts, plans, referrals.
Everything else is re-seeded at launch (admin data, partners, match funds, billers). It is documented as mock and belongs on your backend.
`resetAll()` clears the key and reseeds.

## The clock

`AppStore.startClock()` runs a 1-second timer that calls `tick()`:
- advances biller confirmation (sent, processing, confirmed or unconfirmed),
- runs scheduled payments whose 24-hour cancel window has ended.
Countdown widgets use their own 1-second timers. Nothing else polls.

## Key rules (all in `store.dart`)

**Urgency and feed order**
- A bill stores a level (Emergency, Urgent, Normal). `levelOf` can only raise it using the clock: due within 48 hours is an Emergency, within 7 days is Urgent. Hospital bills default to Emergency.
- `rank`: Emergency 0, vouched 1, Urgent 2, Normal 3. `compare` then sorts by nearest deadline, then lowest funding progress.
- Only Live, unpaused, unfunded bills are in the feed.

**Posting**
- `verify(draft)` runs 5 mock checks and returns a trust score: base `92 + 4 * (tier - 1)`, minus 20 (format), 25 (biller), 25 (amount), 40 (duplicate), 30 (blacklist). Below the admin threshold (default 60) the bill is flagged and goes to review.
- `gate(draft)` returns an error or null: account status, max active bills, duplicate reference, tier limit, one active emergency per user (admin toggle).
- `createBill(draft, source)` is shared by the wizard, drafts, WhatsApp and USSD. Emergencies and channel bills are also queued for admin confirmation (`reviewPending`).

**Payments and biller confirmation**
```
pay() -> conf: sent --(2.5s)--> proc --(7s)--> conf (token)
                                   \--(neverConfirm, 20s)--> unconf -> escalated to admin
unconf -> sponsor "Request refund" or admin Retry / Refund
```
Fee is 2% plus an optional tip. A matching fund adds up to `perDonation` to the bill (also paid to the biller).

**Vouching**
`requestVouch` -> partner `vouch` (needs Active partner, under the daily cap) -> bill gets a badge and +8 trust -> `revoke` by admin removes both and lowers the partner's trust by 15 (below 40 suspends the partner).

**Notifications**
`push(text)` stores the item, checks the type switch, then shows a delayed toast unless quiet hours apply (emergencies can override).

**Offline**
`offline = offlineSim || !onlineReal`. At the verify step, offline saves a `DraftData`; `syncDrafts()` posts them when back online.

## Accessibility and languages

`main.dart` wraps the app in a `MediaQuery` override for text scale (1.0, 1.15, 1.3), bold text and reduced motion. High contrast is a theme variant. Simplified layout and low-data mode are flags the screens check. Simple Mode replaces the tabs with three big buttons.
Translations: `lib/core/i18n.dart`. Add a phrase to `_en` and to every language list at the same index. Call sites use `context.t('Phrase')`.

## Testing

`flutter test` runs `test/store_test.dart` (16 tests): formatting, feed order, deadline order, trust score, confirmation lifecycle, escalation and retry, gate rules, emergency limit, vouching and daily cap, matching, WhatsApp flow, USSD flow, referrals, offline drafts, scheduled payments, translations.

## Sponsor Circles

AppStore owns CircleBook and supplies the current active account, a checked destination from the enabled biller directory and a callback for changes to bill progress. The local PWA uses the same Dart ledger compiled by tool/circle_web.dart. Each mock client keeps its own ap4 snapshot. Neither client is an authority for the server pilot.

Available budget equals the owner's cap less confirmed and reserved totals. The demo reserves the fee and tip together with the bill amount. A failure holds nothing. Unconfirmed amounts remain reserved. A completed refund reverses bill progress once and releases the full cost. Public summaries omit identity, account, bill reference and checkout key. See test/circles_test.dart and test/circle_widget_test.dart.


## Connected user pilot

The AP_PORTAL build skips local accounts, timers and storage. AppStore.syncPilot calls PilotGateway with form-encoded data. PilotApi uses a fixed HTTPS origin, Django CSRF tokens and memory-only cookies. GET /api/v1/state/ returns a restricted view of the user's records. Login and mutations use POST. Only the Django service can approve a bill, reserve a quote or advance ledger state. The web dashboards call the same service. Staff workflows stay on the portal. Standalone demo data never crosses this boundary.

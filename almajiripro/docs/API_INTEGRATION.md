# API integration guide

The app runs on mocks. Replace them in this order. Contracts are in `lib/data/services.dart`.

## 1. Backend and auth

| Mock (store method) | Real call |
|---|---|
| `signIn`, `register`, `resetPassword` | `POST /auth/login`, `/auth/register`, `/auth/reset`. Return a session token. Hash passwords on the server. |
| `otp.send / otp.verify` | SMS or email OTP provider (for example Termii, Twilio, Africa's Talking). Never return the code to the client. |
| Seed data (`seed.dart`) | `GET /bills`, `/billers`, `/partners`, `/notifications`, `/me/receipts` |

Suggested endpoints: `POST /bills`, `PATCH /bills/{id}`, `POST /bills/{id}/report`, `POST /vouches`, `POST /payments`, `GET /payments/{id}`, `POST /drafts/sync`.

## 2. Paystack collections

The [Django sandbox](../../portal/README.md#paystack-test-checkout) can initialise and verify a Paystack test checkout for a circle on the development web app. The Flutter client reads the same payment history when connected. Native checkout initiation remains mock. Keep keys on the server. Never accept a callback or a client receipt as proof of collection.

The server uses a unique reference, adds fees and tips to the amount in naira, then requests the total in kobo. Only the bill amount belongs in a future biller settlement. No code transfers funds to a requester. Confirmation, matching funds and refunds remain simulated.

## 3. Biller lookup and confirmation (VTpass, Baxi, Flutterwave Bills, or direct APIs)

| Mock | Real |
|---|---|
| `verify()` biller and amount checks | `BillerGateway.lookup(biller, reference)` returns customer name and amount due. Compare to the posted amount. |
| `tick()` confirmation timers | Biller or aggregator **webhook** sets `conf` to `proc`, `conf` (with the token or receipt number) or `unconf`. Polling `BillerGateway.status` is the fallback. |
| 20 s timeout | A server-side job that marks a payment `unconf` after your SLA, notifies the sponsor and lists it in Admin, Payments. |

The Flutter UI already renders all four states. Only the source of `conf` changes.

## 4. NIMC NINAuth

The chosen identity service is [NIMC NINAuth](https://ninauth.nimc.gov.ng/developers-guide). The Flutter demo no longer asks for a NIN, BVN, ID number, photo or selfie. A new demo account starts at Tier 1. No device action can prove identity. NINAuth has no configured network endpoint in the pilot.

Obtain organisation approval, the assigned test environment, approved consent flow and official result-validation contract from NIMC. Only after review, bind a one-use consent request to the signed-in account on the server. Verify responses with NIMC, expire abandoned requests, reject replay and store only the minimum approved result and audit reference. Do not infer a BVN check from NINAuth. Keep authenticator login separate from identity verification. Never put identity data, share codes, provider credentials or raw results in logs or app storage.

## 5. Notifications

| Channel | Service |
|---|---|
| Push | Firebase Cloud Messaging (`firebase_messaging`) |
| SMS | A Nigerian SMS provider |
| Email | Transactional email provider |
| WhatsApp | WhatsApp Business Cloud API (templates must be approved) |

`AppStore.push()` is the single place notifications are created. Add `NotificationGateway.deliver(...)` there, honouring `NotifPrefs` (channel, type, quiet hours, emergency override).

## 6. WhatsApp bot

`WhatsAppBot` in `channels.dart` is a pure Dart state machine (`handle(text)`). For production:
1. Register a WhatsApp Business number and a webhook (Cloud API).
2. Run the same logic on your server (port the class, or call a shared service), keyed by the sender's phone number.
3. Reply with message templates for notifications and interactive buttons for quick replies.
4. Map the sender to an account by phone number and require a verified phone.
Commands: `HELP`, `POST`, `STATUS`, `EMERGENCY`, `STOP`, `START`, `LANGUAGE`, `CANCEL`.

## 7. USSD

`UssdEngine` models the menus for `*123*45#` (placeholder code). Production needs a **telecom aggregator** (for example Africa's Talking or Infobip) and a **registered shortcode**. The aggregator calls your callback URL with `sessionId`, `phoneNumber` and `text`; reply `CON ...` to continue or `END ...` to finish. Keep responses short (under about 182 characters) and enforce the session timeout server-side.

## 8. Files and uploads

Bill photos and bill proof documents are simulated. Replace with `image_picker` and an upload to object storage (signed URLs), store only the file keys on the bill.

## 9. Partners, match funds and schedules

Move these to the backend: partner verification, daily vouch caps and revocation (server-enforced), match-fund budgets (atomic decrement so two sponsors cannot overspend a fund), and scheduled payments (a server job that runs after the 24-hour cancel window and re-checks the trust threshold).

## 10. Security checklist

- TLS everywhere, certificate pinning if you can.
- Server-side validation of every rule in `gate()` and `verify()`. The client copy is for UX only.
- Rate-limit OTP, login and report endpoints. Log admin actions (the audit log is already modelled).
- Encrypt personal data at rest, restrict who can see documents, and write a data-retention policy (Nigeria Data Protection Act).
- Never show requester identity on shared cards or to sponsors.

# Feature map: prototype to Flutter

Status: **Done** = working with mock data. **Mock** = works but needs a real service. **Not built**.

| Feature | Dart location | Status |
|---|---|---|
| Rename, wordmark, tagline | `ui/widgets.dart` (Wordmark), `ui/auth.dart` | Done |
| Landing, FAQ, About, fun facts | `ui/auth.dart` LandingScreen | Done |
| Sign in (phone or email, eye), register (6 steps), forgot password | `ui/auth.dart`, `store.signIn/register/resetPassword` | Mock (OTP and KYC) |
| Emergency-first feed, urgency, countdown | `store.levelOf/rank/compare/feed`, `ui/discover.dart` | Done |
| Swipe cards with PAY and SKIP stamps | `ui/discover.dart` SwipeStack | Done |
| Pay sheet, fee, tip, receipt | `PaySheet`, `store.pay`, `ReceiptCard` | Mock (payment gateway) |
| Biller confirmation timeline, timeout, refund | `store.tick/refundRequest`, `PaymentTimeline` | Mock (biller webhook) |
| Post a Bill wizard, verification, trust score | `ui/post_bill.dart`, `store.verify/gate/createBill` | Mock (biller lookup) |
| Offline drafts and sync | `store.saveDraft/syncDrafts`, `DraftsScreen`, `OfflineBanner` | Done |
| My Impact, badges, history, emergency tab | `ui/impact.dart` | Done |
| Requester dashboard, edit, withdraw, thank-you, private link | `ui/profile.dart` MyBillCard | Done |
| Notifications center and preferences | `ui/notifications.dart`, `store.push` | Mock (delivery channels) |
| Biller directory and request form | `ui/billers.dart` | Mock (about 100 examples) |
| Referrals | `ui/share.dart` ReferralScreen, `store.applyCode/simulateFriend` | Done (badges only) |
| Impact cards, share as PNG | `ui/share.dart` ImpactCardSheet | Done |
| Accessibility, Simple Mode, read aloud, 5 languages | `ui/accessibility.dart`, `ui/shell.dart`, `core/i18n.dart`, `main.dart` | Done (translations are drafts) |
| WhatsApp bot | `data/channels.dart`, `ui/channels_ui.dart` | Simulator |
| USSD | `data/channels.dart`, `ui/channels_ui.dart` | Simulator |
| Partner vouching | `store.requestVouch/vouch/revoke`, `ui/sponsor.dart` PartnerScreen | Done |
| Sponsor preferences, matched row | `store.matchedForYou`, `SponsorPrefsSheet` | Done |
| Match funds, 2x tag, CSR report | `store._applyMatch`, `CsrScreen` | Done |
| Scheduled sponsoring | `store.nextPick/queueScheduled/runScheduled`, `ScheduledScreen` | Done |
| Admin dashboard (13 sections) | `ui/admin.dart` | Done (local state) |
| Fraud rules and audit log | `Rules`, `store.log`, `ui/admin.dart` | Done |
| Sponsor Circles | `data/store.dart`, `data/circle_book.dart`, `ui/circles.dart`, `ui/discover.dart` | Local mock |
| Loading skeletons | n/a | Not built |

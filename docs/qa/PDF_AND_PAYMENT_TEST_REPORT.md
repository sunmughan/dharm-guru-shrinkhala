# PDF and Payment Test Report

Date: 29 November 2026. Release 17, version 0.1.0+17.
Phase 11 was design only for payments. PDF generation is real code with real tests.

## PDF generation

### What exists

1. Packages: `pdf` 3.13.1 and `printing` 5.15.0 in pubspec.yaml.
2. Code: `lib/services/kundli_pdf.dart` (builds the PDF), `lib/services/kundli_report.dart` (report data), `lib/services/report_builder.dart` (report rows and config).
3. The PDF is built from the real chart values for the given birth: Lagna, planets, dasha, matching values. Unknown birth time is marked approximate in the report. Unknown place throws instead of a silent fallback chart.

### Tests, passing

`test/phase11_test.dart`, 29 tests total in the file, including:

1. Kundli report data (5 tests): real birth gives the real chart values; config rows name the real place and ayanamsa; unknown time is marked approximate; unknown place throws instead of a silent fallback; moon chart report uses the moon lagna.
2. Kundli PDF (2 tests): the embedded font build is a real PDF with 2 or more pages; the embedded font build carries the real content as text. These tests parse the generated PDF bytes. They do not just check that a file was created.
3. Payment lifecycle (3 tests): see below.

### What is NOT proven

1. No PDF was generated in the browser in Release 17. The browser flows are blocked on DF02, so no user tapped generate PDF in a browser session. UG19 stays Blocked in the round 2 user report.
2. No PDF was opened on a phone or in a desktop PDF reader in this release. The tests prove the bytes are a valid multi-page PDF with the real content as text. They do not prove rendering, fonts, or layout on a real reader.
3. No PDF was shared or printed from the app. The `printing` package share path has no test.

## Payments

### Status: DESIGN ONLY, no provider, no live payment

Payment provider is NOT decided. This is the owner order, not a gap to fill without his word. There is no Razorpay, Stripe, or other payment SDK in the app, no purchase code, no webhook endpoint, no price, no currency, no trial, no entitlement check beyond the Remote Config flag.

### What exists

1. `lib/services/payment_lifecycle.dart`: a pure Dart state machine for an order lifecycle (created, paid, refunded, with webhook handling). No provider calls anywhere.
2. `test/phase11_test.dart`, Payment lifecycle group (3 tests): the full path ends refunded after a completed order; client values can never mark an order paid; a duplicate webhook is ignored and the order is unchanged.
3. Admin SubscriptionsScreen reads the plans and payments collections and shows subscription state. No real payment ever lands in the payments collection from the app.
4. Premium gate: `PremiumService` reads Remote Config `premium_enabled`, default false. The full milan report is gated on it and says premium is not available yet. The gate works; the product behind it does not exist yet.

### What is NOT proven

1. No payment of any kind was made, in any currency, through any provider, in any environment.
2. No webhook was received. The duplicate webhook test is a unit test on the state machine, not a live webhook.
3. No refund was processed. The refund path is a state transition in the state machine.
4. No subscription was purchased, no entitlement was granted, no receipt was issued.
5. Firestore rules for `payments` are owner only (proven by static audit RULES, and by rule text reading). No live denial or allow was observed for payments, because no live Firestore operation ran in Release 17.

## Verdicts

1. PDF generation: code PASS at unit level (real PDF bytes, real content). Browser and device proof BLOCKED on DF02.
2. Payments: NOT TESTED as a product. The state machine passes its unit tests. Nothing else about payments is proven, and nothing else is claimed.

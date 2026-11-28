# Library Compatibility Report

Date: 29 November 2026. Release 17, version 0.1.0+17.
Flutter 3.50.0, Dart SDK bundled with it. Full evaluation: `docs/implementation/ASTROLOGY_LIBRARY_EVALUATION.md` (28 November 2026, baseline release 10). This report records the Release 17 dependency state and what was verified by the build and the test suite.

## Astrology engine: kept in house, no external library

Decision from the evaluation, unchanged in Release 17: the pure Dart engine in `lib/services/astro.dart` stays. It has no dependencies, no data files, no network, runs on Flutter Web without native code, works offline, and leaves the app free to sell charts commercially.

Candidates evaluated and rejected, with the reason:

1. Swiss Ephemeris: the most accurate available, about 0.001 arcseconds against JPL data. Rejected on licence: AGPL v3 forces the whole app open source on network use, and the Professional Licence is a one time CHF 700 contract. No Dart port runs on Flutter Web without native code.
2. Astronomy Engine (Don Cross): MIT licence, 1 arcminute accuracy. Rejected: no Dart port.
3. Skyfield (Brandon Rhodes): MIT licence, JPL files NASA public domain, 0.005 arcsecond accuracy. Rejected: Python only, 17 to 33 MB of data files, cannot run on Flutter Web.
4. VedAstro: MIT wrapper over an AGPL core. Rejected: taking the MIT wrapper does not cure the AGPL obligation, and it needs an API or Python.

The engine is validated against two independent ephemerides, not against a library: Skyfield DE421 (12 reference cases) and JPL Horizons DE441 (canonical sidereal table). Full detail in `docs/qa/ASTROLOGY_REFERENCE_VALIDATION.md`. Engine precision: every planet within 0.21 degrees of JPL Horizons DE441 for the canonical birth; tolerances in tests are Sun 0.5, Moon 1.0, planets 2.0 degrees.

## pubspec dependencies, Release 17

Verified by `flutter pub get` plus the full test suite and both web builds passing.

| Package | Version | Use | Licence note |
| firebase_core | 3.8.0 | Firebase init | Firebase, commercial use allowed |
| firebase_auth | 5.3.1 | Email, Google, phone sign in | Firebase |
| cloud_firestore | 5.4.4 | All Firestore reads and writes | Firebase |
| firebase_messaging | 15.1.3 | FCM token and foreground receive | Firebase |
| firebase_remote_config | 5.1.5 | premium_enabled, live_consult_enabled | Firebase |
| firebase_analytics | 11.3.3 | Analytics instance, no event taxonomy | Firebase |
| google_sign_in | 6.2.1 | Google sign in | Google |
| shared_preferences | 2.5.0 | Onboarding flag, local state | Flutter team |
| url_launcher | 6.3.1 | Dial astrologer phone | Flutter team |
| pdf | 3.13.1 | Kundli PDF generation | Apache 2.0 |
| printing | 5.15.0 | PDF preview and share | Apache 2.0 |
| material_ui | 1.11.1 | UI components | Check pub.dev listing before commercial reliance |
| cupertino_icons | 1.0.8 | iOS style icons | MIT |

Dev dependencies: flutter_test, flutter_lints 4.0.0, fake_cloud_firestore 3.1.0 (tests only, never shipped).

## What is NOT in the app

1. No Crashlytics, by decision. `FIREBASE-SETUP.md` section 8 records removal in release 6. CI fails the build if any Crashlytics class is present.
2. No firebase_storage dependency. No Storage code exists. The Storage rules file is a draft.
3. No firebase_app_check dependency. App Check is not configured.
4. No cloud_functions dependency. No Functions exist, by owner order.
5. No astrology library dependency. The engine is pure Dart.
6. No payment SDK. No Razorpay, Stripe, or other payment package. The payment lifecycle is a pure Dart state machine with no provider.

## Compatibility evidence

1. `flutter pub get` resolves clean on Flutter 3.50.0.
2. `flutter analyze` clean, no issues.
3. `flutter test`: 410 tests pass, 0 fail. Includes the Firebase service tests on fake_cloud_firestore, the PDF build tests (a real PDF with 2 or more pages carrying the real content as text), and the payment lifecycle state machine tests.
4. Both web builds compile: user `main.dart.js` 4,496,027 bytes, admin 3,266,143 bytes. Both render in headless Chromium, 0 pageerrors.
5. CI builds Android APKs (user and admin flavors) and iOS on the same dependency set.

## Licence verification results

1. The shipped astrology engine carries no third party licence obligation. It is original code in this repo.
2. The PDF packages (pdf, printing) are Apache 2.0. No attribution change was needed in the app.
3. Swiss Ephemeris was NOT adopted, so no AGPL obligation and no CHF 700 licence applies.
4. Skyfield and JPL DE421/DE441 were used only as offline validation references. Their data is NASA public domain. No JPL data file ships in the app.
5. `material_ui` 1.11.1: the pub.dev listing should be re-checked before any commercial claim is made about it. It is a UI kit, not a calculation dependency. No licence issue was found in the build, but no licence text was read for this report.

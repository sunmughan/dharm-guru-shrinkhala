# Test Suite Summary, Release 17

Date: 29 November 2026. Flutter 3.50.0. 41 test files under `test/`.
Command: `flutter test`, run from the repo root.
Result: 410 passed, 0 failed. Wall time 1 minute 41 seconds.
Command: `flutter analyze`. Result: clean, no issues.
Gate tools: crapper exit 0, dryer exit 0 (no duplicate candidates), mutator scan exit 0.

## New tests in Release 17

1. `test/firestore_retry_test.dart`: RET-10 transient predicate (retries only unavailable, deadline-exceeded, aborted, internal, resource-exhausted), RET-11 never retries permission-denied, not-found or invalid-argument, RET-12 flaky read retried once then succeeds, RET-13 denied write fails on the first attempt.
2. `test/phase9_admin_test.dart`: "Security audit loads audit entries 25 at a time" (30 seeded entries, 25 on the first page, Load more shows all 30, button disappears). This test failed once during the release because the Load more button sits below the viewport fold and `tester.tap` on an off-screen widget silently does nothing; fixed with `ensureVisible` before the tap. See `docs/qa/REGRESSION_REPORT.md`.

## Changed test in Release 17

1. `test/input_validation_test.dart` VAL-03: password minimum 8 to 6, matching the Release 17 rule change (Firebase Auth minimum). Rejects 5 characters, accepts 6.

## Calculation subset, timed

Command: `flutter test test/reference_validation_test.dart test/astro_test.dart test/divisional_test.dart`.
Result: 48 passed, 0 failed, 23.8 seconds wall, about 3 seconds of in-test time.

## Rules static audit

`test/security_rules_test.dart` RULES-01 to RULES-08 pass inside the suite. This is a static audit of the rules text, not an emulator run. Emulator rules tests T01 to T12 are BLOCKED; see `docs/qa/FIREBASE_SECURITY_REPORT.md`.

## What the suite does NOT prove

1. No live Firebase operation. All Firestore tests run on fake_cloud_firestore.
2. No live Auth sign in. No live Google sign in, no live phone OTP.
3. No browser flow. Browser proof lives in the two browser test reports, not in this suite.
4. No device test. No APK was installed on a phone in this release.

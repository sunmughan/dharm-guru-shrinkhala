# Firebase Integration Report

Date: 29 November 2026. Release 17, version 0.1.0+17.
Project: dharm-guru-shrinkhala, project number 987289079284, Firestore asia-south1.
Web Firebase config: placeholders in `lib/firebase_options.dart`. Android and iOS values are real.

## Status

PARTIAL. Integration is proven on fake Firestore and in the unit suite. No live Firebase operation was verified in Release 17, because the Firebase CLI is not logged in, the web config is placeholders, and the sandbox cannot reach Google APIs. Nothing in this report claims a live round trip.

## What is proven

### Automated tests, passing

Full suite 410 tests, 0 failing, wall time 1 minute 41 seconds. Firebase related files:

1. `test/firestore_flow_test.dart` (3 cases): profile save and read through FirestoreService on fake Firestore.
2. `test/firestore_retry_test.dart` (RET-10 to RET-13, new in Release 17): the transient error predicate retries only unavailable, deadline-exceeded, aborted, internal and resource-exhausted; it never retries permission-denied, not-found or invalid-argument; a flaky read retried once succeeds; a denied write fails on the first attempt without a retry.
3. `test/pagination_test.dart` (PAGE-01 to PAGE-04): getDocsPaged returns pages newest first, walks every document once, handles a limit larger than the collection and an empty collection.
4. `test/phase9_admin_test.dart` (24 cases): admin screens on fake Firestore, including the new paging widget test, 30 seeded audit entries, 25 on the first page, Load more shows all 30, button disappears.
5. `test/security_rules_test.dart` (RULES-01 to RULES-08): static audit of the shipped rules text, passing.
6. `test/chat_test.dart`, `test/admin_proof_test.dart`, `test/astrologer_workspace_test.dart`: chat, admin and astrologer flows on fake Firestore.
7. `test/widget_test.dart`: auth screen, onboarding, splash, sign in gate.

### Code wiring, Release 17

1. `FirestoreService` wraps 10 one-shot methods in a retry helper with the transient-only predicate: logAudit, isAdmin, ensureAdminDoc, getUserProfile, getDocsPaged, getDoc, addDoc, saveDoc, deleteDoc, saveUserProfile. `isAdminUser` is deliberately unwrapped because its Firestore work goes through `isAdmin`, which retries. Streams (`watchDocs`) are not retried.
2. `SecurityAuditScreen` audit logs moved from the `watchDocs` stream to `getDocsPaged`, 25 per page, Load more button, search covers loaded entries only with an on-screen note.
3. `InputValidation` wired into `lib/screens/auth_screen.dart` (validateEmail and validatePassword delegate to it). Admin screens import the same validators. Password minimum 6, matching Firebase Auth. Proven live in the browser in round 2.
4. Firestore indexes: `firebase/firestore.indexes.json` with 6 indexes, wired in `firebase.json`.
5. Storage rules draft: `firebase/storage.rules`, default deny.

## What is NOT proven

1. No live Firestore read or write. The web app attempts Firestore Listen on boot and fails against PROJECT_ID_PLACEHOLDER (observed in the round 2 admin browser log). No live document was created, read, updated or deleted in Release 17.
2. Indexes are repo only, NOT deployed. Any query needing one fails at runtime with a missing-index error until the owner deploys them. Deploy needs the owner Firebase login: `firebase projects:list` reports "Failed to authenticate, have you run firebase login?"
3. Storage rules are NOT published. Same login blocker.
4. Firestore rules are NOT republished in Release 17. The repo file matches the console version verified 28 Nov 2026 00:06 IST. No rule change was made, so no republish was needed.
5. Auth: no live sign in, no live Google sign in, no live phone OTP. The browser probe sign in reaches the Auth endpoint and fails at the network (placeholder key plus sandbox tunnel block). The app handles it with "No internet connection. Check your connection and try again."
6. Remote Config: no live fetch in Release 17. The console value premium_enabled false was verified 28 Nov 2026 00:06 IST, before this release.
7. Messaging: token fetched, never stored. No push addressed to a user, no delivery proof.
8. Emulator rules tests T01 to T12: BLOCKED. The emulator starts and serves on 8080, but the `:securityRules` PUT returns 503 "io exception" or times out, and the Firestore REST path stops responding while the hub stays up. Full evidence in `docs/qa/FIREBASE_SECURITY_REPORT.md`.
9. App Check: not configured. No code, no console state.

## Console state, carried from 28 Nov 2026 00:06 IST

These are the last live console facts, recorded in `docs/implementation/FEATURE_INVENTORY.md`. None was re-verified in Release 17.

1. Firestore rules published from the repo file, live version matches.
2. Owner record for the old default admin account, role owner, existed in the admins collection; delete it per FIREBASE-SETUP.md section 11.
3. Rules Playground: owner write allowed, non-owner write denied.
4. Remote Config premium_enabled false is the live value.
5. Admin iOS app registered (bundle com.codeair.dharmgurushrinkhala.admin).

## What the owner must do

1. Log in to the Firebase CLI (or the console) and deploy the 6 indexes from `firebase/firestore.indexes.json`.
2. Publish `firebase/storage.rules` when Storage is wanted. It is a draft today.
3. Register a web app in the Firebase console for the project and replace the placeholders in `lib/firebase_options.dart` with the real values. Do not invent values.
4. Decide P0-1 (any signed-in user can create their own admins document as owner) and the admin seed removal, then republish the rules.

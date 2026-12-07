# Firebase Security Report

Date: 29 November 2026. Release 17, version 0.1.0+17.
Project: dharm-guru-shrinkhala (project number 987289079284, Firestore asia-south1).
Rules files: `firebase/firestore.rules` (171 lines), `firebase/storage.rules` (draft, not published).
Rules tests: `firebase/firestore.rules.test.mjs` (T01 to T12), `test/security_rules_test.dart` (RULES-01 to RULES-08).
Full Phase 1 analysis: `docs/implementation/FIREBASE_SECURITY.md`.

## What is proven

### Static audit, passing

`test/security_rules_test.dart` runs in the Flutter suite and passes (part of the 410 tests, 0 failing). RULES-01 to RULES-08 assert on the shipped rules text:

1. RULES-01: no open allow anywhere in the Firestore rules. No `allow read, write: if true`, no `allow read: if true`, no `allow write: if true`.
2. RULES-02: a user reads and writes only their own profile. The rules carry `match /users/{uid}` and `request.auth.uid == uid`.
3. RULES-03: published content writes need the owner role. The rules carry `allow write: if isOwner()` and `data.role == 'owner'`.
4. RULES-04 to RULES-08: chats are participant or owner only, payments and moderation are owner only, horoscopes read is signed-in only, Storage rules have no open allow and default deny.

The CI rules-gate job runs the same audit as grep checks on every push, plus a file existence check for firestore.rules, storage.rules and firestore.indexes.json.

### Rules text, read 29 November 2026

- `match /users/{uid}`: read and write only when `request.auth.uid == uid`, or the caller is owner.
- `match /admins/{uid}`: read when self or owner. Update and delete when owner only. Create: see P0-1 below.
- `match /horoscopes/{id}`: read signed in, write owner only.
- `match /panchang/{id}`, `/chats/{id}` (participants or owner), `/payments/{id}` (owner only), `/moderation/{id}` (owner only).
- Storage rules: default deny, owner writes, users write only their own paths, images only, under 5 MB. Draft only, not published.

## P0-1: privilege escalation, CONFIRMED by code reading, NOT fixed

Rule `firebase/firestore.rules` line 41:

`allow create: if request.auth != null && request.auth.uid == uid;`

Any signed-in user can create their own `admins/{uid}` document with any role, including `owner`. The app compounds it: `ensureAdminDoc` writes role owner for any Google account that signs in through the admin app (baseline item 2.9c). The live owner record for the old default admin account already existed in the console, so the escalation path was: any Google account, sign in to the admin app, get an owner document, get full owner access.

The emulator test T05 asserts exactly this denial and is written to FAIL against the shipped rules. The test file header says so, and the rule text proves it. This is a real P0.

Why it is not fixed in Release 17: the fix (create only when isOwner) breaks the admin seed bootstrap on a fresh install, because the seed creates the Auth account and then writes the admins document as that new non-owner user. The seed exists by the owner own Round 4 order, and the master order says the seed goes only after secure owner provisioning is proven working, with the decision going to the parent. Changing the rule unilaterally would break first launch admin setup. The fix needs the owner decision, recorded here and in the final summary. Do not ship a "fixed" claim for this item.

## Emulator rules tests: BLOCKED, exact evidence

The emulator tests T01 to T12 were attempted on 29 November 2026 and could NOT run. Exact sequence:

1. Firebase CLI 15.37.0 at `~/workspace/tools/firebase-tools`, Java 21 (Temurin 21.0.13) on PATH. The test file header says "This VM has no Java"; that is outdated, Java 21 is present.
2. `@firebase/rules-unit-testing` 6.0.0 and `firebase` 11.9.1 installed from the npm registry into `/tmp/dg-rules-test` (86 packages, install succeeded). The repo `firebase/` directory has no package.json, so the packages live outside the repo and the test file plus the rules file were copied there byte identical (sha256 3cab9192fad2751f72ba2f774f65770d038742ed3d136358557c3485c50d6ab4 for both copies).
3. Firestore emulator v1.22.0 jar downloaded and started on 127.0.0.1:8080, hub on 4400, project demo-dharm-guru-test. Root endpoint returns 200, hub returns 200.
4. First failure mode: with the sandbox proxy vars set, `initializeTestEnvironment` hangs. The node test run was killed by a 240 second timeout with "Promise resolution is still pending".
5. Second failure mode: with proxy vars unset and NO_PROXY set, `initializeTestEnvironment` fails at `loadFirestoreRules` with `{"code":503,"message":"io exception","status":"UNAVAILABLE"}`. A direct curl PUT to `/emulator/v1/projects/demo-dharm-guru-test:securityRules` returns the same 503. The emulator debug log records "Exception when handling request: UNAVAILABLE: io exception" with no further detail.
6. Third failure mode: after restarting the emulator without the `--rules` flag, the same PUT times out at 30 seconds, and the Firestore REST path then returns 000 even at a 60 second timeout, while `/` and the hub still return 200. The emulator process stays alive but stops serving Firestore API calls.

Result: 0 of 9 runnable emulator tests executed. T01 to T09 are BLOCKED, not failed and not passed. T10 to T12 are skipped in the file itself (suspended user rule not written, Storage rules draft only, no Functions exist). The emulator run is recorded as blocked, with the jar and the packages kept on disk for a retry on a machine where the emulator serves normally.

What this means: the only live allow/deny proof in this release is the static audit plus the rule text reading. No emulator denial was observed. The console verification from 28 Nov 2026 00:06 IST (rules published from this exact file, Rules Playground owner write allowed and non-owner write denied) still stands as the only live rules evidence, and it predates Release 17.

## What is NOT deployed

1. Firestore indexes: `firebase/firestore.indexes.json` has 6 indexes, wired in `firebase.json`. Repo only. `firebase deploy` needs a logged-in Firebase CLI; the CLI reports "Failed to authenticate, have you run firebase login?" Owner console action required.
2. Storage rules: draft file only, never published. Same login blocker.
3. Firestore rules: the repo file matches the console version verified 28 Nov 2026 00:06 IST. No rule change was made in Release 17, so no republish was needed. If P0-1 is fixed later, the rules must be republished and the console version re-verified.

## Storage

No app code uploads to Storage. The rules file proposes paths for profile images and horoscope images that no UI uses yet. No Storage test was run. UG30 stays Not Tested.

## App Check

Not configured. No dependency, no code, no console enforcement state. The master order acceptance item "App Check is configured and tested" is NOT met. This is an owner console step plus code wiring, not a Release 17 change.

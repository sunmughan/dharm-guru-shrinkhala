# Dharm Guru Shrinkhala Phase 12 Completion Report

Date: 29 November 2026.
Branch: `phase12-main`, merged to `main` as Release 16, version 0.1.0+16.
Baseline: Release 15, HEAD `b6abdc1`, 355 tests, `flutter analyze` clean.
Source reviewed: `origin/phase1218-ci` (38 files, based on release 10 HEAD
`eb0c471`), adapted onto main instead of merged blind. A blind merge would
have overwritten the Phase 16 QA reports with release 10 versions, replaced
the Phase 1 Storage rules draft with the older branch version, and reformatted
`lib/services/astro.dart` wholesale. None of that was taken.

## 1. What Phase 12 is

From the branch summary (`docs/FINAL_IMPLEMENTATION_SUMMARY.md` on
`origin/phase1218-ci`, section 2): validation, retry, redacted logging,
calculation caching, Firestore pagination, Firestore indexes, Storage rules.
That is the only definition of Phase 12 found in the repo. Phases 13, 14 and
15 have no definition in any source this agent could read: not in the repo,
not on any branch, not in memory. They are NOT claimed here. The parent must
supply their definitions before they can be built.

## 2. What landed on main

| Item | Files | Status |
| --- | --- | --- |
| Redacted logging | `lib/core/app_logger.dart` (new, verbatim from branch) | Done. Emails and digit runs of 6+ are replaced before any log line is written. Wired into the error logs in `lib/services/admin_seed_service.dart` (3 sites), `lib/services/firebase_service.dart` (`_runOptional`), `lib/services/notification_service.dart` (2 sites). |
| Input validation | `lib/core/input_validation.dart` (new, verbatim from branch) | Done as a helper. NOT wired into the auth screen: the screen validates email with its own message and a 6 character password minimum (Firebase minimum), while this helper requires 8 characters and different wording. Swapping would change behaviour, so wiring waits for a product decision. |
| Retry and memo cache | `lib/core/performance.dart` (new, verbatim from branch): `BackoffRetry`, `MemoCache`, `measureSync`, `measure` | Done as helpers. `BackoffRetry` is not wired into any Firestore call: the default predicate retries permission errors too, which would delay a real denial three times. Wiring it needs a per call predicate decision. |
| Calculation caching | `lib/services/astro.dart`: `KundliCalculator` and `PanchangCalculator` memo caches with `clearCache()` | Done. Cache keys carry date, time, place text, coordinates and the time known flag, never a name. The branch key had no coordinates; main's `calculate` takes latitude and longitude since release 15, so they are in the key. Panchang key also carries coordinates, the branch key carried the place name only. |
| Firestore pagination | `lib/services/firestore_service.dart`: `getDocsPaged`, value cursor on `createdAt` | Done, with the branch `shortcut:` caveat kept in the doc comment: documents without `createdAt` are never returned, and two documents sharing one `createdAt` value can be skipped at a page boundary. No admin screen uses it yet: the screens use `watchDocs` streams, and converting a StreamBuilder list to paging is a per screen change, not a Phase 12 change. |
| Model serialisation | `lib/models/kundli.dart`, `lib/models/panchang.dart`, `lib/models/remedies.dart`: `toJson` and `fromJson` | Done. `PlanetDetail` carries `longitude` (required since the divisional work) and `BirthDetails` carries `latitude` and `longitude` (release 15); both round trip. The branch `UserProfile` serialisation was dropped: that model no longer exists on main. |
| Firestore indexes | `firebase/firestore.indexes.json` (new, verbatim from branch), `firebase.json` now points at it | Done. Six indexes: horoscopes status plus date, notifications userId plus createdAt, chats participantIds plus createdAt, messages createdAt, payments uid plus createdAt, panchang date. |
| Storage rules | Kept main's Phase 1 draft | Already on main (`firebase/storage.rules`, Phase 1). The branch version was older and weaker (no image type or size check); it was not taken. |
| CI format gate | `.github/workflows/flutter-analyze.yml`: new `format` job | Done, scoped to the Phase 12 new files only. Pre-existing formatting debt in `lib/services/astro.dart` and the rest of lib is not gated. |
| CI rules gate | `.github/workflows/flutter-analyze.yml`: new `rules-gate` job | Done: no open allow in either rules file, both Firebase JSON configs parse, all three rules files exist. Static audit only, not an emulator run. |
| Tests | 8 new files, 51 new cases | Done. See section 3. |

## 3. Tests

New cases, counted from the test files:

| File | Cases | IDs |
| --- | --- | --- |
| `test/app_logger_test.dart` | 4 | LOG-01 to LOG-04 |
| `test/input_validation_test.dart` | 9 | VAL-01 to VAL-09 |
| `test/model_serialization_test.dart` | 6 | SER-01 to SER-06 (renumbered: branch SER-05 UserProfile dropped, branch SER-06 Remedy is now SER-05, branch SER-07 is now SER-06) |
| `test/negative_admin_test.dart` | 5 | NEG-01 to NEG-05 |
| `test/pagination_test.dart` | 4 | PAGE-01 to PAGE-04 |
| `test/performance_cache_test.dart` | 5 | PERF-01 to PERF-05 |
| `test/retry_test.dart` | 9 | RET-01 to RET-05, CACHE-01 to CACHE-04 |
| `test/security_rules_test.dart` | 8 | RULES-01 to RULES-08 |
| Total new | 50 | |

Confirmed total after merge: 355 + 50 = 405, verified in the main CI
run log ("405 tests passed", run `46185337648`).

## 4. Deliberately NOT taken from origin/phase1218-ci

* `docs/qa/*` reports (14 files): main's Phase 16 reports are newer. The
  branch versions are release 10 based and claim NOT_TESTED for work Phase
  16 has since run. Overwriting them would destroy newer QA evidence.
* `docs/FINAL_IMPLEMENTATION_SUMMARY.md`: branch only, release 10 based,
  says Cloud Functions are the next step. The user has since ordered NO
  Cloud Functions and no Blaze upgrade, so its sections 12 to 16 are stale.
  No final summary is written here; Phase 24 owns it when all phases land.
* The branch CI `cloud-functions` job: fails loudly until `functions/`
  exists. Cloud Functions are forbidden by the user order of 28 Nov 2026
  11:33 IST, so the job was not added. No release gate depends on it.
* The branch CI `browser-smoke` job: needs a working web build against
  real Firebase config. Web Firebase options are still placeholders and
  Phase 16 records the web config as blocked (DF02). The job was not added.
* The branch `lib/services/astro.dart` reformat (about 290 lines, mostly
  `dart format` reflow): not taken. Only the cache changes were applied,
  so the diff stays reviewable.
* The branch `lib/services/firestore_service.dart` reformat: same, only
  `getDocsPaged` was applied.

## 5. What is NOT proven

* No live device check: no phone install, no live Firestore round trip,
  no live push delivery. All proof is CI (`flutter analyze`, `flutter
  test`, APK and iOS builds) plus the static rules audit.
* `getDocsPaged` is proven against `fake_cloud_firestore` only. A real
  Firestore page walk is unproven until an admin list uses it live.
* The six indexes are defined in the repo only. They are NOT deployed:
  deploying indexes needs a Firebase console or CLI deploy step, which
  this agent did not run. Until deployed, a query that needs one fails
  at runtime with a missing index error.
* Storage rules are NOT published. The file is a draft; the console state
  is unchanged by this phase.
* `NEG-03` pins a known P1 defect on purpose: the seeded admin email
  still passes `isAdminUser` with no admins document. The seed stays
  until secure owner provisioning is proven working, per the parent
  decision. The test makes removal a visible deliberate change.
* Phases 13, 14 and 15: undefined in every source available. Not built,
  not claimed.

## 6. Remaining work

1. Parent to supply Phase 13, 14 and 15 definitions from the master order.
2. Deploy `firestore.indexes.json` to the Firebase console and confirm
   each index builds.
3. Publish the Storage rules once a Storage bucket exists in the console.
4. Wire `getDocsPaged` into one admin list (users or audit logs first)
   and prove a real page walk.
5. Decide the `InputValidation` password minimum (8) against the auth
   screen (6) and wire the validators, or drop the helper password rule.
6. Decide per call `BackoffRetry` predicates before wiring retry into
   any Firestore call.
7. Emulator rules tests stay blocked: no emulator job in this CI.
8. Live device proof stays owed by the user on his phone.

## 7. Verification evidence

Verified firsthand with `gh` on 29 November 2026. Full record in
`docs/qa/PHASE12_RUN_LOG.md`.

* Main HEAD `6b0326264c338b336700ed94b06a81d5a76063c9`, merge of PR #7.
* Main CI run `46185337648`: conclusion success, all 6 jobs success
  (analyze, format, rules-gate, build-web, build-apk, build-ios).
* `flutter analyze`: "No issues found! (ran in 8.7s)" on the main run.
* Test count: 405 passed on the main run (355 baseline + 50 new).
* APK fingerprints, from the main run build-apk log: user APK and admin
  APK both subject C=IN, O=Codeair Software Solutions, CN=Dharm Guru
  Shrinkhala, SHA-1 D9:1A:02:84:0D:FE:F5:82:D3:3E:3E:9C:21:5A:77:D2:73:D7:89:A3.
  Firebase dex check passed for both APKs.
* No APK was uploaded or shared anywhere in this phase.

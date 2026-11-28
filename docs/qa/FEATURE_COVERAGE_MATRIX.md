# Feature Coverage Matrix

Date: 29 November 2026. Release 17, version 0.1.0+17.
Source inventory: `docs/implementation/FEATURE_INVENTORY.md` (baseline release 10, 19 user, 9 admin, 11 platform entries).
Status words: WORKING, PARTIALLY IMPLEMENTED, BLOCKED, MISSING, NOT APPLICABLE (owner order).
Browser test IDs: UG01 to UG30 (user), ADM001 to ADM029 (admin). "Blocked" in the browser column means the browser flow cannot run past the sign in gate (DF02), not that the code is missing.

## 1. User app features

| ID | Feature | Implementation files | Backend integration | Automated tests | Browser test IDs | Final status |
| 1.1 | Splash screen | lib/screens/screens.dart SplashScreen | None | test/widget_test.dart | UG01 | WORKING |
| 1.2 | Onboarding | lib/screens/screens.dart OnboardingScreen, SharedPreferences onboarding_seen | Local only | test/widget_test.dart | UG01 | WORKING, browser proven round 2 |
| 1.3 | Auth gate and sign in | lib/core/navigation/app_shell.dart, lib/screens/auth_screen.dart, lib/services/auth_service.dart, lib/services/input_validation.dart | Firebase Auth (email, Google, phone code present) | test/widget_test.dart, test/google_signin_error_test.dart, test/input_validation_test.dart | UG03, UG04, UG05, UG24 | WORKING in code, browser gate proven, sign in BLOCKED on DF02 |
| 1.4 | Home | lib/screens/screens.dart HomeScreen | Firestore horoscopes (published only) | test/widget_test.dart, test/proof_test.dart | UG02, UG15 | WORKING in code, browser BLOCKED on DF02 |
| 1.5 | Kundli input form | lib/screens/screens.dart KundliInputScreen, lib/services/astro.dart kIndianCities (80 towns incl Jirapur plus 24 MP/CG towns) | Local, place autocomplete needs GOOGLE_PLACES_API_KEY secret | test/astro_test.dart, test/proof_test.dart | UG06, UG07 | WORKING in code, browser BLOCKED on DF02 |
| 1.6 | Kundli chart | lib/screens/screens.dart KundliChartScreen, lib/widgets/kundli_chart.dart, lib/widgets/planet_details.dart | Local engine | test/astro_test.dart, test/proof_test.dart, test/widget_test.dart, test/reference_validation_test.dart | UG08, UG09 | WORKING |
| 1.7 | Planet details | lib/widgets/planet_details.dart, lib/screens/screens.dart PlanetDetailsScreen | Local engine | test/astro_test.dart, test/proof_test.dart | UG08, UG09 | WORKING |
| 1.8 | Daily horoscope | lib/screens/screens.dart HoroscopeScreen | Firestore horoscopes, published only, drafts never shown | test/widget_test.dart, test/proof_test.dart | UG15 | WORKING in code, browser BLOCKED on DF02 |
| 1.9 | Panchang | lib/screens/screens.dart PanchangScreen, lib/services/astro.dart PanchangCalculator | Local engine plus published panchang docs | test/astro_test.dart, test/proof_test.dart, test/reference_validation_test.dart, test/panchang_extra_test.dart | UG13, UG14 | WORKING |
| 1.10 | Kundli matching | lib/screens/screens.dart MatchingScreen, lib/services/matching.dart | Local engine | test/matching_test.dart, test/proof_test.dart | UG16 | WORKING in code, browser BLOCKED on DF02. Yoni refinement deferred. Full report premium gated. |
| 1.11 | Remedies | lib/screens/screens.dart RemediesScreen, lib/services/remedies_engine.dart | Local engine | test/remedies_test.dart, test/proof_test.dart | UG18 | WORKING |
| 1.12 | Profile | lib/screens/profile_form_screen.dart, lib/services/user_profile.dart | Firestore users (own document only) | test/widget_test.dart, test/proof_test.dart, test/firestore_flow_test.dart | UG06, UG23 | WORKING in code, browser BLOCKED on DF02 |
| 1.13 | Live consult chat | lib/screens/screens.dart ConsultScreen, ChatScreen, lib/services/chat_service.dart | Firestore chats, one thread per user, TEXT ONLY | test/chat_test.dart, test/firestore_flow_test.dart, test/admin_proof_test.dart, test/astrologer_workspace_test.dart | UG22 | WORKING in code, browser BLOCKED on DF02. Astrologer Hans Ojha has no sign in yet, admin answers. |
| 1.14 | Live consult call | lib/screens/screens.dart ConsultScreen _callAstrologer, url_launcher dial | None, dials saved phone only | test/astrologer_workspace_test.dart | UG22 | PARTIALLY IMPLEMENTED. No in app voice or video call, no scheduling, no billing, no history. |
| 1.15 | Premium upgrade | lib/services/premium_service.dart, MatchingScreen gate | Remote Config premium_enabled, default false | test/premium_test.dart | UG20 | PARTIALLY IMPLEMENTED. Gate works, no pricing, no provider, no purchase. |
| 1.16 | Notifications, user side | lib/core/navigation/app_shell.dart permission dialog, lib/services/notification_schedule.dart, lib/services/firebase_service.dart, lib/services/notification_service.dart | FCM token fetched, never stored | test/notification_schedule_test.dart | UG21 | PARTIALLY IMPLEMENTED. No token storage, no delivery proof. |
| 1.17 | Library | lib/screens/screens.dart LibraryScreen, lib/services/library_content.dart | Local engine (festival days, dasha timeline) | test/library_test.dart, test/proof_test.dart | UG02 | WORKING |
| 1.18 | Divisional charts (16 varga) | lib/services/divisional.dart, lib/services/calculation.dart, lib/models/kundli.dart, lib/screens/screens.dart | Local engine | test/divisional_test.dart, test/phase8_test.dart | UG10, UG11 | WORKING in code (was MISSING at baseline). Browser BLOCKED on DF02. No independent divisional ephemeris table. |
| 1.19 | Hindi copy | None | None | None | None | MISSING, NOT APPLICABLE by owner order. Hindi copy was never ordered. |

## 2. Admin app features

| ID | Feature | Implementation files | Backend integration | Automated tests | Browser test IDs | Final status |
| 2.1 | Admin dashboard | lib/screens/admin_screens.dart AdminDashboardScreen | Firestore counts, feature flags | test/admin_proof_test.dart, test/admin_gate_test.dart | ADM011 | WORKING in code, browser BLOCKED on DF02 |
| 2.2 | Manage astrologers | lib/screens/admin_screens.dart AstrologersScreen, lib/services/astrologer_service.dart | Firestore astrologers, hans-ojha record | test/admin_proof_test.dart, test/admin_gate_test.dart, test/astrologer_workspace_test.dart | ADM014 | WORKING in code, browser BLOCKED on DF02. Only his name settled, no photo, bio, languages, experience, rate, sign in. |
| 2.3 | Publish daily horoscope | lib/screens/admin_screens.dart DailyContentScreen, _HoroscopeGrid, _PanchangForm | Firestore horoscopes and panchang, draft vs publish | test/admin_proof_test.dart | ADM019, ADM018 | WORKING in code, browser BLOCKED on DF02 |
| 2.4 | Subscriptions and payments | lib/screens/admin_screens.dart SubscriptionsScreen | Firestore plans and payments (read only, no live data) | test/admin_proof_test.dart | ADM020, ADM021 | PARTIALLY IMPLEMENTED. No provider, no purchase, no webhook, no price. |
| 2.5 | Analytics and revenue | lib/screens/admin_screens.dart AnalyticsScreen | Firestore data, not Analytics events | test/admin_proof_test.dart | ADM025 | PARTIALLY IMPLEMENTED. Revenue depends on payments data that does not exist. |
| 2.6 | Push notifications, admin side | lib/screens/admin_screens.dart NotificationsScreenAdmin, lib/services/notification_schedule.dart | None, compose only | test/notification_schedule_test.dart | ADM023 | PARTIALLY IMPLEMENTED. No send call anywhere. |
| 2.7 | Content moderation | lib/screens/admin_screens.dart ModerationScreen | Firestore moderation, owner only | test/admin_proof_test.dart | ADM019 | WORKING in code, browser BLOCKED on DF02 |
| 2.8 | Admin account screen | lib/screens/admin_screens.dart AdminAccountScreen | Firebase Auth | test/admin_proof_test.dart, test/admin_gate_test.dart | ADM029 | WORKING in code, browser BLOCKED on DF02 |
| 2.9 | Admin gate and admin seed | lib/screens/admin_screens.dart DharmGuruAdminApp, lib/services/firestore_service.dart isAdmin/isAdminUser, lib/services/admin_seed_service.dart | Firestore admins, Firebase Auth | test/admin_gate_test.dart | ADM001 to ADM010, ADM027, ADM028 | WORKING with P0-1 open: any signed-in user can create their own admins document as owner (rules line 41). Seed admin@gmail.com / admin123 stays until secure owner provisioning is proven. |

## 2b. Admin Phase 9 screens (not in the baseline inventory, added in Phase 9)

| Feature | Implementation files | Backend integration | Automated tests | Browser test IDs | Final status |
| Users management | lib/screens/admin_phase9_screens.dart UsersScreen | Firestore users | test/phase9_admin_test.dart | ADM012 | WORKING in code, browser BLOCKED on DF02 |
| Admin team management | lib/screens/admin_phase9_screens.dart AdminTeamScreen | Firestore admins | test/phase9_admin_test.dart | ADM013 | WORKING in code, browser BLOCKED on DF02 |
| Astrology library | lib/screens/admin_phase9_screens.dart AdminLibraryScreen | Firestore library | test/phase9_admin_test.dart | ADM016 | WORKING in code, browser BLOCKED on DF02 |
| Calculation settings | lib/screens/admin_phase9_screens.dart CalcConfigScreen | Firestore config | test/phase9_admin_test.dart | ADM017 | WORKING in code, browser BLOCKED on DF02 |
| Content manager | lib/screens/admin_phase9_screens.dart ContentManagerScreen | Firestore content | test/phase9_admin_test.dart | ADM019 | WORKING in code, browser BLOCKED on DF02 |
| Consultations | lib/screens/admin_phase9_screens.dart ConsultationsScreen | Firestore chats | test/phase9_admin_test.dart | ADM022 | WORKING in code, browser BLOCKED on DF02 |
| Security audit logs | lib/screens/admin_phase9_screens.dart SecurityAuditScreen | Firestore audit logs via getDocsPaged, 25 per page | test/phase9_admin_test.dart (paging widget test) | ADM026 | WORKING in code, browser BLOCKED on DF02 |
| KYC | Only a kycStatus label in lib/screens/admin_screens.dart:1635 | None | None | ADM015 | MISSING. No dedicated screen. |
| Admin chats | lib/screens/admin_screens.dart AdminChatsScreen | Firestore chats | test/admin_proof_test.dart | ADM022 | WORKING in code, browser BLOCKED on DF02 |
| Reports | No dedicated screen found | None | None | ADM024 | MISSING. |

## 3. Platform and service features

| ID | Feature | Implementation files | Backend integration | Automated tests | Browser test IDs | Final status |
| 3.1 | Firebase Auth | lib/services/auth_service.dart, lib/screens/auth_screen.dart | Firebase Auth | test/widget_test.dart, test/google_signin_error_test.dart | UG03, UG04, UG05, ADM005 to ADM010 | WORKING in code, browser sign in BLOCKED on DF02. Phone code present, live proof absent. |
| 3.2 | Firestore rules | firebase/firestore.rules | Live rules, console verified 28 Nov 2026 00:06 IST | test/security_rules_test.dart RULES-01 to RULES-08 | UG25, ADM027, ADM028 | WORKING with P0-1 open. Emulator tests BLOCKED. |
| 3.3 | Remote Config | lib/services/firebase_service.dart | Remote Config, premium_enabled false, live_consult_enabled false | test/premium_test.dart | UG20 | WORKING in code. No live fetch in Release 17. |
| 3.4 | Cloud Messaging | lib/services/firebase_service.dart, lib/services/notification_service.dart | FCM token fetch, foreground listener | test/notification_schedule_test.dart (math only) | UG21, ADM023 | PARTIALLY IMPLEMENTED. No token storage, no delivery proof. |
| 3.5 | Cloud Functions | None | None | None | ADM022 | MISSING, NOT APPLICABLE by owner order. No Functions, no Blaze upgrade. |
| 3.6 | Storage | None in lib. firebase/storage.rules draft exists. | None | None | UG30 | BLOCKED. Rules draft only, not published. No upload or download code. |
| 3.7 | App Check | None | None | None | None | MISSING. Not configured. Owner console step plus code wiring. |
| 3.8 | Crashlytics | None, removed release 6 | None | CI dex gate fails build if present | None | MISSING by decision. Do not re-enable without reversing the decision. |
| 3.9 | Analytics | lib/services/firebase_service.dart FirebaseService.analytics | Firebase Analytics instance | None for events | ADM025 | PARTIALLY IMPLEMENTED. No event taxonomy, no screen logs a named event. |
| 3.10 | CI build and test | .github/workflows/flutter-analyze.yml (6 jobs), .github/workflows/qa-web-build.yml | GitHub Actions | Full suite in CI | UG26 to UG29 | WORKING. Analyze, format, rules-gate, build-apk, build-web, build-ios. |
| 3.11 | iOS and Android apps | android/app/build.gradle.kts flavors, ios/Runner schemes | Firebase Android and iOS values real | CI build-ios green | None | WORKING for Android and iOS in CI. Web config placeholders. |

## Counts at Release 17

| Status | Count |
| WORKING | 24 (19 user and admin code features plus platform items, counting 1.18 as WORKING and the Phase 9 screens) |
| PARTIALLY IMPLEMENTED | 8 |
| BLOCKED | 2 (3.6 Storage, DF02-gated browser proof for otherwise working features) |
| MISSING | 5 (1.19 Hindi copy, 3.5 Cloud Functions, 3.7 App Check, 3.8 Crashlytics by decision, KYC screen, Reports screen) |

Note: the count above covers the 39 inventory entries plus the 10 Phase 9 screens. Features marked WORKING in code but BLOCKED in the browser are counted as WORKING with the browser block named, because the block is DF02 (external config), not the feature code. The browser reports carry the honest per-test verdicts.

# Performance Report

Date: 29 November 2026. Release 17, version 0.1.0+17.
Machine: this VM, shared 1.5 CPUs, 6 GB RAM. Numbers are from this machine, not from a phone.

## Calculation timing, measured

Probe script `/tmp/dg-perf-probe.dart`, run with the repo package config against the real engine (`lib/services/astro.dart`). 12 reference cases from `docs/implementation/reference_cases.json`.

1. Cold: 12 kundli plus 12 panchang calculations in 78 ms, 6.5 ms per case.
2. Warm (memo cache): 12 kundli calculations in 1 ms. Both KundliCalculator and PanchangCalculator use a bounded MemoCache (64 entries for panchang, keyed on date plus place and coordinates for kundli).
3. No calculation takes more than a few milliseconds. Chart rendering is the only work left to the UI thread, and it draws from already computed values.

## Test suite timing, measured

1. Full suite: 410 tests, 0 failing, wall time 1 minute 41 seconds. Most of that is Flutter test harness startup and widget pumping, not calculation time.
2. Calculation tests alone: 48 tests (astro, reference validation, divisional) in 23.8 seconds wall, about 3 seconds of in-test time.
3. `flutter analyze`: clean, no issues.

## Web build sizes, measured

Built with `flutter build web --release --no-web-resources-cdn` on 29 November 2026.

| Build | main.dart.js | Total build dir | Assets |
| User (`-t lib/main.dart`) | 4,496,027 bytes (4.3 MB) | 44 MB | 2.7 MB |
| Admin (`-t lib/main_admin.dart`) | 3,266,143 bytes (3.1 MB) | 43 MB | 2.7 MB |

The build directories are large because CanvasKit is bundled locally (about 35 MB) instead of fetched from the CDN. That is deliberate: the sandbox cannot reach the CDN, and a local bundle is the only way the app renders here. On a real deploy the CDN build would be smaller, but no size claim is made for a deploy that has not happened.

## Browser boot timing, observed

Headless Chromium, local server, both viewports. The app renders the onboarding screen within the 12 second wait in the probe harness. Firebase init completes about 4 seconds after load in the log. First render was not instrumented to the millisecond; the bound observed is "renders within 12 seconds in headless Chromium on this VM". No boot time claim is made for a phone or a real network.

## Browser console and network, observed

1. 0 pageerrors (uncaught JavaScript exceptions) across all round 2 runs, both apps, both viewports.
2. 0 failed local asset requests, 0 HTTP 4xx or 5xx on local assets.
3. Failed requests are only Google API endpoints (accounts.google.com gsi client, firebaseinstallations, identitytoolkit, firestore listen), failing on the placeholder project id and the sandbox tunnel block.

## What is NOT measured

1. No phone timing. No APK was installed on a phone in this release, so no frame time, no cold start, no scroll jank number exists.
2. No real network timing. All browser runs were against a local server. No CDN, no Firestore latency, no Auth latency was measured, because the sandbox blocks Google APIs.
3. No memory profile. No heap, no image cache, no Firestore listener count was measured.
4. No load test. One user, one browser context at a time. No concurrent user number exists.

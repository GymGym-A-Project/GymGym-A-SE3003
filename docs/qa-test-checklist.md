# QA Test Checklist

- **Maintained by:** Berat Kaan Akcan (`230717052` — Quality and Test Lead)
- **Baseline:** M2 Project Plan Baseline Report (submitted 01.11.2026), acceptance criteria per Work Package
- **Last reviewed:** 24.12.2026 for the final regression, on the code of PR #78 (`38a813d`, `main` @ `81e5a89` plus the calendar day tap).
- **Related:** [Definition of Done (`docs/definition-of-done.md`)](definition-of-done.md) · [Firebase, Auth & Domain Contract (`docs/firebase-auth-and-domain.md`)](firebase-auth-and-domain.md) · [Week 3 Spike Summary (`docs/spike-summary.md`)](spike-summary.md)

This checklist turns each M2 acceptance criterion into one or more test cases. Each row says how the case is checked and whether that check exists today. It is the reference for DoD item **(b)** (emulator acceptance) and item **(d)** (tests pass).

## Contents

1. [Status legend and test types](#status-legend-and-test-types)
2. [Coverage summary](#coverage-summary)
3. [Work Package checklists](#wp-01--project-setup--exercise-catalog-sprint-1) (`WP-01` – `WP-08`)
4. [Synthetic 30-day plateau datasets](#synthetic-30-day-plateau-datasets-wp-07--a-05)
5. [Regression](#regression)
6. [Defect severity scale](#defect-severity-scale)
7. [How to run tests](#how-to-run-tests)
8. [Test-run log (M3)](#test-run-log-m3)

## Status legend and test types

| Status | Meaning |
| :--- | :--- |
| **Automated ✅** | An automated test in the repository covers the case and passes. *(local)* means it passes locally but does **not** run in CI yet. |
| **Measured ✅** | A performance target was met in a dated run on a device or emulator. The row gives the result and its limits. |
| **Manual** | The feature exists. The case is checked by hand on an emulator or device and recorded in the [test-run log](#test-run-log-m3). |
| **Not yet implemented — Sprint N** | The feature or the test does not exist yet. *N* is the sprint planned in the M2 baseline. |

**Test types:** `unit` · `widget` · `integration` (runs on an emulator against the Firebase Emulator Suite) · `Firestore rules` · `manual-emulator` · `performance`.

**CI** ([`.github/workflows/ci.yml`](../.github/workflows/ci.yml)) runs `analyze-and-test` (format, fatal-info analysis and Flutter tests), `firestore-rules` (rules tests against the Firestore emulator), and `functions` (Node proxy tests). Device integration, HTTP emulator smoke tests and live Gemini latency measurements still run locally.

## Coverage summary

All 52 rows were reviewed on 24.12.2026 for the final regression. This table is coverage. Which suites were rerun, and when, is recorded in the dated [test-run log](#test-run-log-m3).

| WP | Sprint | Test cases | Automated or measured ✅ | Manual, passed | Not yet implemented |
| :--- | :---: | :---: | :---: | :---: | :---: |
| WP-01 | 1 | 8 | 6 | 1 | 1 |
| WP-02 | 1 | 8 | 6 | 2 | 0 |
| WP-03 | 1 | 7 | 6 | 1 | 0 |
| WP-04 | 1 | 7 | 7 | 0 | 0 |
| WP-05 | 2 | 6 | 6 | 0 | 0 |
| WP-06 | 2 | 4 | 4 | 0 | 0 |
| WP-07 | 3 | 9 | 9 | 0 | 0 |
| WP-08 | 4 | 3 | 2 | 1 | 0 |
| **Total** | | **52** | **46** | **5** | **1** |

At M3 (19.11.2026) the totals were 37 automated, 4 manual and 11 not yet implemented.

**Still open:**

- **QA-WP01-02 (iOS):** not implemented. It depends on the instructor's decision on Android-only scope (CR-03 / D-1).
- **Live AI answer on a phone:** the release APK has no proxy address, so it always shows the library alternatives. Gemini was only measured on the Android emulator (QA-WP07-02).
- **Known limits:** the live 30-day query was over 50 ms in 1 of 4 runs on a phone (QA-WP06-04), and 2 of 10 AI answers were fallbacks with no recorded cause (QA-WP07-02).

---

## WP-01 — Project setup & exercise catalog (Sprint 1)

| Test ID | Criterion | Type | How to run / perform | Covering test | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| QA-WP01-01 | App builds and launches on an Android emulator. | manual-emulator | `flutter run` on an Android AVD (e.g. Pixel, API 34+). The app must reach the sign-in screen with no red error screen and no exceptions in the console. | — (CI does not build an APK) | Manual; passed 22.12.2026 by Mehmet Egemen Karagöz (#72), Android emulator API 37 |
| QA-WP01-02 | App builds and launches on an iOS Simulator. | manual-emulator | On macOS: `flutter run -d <simulator-id>`. Same pass condition as QA-WP01-01. | — | Not yet implemented — Sprint 1 (`lib/firebase_options.dart` throws `UnsupportedError` on iOS; FlutterFire iOS config and `GoogleService-Info.plist` are missing) |
| QA-WP01-03 | Firebase connection verified: Auth and Firestore are reachable, and offline persistence returns cached data. | integration | Run the integration test against the emulator suite (see [How to run tests](#how-to-run-tests)). | `integration_test/firebase_auth_test.dart` | Automated ✅ (local) |
| QA-WP01-04 | Exactly 152 exercises load, with unique IDs, the 6 agreed muscle-group quotas and all required fields. | unit | `flutter test test/data/exercise_catalog_test.dart` | `test/data/exercise_catalog_test.dart` (`contains exactly 152 exercises…`, `covers 6 muscle groups…`, `every record has its required fields…`) | Automated ✅ |
| QA-WP01-05 | Catalog load regression guard: < 500 ms in the test VM. | performance | `flutter test test/data/exercise_catalog_test.dart` and read the printed `Exercise catalog load time`. | `test/data/exercise_catalog_test.dart` (`loads within 500 ms (CI regression guard)`) | Automated ✅ |
| QA-WP01-06 | **Baseline target:** 152 exercises load locally in **< 100 ms** on an emulator/device. | performance | Native profile run of `integration_test/qa_timings_test.dart` (command in the test-run log row of 06.12.2026). The asset cache is evicted before each of the 10 samples. | `qa_timings_test.dart` (`QA_WP01_06_TIMING`) | Measured ✅ 06.12.2026: median 8.7 ms on the Android emulator (API 37, profile); 7.8–15.0 ms across 4 runs |
| QA-WP01-07 | Every record carries the "© Gym visual" attribution, and every referenced GIF/thumbnail file exists. | unit | `flutter test test/data/exercise_catalog_test.dart` | `test/data/exercise_catalog_test.dart` (`…required fields and attribution`, `every gifPath and thumbPath file exists`) | Automated ✅ |
| QA-WP01-08 | "© Gym visual" attribution is visible in the app UI. | widget | `flutter test test/features/exercises/` | `test/features/exercises/exercises_screen_test.dart`, `exercise_detail_screen_test.dart` | Automated ✅ |

> **Note: the 100 ms target vs the 500 ms CI guard (QA-WP01-05 / -06).** The M2 criterion is **< 100 ms** on an emulator or device. The automated test runs in the `flutter test` VM (JIT, cold asset bundle, shared CI runners). There, the same load measured **56–132 ms** across 6 runs on a developer laptop on 28.10.2026, so a hard 100 ms assertion would fail at random. The test therefore keeps a 500 ms guard that catches large regressions (for example, a much bigger JSON file or slow parsing). The 100 ms target is a separate case (QA-WP01-06) that must be measured on a device in profile mode. The test file contains a comment naming that target.

## WP-02 — Authentication (Sprint 1)

| Test ID | Criterion | Type | How to run / perform | Covering test | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| QA-WP02-01 | Sign up with email and password opens the app. | widget, integration | `flutter test test/features/auth/`; integration test on the emulator suite | `test/features/auth/auth_flow_test.dart` (`signed-out access redirects; registering opens app…`), `integration_test/firebase_auth_test.dart` | Automated ✅ |
| QA-WP02-02 | Log in with valid credentials and return to the requested protected screen. | widget, integration | as above | `auth_flow_test.dart` (`sign in restores protected deep link…`), `firebase_auth_test.dart` | Automated ✅ |
| QA-WP02-03 | User stays logged in after an app restart. | manual-emulator | Sign in. Force-stop the app (`adb shell am force-stop com.gymgyma.gymgym_a`) and relaunch it. It must open on the home tab, not on `/auth`. Repeat after an emulator reboot. | — (the integration test signs out and in within one process; it does not restart the app) | Manual; passed 22.12.2026 by Mehmet Egemen Karagöz (#72), Android emulator API 37: session kept after a force-stop and a full reboot |
| QA-WP02-04 | Password reset shows a neutral message, does not reveal whether the account exists, and keeps the user signed out. | widget, integration | as QA-WP02-01 | `auth_flow_test.dart` (`reset password keeps user signed out…`), `firebase_auth_test.dart` (`resetPassword`) | Automated ✅ |
| QA-WP02-05 | Logout returns to the sign-in screen, and protected routes stay blocked afterwards. | widget, integration | as QA-WP02-01 | `auth_flow_test.dart` (`…logout guards routes`), `firebase_auth_test.dart` | Automated ✅ |
| QA-WP02-06 | Clear error messages for invalid credentials: wrong password, invalid email, mismatched passwords, duplicate account. | unit, widget | `flutter test test/data/auth_repository_test.dart test/features/auth/` | `auth_flow_test.dart` (`…rejects wrong password`, `invalid input and mismatched passwords…`), `test/data/auth_repository_test.dart` (`fake rejects invalid credentials…`) | Automated ✅ |
| QA-WP02-07 | Error messages from the **real** Firebase Auth are mapped to readable text: wrong password, email already in use, weak password, no network. | manual-emulator | Run against the Auth emulator (`--dart-define=USE_FIREBASE_EMULATORS=true`) and trigger each case. Then enable airplane mode and try to sign in. No raw `FirebaseAuthException` codes may appear. | — (automated tests use `FakeAuthRepository`) | Manual; passed 22.12.2026 by Mehmet Egemen Karagöz (#72), Android emulator API 37. **Limits:** run against the live Firebase project instead of the Auth emulator; the weak-password text came from the form check, so Firebase's own `weak-password` error was not triggered |
| QA-WP02-08 | User data is isolated per UID: signed-out users and other UIDs cannot read, write or delete `routines`, `workouts` or `lastPerformance`, and unknown collections are denied. | Firestore rules | Firestore rules tests (see [How to run tests](#how-to-run-tests)) | `test/firebase/firestore.rules.test.js` (`signed-out and other users cannot access private data`, `workout timestamps and user isolation are enforced`) | Automated ✅ |

## WP-03 — Exercise library (Sprint 1)

| Test ID | Criterion | Type | How to run / perform | Covering test | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| QA-WP03-01 | Filtering by each of the 6 muscle groups (and "All") returns the expected count. | unit, widget | `flutter test test/features/exercises/` | `exercise_filter_test.dart` (`<group> returns <n> exercises`), `exercises_screen_test.dart` (`tapping a muscle chip filters the list`) | Automated ✅ |
| QA-WP03-02 | Keyword search is case-insensitive, matches the name, target muscle and equipment, combines with the muscle filter, and shows an empty state when nothing matches. | unit, widget | as above | `exercise_filter_test.dart`, `exercises_screen_test.dart` (`search combines with the chip and shows an empty state`) | Automated ✅ |
| QA-WP03-03 | Filter + search over the 152 real exercises completes in **< 150 ms**. | performance | as above; the test prints `Filter + search time` (≈ 0.4 ms on 28.10.2026) | `exercise_filter_test.dart` (`filter + search over 152 items takes under 150 ms`) | Automated ✅ |
| QA-WP03-04 | The detail card shows the image/GIF at 180×180, never larger, with a placeholder if the media is missing. | widget | as above | `exercise_detail_screen_test.dart` (`never shows the GIF larger than 180x180`) | Automated ✅ |
| QA-WP03-05 | "© Gym visual" attribution is shown on the list and on every detail card. | widget | as above | `exercises_screen_test.dart` (`shows all exercises and the Gym visual attribution`), `exercise_detail_screen_test.dart` (`shows the Gym visual attribution`) | Automated ✅ |
| QA-WP03-06 | Tapping a list item opens its detail view; an unknown ID shows a "not found" state. | widget | as above | `exercise_detail_screen_test.dart` (`tapping a list item opens its detail view`, `unknown id shows a not found state`) | Automated ✅ |
| QA-WP03-07 | On the emulator, the real GIFs animate at 180×180 and the attribution is readable (spot-check at least 1 exercise per muscle group). | manual-emulator | `flutter run`. Open one exercise per muscle group; check the GIF, the instructions (EN/TR) and the attribution text. | — (widget tests use fake exercises without real media) | Manual; passed 22.12.2026 by Mehmet Egemen Karagöz (#72), Android emulator API 37: one exercise in each of the 6 muscle groups |

## WP-04 — Custom routines (Sprint 1)

| Test ID | Criterion | Type | How to run / perform | Covering test | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| QA-WP04-01 | The routine domain model accepts 1 and 15 exercises and rejects 0 and 16; it also rejects blank names and non-positive target sets. | unit | `flutter test test/data/routine_test.dart` | `test/data/routine_test.dart` | Automated ✅ |
| QA-WP04-02 | Firestore rules enforce 1–15 items and valid routine fields. | Firestore rules | Firestore rules tests | `firestore.rules.test.js` (`routine validation rejects malformed values and accepts 15 items`, `owners can create, read, update and delete their routines`) | Automated ✅ |
| QA-WP04-03 | The repository contract covers create, get, update, delete and reorder, with live updates to listeners. | unit | `flutter test test/data/fake_routine_repository_test.dart` | `test/data/fake_routine_repository_test.dart` | Automated ✅ |
| QA-WP04-04 | User can create, view, edit and delete a routine from the UI. | widget, manual-emulator | `flutter test test/features/routines/`; manual run on the Android emulator | `routine_create_screen_test.dart` (`create flow: name, 2 exercises and sets appear in the list`), `routine_edit_screen_test.dart` (`a saved edit shows in the view and the list`), `routine_detail_screen_test.dart` (`confirm removes the routine and goes back to the list`), `routines_screen_test.dart` | Automated ✅; manual emulator run passed 19.11.2026 |
| QA-WP04-05 | User can reorder routines and the exercises inside a routine from the UI. | widget, manual-emulator | as above | `routines_screen_test.dart` (`dragging a routine updates its order and the display order`, `dropping a routine in place saves nothing`), `routine_edit_screen_test.dart` (`dragging an exercise saves the new exercise order`), `routine_order_test.dart` | Automated ✅; manual emulator run passed 19.11.2026 |
| QA-WP04-06 | Changes are saved instantly to Firestore under `users/{uid}/routines`; a write the server rejects is undone and the user is told (#45). | unit, widget, integration | `flutter test test/data/ test/features/routines/`; integration suite 3 (`integration_test/firestore_routine_repository_test.dart`) | `firestore_routine_repository_test.dart` (round trip, allowed keys, user scope, `a rejected save emits one failure…`), `routines_screen_test.dart` (`a rejected save shows that the change was undone`, `a rejected delete shows that the routine was restored`), `integration_test/firestore_routine_repository_test.dart` | Automated ✅ (integration local); manual emulator run passed 19.11.2026 |
| QA-WP04-07 | Changes made offline appear immediately (offline cache) and sync after reconnecting. | integration, manual-emulator | Create or edit a routine in airplane mode, relaunch the app, then reconnect and check the Firestore emulator. | `integration_test/firestore_routine_repository_test.dart` (`routines pass the rules and save instantly while offline`) | Automated ✅ (local); manual emulator run passed 19.11.2026 |

## WP-05 — Workout logger & ghost values (Sprint 2)

| Test ID | Criterion | Type | How to run / perform | Covering test | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| QA-WP05-01 | A set accepts finite `weightKg >= 0` (bodyweight = 0) and integer `reps > 0`; session total volume is derived, never trusted from JSON. | unit | `flutter test test/data/workout_session_test.dart` | `test/data/workout_session_test.dart` | Automated ✅ |
| QA-WP05-02 | A session has 1–15 distinct exercises, and its finish time is not before its start time (model and rules). | unit, Firestore rules | as above, plus the Firestore rules tests | `workout_session_test.dart` (`session validates time range and exercise count and ids`), `firestore.rules.test.js` (`workout timestamps…`) | Automated ✅ |
| QA-WP05-03 | Last **completed** sets per exercise appear as faint hints; blank actual inputs remain invalid. Native cache read + lookup median target **< 200 ms**, excluding navigation. | unit, widget, performance | Logger unit/widget suite; native profile command in `docs/workout-logger.md` | `ghost_values_test.dart`, `ghost_values_screen_test.dart`, `integration_test/ghost_values_test.dart` | Automated ✅; native profile run is local, not CI; see test-run log |
| QA-WP05-04 | User can add and remove exercises during an active workout. | unit, widget | `flutter test test/features/logger/` | `active_workout_test.dart` (1–15 distinct exercises), `logger_screen_test.dart` (shared picker adds/removes without changing the routine) | Automated ✅ (unit/widget); Android acceptance tracked in the US-09 PR |
| QA-WP05-05 | On finish, a timestamped session is saved and a summary of total volume and set count is shown. | widget, integration | `flutter test test/features/logger/`; Android command in `docs/workout-logger.md` | `workout_summary_test.dart`, `ghost_values_screen_test.dart`, `workout_logger_test.dart`, `integration_test/ghost_values_test.dart` (offline summary and server sync) | Automated ✅; native integration is local, not CI |
| QA-WP05-06 | Stress test (assumption **A-01**): with 60 completed sessions, native cache read + lookup median stays < 200 ms and offline finish/summary stays < 1 s. | performance, integration | Profile command in `docs/workout-logger.md`; ten lookup samples with networking disabled | `integration_test/ghost_values_test.dart`; measures cache + lookup separately from navigation/animations | Automated ✅ (local); see test-run log for emulator results and measurement scope |

## WP-06 — Workout history (Sprint 2)

| Test ID | Criterion | Type | How to run / perform | Covering test | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| QA-WP06-01 | Session snapshots are ordered by start time (newest first, ties by ID) and update listeners on save and delete. | unit | `flutter test test/data/workout_session_test.dart` | `workout_session_test.dart` (`fake CRUD, sorting…`, `each observer receives…`) | Automated ✅ |
| QA-WP06-02 | A completed workout appears in History immediately, in chronological order (newest first, D-4). | widget, integration | `flutter test test/features/history/ test/features/logger/`; Android: `integration_test/m3_demo_test.dart` | `history_screen_test.dart` (`lists completed sessions newest first, without unfinished…`, `a session saved later appears without a restart`), `logger_screen_test.dart` (finish → View history), `workout_session_providers_test.dart` (`history keeps only finished sessions, newest first`) | Automated ✅; Android run in the M3 demo (local) |
| QA-WP06-03 | Selecting an exercise shows weight/rep performance by date. | unit, widget | `flutter test test/features/history/` | `history_screen_test.dart` (`the by-exercise tab lists performed exercises and opens one`, `exercise history shows date-by-date max weight, best set and…`), `exercise_progress_test.dart` | Automated ✅ |
| QA-WP06-04 | The 30-day history query from the local cache stays < 50 ms (M1 spike target). | performance | Native profile run of `integration_test/qa_timings_test.dart`: 60 cached sessions (30 in the window), network disabled, 10 samples per path. | `qa_timings_test.dart` (`QA_WP06_04_TIMING`); spike result 36 ms | Measured ✅ 21.12.2026 (#70, PR #73) on a Samsung SM-S711B (Android 16, profile): **30-day cache read** medians 32.9–47.9 ms, within the target in 4 of 4 runs. **Known limit:** the live query behind the History and Analyzer screens (time to first result) had medians of 37.9–56.6 ms, over 50 ms in 1 of 4 runs; before #70 it was 88.8–108.8 ms on the same phone |

> **PO decision D-4 (WP-06, #21, 19.11.2026):** "chronological order" means **newest first**: sessions are ordered by `startedAt` descending, with the session ID breaking ties. QA-WP06-01 and QA-WP06-02 test this order.

> **PO decision D-7 (WP-06, #70, 24.12.2026):** the History lists (Sessions, By exercise), the exercise history and the Analyzer cover the **last 30 days**. The calendar and the previous-set hints (ghost values) use the **whole history**. Older workouts are opened from the calendar (QA-WP08-01).

## WP-07 — Plateau analyzer & AI explanation (Sprint 3)

| Test ID | Criterion | Type | How to run / perform | Covering test | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| QA-WP07-01 | Plateau rule: an exercise is flagged when neither its max weight nor its total volume increases over ≥ 3 sessions in the last 30 days. Validated against the 10 synthetic datasets `TC-P01`–`TC-P10` (progressing, stalled, deload, irregular; assumption **A-05**). | unit | `flutter test test/features/analyzer/plateau_rules_test.dart` | `plateau_rules_test.dart`: one test per `TC-P01`–`TC-P10`, the D-4 sibling `TC-P09b`, plus stall-after-progress, unfinished/future sessions, input order and empty history; `AppPlateauRules` is the default `plateauRuleEngineProvider` | Automated ✅ (CI) |
| QA-WP07-02 | The AI explanation and 2–3 library-verified alternatives arrive in **< 5 s** end to end (app → proxy → Gemini → app). | performance, manual-emulator | **Debug** build with a real `GEMINI_API_KEY` in the Functions emulator; time from tap to rendered result, 10 runs after one excluded warm-up. The app reaches the local proxy only in debug mode, so a profile build always shows the fallback. Command in [qa-wp07-e2e.md](qa-wp07-e2e.md). | `integration_test/plateau_proxy_test.dart` (`QA_WP07_02_TIMING`) | Measured ✅ 22.12.2026 by Çağatay Oruk (#71, PR #74), Android emulator API 36, debug: median 2.2 s, range 1.2–4.4 s; 8 Gemini and 2 fallback results. **Limits:** not a profile/release, deployed-proxy or physical-device measurement; the cause of the 2 fallbacks was not recorded |
| QA-WP07-03 | Hallucinated exercise IDs are discarded by the 152-ID whitelist. | unit | `cd functions && npm test` | `index.test.js`: unknown, unrequested, current and duplicate IDs filtered; Flutter response resolves local names | Automated ✅ (Functions CI) |
| QA-WP07-04 | The proxy whitelist (`functions/exercise_ids.json`) contains exactly the 152 IDs in `assets/data/exercises.json`. | unit | `cd functions && npm test` | `index.test.js`: exact 152-ID catalog parity and uniqueness | Automated ✅ (Functions CI) |
| QA-WP07-05 | The proxy aborts after **4 s** and returns a fallback, both on timeout and on an upstream error or missing key. | unit | `cd functions && npm test` | `index.test.js`: stuck body reader, missing key, HTTP errors, invalid/blocked/truncated output | Automated ✅ (Functions CI); <5 s live end-to-end latency remains QA-WP07-02 |
| QA-WP07-06 | Offline or proxy failure: the app still shows the rule-based plateau result plus alternatives taken from the local catalog. | widget, integration | `flutter test test/features/analyzer/`; native `integration_test/plateau_proxy_test.dart` ([qa-wp07-e2e.md](qa-wp07-e2e.md)) | `analyzer_screen_test.dart`, `plateau_advice_client_test.dart`: missing endpoint, offline, HTTP failures, token/body deadline and unchanged local finding; `plateau_proxy_test.dart` (`QA_WP07_FALLBACK`): unavailable and stalled transport with the real rule engine | Automated ✅ (native run local, 22.12.2026, #71): fallback shown after 0.7 s (unavailable) and 4.8 s (stalled, 4.5 s client deadline). Failures were injected in the transport, not by disconnecting the network |
| QA-WP07-07 | PII (name, email, uid) is stripped before the proxy builds the prompt (risk **R-04**). | unit | `cd functions && npm test` | `index.test.js`: allowlist projection drops nested PII, unknown strings and metadata; UID authorizes HTTP only | Automated ✅ (Functions CI) |
| QA-WP07-08 | The app client sends no PII in the request body, including inside nested objects. | unit, integration | `flutter test test/features/analyzer/`; native `integration_test/plateau_proxy_test.dart` | `plateau_advice_test.dart`, `plateau_advice_client_test.dart`, `analyzer_screen_test.dart`: typed projection through HTTP, token in header only, late responses discarded across sign out; `plateau_proxy_test.dart`: exact nested JSON schema on every request with the real rule engine | Automated ✅ (native run local, 22.12.2026, #71): all 10 requests carried no UID, email, session or routine strings, or token in the body or URL |
| QA-WP07-09 | The "Advisory only - not medical or coaching advice" notice is shown with every AI/plateau result. | widget | `flutter test test/features/analyzer/`; native `integration_test/plateau_proxy_test.dart` | `plateau_advice_test.dart`, `analyzer_screen_test.dart`: AI/fallback/request UI always displays app-owned notice; `plateau_proxy_test.dart`: notice checked for Gemini and fallback results with the real rule engine | Automated ✅ (native run local, 22.12.2026, #71) |

## WP-08 — Calendar, Google Sign-In & starter routines (Sprint 4)

| Test ID | Criterion | Type | How to run / perform | Covering test | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| QA-WP08-01 | The calendar highlights every workout day in the selected month, including the first and last day of the month and days with several workouts. Tapping a highlighted day opens the workouts of that day (#25). | widget, manual-emulator | `flutter test test/features/history/`. On Android: History → Calendar; check the 1st and last day, a day with 2 workouts and the month arrows, then tap a workout day and an empty day. | `workout_calendar_test.dart`: `workoutsByDay` groups the workouts of the first/last day and of days with several workouts, ignores unfinished workouts and other months, uses the local day; widgets "highlights every workout day of the selected month", "the arrows switch months and their workout days", "a leap-year February shows 29 days" (PR #68). `history_screen_test.dart`, group "tapping a calendar day": a workout older than 30 days, several workouts on one day, days without a completed workout, screen-reader buttons (PR #78) | Automated ✅ (widget); Android PO acceptance of the highlighting passed 24.12.2026. The day tap (PR #78) passed 24.12.2026 on a Samsung SM-S711B with real account data (release APK); its PO acceptance is open |
| QA-WP08-02 | Google Sign-In works on the emulator: first sign-in creates the user, a returning user keeps the same UID, and cancelling the picker shows no error. | manual-emulator, integration | Android build with registered SHA-1; see PR #64 | `google_sign_in` and repository/widget tests are merged in #64; PR records live Android phone sign-in on 19.11.2026 | Manual; passed 22.12.2026 by Mehmet Egemen Karagöz (#72), Android emulator API 37, `main` @ `8baf829` with the SHA-1 from PR #76: first sign-in, cancelled picker and returning user with the same UID. Earlier phone sign-in evidence is in #64. Release APK on a Samsung SM-S711B, 24.12.2026: cancelled picker without an error, and signing in again brought back the same routines and workouts |
| QA-WP08-03 | Any of the 3 starter routines (PPL, Upper/Lower, Full Body) is copied with one tap into the user's routines as an independent, editable copy. | widget, Firestore rules, manual-emulator | `flutter test test/features/routines/starter_programs_test.dart`; rules: see [How to run tests](#how-to-run-tests). On Android: Routines → Starter programs → add each program, then rename and edit one copy. | `starter_programs_test.dart`: data tests (3 programs, every exercise in the catalog and fits its day, fresh ids and next orders); widgets "one tap adds every day of a program after existing routines", "a program added twice gives two independent copies" (editing one copy leaves the other and the program unchanged), "an added routine opens like any other routine" (PR #69). `firestore.rules.test.js` accepts `source: 'starter:ppl'`. | Automated ✅ (widget, rules); Android PO acceptance passed 24.12.2026 (see test-run log) |

---

## Synthetic 30-day plateau datasets (WP-07 / A-05)

These 10 datasets are the fixed inputs for QA-WP07-01. Each is one unit test case in `test/features/analyzer/plateau_rules_test.dart`. Rule: per exercise, sessions are read oldest first; a session improves when it beats the best max weight **or** the best volume so far; the exercise is flagged when ≥ 3 sessions (the last improvement and the sessions after it) show no improvement. Volume = Σ(`weightKg` × `reps`) per session.

| Case ID | Category | Scenario | 30-day session pattern (weight × reps × sets) | Expected flag | Rationale |
| :--- | :--- | :--- | :--- | :---: | :--- |
| `TC-P01` | Progressing | Linear weight progression | `60 kg × 8 × 3` → `62.5 kg × 8 × 3` → `65 kg × 8 × 3` | `false` | Max weight and volume both increase |
| `TC-P02` | Progressing | Volume progression at constant weight | `80 kg × 8,8,8` (1920) → `80 × 9,9,8` (2080) → `80 × 10,10,9` (2320) | `false` | Max weight is flat but volume increases |
| `TC-P03` | Stalled | Flat 3-session stagnation | `80 kg × 8 × 3` three times | `true` | Neither max weight nor volume increases |
| `TC-P04` | Stalled | 4-session regression | `100 kg × 5 × 3` (1500) → three sessions of `95 kg × 5 × 3` (1425) | `true` | No later session exceeds the first session's peak |
| `TC-P05` | Irregular | Too few sessions | Two sessions of `50 kg × 10 × 3` in 30 days | `false` | Fewer than 3 sessions in the window |
| `TC-P06` | Irregular | Sessions outside the window | Sessions at day −45 and −35, plus two in-window sessions of `80 kg × 8 × 3` | `false` | Old sessions are excluded, leaving < 3 in the window |
| `TC-P07` | Deload | Planned deload then recovery | `90 kg × 8 × 3` → `70 kg × 8 × 3` (deload) → `92.5 kg × 8 × 3` | `false` | Max weight rises above the earlier peak |
| `TC-P08` | Progressing | Heavier top sets, lower volume | `80 kg × 10 × 3` (2400) → `82.5 × 8 × 3` (1980) → `85 × 6 × 3` (1530) | `false` | Max weight increases (an OR condition) |
| `TC-P09` | Stalled | Bodyweight stagnation | `0 kg × 12 × 3` → `0 × 12 × 3` → `0 × 11 × 3` | `true` | No increase in load or reps |
| `TC-P10` | Irregular | Two exercises in one log | `0025` stalled for 3 sessions; `0033` progresses in weight | `0025: true`, `0033: false` | Each `exerciseId` is evaluated independently |

> **PO decision D-4 (TC-P09, #23, 19.11.2026):** for bodyweight exercises (every set `weightKg = 0`) the plateau rule uses **total reps** (Σ `reps`) as the volume. TC-P09 stays `true` (12 → 12 → 11 reps). Its sibling case `TC-P09b` (12 → 13 → 15 reps) expects `false`; both are automated.

---

## Regression

- **When:** at the end of every sprint, and as a release gate **before M4**. Also run it whenever `firestore.rules`, `functions/` or a shared model in `lib/data/` changes.
- **Scope:** the full automated suite (all four commands in [How to run tests](#how-to-run-tests), including the suites that are not in CI), plus every row marked **Manual** for the WPs delivered so far.
- **Exit criteria before M4:** the full suite passes with **zero open Critical defects**. Every open Major defect must have an owner, a target sprint and a workaround the Project Manager has accepted. Each run is recorded in the [test-run log](#test-run-log-m3).
- **Rule for new tests:** when a "Not yet implemented" row becomes automated, the PR that adds the test also updates its status here, so the regression scope grows with the product.

## Defect severity scale

| Severity | Definition | Examples | Handling |
| :--- | :--- | :--- | :--- |
| **Critical** | Blocks a core flow, loses or corrupts user data, exposes another user's data or PII, or breaks a mandatory legal/attribution requirement. No workaround. | Workout lost on finish; cross-UID read allowed by rules; PII sent to the AI proxy; "© Gym visual" missing; app crashes on launch. | Fix before the next merge to `main`. Blocks DoD and the M4 release. |
| **Major** | A core feature does not work as specified, but a workaround exists, or a baseline performance target is missed. | Ghost values take 400 ms; filter returns wrong results for one muscle group; the advisory notice is hidden behind a scroll. | Fix within the current or next sprint; must have an owner. |
| **Minor** | Cosmetic or low-impact problem that does not affect correctness or data. | Typo, misaligned chip, inconsistent padding, an unclear but harmless message. | Put on the backlog; fix when convenient. |

## How to run tests

These commands come from [`.github/workflows/ci.yml`](../.github/workflows/ci.yml), [`docs/firebase-auth-and-domain.md`](firebase-auth-and-domain.md) and `functions/package.json`. Run them from the repository root unless stated otherwise.

**1. Static checks and Flutter unit/widget tests** (the same as CI):

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze --fatal-infos
flutter test
```

**2. Firestore rules tests** (`test/firebase/`; needs Node.js and Java; the same command as the CI `firestore-rules` job):

```bash
cd test/firebase && npm ci && cd ../..
npx --yes firebase-tools@14.20.0 emulators:exec --only firestore --project demo-gymgym "node --test test/firebase/firestore.rules.test.js"
```

**3. Integration test with the Firebase emulators** (needs a running Android emulator; it refuses to run against a production project):

```bash
firebase emulators:exec --only "auth,firestore" --project gymgym-a "flutter test integration_test/firebase_auth_test.dart -d emulator-5554 --dart-define=USE_FIREBASE_EMULATORS=true"
firebase emulators:exec --only "auth,firestore" --project gymgym-a "flutter test integration_test/workout_logger_test.dart -d emulator-5554 --dart-define=USE_FIREBASE_EMULATORS=true"
```

**4. Cloud Functions proxy tests** (`functions/test/`; whitelist, PII and timeout; takes about 5 s because of the timeout test):

```bash
cd functions && npm ci && npm test
```

To run the Android app against the emulators by hand for manual checks: `firebase emulators:start --only "auth,firestore" --project gymgym-a`, then `flutter run --dart-define=USE_FIREBASE_EMULATORS=true`. Stop standalone services before using `emulators:exec`; see `docs/workout-logger.md` for the US-09 acceptance flow.

## Test-run log (M3)

Add one row per regression or acceptance run. "Results" lists pass/total per suite (1 = Flutter, 2 = rules, 3 = integration, 4 = functions, M = manual rows). "Defects" links the issues with their severity.

| Date | Build / commit | Tester | Scope | Results | Defects (severity) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 28.10.2026 | `docs/qa-checklist-dod` (based on `4d44745`) | Berat Kaan Akcan | Suites 1, 2 & 4 (baseline, before M3) | 1: 53/53 · 2: 4/4 · 4: 5/5 · 3, M: not run (no Android emulator) | — |
| 19.11.2026 | `feat/WP-05-active-logger` (code `aaf60bc`) | Çağatay Oruk | Suite 1 + US-09 Android integration | 1: 172/172; 3: logger 1/1 on API 36.1 (real device preferences, container restart, offline finish, History and server sync); format/analyze clean. Other integration suites, 2, 4 and M not rerun. | None observed in these runs; US-10 summary/ghost checks remain open. |
| 19.11.2026 | `feat/WP-05-ghost-values` (based on `7f6890c`) | Çağatay Oruk | Suite 1 + US-10 Android profile acceptance | 1: 183/183; format/analyze clean. 3: ghost acceptance 1/1 on API 36.1; 60 cached sessions, 10 samples, median 56.783 ms (range 42.481–125.768 ms); offline finish/summary 366 ms. Explicit previous-set confirmation, cached History and server sync passed. Other integration suites, 2, 4 and M not rerun. | None observed in these runs. Timings cover native cache read + lookup and the separate finish UI action, not end-to-end navigation or all devices. |
| 19.11.2026 | `feat/WP-07-gemini-proxy` (based on `648b34b`) | Çağatay Oruk | Suite 1 + US-14 Functions tests and local HTTP/Auth smoke | 1: 189/189; format/analyze clean. 4: 11/11, including real 4 s mocked-body deadline. HTTP smoke assertions passed (401 without token; 200 fallback with a real local Auth token); CLI script exited 0 but emulator shutdown timed out and wrapper exited 2. Suites 2, device integration and live Gemini latency not run. | No product failure observed in tested paths. Firebase CLI shutdown timeout is an environment limitation; live deployment and US-13/US-15 workflow remain unverified. |
| 19.11.2026 | `main` (`9887005`) | Doğukan Direksiz | QA-WP04-04: create, view, edit and delete a routine from the UI (Android API 36 + emulators) | 1: 189/189 · 3: routine 1/1 · M: 1/1 passed. Created "Push"/"Pull", edited "Push" → "Push2" (3 exercises), created and deleted "Temp"; the list and `users/{uid}/routines` matched (`qa-wp04-a.png`, `firestore-after-a.txt`). | None observed. |
| 19.11.2026 | `main` (`9887005`) | Doğukan Direksiz | QA-WP04-05: reorder routines and the exercises inside a routine from the UI | M: 1/1 passed. Routines dragged so "Pull" is first; server `order` Pull = 0, Push2 = 1. The exercise order inside "Push2" was changed in the editor and saved (no separate screenshot of the exercise order). | None observed. |
| 19.11.2026 | `main` (`9887005`) | Doğukan Direksiz | QA-WP04-06: changes saved instantly to Firestore under `users/{uid}/routines`; #45 rejected save/delete message | 3: routine 1/1 · M: 1/1 passed. Online writes visible in the Firestore emulator right after each action. Rejected save (emulator rule override): SnackBar "Could not save your routine on the server. Your change was undone." and the name back to "Pull" (`qa-wp04-c-rejected-save.png`). Rejected delete: "Offline" left the list, then SnackBar "Could not delete your routine on the server. It has been restored." and it came back (`qa-wp04-d1/d2`). Server unchanged both times (`firestore-after-c/d.txt`). | None observed. The rejection was forced with temporary in-memory emulator rules, not with a 16-exercise routine (the UI caps a routine at 15). |
| 19.11.2026 | `main` (`9887005`) | Doğukan Direksiz | QA-WP04-07: an offline change appears immediately, survives a restart and syncs after reconnecting | 3: routine 1/1 (offline save visible < 1 s) · M: 1/1 passed. Airplane mode on → saved "Offline": shown at once, absent on the server (`firestore-during-b.txt`). App swiped away and relaunched (PID 13846 → 14412), still offline: "Offline" still listed. Airplane mode off → document on the server with order 2 and 2 exercises (`firestore-after-b.txt`). | None observed. |
| 19.11.2026 | `main` (`edc3c0b`) | Berat Kaan Akcan | M3 regression, suites 1, 2 & 4; checklist review | 1: 189/189 · 2: 4/4 (isolated local Firestore emulator) · 4: 11/11 · `dart analyze --fatal-infos` and format clean. 3 and M not rerun on this workstation (no Android emulator); see the Android rows above. | None observed. Open: QA-WP01-06 and QA-WP06-04 device timings. |
| 06.12.2026 | `feat/checkpoint-cagatay` (based on `55e2d33`; CR-04 code `c031a4b`) | Çağatay Oruk | CR-04 and US-14 client/Android integration | 1: 226/226; fatal-info analysis and format clean. 4: 11/11. 3: logger 1/1 (native confirmation restoration, offline finish/server sync); proxy 1/1 (real local Firebase Auth/Firestore/Functions, Gemini HTTP 200, source gemini, warmed debug tap-to-result 3,515 ms). | No product failures observed in these runs. Proxy uses a labelled fixture rule adapter; US-13 algorithm, ten-run profile latency and QA-WP01-06/QA-WP06-04 remain open. Rules-only suite and full manual regression were not rerun. |
| 06.12.2026 | `feat/WP-07-plateau-rule-engine` (based on `6382c94`) | Berat Kaan Akcan | US-13 rule engine; QA-WP01-06 and QA-WP06-04 native profile timings | 1: `plateau_rules_test.dart` 18/18 (TC-P01–TC-P10, TC-P09b, edge cases); full suite passes except `plateau_advice_client_test.dart › native loopback HTTP` (2 s timeout once under parallel load, passes alone). Analyzer: no errors; format clean. 3: `qa_timings_test.dart` 2/2 on the Android emulator (API 37, x86_64, profile) with local Auth/Firestore emulators: `firebase emulators:exec --only "auth,firestore" --project gymgym-a "flutter drive --profile --driver=test_driver/integration_test.dart --target=integration_test/qa_timings_test.dart -d emulator-5554 --dart-define=USE_FIREBASE_EMULATORS=true"`. Final run: catalog median 8.7 ms; 30-day cache range query 26.6 ms; app path 50.8 ms. | **Minor:** the app reads the whole cached history and filters 30 days in Dart; this path missed the 50 ms target in 3 of 4 runs (40.8–91.6 ms) and grows with history size. Proposed fix: a 30-day range query for History/Analyzer. Emulator only; no physical device run. |
| 22.12.2026 | `main` (`071e002`) | Berat Kaan Akcan | Final regression, automated part: suites 1, 2, 3 & 4 | 1: 264/264; format and `flutter analyze --fatal-infos` clean. 2: 4/4. 4: 11/11. 3, on the Android emulator (API 37, x86_64) with local Auth/Firestore emulators: auth 1/1, logger 1/1, M3 demo flow 1/1 (`RUN_M3_DEMO=true`), ghost values 1/1 (profile), timings 2/2 in each of 4 profile runs, routine repository **failed in the first run, then passed 5 of 5 reruns**. Medians: catalog 8.8–22.2 ms; 30-day cache read 13.8–20.1 ms; live 30-day query 16.1–27.5 ms; ghost lookup 53.3 ms (60 sessions); offline finish 116 ms. The AI proxy suite was not rerun (no Gemini key on this workstation); see the evidence from #71 in the WP-07 rows. M: not run. | **Minor (provisional), open:** intermittent failure in `firestore_routine_repository_test.dart`: `repository.get()` returned null right after the server had confirmed the same routine. Seen in 1 of 6 runs; a temporary stress test of the same read passed 60/60 in one process and 36/36 across 12 cold starts. Cause not found. At this commit `get()` also returned null when Firestore reported `unavailable`, which hid the reason. PR #75 (merged) now reports that error instead; it does not claim to fix the cause. No screen calls this `get()`. |
| 22.12.2026 | `fix/WP-04-routine-read` (`331d89e`, PR #75) | Berat Kaan Akcan | Read-error fix in the routine and workout repositories | 1: 266/266 (2 new tests); format and analysis clean. 3: routine repository 10/10 cold starts on the Android emulator (API 37, debug), run with the routine change only; the workout change is covered by unit tests. CI (suites 1, 2 & 4) passed on `main` @ `8baf829` after the merge. | The intermittent routine test failure above did not recur; its cause is still unknown. |
| 22.12.2026 | `main` (`e155594` / `8baf829`) | Mehmet Egemen Karagöz | Manual Android QA: QA-WP01-01, QA-WP02-03, QA-WP02-07, QA-WP03-07 & QA-WP08-02 (`Medium_Phone` emulator, API 37, live `gymgym-a` project) | M: 5/5 passed. WP01-01: clean debug build installed and launched to `/auth`, no console or UI errors. WP02-03: session kept after `am force-stop` and `adb reboot`, opening on `/exercises`. WP02-07: wrong password, duplicate email, short password (form check) and airplane mode showed readable text, no raw `FirebaseAuthException` codes. WP03-07: `0025`, `0652`, `0043`, `0091`, `0031`, `0274` animated at 180×180 with readable attribution and EN/TR instructions. WP08-02 (`8baf829`): first Google sign-in created the user, cancelling the picker showed no error, and signing in again kept the same UID. Evidence: [comment on #72](https://github.com/GymGym-A-Project/GymGym-A-SE3003/issues/72#issuecomment-7963653006). | None observed. Emulator only; the release APK on a physical phone is still to be checked. |
| 24.12.2026 | `docs/qa-wp08-acceptance` (= `main` `275defc` + checklist only) | Doğukan Direksiz | QA-WP08-01 and QA-WP08-03 PO acceptance; CR-04 set confirmation and Analyzer review (Android API 36, debug build, local Auth/Firestore emulators; device date set by hand to 1, 24 and 31 Dec) | 1: 258/258 · 2: 4/4 · 4: 11/11 · format/analyze clean (23.12.2026). M: 4/4 areas passed. Starter programs: PPL, Upper/Lower and Full Body each added with one tap (`source` `starter:*`, next `order`); a second Full Body copy got its own id; renaming and editing one copy left the other copy and the program unchanged; deleting it kept the other; an offline add showed at once, survived a force-stop (PID 4574 → 7888) and reached the server after reconnecting (`po-sp-01`…`po-sp-12`, `po-sp-04.mp4`, `firestore-after-offline.txt`). Calendar: 1, 24 (2 workouts) and 31 Dec highlighted, "3 workout days this month"; November empty; arrows switch months; an unfinished workout is not counted (`po-cal-01-month.png`, `po-cal-01-semantics.txt`). CR-04: empty ✓ shows "Enter valid kg and reps before completing this set."; a valid set turns green; a new set waits for ✓; ✓ on ghost values 60/8 saves them. Analyzer: Bench Press plateau card after 3 equal sessions; "Explain plateau" without a proxy shows "Library alternatives" with the advisory notice and 3 catalog alternatives, which open the exercise detail. Not run: empty-history Analyzer text (widget-tested), a progressing exercise, the offline retry, fallback timing and a live Gemini answer (#71). | None blocking. Minor UX: several workouts on one day look like one; the summary always says "Offline changes will sync" with "Retry saving workout", even after a server save. |
| 24.12.2026 | `feat/WP-08-calendar-day-details` (`38a813d`, PR #78 = `main` `81e5a89` + the calendar day tap) | Berat Kaan Akcan | Final regression: suites 1, 2, 3 & 4 | 1: 270/270; format and `dart analyze --fatal-infos` clean. 2: passed in CI. 4: 11/11. 3, on the Android emulator (API 37, x86_64) with local Auth/Firestore emulators (demo project): auth 1/1, routine repository 1/1, logger 1/1, M3 demo flow 1/1 (debug); ghost values 1/1, timings 2/2 (profile, one run each). Medians of 10 samples: catalog 15.2 ms; 30-day cache read 29.3 ms; live 30-day query 35.3 ms; ghost lookup 76.5 ms (60 sessions). Offline finish 398 ms. The calendar day tap also passed a temporary device test with fake data. The AI proxy suite was not rerun (no Gemini key on this workstation; evidence in #71). M: not rerun; see the rows of 22.12 and 24.12. | None observed. The intermittent routine test failure of 22.12 did not recur; its cause is still unknown. The workstation was under load, so the medians are not comparable with the runs of 22.12. |
| 24.12.2026 | Release APK from `38a813d` (PR #78), signed with a registered SHA-1 | Berat Kaan Akcan | End-to-end check of the release APK on a physical phone (Samsung SM-S711B, Android 16, live `gymgym-a` project), driven over `adb`; Google sign-in by hand | M: passed. Cold start 1.1 s. Search, animated GIF and attribution. Calendar day tap on days with 1 and 2 workouts, and "Top weight (30 days)", with real account data. With a temporary email account: sign-up, sign-out and sign-in with the data restored; Push/Pull/Legs added with one tap; empty set rejected, previous values shown and accepted with ✓, a valid unconfirmed set saved; typed values kept after a force-stop; a workout finished in airplane mode appeared in History at once, was not on the server while offline and was there about 3 s after reconnecting; plateau card after 3 equal sessions, "Explain plateau" with 3 library alternatives and the advisory notice. Google: cancelled picker without an error, and signing in again brought back the same routines and workouts. The temporary account and its data were deleted. Not run: a live Gemini answer (no proxy address in the release APK), workouts from earlier months in the calendar. | No crash or ANR in the device log. Minor UX, already noted by the PO: the summary shows "Retry saving workout" even after the server has the workout. |

# WP-07 end-to-end verification (issue #71)

## Scope and reproduction

`integration_test/plateau_proxy_test.dart` uses the application's default
`AppPlateauRules`, real local Firebase Auth/Firestore/Functions emulators and the
Android Analyzer UI. It seeds three completed sessions: `0025` stays at 60 kg,
8 reps, 3 sets; `0033` increases from 30 to 40 kg. Only `0025` may be flagged.
No rule-engine override is used.

Prerequisites: Flutter 3.47.5, Java/Android SDK, a running Android emulator,
installed Functions dependencies, Firebase CLI, and a valid local-only
`functions/.secret.local` containing `GEMINI_API_KEY`. Never commit or print the
key. The Gemini model can be configured with `GEMINI_MODEL` in the ignored
`functions/.env.local` file.

With the default emulator ports available, run from the repository root:

```sh
firebase emulators:exec --only auth,firestore,functions --project gymgym-a "flutter test integration_test/plateau_proxy_test.dart -d emulator-5554 --dart-define=USE_FIREBASE_EMULATORS=true"
```

Android uses `10.0.2.2` to reach the host. An `adb reverse` setup may instead use
`--dart-define=FIREBASE_EMULATOR_HOST=127.0.0.1`. The test creates and deletes its
own emulator-only user and workouts. It does not write production Firebase data.

## What is measured

After one excluded UI warm-up, ten sequential taps are timed from **Explain
plateau / Retry explanation** to the rendered advice card. Each log line reports
elapsed milliseconds, HTTP status and `gemini`/`fallback` source. The summary
reports minimum, median (mean of the two middle samples), maximum and source
counts. A fallback-only batch fails verification of the real Gemini path even
if its latency is low.

These are warmed **debug** Android measurements against local emulators, not
profile/release, production deployment, cold-start or physical-device evidence.
The local HTTP proxy is intentionally debug-only. Rule detection and history
loading are verified before the timed taps; their startup time is not included
in tap-to-result latency.

Before every request, the recorder checks the exact JSON schema down to numeric
session metrics. UID, e-mail, private session/routine strings and the bearer
token must be absent from the body and URL; authentication stays in its header.
Each real proxy response must contain 2–3 distinct alternatives from both the
152-ID catalog and the request's allowed IDs. The displayed alternatives and
advisory disclaimer are checked again in the UI.

Separate transport-injection scenarios simulate an unavailable connection and
a request that never responds. Both must display the same deterministic local
alternatives and disclaimer. The stalled request uses the real client's 4.5 s
deadline; it is not a claim that a real network was disconnected. The Functions
unit test independently exercises the real 4 s server deadline and abort signal.

## Evidence ownership

Run results belong in issue #71. Berat transfers accepted evidence into
`docs/qa-test-checklist.md` during final regression. This change does not update
the shared checklist or close issue #71 before review.

## Recorded run: 22 December 2026

Android emulator `Medium_Phone_API_36.1` (`sdk_gphone64_x86_64`, API 36,
x86_64), Flutter 3.47.5, debug build; the existing local model configuration was
`gemini-3.1-flash-lite`. Local emulator ports on this workstation
were Auth 19099, Firestore 18080 and Functions 15001, reached through
`adb reverse` at Android ports 9099, 8080 and 5001 respectively. The build used
`USE_FIREBASE_EMULATORS=true`, `FIREBASE_EMULATOR_HOST=127.0.0.1` and
`FIREBASE_FUNCTIONS_PORT=5001`. One excluded UI warm-up took 3010 ms and returned
`gemini`; local function/Auth initialization was warmed separately first.

| Run | Tap-to-result (ms) | HTTP | Source |
| --- | ---: | ---: | --- |
| 1 | 2531 | 200 | gemini |
| 2 | 3216 | 200 | gemini |
| 3 | 1996 | 200 | gemini |
| 4 | 2146 | 200 | fallback |
| 5 | 1930 | 200 | gemini |
| 6 | 1864 | 200 | gemini |
| 7 | 4401 | 200 | fallback |
| 8 | 2262 | 200 | gemini |
| 9 | 1198 | 200 | gemini |
| 10 | 2598 | 200 | gemini |

Minimum **1198 ms**, median **2204 ms**, maximum **4401 ms**; **8 Gemini / 2
fallback** results. The median meets the <5 s response target in this measured
environment. This does not guarantee that every upstream request produces AI
advice. The recorder did not capture server fallback reasons; no specific cause
is attributed to those two responses.

All ten requests passed the exact anonymous payload check, response and UI
whitelist checks, and visible disclaimer check. The actual default rule engine
flagged only `0025`, leaving the improving `0033` unflagged.

Separate injected failures both displayed deterministic local alternatives and
the disclaimer: unavailable transport **664 ms**; non-responding transport
**4794 ms** tap-to-result (4.5 s client deadline plus UI scheduling). These two
scenarios and the warm-up are excluded from the ten-run statistics. The
Functions test separately passed its 4 s server-abort assertion.

```text
QA_WP07_02_TIMING mode=debug engine=AppPlateauRules warmup=1 runs=10 minMs=1198 medianMs=2204.0 maxMs=4401 gemini=8 fallback=2
QA_WP07_FALLBACK scenario=offline elapsedMs=664 source=fallback whitelist=passed disclaimer=visible
QA_WP07_FALLBACK scenario=stalled elapsedMs=4794 source=fallback whitelist=passed disclaimer=visible
00:42 +1: All tests passed!
```

Validation: Android integration **1/1**, Flutter regression **264/264**, Functions
**11/11**, static analysis clean. No prompt, model generation settings, client
deadline or production application behavior was changed for this result.

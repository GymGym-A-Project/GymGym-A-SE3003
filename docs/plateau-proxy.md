# Plateau explanation proxy (US-14)

The rule engine owns the plateau decision. This proxy only explains an already
detected plateau and suggests 2–3 exercises from a caller-selected catalog subset.
It never writes workouts or changes the rule result. US-14 now supplies the
Android request/result flow; US-13 still owns the deterministic plateau decision.

## HTTP contract

`POST /explainPlateau`, JSON, maximum 32 KiB. Send a Firebase ID token as
`Authorization: Bearer <token>`. The production endpoint uses `europe-west1`.
The UID is verified by Admin Auth but is not added to the prompt. Requests without
a valid token return 401; unsupported methods/types return 405/415 and oversized
requests return 413. Responses use `Cache-Control: no-store`.

```json
{
  "summary": {
    "exercises": [{
      "exerciseId": "0025",
      "sessions": [{"maxWeightKg": 60, "totalVolume": 480}]
    }]
  },
  "allowedExerciseIds": ["0030", "0033", "0003"]
}
```

Both `plateauRequest` in Flutter and `anonymize` in Node project to known IDs and
finite, nonnegative numeric metrics. Nested names, emails, UIDs, dates, routine
names, document IDs, notes and arbitrary fields are excluded rather than copied
recursively. At most 15 exercises and the last 60 metric samples per exercise
are accepted. No prompt, credentials or upstream error details are logged.

Response: `source` (`gemini` or `fallback`), `explanation`, `alternatives` (IDs),
and `disclaimer`; fallback also has a stable `reason`. The HTTP layer adds
`elapsedMs`. Suggestions must be unique, in the bundled 152-ID list, in the
requested subset, and different from the exercises being analyzed. Model output
with fewer than two valid alternatives, missing/oversized explanation,
truncation, blocking, invalid JSON or an HTTP failure yields deterministic
fallback. Fallback uses up to three valid requested IDs in request order; an
invalid request with fewer candidates can return fewer. These are library
choices, not a claim of medical suitability. The client selects alternatives
from the same primary muscle group, excluding exercises already in the current
30-day history. It resolves all display names from the local catalog.

The upstream operation, including body decoding, races a 4,000 ms timer and is
aborted on timeout even if a transport ignores abort. This bounds model wait;
it does **not** guarantee a <5 s end-to-end interaction through network latency,
Auth verification or a cold start. That acceptance measurement remains open.

## Flutter integration and US-13 handoff

`plateau_review.dart` prepares completed workouts in the last 30 days, ordered
oldest first. Future and unfinished sessions are excluded. The local
`PlateauRuleEngine.stalledExerciseIds(sessions, now: now)` adapter returns flagged
exercise IDs. **Berat must implement this interface with the US-13 rule engine
and replace the null `plateauRuleEngineProvider` default.** US-15 is the calendar
story, not this integration. The default null adapter deliberately produces no
plateau claim and no AI request until the real engine is delivered.

The UI renders one result per known flagged exercise. An explicit **Explain
plateau** tap calls `PlateauAdviceClient`; the Firebase ID token goes only in the
Authorization header. The body is rebuilt through `plateauRequest`, never
`WorkoutSession.toJson()`. Bodyweight-only history uses total reps as the numeric
volume metric, matching D-4. A 4,500 ms client deadline covers token retrieval,
connection and response-body decoding. Late token completion cannot start an
HTTP request. Redirects are refused, responses are bounded to 64 KiB and the
per-request HTTP client is closed on completion/timeout.

Missing configuration/authentication, offline/HTTP failures, malformed or
oversized responses, and timeout all show deterministic local catalog
alternatives. They do not change the local rule finding. The app always shows
**Advisory only - not medical or coaching advice** on AI and fallback results.
Alternative buttons open the exercise detail route. In-flight result state is
keyed by UID, exercise, metrics and allowed IDs, so it is discarded when the
account or source finding changes.

Client/widget tests use a fixed **fixture adapter**, explicitly not the US-13
algorithm. These tests demonstrate the integration boundary; they do not claim
that TC-P01-TC-P10 or the complete real-engine analyzer have passed.

### No-billing local demo

Use the existing ignored `functions/.secret.local` for `GEMINI_API_KEY` and
`functions/.env.local` for the server-only `GEMINI_MODEL`. Start Auth, Firestore
and Functions emulators, then launch Android with:

```powershell
flutter run --dart-define=USE_FIREBASE_EMULATORS=true
```

The client uses `http://10.0.2.2:5001/gymgym-a/europe-west1/explainPlateau` by
default on an Android emulator. `FIREBASE_EMULATOR_HOST` and
`FIREBASE_FUNCTIONS_PORT` can override local addressing; adb-reverse setups use
`FIREBASE_EMULATOR_HOST=127.0.0.1`. Plain HTTP is allowed by the client only in
debug emulator mode and only for loopback/Android-host addresses.

A release build makes no production proxy request unless an HTTPS
`PLATEAU_PROXY_URL` is explicitly supplied with `--dart-define`. Without it the
local fallback works. No billing upgrade or production deployment is part of
this student MVP integration. The Gemini key is never a Dart define or APK asset.

## Configuration and release

`GEMINI_API_KEY` is bound through Firebase Secret Manager. `GEMINI_MODEL` is a
server-only string parameter (default inherited from the spike:
`gemini-2.5-flash`); the model can be replaced without editing Flutter. Verify
model availability and latency with the actual project key before release.
Never bundle the Gemini key into the app. Local secrets belong in ignored
`functions/.secret.local`; `.env.*` files are also ignored.

Deployment is a separate release step. Confirm project billing/Blaze readiness,
set the secret interactively and deploy the function when ready:

```powershell
firebase functions:secrets:set GEMINI_API_KEY --project gymgym-a
firebase deploy --only functions:explainPlateau --project gymgym-a
```

These commands were **not run** for this change. No production configuration,
billing or secret was changed. A missing key returns a local fallback when the
function can start; provisioning a bound secret is still required for deployment.

## Verification

### Checkpoint integration verified on 6 December 2026

- Flutter regression: **226/226**, fatal-info analysis and format clean.
- Functions: **11/11**. Existing nested-PII/whitelist tests still pass.
- Android API 36.1 logger acceptance: **1/1**, including confirmation restored
  from native device preferences, offline finish and server sync.
- Android API 36.1 proxy acceptance: **1/1**, with real local Auth/Firestore/
  Functions and the actual local Gemini key. The request returned HTTP 200 and
  `source=gemini`; tap-to-result was **3,515 ms** after warming local function/Auth
  initialization. Request-body assertions exclude session/routine identifiers
  and email. The API key remains server-only and is not logged.

This is one warmed debug integration sample with a fixed fixture rule decision.
It does not close the real US-13 detection, ten-run profile latency criterion,
or production deployment. The two native tests are
`integration_test/workout_logger_test.dart` and
`integration_test/plateau_proxy_test.dart`.

```powershell
cd functions
npm ci
npm test
```

Functions tests now run in CI. They cover catalog parity, nested PII exclusion,
input/output validation, authorization, upstream failure and the real four-second
deadline using a stuck mocked body reader. Flutter tests cover numeric request
projection, local response filtering and the advisory on AI/fallback cards.

The no-Gemini smoke script can run under the Functions/Auth emulators:

```powershell
$env:PLATEAU_FUNCTIONS_HOST='127.0.0.1:5001'
firebase emulators:exec --only "auth,functions" --project demo-gymgym "node scripts/plateau_proxy_smoke.cjs"
```

Use an ignored local secret `GEMINI_API_KEY=local-unused-no-upstream` in
`functions/.secret.local` and `GEMINI_MODEL=gemini-2.5-flash` in
`functions/.env.local` for this smoke run (the Firebase CLI otherwise prompts
for the model parameter). It tests invalid input intentionally, returning before model access;
it creates/deletes a local Auth account and refuses non-loopback emulator hosts.
The unit suite uses injected transports and never calls Gemini.

Verified on 19 November 2026: Flutter **189/189**, clean format/fatal-info
analysis, Functions **11/11**. Real Functions/Auth emulator HTTP assertions
passed (401 anonymous, 200 authenticated fallback). The smoke script exited 0;
Firebase CLI later timed out during emulator shutdown and its wrapper exited 2.
Temporary local configuration/secrets were removed. No live Gemini response,
production deployment, device analyzer integration or <5 s end-to-end timing
was verified.

References: [Firebase parameter and secret configuration](https://firebase.google.com/docs/functions/config-env),
[Gemini structured JSON output](https://ai.google.dev/gemini-api/docs/structured-output).

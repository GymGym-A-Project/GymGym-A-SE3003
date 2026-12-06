# 10 December checkpoint handoff

Status reviewed on 6 December 2026. The review is a progress checkpoint, not a
claim that the full analyzer or final product has been accepted.

## Cagatay's implementation

- CR-04 / #55: every set has a completion control. Invalid values cannot be
  confirmed; hints fill only blank fields. Confirmation survives device draft
  restoration and clears when an input changes. Finishing saves all valid input.
- US-14 / #24: authenticated HTTP client, anonymous metric projection, a 4.5 s
  client deadline, deterministic fallback, bounded responses, local catalog
  links and mandatory advisory UI are connected to the Analyzer screen.
- The rule-engine boundary is ready in `plateau_review.dart`; its default is
  deliberately null. The real US-13 algorithm is still required before the
  normal app can claim a plateau or offer its AI explanation. Integration tests
  use an explicitly labelled fixture decision, not a replacement algorithm.
- The MVP demo uses local Auth/Firestore/Functions emulators. No billing upgrade
  or production Gemini deployment is needed. Secrets stay in ignored local
  files, outside Git and the APK.

## Remaining team work

| Owner | Required handoff before the presentation |
| --- | --- |
| Berat | Implement US-13 / #23 with TC-P01-TC-P10 and the bodyweight reps-growth case. Implement `PlateauRuleEngine` and wire it as the `plateauRuleEngineProvider` default; run the full app with this real adapter. |
| Berat | Measure QA-WP01-06 (< 100 ms catalog) and QA-WP06-04 (< 50 ms history) in profile mode, ten runs each; log device/build, median and scope. Complete real-engine QA-WP07-02/06/08/09 evidence. |
| Dogukan | Review CR-04 first-workout/new-exercise/new-set acceptance and the analyzer handoff. Record any announced Course Change Event with its actual scope and impact; do not invent an event or an approval. |
| Egemen | Review/merge the corrected M3 report PR; update board states, planned-vs-actual dates and the two-week corrective plan from evidence. Prepare at most ten slides or the four required Markdown headings. |
| Whole team | At least two presenters; everyone can explain their own contribution. Open board, one issue-to-PR-to-test example and one deviation before the session. Assign a feedback note-taker. |

Suggested coordination target: integrate and collect evidence by 8 December,
then review the board and rehearse on 9 December. These are proposed preparation
dates, not a retroactive claim that the original deadlines were met.

## Rule-engine interface

```dart
class AppPlateauRules implements PlateauRuleEngine {
  @override
  Set<String> stalledExerciseIds(
    List<WorkoutSession> sessions, {
    required DateTime now,
  }) {
    // Delegate to US-13's tested deterministic implementation.
    // Return known exercise IDs, never an AI decision.
    throw UnimplementedError();
  }
}
```

This snippet documents the interface only; do not register it while it throws.
The integration supplies completed 30-day history in chronological order. Rules
must handle insufficient data and remain local. Only exercise IDs and numeric
metrics are sent to the proxy, on an explicit user tap.

## Evidence and limits

Verified on 6 December: Flutter **226/226**, Functions **11/11**, clean format
and fatal-info analysis. Native Android API 36.1: logger **1/1**, proxy **1/1**.
The proxy run used real local Firebase authentication and a real Gemini response
(HTTP 200, **3,515 ms** tap-to-result after local warm-up) with a labelled fixture
rule decision. Full real-engine acceptance and ten profile samples remain open.

Run `flutter test`, `flutter analyze --fatal-infos`, and `npm test` under
`functions/`. Native acceptance targets are
`integration_test/workout_logger_test.dart` (device confirmation restoration and
offline save) and `integration_test/plateau_proxy_test.dart` (real local HTTP/Auth
with a fixture decision). Run them with `USE_FIREBASE_EMULATORS=true`; see
`plateau-proxy.md` for host configuration.

The client bounds waiting and can show fallback under five seconds. This is not
evidence that every live Gemini explanation succeeds under five seconds; QA's
ten-run real-model profile measurement remains distinct. The existing nested-PII
test already passes; do not assign it again as missing work.

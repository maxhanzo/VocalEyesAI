# Feature 001 Data Model and State Design

## Entities

### CalibrationTarget

One of the nine user-relative directions: `center`, `left`, `right`, `up`, `down`, `upperLeft`,
`upperRight`, `lowerLeft`, and `lowerRight`. Calibration order and verification order are
separate fixed permutations. A prompt is never recognizer input.

### GazeSample

An in-memory domain input produced by the camera boundary.

- `measurement`: the selected representation after the device experiment.
- `timestamp`: controlled in tests and monotonic in live capture.
- `availability`: valid sample or unavailable tracking.
- `orientation`: user-relative orientation resolved at the camera boundary.

Framework image buffers, Vision landmark objects, and raw frames are not domain fields and are
not persisted.

### CalibrationAttempt

One caregiver-started capture for a target: target, status, valid/invalid sample counts,
dispersion, measurement summary, and start/finish times. Status is one of `pending`, `capturing`,
`usable`, `unusable`, or `failed`.

Capture begins with spoken 3, continues through spoken 2 and 1, and finishes at spoken zero.
Initial usability assumptions are at least 30 valid samples during that window, no more than 20%
invalid frames, and dispersion at most 0.12 normalized radius units. These values are subject to
device validation.

### CandidateCaptureSet

The replacement candidate's per-target captures:

- Before a target succeeds: zero active captures.
- After its first usable capture: exactly one active capture.
- Failed retry: previous active capture remains active; the failed outcome is caregiver-visible
  but is not an active candidate capture.
- Successful retry: replaces the target's active capture and invalidates prior candidate
  verification.

The candidate is not the active saved profile until caregiver acceptance and successful save.

### VerificationPrompt

One step in the fixed verification permutation: step index, expected target, attempt count,
mismatch count, and status (`pending`, `matching`, `verified`, `unavailable`, or `unreliable`).
`expectedTarget` is sequence-owned and is not passed to the recognizer.

### RecognitionResult

The recognizer's live output: recognized target, stability count, stable flag, and tracking
status. The recognized target is one of the nine directions, `neutral`, or `unavailable`.

- `center`: valid live tracking stably recognizes intentional center gaze.
- `neutral`: valid live tracking exists, but no direction has stable evidence, including
  insufficient evidence for center.
- `unavailable`: no valid current tracking sample exists because camera, face, or landmark input
  is missing or interrupted.

A stable match requires five consecutive valid outputs for the same direction within approximately
750 ms, with no unavailable sample between outputs. Numeric timing and quality values are
provisional until the physical-iPhone experiment. A mismatch attempt counts once at most;
tracking loss is inconclusive.

### CalibrationProfile

The locally persisted accepted calibration: format/version identifier, creation time, exactly one
accepted capture for each target, selected measurement metadata/threshold set, and verification
acceptance record.

A profile is usable only when it decodes, is compatible with current rules, has all nine active
captures, and has successful all-nine verification.

### ActiveProfile and ReplacementCandidate

These are distinct lifecycle roles:

- `activeProfile`: last successfully saved usable profile; remains available during replacement.
- `replacementCandidate`: draft captures and verification state; may be discarded without
  changing `activeProfile`.

## State transitions

### Diagnostic mode

`FirstLaunch` or `CalibrationRoute` → `DiagnosticReady` → `DiagnosticCapturing(target)` →
`DiagnosticVerification` → `DiagnosticReport`.

Diagnostic mode is development-only and touch-accessible on first launch even when no saved
profile exists. One shared live camera-frame and landmark stream feeds both measurement strategies.
Each strategy receives labeled captures for all nine directions and is then evaluated during a
fresh verification pass. The expected target is stored by the diagnostic coordinator and is not
input to either recognizer. `DiagnosticReport` contains aggregate results per strategy and
direction, including unavailable input; frames and landmark traces are never persisted.

If neither strategy reliably separates all nine directions, the report records the observed
confusion and leaves production measurement selection open.

### Launch

`NoProfile` or `IncompatibleProfile` → `CalibrationReady`

`UsableProfile` → `Communication`

Loading or validation failure produces an actionable caregiver message, not a silent usable state.

`NoProfile + CandidateVerified` → `SavingInitial` → `Communication` on successful first save.
An initial-save failure leaves the candidate available for retry and produces an actionable
caregiver message; there is no prior active profile to replace.

### Capture

`CalibrationReady(target)` → `Prompting(target)` → `Capturing(target)` → one of:

`Capturing(target)` owns the complete spoken countdown and capture window: it starts at spoken 3,
continues through spoken 2 and 1, and finishes at spoken zero. `CountingDown(target)` is not a
separate state; the countdown must not finish before sampling begins.

- `CaptureUsable(target)`: update that target's active candidate capture.
- `CaptureUnusable(target)`: retain any prior active capture and offer retry.
- `CaptureFailed(target)`: retain any prior active capture and offer retry/cancel.

`Repeat(target)` returns to `Prompting(target)` without deleting the prior active capture.

### Verification

`CandidateComplete` → `VerificationPrompting(step)` → `Verifying(step)` → one of. The recognizer
uses the current candidate profile for this transition on both first run and recalibration; it
does not use the previously saved profile when a replacement candidate is being verified:

- `Verified(step)`: retain successful matches for other prompts and advance.
- `Mismatch(step)`: show expected and recognized directions, count one mismatch for the attempt,
  and offer targeted retry.
- `TrackingUnavailable(step)`: leave the prompt pending and offer resume/retry; do not count a
  mismatch.
- `Unreliable(step)`: after three consecutive mismatches, keep acceptance disabled and offer
  targeted retry or recalibration.

A stable targeted retry returns a prompt to `Verified` and clears its warning. The sequence may
continue without restarting.

### Candidate replacement and acceptance

`ActiveProfile + ReplacementCandidate` → `Recalibrating`

`Recalibrating` → `Canceled` or `Failed`: discard candidate; retain active profile and return to
communication.

`Recalibrating` → `CandidateVerified`: enable `Accept Calibration` only after all nine prompts
are stable matches.

`CandidateVerified` → `SavingReplacement` →:

- `Communication` on successful save; replacement becomes active.
- `SaveFailed`: show failure, keep old active profile usable, and allow retry or return to board.

## Invariants

- Prompted direction and recognized direction are separate values.
- Missing landmarks, camera interruption, and unavailable tracking cannot commit a match.
- A target has zero active captures until its first usable capture, then exactly one.
- Failed retries do not remove a last usable capture.
- The old saved profile is not removed before a replacement save succeeds.
- Verification samples are classified against the current candidate, never against the old active
  profile during recalibration.
- Accept Calibration is unavailable until all nine directions are verified for the current
  candidate.
- No state in this model sends gaze or blink events to board selection.

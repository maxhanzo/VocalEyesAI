# Gaze Calibration Contracts

These behavioral contracts are independent of camera framework types, UI rendering, and storage
technology.

## Camera boundary contract

The camera service owns permission, front-camera capture, orientation, mirroring, landmark
extraction, and the selected gaze measurement. It emits either:

- `valid(sample)`, containing user-relative domain coordinates and timestamp; or
- `unavailable(reason)`, containing no coordinates and never implying a direction.

It must not receive the expected verification prompt or emit a board selection or confirmation.

## Diagnostic measurement contract

The development-only diagnostic service consumes one shared live frame and landmark stream and
evaluates both the full-image pupil midpoint and eye-relative pupil position for that same input.
It collects labeled calibration captures for each of the nine directions, then evaluates both
strategies during a fresh verification pass. The expected prompt is recorded by the diagnostic
coordinator and is never passed to either recognizer. It reports aggregate results per strategy
and direction, including unavailable input. Frames and landmark traces remain in memory only and
are not logged, persisted, or sent to analytics.

The diagnostic route may be opened by touch on first launch, including when no saved profile
exists. It is not a production calibration acceptance path.

## Recognizer contract

Input: a stream of valid domain samples and unavailable tracking events, plus a calibration
profile. Output: `neutral`, one of the nine directions, or `unavailable`.

The recognizer derives output solely from live input and the supplied current candidate profile.
On first run and recalibration, verification supplies the candidate being tested, never the
previously saved active profile. It does not accept an expected target, prompt index, or caregiver
request. Outputs are unambiguous: `center` is stable intentional center gaze; `neutral` is valid
tracking without a stable direction, including insufficient evidence for center; `unavailable` is
no valid current sample because camera, face, or landmark input is missing or interrupted. A
stable match is five consecutive valid outputs for the same direction within the initial 750 ms
assumption, with no unavailable event between them. Numeric thresholds remain subject to
physical-iPhone evidence.

## Verification contract

The verification coordinator owns a fixed nine-direction permutation distinct from calibration.
It records expected target from the prompt sequence, recognized target from the recognizer,
tracking status, attempt outcome (stable match, mismatch, or inconclusive tracking loss), and
mismatch count capped at one per caregiver-started attempt.

It marks a direction verified only for a stable match. It retains successful matches while a
different prompt is retried. Three consecutive mismatches mark the prompt unreliable, show both
directions, and block acceptance. A stable targeted retry clears the warning.

## Profile repository contract

The repository exposes load, validate, save an initial accepted profile, save replacement, and
recovery operations through a
domain-facing contract. Saving an accepted replacement is transactional: either the replacement
becomes the usable active profile, or the previous active profile remains unchanged and the
caller receives a failure suitable for a caregiver-facing message.

The repository must not persist camera frames, landmark traces, composed messages, or spoken
messages. A profile is usable only after compatibility validation, nine active captures, and
successful all-nine verification.

## Capture timing contract

The capture window begins with the spoken 3, continues through spoken 2 and 1, and finishes at
spoken zero. Initial sample-count, invalid-rate, dispersion, and timing values are provisional
experiment assumptions rather than final product thresholds.

## Candidate isolation test contract

Deterministic tests must seed an existing saved profile A and a distinct current candidate B,
provide live samples that match B but not A, and assert that verification uses B. Before caregiver
acceptance, A must remain unchanged and usable; a failed replacement save must also leave A active.

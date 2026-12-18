# Feature 001 Validation Quickstart

This guide validates the feature after implementation. It separates deterministic tests from
physical-iPhone evidence and does not define implementation tasks.

## Prerequisites

- Open the `VocalEyesAI` scheme in Xcode.
- Use the configured iOS 18.6 deployment target.
- Have a physical iPhone with a front camera for camera scenarios.
- Use a clean profile store for first-run scenarios and prepared valid, incompatible, and corrupt
  profile fixtures for routing and recovery tests.
- Keep the existing `VocalEyesView` landscape board and joystick available.
- Create the unit-test target, register it in the `VocalEyesAI` test plan, then verify a smoke test
  is discovered and executed in that order. The audit found no existing unit-test target and zero
  tests in the active test plan.

## Deterministic validation

Run the configured test target and verify:

1. A target begins with zero active captures; its first usable capture creates exactly one.
2. Capture starts with spoken 3, continues through spoken 2 and 1, and finishes at spoken zero;
   timing/quality thresholds remain provisional.
3. An unusable first attempt leaves zero active captures and offers retry.
4. A failed retry preserves the last usable capture; a successful retry replaces it.
5. A successful candidate replacement invalidates prior verification and requires all nine
   directions again.
6. Verification against candidate B with saved profile A uses B's recognition behavior, leaves A
   unchanged before acceptance, and does not silently fall back to A.
7. A prompt of up plus stable recognized input of left records one mismatch and does not change
   the recognized result to up.
8. Center is a stable intentional center result; neutral is valid tracking without a stable
   direction; unavailable has no valid current tracking sample.
9. Tracking loss is unavailable/inconclusive, not a mismatch, and cannot enable acceptance.
10. Three consecutive mismatches mark one prompt unreliable; a stable targeted retry clears it.
11. `Accept Calibration` is unavailable until all nine prompts have stable matches.
12. First-run acceptance saves the candidate profile locally and supports a retry with an
    actionable message if the initial save fails.
13. Canceled/failed replacement and failed replacement save preserve the previous profile and
   return an actionable failure to the caregiver.
14. Missing, corrupt, incomplete, or incompatible profiles route to calibration; usable profiles
    route to the board.
15. The GA joystick regression remains unchanged: Up → confirm → Right → confirm produces G;
    Upper-left → confirm → Left → confirm produces A, with expected highlights and reset after
    each letter.

## Earliest diagnostic-iPhone checkpoint

The earliest runnable diagnostic checkpoint is after the diagnostic build chain is complete:
shared dual-measurement frame pipeline, first-launch diagnostic route, and diagnostic collection
and reporting. Test-target setup is independent and is not required for this checkpoint.

1. Build and run the app on a physical iPhone using the configured deployment target.
2. On first launch with no saved profile, tap the development-only **Diagnostic** entry.
3. Grant front-camera permission and select the full-image pupil-midpoint and eye-relative
   measurements.
4. Capture center, left, right, up, down, upper-left, upper-right, lower-left, and lower-right
   using the spoken 3–2–1–0 window for each strategy from the same live frames.
5. Run a fresh verification pass in the diagnostic order, including one deliberate prompt/input
   mismatch to confirm the prompt does not bias either recognizer.
6. Repeat in both landscape orientations and include small head movements.
7. Review aggregate results per strategy and direction, including unavailable input. Do not export
   frames or landmark traces.

## Highest-risk physical-iPhone experiment

Run this before finalizing measurement and thresholds. The spoken capture window runs from 3
through zero; all numeric quality and stability thresholds below remain provisional:

1. Start with no usable profile and grant front-camera permission.
2. Test the current full-image pupil midpoint and the eye-relative measurement under the same
   protocol and from the same live frames.
3. For center, up, down, left, and right, hold the gaze through the capture window and then make
   small head translations and rotations while holding it.
4. Test adjacent diagonal boundaries, especially upper-left versus up and left, then all four
   diagonals.
5. Repeat the full matrix in both supported landscape orientations and record whether user-left
   remains user-left after mirroring and orientation handling.
6. Record valid-sample rate, dispersion, stable-match latency, confusion pairs, unavailable
   tracking, and whether a stable direction remains stale after tracking loss.

**Device-only conclusions:** whether all nine directions are separable, whether orientation and
mirroring are correct, whether small head movements are tolerated, and which measurement and
thresholds are suitable for the user. If neither strategy reliably separates all nine directions,
record the confusion and leave the production choice open.

## Physical-iPhone end-to-end procedure

1. Launch without a usable profile; confirm CalibrationView opens.
2. Complete all nine calibration targets, including a failed capture and a retry. Confirm the
   failed retry does not destroy a prior usable capture.
3. Verify using the fixed order, deliberately request up while the user supplies stable left,
   and confirm the UI shows “Requested up, recognized left” and one mismatch.
4. Demonstrate tracking loss during verification; confirm unavailable is visible and the prompt
   remains pending.
5. Complete stable matches for all nine directions. Confirm Accept Calibration becomes available
   only then; tap it and enter VocalEyesView.
6. Relaunch and confirm the board opens directly.
7. Tap Calibrate, then cancel or force a failed replacement/save. Confirm the previous profile
   remains usable and the caregiver sees the failure.
8. Repeat with a successful replacement and confirm it is used after relaunch.
9. Run the GA joystick sequence and record joystick regression evidence separately from camera
   evidence.

## Evidence record

For each run record device model, OS version, orientation, measurement candidate, threshold set,
target order, valid-sample rate, dispersion, stable-match latency, confusion pairs, tracking-loss
behavior, and whether the result is simulated or physical-device evidence. Do not record frames,
landmark traces, composed messages, or spoken messages.

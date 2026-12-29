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
- For camera observability, use a phone mount or caregiver-held position that lets the caregiver
  see the person's face and the app display at the same time.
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
8. Verification prompts begin in the cardinal-first order left, right, up, down. After each
   attempt, the caregiver can retry or advance; advancing an inconclusive or mismatched prompt
   leaves it pending and does not block the next cardinal direction.
9. After the down attempt, the compact cardinal summary shows one result each for left, right,
   up, and down. For example, left/right stable match, up stable mismatch detected as down, and
   down inconclusive leave Accept Calibration unavailable.
10. Center is a stable intentional center result; neutral is valid tracking without a stable
   direction; unavailable has no valid current tracking sample.
11. Tracking loss is unavailable/inconclusive, not a mismatch, and cannot enable acceptance.
12. Three consecutive mismatches mark one prompt unreliable; a stable targeted retry clears it.
13. `Accept Calibration` is unavailable until all nine prompts have stable matches.
14. First-run acceptance saves the candidate profile locally and supports a retry with an
    actionable message if the initial save fails.
15. Canceled/failed replacement and failed replacement save preserve the previous profile and
   return an actionable failure to the caregiver.
16. Missing, corrupt, incomplete, or incompatible profiles route to calibration; usable profiles
    route to the board.
17. The GA joystick regression remains unchanged: Up → confirm → Right → confirm produces G;
    Upper-left → confirm → Left → confirm produces A, with expected highlights and reset after
    each letter.

## Earliest observability-iPhone checkpoint

The smallest next build to run is the observability slice after T006c. It is intentionally before
any production threshold change. It must show whether a failure occurs at camera framing, face
detection, eye/pupil landmarks, measurement availability, or direction classification. It must
also show the same camera preview and marker state during Calibration and Diagnostic; test-target
setup remains independent.

1. Build and run the app on a physical iPhone using the configured deployment target.
2. On first launch with no saved profile, open the caregiver positioning step. The app requests
   camera permission when this preview first starts; grant it to continue.
3. Move the stand around the person's comfortable resting position and confirm that the face is
   inside the guide. Observe the front-camera image, face guide, eye markers, pupil markers, and
   explicit tracking state before confirming the position.
4. Tap the development-only **Diagnostic** entry; it starts its own active analysis session and
   uses that session for the Diagnostic preview.
5. Confirm that Diagnostic shows the requested direction separately from each strategy's live
   recognized direction and unavailable state.
6. Capture center, left, right, up, down, upper-left, upper-right, lower-left, and lower-right
   using the spoken 3–2–1–0 window from the same live frames.
7. Run a fresh verification pass in the diagnostic order, including one deliberate prompt/input
   mismatch. Record whether the prompt remains separate from both recognizers.
8. Repeat the physical check with eyes moving while the head remains still, then with the head
   moving slightly while gaze stays on one target. Record the first failing stage and aggregate
   results only. Do not export frames or landmark traces.

## Highest-risk physical-iPhone experiment

Run this before finalizing measurement and thresholds. The spoken capture window runs from 3
through zero; all numeric quality and stability thresholds below remain provisional:

1. Start with no usable profile and grant front-camera permission.
2. Complete positioning at the person's comfortable resting position. If the face is out of
   frame, eyes are unavailable, or head movement is excessive, record that state before trying to
   capture.
3. Test the current full-image pupil midpoint and the eye-relative measurement under the same
   protocol and from the same live frames.
4. For center, up, down, left, and right, compare eyes moving with the head still against slight
   head movement while gaze remains on one target.
5. Test adjacent diagonal boundaries, especially upper-left versus up and left, then all four
   diagonals.
6. Repeat the full matrix in both supported landscape orientations and record whether user-left
   remains user-left after mirroring and aspect-fill coordinate conversion.
7. Record aggregate valid-sample rate, dispersion, stable-match latency, confusion pairs,
   unavailable tracking, and the first failing stage. Confirm that markers clear rather than
   remaining stale after tracking loss.

**Device-only conclusions:** whether all nine directions are separable, whether orientation and
mirroring are correct, whether small head movements are tolerated, and which measurement and
thresholds are suitable for the user. If neither strategy reliably separates all nine directions,
record the confusion and leave the production choice open.

## Physical-iPhone end-to-end procedure

1. Launch without a usable profile; confirm CalibrationView opens.
2. Complete the caregiver positioning step at a comfortable resting position. Confirm the
   preview, face guide, eye/pupil markers, and explicit tracking state are visible before GO.
3. Complete all nine calibration targets, including a failed capture and a retry. Confirm the
   failed retry does not destroy a prior usable capture.
4. Verify using the fixed order, deliberately request up while the user supplies stable left,
   and confirm the UI shows “Requested up, recognized left” and one mismatch.
5. Demonstrate tracking loss during verification; confirm unavailable is visible, markers clear,
   and the prompt
   remains pending.
6. Complete stable matches for all nine directions. Confirm Accept Calibration becomes available
   only then; tap it and enter VocalEyesView.
7. Relaunch and confirm the board opens directly.
8. Tap Calibrate, repeat positioning, then cancel or force a failed replacement/save. Confirm the previous profile
   remains usable and the caregiver sees the failure.
9. Repeat with a successful replacement and confirm it is used after relaunch.
10. Run the GA joystick sequence and record joystick regression evidence separately from camera
   evidence.
11. In development Diagnostic, complete at least one labeled capture and one verification hold.
    Tap **Export Diagnostic Session**, choose **Save to Files** in the iOS share sheet, and retain
    the `VocalEyesAI-Diagnostic-Session-v1-<timestamp>.json` file. Confirm that the JSON contains
    aggregate measurements, candidate revisions, calibration references, both classifier outcomes,
    and failed or inconclusive attempts, but no frames, landmark traces, eye crops, or messages.
12. With the same labeled candidate still active, tap **Repeat L/C/R** and hold left, center, and
    right in sequence. Confirm each completed row shows its fresh full-image and eye-relative mean
    beside the original reference and that the candidate revision has not changed.
13. During each hold, follow the **Hold steadily** cue. Diagnostic uses the latest eight usable
    samples and requires six matching provisional winners for a rolling stable result; a brief
    excursion should return to the prior stable direction, while an ambiguous hold remains
    inconclusive. Treat these interval and support values as provisional until device evidence is
    reviewed.

## Evidence record

In Diagnostic, complete four holds and confirm every completed hold remains in the history with
requested target, nine-direction result, five-direction result, usable/received counts,
positioning status, and the actual inconclusive reason. For a left hold, compare the eye-relative
mean with the calibrated left and up references; record both coordinates and distances before
changing thresholds. Confirm that the same hold samples feed both direction comparisons.

For each run record device model, OS version, orientation, measurement candidate, threshold set,
target order, valid-sample rate, dispersion, stable-match latency, confusion pairs, tracking-loss
behavior, eyes-moving/head-still versus head-moving/gaze-held condition, first failing stage, and
whether the result is simulated or physical-device evidence. Do not record frames, landmark
traces, composed messages, or spoken messages.

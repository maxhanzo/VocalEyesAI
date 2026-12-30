# Feature 002 Verification Quickstart

## Prerequisites

- A build with an accepted, compatible Feature 001 eye-relative profile.
- A physical iPhone in one of the supported landscape orientations for device checks.
- The caregiver can reach the existing board, Calibrate, and the mode control by touch.
- The existing `VocalEyesAITests` target is registered in the `VocalEyesAI` scheme/test plan.
  Runtime test discovery remains pending until T002 actually runs the smoke test.

## Earliest runnable physical build: Checkpoint A

This is the first build to install, after task T015. It is runnable as soon as stable eye-relative
6-of-8 output drives `look(_:)`, touch still drives `confirm()`, and the existing test target's
smoke test has been discovered and run; no eyelid implementation is needed.

1. Cold-launch with the compatible saved profile. The app must enter `VocalEyesView` directly and
   start/acquire the active camera analysis session; do not open Calibration first.
2. Leave the joystick arrows untouched. Use gaze alone at **up** until the upper-middle block is
   highlighted, then tap the existing confirmation control. The block must
   remain blue and identifiable; text must still be empty.
3. Hold gaze at **right** until a fresh stable letter candidate appears. Tap confirm. The board
   must append exactly one `G` and clear highlights.
4. Repeat: hold **up**, tap confirm, then continue looking up while fresh post-confirmation camera
   samples establish a new stable **up**, and tap confirm. The board must append exactly one `F`.
5. Verify the optional map regression with upper-left then left to append exactly one `A`.
6. Repeat GA and F in the other supported landscape orientation.

Record the actual iPhone behavior separately from deterministic test results: gaze stability,
tracking loss, orientation, and whether the fresh second `up` is visibly reacquired.

## Checkpoint B: long-blink device check

1. Enable hands-free mode and confirm the joystick is hidden. Start at the default 800 ms; adjust
   only within 600–1200 ms if the caregiver is testing the provisional range.
2. Hold a stable block direction, close the eyes for less than the threshold, and reopen. Confirm
   no selection or text change.
3. Hold a stable block direction, close continuously for at least the threshold, and reopen.
   Confirm one locked block, no text change, and no repeat confirmation while still closed.
4. Acquire a fresh stable letter direction, perform another qualifying closure, and reopen.
   Confirm one appended letter and cleared highlights.
5. Cause tracking loss while closed before reopening. Confirm a visible unavailable/inconclusive
   state and no confirmation.
6. After the caregiver mode control exists from T014 and mode-switch cancellation is complete at
   T028, switch mode while closed. Confirm the pending gesture and active selection cancel while already
   composed text remains.
7. Verify F specifically: first `up` blink locks the block; after reopening, wait for a new stable
   `up` window, then blink again. The old block hold must not select F.

These checks require the iPhone because eyelid evidence, glasses/reflections, camera interruption,
frame timestamps, and closure/reopening quality cannot be established by unit tests. The test
suite still provides deterministic coverage for the same transitions.

## Deterministic test expectations

- Stable gaze plus touch covers G, A, and F, including stage-one locked highlight and stage-two
  reset.
- A 799 ms closure is inconclusive; an 800 ms observed closure commits once on reopening.
- Unavailable tracking before reopening cancels the pending gesture.
- Mode switching cancels pending closure and selection but preserves composed text.
- Center and missing/neutral input never confirm.

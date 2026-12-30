# Hands-free Spelling Contracts

## Gaze input contract

The camera/recognition service exposes the current compatible profile's eye-relative stable
output. The output contains a direction, timestamp, phase-independent measurement, and enough
availability information to distinguish a usable direction from neutral or unavailable input.
It does not receive or publish an expected prompt.

The board input owner subscribes once while VocalEyesView is active, forwards a usable stable
direction to `VocalEyesViewModel.look(_:)`, and cancels the subscription on route exit, mode
switch, or deactivation. Reopening the screen creates one new subscription only.

## Eyelid input contract

The camera service publishes `EyelidObservation` values from the same active analysis session as
gaze. `closed` requires observed eyelid evidence with valid tracking. `unavailable` covers missing
face/eye landmarks, camera interruption, and insufficient evidence; it never means open. Events
carry camera timestamps and are ordered by frame sequence.

The blink state machine owns a pending gesture and its cancellation. It starts only with a stable
pre-closure candidate, measures `reopenedAt - closedAt`, and emits one confirmation on observed
reopening when the duration meets the caregiver-selected minimum. The default is 800 ms; the
allowed provisional range is 600–1200 ms. It emits no confirmation at threshold crossing alone.

## Board contract

- `look(_:)` is the sole selection operation for joystick and gaze.
- `confirm()` is the sole commit operation for touch and long blink.
- Stage one locks whichever selected block, preserves its blue highlight, and does not change
  text.
- Stage two appends the selected letter exactly once and clears highlights.
- Center is a valid look direction but not a confirmation.
- A stale candidate, unavailable input, or canceled pending gesture cannot confirm.

## Caregiver and lifecycle contract

Calibrate and mode switching remain touch-accessible. Switching mode or leaving the route cancels
the pending blink and active selection, while preserving already composed text. The caregiver
mode keeps the existing joystick visible; hands-free mode hides it.

The coordinator owns route changes. The camera service owns the analysis session. The board input
owner owns Combine subscriptions/tasks and documents cancellation on backgrounding, interruption,
mode switch, and screen reopening.

## Test contract

Tests inject profile-compatible eye-relative measurements, timestamps, gaze availability, eyelid
events, and a controllable clock. Tests must be able to observe `look`, `confirm`, phase token,
locked block, composed text, and highlight reset without starting a camera.

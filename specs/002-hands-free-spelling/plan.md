# Implementation Plan: Hands-free Spelling

**Branch**: `002-hands-free-spelling` | **Date**: 2026-12-29 | **Spec**: [spec.md](spec.md)

## Summary

Feature 002 adds gaze-driven board selection to the existing patient-side board in two independently testable checkpoints. The first connects the accepted Feature 001 eye-relative rolling 6-of-8 recognizer to `VocalEyesViewModel.look(_:)` while touch continues to call `confirm()`. The second adds a camera-owned eyelid event stream and a timestamped long-blink state machine that calls the same `confirm()` operation only after observed reopening.

The plan preserves the Becker board mapping, joystick behavior, caregiver recovery, and calibration acceptance rules. It does not retune gaze thresholds. A selection-phase token and sample boundary make the repeated-direction F sequence explicit: the second `up` must be a fresh stable result after the first confirmation, not a carry-over from the block hold.

## Technical Context

**Language/Version**: Swift, using the deployment target configured by the existing Xcode project  
**Primary Dependencies**: SwiftUI, Combine, Vision, AVFoundation, Foundation; existing eye-relative calibration and `CalibrationRollingStability`  
**Storage**: Existing accepted local `CalibrationProfile`; no frames, landmarks, eyelid traces, or composed messages persisted  
**Testing**: Existing `VocalEyesAITests` target in the `VocalEyesAI` scheme and `VocalEyesAI.xctestplan`, deterministic injected gaze/eyelid events, and physical-iPhone checks; the target and test-plan registration are verified, while runtime discovery remains pending until the smoke test actually runs
**Target Platform**: iPhone-only, both supported landscape orientations  
**Project Type**: SwiftUI mobile application using MVVM and the existing app composition root  
**Performance Goals**: Consume the active camera stream without blocking the main actor and avoid duplicate delivery when the board is reopened  
**Constraints**: Camera and Vision services remain in Data/Infrastructure; board interpretation, selection phases, confirmation rules, and test clocks remain framework-independent; thresholds remain provisional where the spec says so  
**Scale/Scope**: One patient-side board, one accepted nine-direction profile, one active camera session, two input modes, and two delivery checkpoints

## Constitution Check

| Gate | Plan result |
|---|---|
| Authoritative board mapping | Pass. `BeckerBoard` remains the mapping used by `look(_:)`, joystick rendering, and gaze input. |
| Domain/UI and framework separation | Pass. Gaze and eyelid domain events enter at the camera boundary; Vision and AVFoundation do not enter board logic. |
| Dependency ownership | Pass. The composition root injects profile, streams, clock, and input orchestration. Camera ownership remains separate from navigation. |
| Presentation state | Pass. `VocalEyesViewModel` owns selection/mode state and exposes derived highlights. |
| Recovery and privacy | Pass. Touch Calibrate and caregiver mode remain available; only calibration data is persisted. |
| Verification | Pass. Deterministic tests cover selection, blink timing, loss, cancellation, and phase boundaries, with physical-iPhone evidence at both checkpoints. |

No constitution exception is required.

## Existing implementation and ownership map

| Concern | Current source and symbol | Feature 002 responsibility |
|---|---|---|
| Board map | `VocalEyesAI/Domain/BeckerBoard.swift`, `BeckerBoard.BlockPosition.letters` | Preserve unchanged; use for joystick and gaze. |
| Direction values | `VocalEyesAI/Domain/EyeMovement.swift` | Preserve; center remains a gaze-only direction. |
| Selection and composition | `VocalEyesAI/Features/Communication/VocalEyesViewModel.swift`, `look(_:)`, `confirm()` | Add input orchestration around these methods; do not duplicate board interpretation. |
| Joystick | `VocalEyesAI/Features/Communication/JoystickView.swift` | Preserve for caregiver testing; hide only in hands-free mode. |
| Board presentation | `VocalEyesAI/Features/Communication/VocalEyesView.swift` and subviews | Derive locked-block and letter highlights from the same ViewModel selection. |
| Accepted profile | `VocalEyesAI/Domain/Calibration.swift`, `CalibrationProfile.isCompatibleWithCurrentRecognizer` | Reject missing/legacy full-image profiles and require compatible eye-relative profiles. |
| Production recognizer | `CalibrationCandidateRecognizer` plus `CalibrationRollingStability` | Reuse the eye-relative measurement and rolling 6-of-8 rule used by Feature 001. |
| Camera analysis | `VocalEyesAI/Infrastructure/Camera/CameraCalibrationCaptureService.swift`, `CameraPreviewFrame` | Continue producing eye-relative measurements; add eyelid evidence at this boundary. |
| Composition/navigation | `VocalEyesAI/App/AppCoordinator.swift`, `VocalEyesAI/ContentView.swift` | Inject services and stop/cancel streams on route changes. |

## Checkpoints and dependency order

The existing `VocalEyesAITests` target is reused. `VocalEyesAI.xcscheme` references it for
testing, and `VocalEyesAI.xctestplan` contains it as the sole test target. The implementation
must run the smoke test and confirm discovery before treating the target as executable; it must
not create a duplicate test target.

### Checkpoint A: gaze selection plus touch confirmation

Build through the point where the normal cold-launch communication route acquires the camera
session, delivers the accepted profile's eye-relative rolling 6-of-8 output to the board input
owner, and a stable output calls `look(_:)`. Touch buttons continue to call `confirm()`.

This is the earliest physical-iPhone build for spelling with gaze and touch. The exact installable
checkpoint is after task T015: the production gaze stream is wired to the existing board and the
US1 deterministic tests pass. With an accepted Feature 001 profile, the caregiver can verify:

1. Stable `up` gaze highlights the upper-middle block; touch confirm locks that block, leaves text unchanged, and keeps the blue block highlight visible.
2. A fresh stable `right` gaze selects G; touch confirm appends exactly one G and clears the highlights.
3. Stable `up` followed by touch confirm locks the block; after the phase boundary, a new stable `up` followed by touch confirm selects and appends F exactly once.
4. The same two-stage path produces A from upper-left then left.

No eyelid recognition is required for this checkpoint. The joystick remains available as a caregiver regression path.

### Checkpoint B: long-blink confirmation

After Checkpoint A passes, add eyelid observation, the timestamped closure state machine, and hands-free mode. Physical testing must establish whether the device can distinguish:

- **observed closure**: a usable face/eye observation immediately before closure, a subsequent observation with eyelid evidence indicating closure, monotonically increasing frame timestamps, and a later usable observation indicating reopening; and
- **unavailable tracking**: missing face/eye landmarks, camera interruption, or no eyelid evidence on a frame. Unavailable tracking cannot start or complete a blink and cancels a pending closure if it occurs before reopening.

The default minimum closure is 800 ms and the caregiver-adjustable range is 600–1200 ms. Duration is `reopenTimestamp - closedTimestamp` from camera timestamps, not a sleep or wall-clock estimate. A qualifying closure confirms the last stable pre-closure candidate exactly once on observed reopening; it does not confirm when the minimum is crossed. The minimum touch-accessible mode control is available by the Checkpoint A build; the physical mode-switch cancellation check is deferred until mode-switch cancellation is complete at T028.

## State and sample-boundary design

The domain state machine is described in [data-model.md](data-model.md). The important boundary is:

`blockSelection --confirm--> lockedBlock(letterSelection, phaseToken+1)`

At that transition the recognizer's rolling buffer, provisional winner, and stable candidate are cleared or tagged with the new selection phase. Only samples whose sequence number or timestamp is after the new phase boundary may establish the next stable candidate. Thus an old stable `up` hold cannot select F by itself. The second confirmation appends the letter once and returns to `blockSelection` with highlights cleared.

## Deterministic verification plan

- Inject a compatible nine-direction profile and a controllable rolling-stability stream. Assert that gaze calls `look(_:)`, touch calls `confirm()`, and the stage-one/stage-two state and text behavior match the clarified wording.
- Inject `up`, touch confirm, then only pre-boundary `up` samples; assert F is not committed. Inject six-of-eight new `up` samples after the phase token, touch confirm, and assert exactly one F.
- Inject an open observation, a closure lasting 799 ms, and reopening; assert no confirmation.
- Inject an open observation, closure at timestamp T, frames while closed, reopening at `T + 800 ms`; assert one confirmation and no second confirmation from additional closed frames.
- Inject closure followed by unavailable tracking before reopening; assert the pending gesture is canceled and no confirmation occurs.
- Switch mode during closure; assert pending gesture and active selection are canceled while already composed text remains.
- Assert center gaze updates the live candidate but never calls `confirm()`, and missing or neutral input cannot commit.

The existing `VocalEyesAITests` target is present and registered in the shared scheme and test
plan. T002 must still run the smoke test and record runtime discovery before the test target is
treated as executable.

## Physical-iPhone checks

### Checkpoint A

- Install the build with a previously accepted compatible profile.
- Enter the board, leave caregiver touch controls available, and repeat in both supported landscape orientations.
- Perform `up` + touch confirm, `right` + touch confirm and inspect G; repeat `up` + touch confirm, fresh `up` + touch confirm and inspect F; perform upper-left/left for A.
- Confirm first confirmation leaves text unchanged with the locked block visible; second appends once and clears highlights. Record actual gaze quality as device evidence.

### Checkpoint B

- Enable hands-free mode and set 800 ms first; adjust only within 600–1200 ms if needed.
- Hold `up`, close for less than the threshold, reopen, and confirm no action.
- Hold `up`, close for at least the threshold, keep closure continuous, reopen, and confirm one block lock; repeat with a fresh stable direction and confirm one letter append.
- Interrupt tracking while closed before reopening; confirm no action and visible recovery.
- Switch mode while closed; confirm the pending gesture and selection clear while composed text remains.
- For F, verify the second `up` is visibly reacquired after the first confirmation and is not produced by the old hold.

Outstanding device checks are eyelid landmark quality under the user's lighting and glasses, actual closure/reopening timestamps, threshold suitability, tracking interruption behavior, and equivalence of both landscape orientations.

## Project Structure

### Documentation

```text
specs/002-hands-free-spelling/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   └── hands-free-spelling-contract.md
└── tasks.md                 # created later by $speckit-tasks; not created here
```

### Eventual source changes

```text
VocalEyesAI/
├── App/                         # composition and route lifecycle
├── Core/Domain/Models/          # gaze, eyelid, selection-phase state
├── Core/Domain/Protocols/       # gaze/eyelid input contracts
├── Features/Communication/     # existing board and ViewModel
└── Infrastructure/Camera/      # Vision/AVFoundation event conversion
```

Current repository paths are retained while files are migrated only when this feature changes them.

## Complexity Tracking

No constitution violations or additional architectural projects are proposed.

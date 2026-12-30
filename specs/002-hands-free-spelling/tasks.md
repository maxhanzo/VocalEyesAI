---
description: "Feature 002 implementation task list"
---

# Tasks: Hands-free Spelling

**Input**: Design documents from `specs/002-hands-free-spelling/`

**Prerequisites**: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/hands-free-spelling-contract.md`, and `quickstart.md`

**Checkpoint A**: The earliest installable physical-iPhone build is after **T015**. It must use the accepted eye-relative Feature 001 profile, drive gaze selection through `look(_:)`, retain touch confirmation through `confirm()`, and pass the US1 tests for GA and F. Eyelid implementation is not required for this checkpoint.

## Phase 1: Setup and test-target verification

**Purpose**: Reuse the current Xcode test target and establish a runnable test baseline.

- [X] T001 Inspect `VocalEyesAI.xcodeproj/xcshareddata/xcschemes/VocalEyesAI.xcscheme` and `VocalEyesAI.xcodeproj/VocalEyesAI.xctestplan`; confirm the existing `VocalEyesAITests` target is registered for the `VocalEyesAI` scheme and record the configured deployment target without creating a second target.
- [ ] T002 Add or update the Feature 002 smoke test in `VocalEyesAITests/Feature002TestTargetSmokeTests.swift` using the existing `VocalEyesAITests` target, then run the `VocalEyesAI` scheme test plan and record whether Xcode discovers and executes it; leave runtime discovery unmarked until it actually runs.

## Phase 2: Foundational input and lifecycle contracts

**Purpose**: Establish the shared production input boundary before story-specific behavior.

- [X] T003 [P] Define the injectable gaze-only input contract in `VocalEyesAI/Core/Domain/Protocols/HandsFreeInputStreaming.swift`, keeping expected prompts outside recognizer inputs and exposing cancellation ownership per `contracts/hands-free-spelling-contract.md`; defer eyelid/blink contracts to US2.
- [X] T004 [P] Add gaze/selection domain models `GazeInput`, `SelectionPhase`, `StableGazeCandidate`, and `ConfirmationRequest` in `VocalEyesAI/Core/Domain/Models/HandsFreeInput.swift`; cite `data-model.md` fields `GazeInput.direction`, `GazeInput.measurement`, `GazeInput.sampleSequence`, `GazeInput.timestamp`, `GazeInput.availability`, `SelectionPhase.token`, `SelectionPhase.boundarySequence`, and `StableGazeCandidate.phaseToken`.
- [X] T005 [P] Add a controllable timestamp source and deterministic event fixtures in `VocalEyesAI/Core/Domain/Models/HandsFreeTestFixtures.swift`; keep camera frames, landmarks, eyelid observations, and composed text in memory only as required by `data-model.md` invariants.
- [X] T006 Implement the gaze-and-touch board-input owner in `VocalEyesAI/Features/Communication/HandsFreeInputCoordinator.swift`, subscribing once to the active gaze stream, routing stable gaze to `VocalEyesViewModel.look(_:)`, routing touch confirmation to `confirm()`, and canceling the gaze subscription on route exit, backgrounding, interruption, and reopening; defer eyelid subscription work to US2.
- [X] T007 [P] Add the gaze-only camera observation adapter in `VocalEyesAI/Infrastructure/Camera/CameraCalibrationCaptureService.swift` and `VocalEyesAI/Core/Domain/Models/TrackingStatus.swift`, exposing existing eye-relative measurements and availability to the board stream without adding eyelid conversion; eyelid work is deferred to US2.

## Phase 3: User Story 1 - Gaze selection with touch confirmation (Priority: P1) 🎯 MVP

**Goal**: Use the accepted Feature 001 eye-relative rolling 6-of-8 recognizer to select board directions while touch calls the existing confirmation path.

**Independent Test**: With a compatible accepted profile and injected stable gaze, compose G, A, and F using gaze selection plus touch confirmation. Stage one locks whichever selected block, preserves its blue highlight, and leaves text unchanged. Stage two appends exactly one letter and clears highlights. Center, unavailable input, and stale samples do not confirm.

### Tests for User Story 1

- [X] T008 [P] [US1] Add deterministic gaze-to-board tests in `VocalEyesAITests/Communication/GazeTouchCheckpointATests.swift` proving stable eye-relative output calls `look(_:)`, touch calls `confirm()`, center never confirms, and unavailable or neutral input cannot commit.
- [X] T009 [P] [US1] Add deterministic GA and F interaction tests in `VocalEyesAITests/Communication/GazeTouchCheckpointATests.swift` covering up/touch → locked block, right/touch → one G/reset, upper-left/left → one A/reset, and up/touch → fresh up/touch → one F/reset.
- [X] T010 [P] [US1] Add phase-isolation tests in `VocalEyesAITests/Communication/GazeTouchCheckpointATests.swift` that queue pre-confirmation up samples, confirm the block, prove queued samples cannot contribute to letter selection, then feed new post-boundary up samples and verify F without requiring the user to look away.

### Implementation for User Story 1

- [X] T011 [US1] Inject the accepted `CalibrationProfile`, production eye-relative `CalibrationCandidateRecognizer`, and `CalibrationRollingStability` into `VocalEyesAI/Features/Communication/HandsFreeInputCoordinator.swift`; wire the normal cold-launch communication route through `VocalEyesAI/App/AppCoordinator.swift` and `VocalEyesAI/ContentView.swift` so a compatible saved profile enters `VocalEyesView`, starts or acquires the camera analysis session, delivers live eye-relative samples to the board input owner, and uses the existing `look(_:)` and `confirm()` operations. Cover route exit, backgrounding, and reopening so only one subscription delivers samples; reject missing/incompatible profiles and keep the prompt independent from classification.
- [X] T012 [US1] Implement phase-scoped rolling-window ownership in `VocalEyesAI/Features/Communication/HandsFreeInputCoordinator.swift`; reset or invalidate the window, provisional winners, and stable candidate at each confirmed phase change using the new `SelectionPhase` token and sample boundary from `data-model.md`.
- [X] T013 [US1] Integrate caregiver touch confirmation and gaze selection with the existing `look(_:)` and `confirm()` methods in `VocalEyesAI/Features/Communication/VocalEyesViewModel.swift`, deriving locked-block and letter highlights from the single selection state and preserving stage-one text/highlight behavior.
- [X] T014 [US1] Update `VocalEyesAI/Features/Communication/VocalEyesView.swift` and `VocalEyesAI/Features/Communication/JoystickView.swift` so the caregiver confirmation control, a minimum touch-accessible caregiver/hands-free mode control, and the existing joystick arrows remain available without changing the board map while gaze selection is active.
- [ ] T015 [US1] Build the `VocalEyesAI` scheme, run the discovered `VocalEyesAITests` test plan, and verify the Checkpoint A installation path in `specs/002-hands-free-spelling/quickstart.md`: accepted profile → gaze/touch GA → gaze/touch F, including locked block highlight, unchanged stage-one text, one-letter stage-two append, and highlight reset.

**Checkpoint**: Install after T015 for the first physical-iPhone build. Verify GA and F with gaze selection and touch confirmation before starting blink work.

## Phase 4: User Story 2 - Long-blink confirmation (Priority: P1)

**Goal**: Confirm the last stable pre-closure candidate exactly once on observed reopening using timestamped eyelid evidence.

**Independent Test**: Inject a stable pre-closure candidate, an observed closure with no usable pupil-gaze measurement, and observed reopening at 800 ms; assert one confirmation. Separately lose eyelid evidence before reopening and assert zero confirmations. Cover short blink, sustained closure, mode switch, touch/blink deduplication, and F's fresh post-boundary up.

### Tests for User Story 2

- [ ] T016 [P] [US2] Add eyelid/blink contracts and models in `VocalEyesAI/Core/Domain/Protocols/HandsFreeInputStreaming.swift` and `VocalEyesAI/Core/Domain/Models/HandsFreeInput.swift`; define `EyelidObservation.state`, `EyelidObservation.timestamp`, `PendingLongBlink.phaseToken`, `PendingLongBlink.closedAt`, `PendingLongBlink.minimumDuration`, `PendingLongBlink.invalidated`, and `PendingLongBlink.consumed` exactly as specified in `data-model.md`.
- [ ] T017 [P] [US2] Add camera-boundary eyelid observation conversion in `VocalEyesAI/Infrastructure/Camera/CameraCalibrationCaptureService.swift` and `VocalEyesAI/Core/Domain/Models/TrackingStatus.swift`; distinguish observed `open`/`closed` evidence from `unavailable` missing landmarks, interruption, or insufficient eyelid evidence without exposing Vision types to Domain.
- [ ] T018 [P] [US2] Add deterministic long-blink timing tests in `VocalEyesAITests/Communication/LongBlinkConfirmationTests.swift` for a 799 ms short blink, an observed closed interval of exactly 800 ms with no usable pupil-gaze measurement after closure, one confirmation on reopening, and no repeat from additional closed frames; cite `data-model.md` fields `EyelidObservation.state`, `EyelidObservation.timestamp`, `PendingLongBlink.closedAt`, and `PendingLongBlink.minimumDuration`.
- [ ] T019 [P] [US2] Add deterministic cancellation tests in `VocalEyesAITests/Communication/LongBlinkUnavailableTrackingTests.swift` proving eyelid evidence loss before reopening cancels the pending gesture with zero confirmations, and proving camera interruption/missing landmarks are unavailable rather than open.
- [ ] T020 [P] [US2] Add deterministic mode-switch and deduplication tests in `VocalEyesAITests/Communication/LongBlinkLifecycleTests.swift` proving mode switch cancels pending closure and selection while preserving composed text, touch plus blink cannot confirm the same phase twice, and stream subscriptions are canceled exactly once on route change/reopen.
- [ ] T021 [P] [US2] Add deterministic blink F tests in `VocalEyesAITests/Communication/LongBlinkRepeatedDirectionTests.swift` proving the first up blink locks the block, pre-boundary samples cannot select F, and a fresh post-confirmation stable up followed by a second blink appends F once without looking away.

### Implementation for User Story 2

- [ ] T022 [US2] Implement the timestamped long-blink state machine in `VocalEyesAI/Features/Communication/LongBlinkConfirmationCoordinator.swift`; start only from observed closure with a stable pre-closure candidate, measure camera `reopenedAt - closedAt`, require the 800 ms default/provisional 600–1200 ms range, and confirm only on observed reopening.
- [ ] T023 [US2] Integrate `EyelidObservation` events from `CameraCalibrationCaptureService` into `HandsFreeInputCoordinator.swift`, preserving the candidate when pupil measurement becomes unavailable during closure, canceling on unavailable eyelid evidence before reopening, and preventing repeated confirmations from one sustained closure.
- [ ] T024 [US2] Add caregiver threshold controls and visible unavailable/inconclusive feedback in `VocalEyesAI/Features/Communication/VocalEyesView.swift` and `VocalEyesAI/Features/Communication/VocalEyesViewModel.swift`, with default 800 ms and touch-adjustable provisional bounds of 600–1200 ms.
- [ ] T025 [US2] Add hands-free mode routing and camera lifecycle integration in `VocalEyesAI/App/AppCoordinator.swift` and `VocalEyesAI/ContentView.swift`, ensuring the active analysis session is owned separately from navigation and subscriptions stop on route changes or backgrounding; the minimum touch-accessible mode control from T014 must be usable before the Checkpoint B blink test.

**Checkpoint**: Run all US2 deterministic tests, then perform the physical long-blink checks in `quickstart.md`, including closure with unavailable pupil gaze, observed reopening at 800 ms, tracking loss before reopening, mode switch, deduplication, and repeated-direction F.

## Phase 5: User Story 3 - Caregiver recovery and mode control (Priority: P2)

**Goal**: Preserve joystick testing, touch recovery, and safe profile access while hands-free input is unavailable.

**Independent Test**: Switch between caregiver testing and hands-free mode, verify joystick visibility and unchanged selection behavior, open Calibrate by touch, and cancel a pending gesture without losing already composed text.

### Tests for User Story 3

- [ ] T026 [P] [US3] Add caregiver-mode tests in `VocalEyesAITests/Communication/CaregiverModeRecoveryTests.swift` proving joystick visibility in caregiver mode, joystick GA behavior, hands-free joystick hiding, touch Calibrate access, and cancellation of active selection on mode switch while preserving composed text.
- [ ] T027 [P] [US3] Add invalid-profile recovery tests in `VocalEyesAITests/Communication/HandsFreeProfileRecoveryTests.swift` proving missing, invalid, or incompatible profiles cannot start hands-free recognition and leave caregiver calibration access available; this completes the mode-switch cancellation test prerequisite after the control exists from T014.

### Implementation for User Story 3

- [ ] T028 [US3] Add explicit caregiver/hands-free mode state and mode-switch cancellation in `VocalEyesAI/Features/Communication/VocalEyesViewModel.swift`, clearing transient selection and pending blink while retaining composed text; the physical mode-switch check runs only after this task.
- [ ] T029 [US3] Update `VocalEyesAI/Features/Communication/VocalEyesView.swift` and `VocalEyesAI/Features/Communication/JoystickView.swift` to hide joystick controls only in hands-free mode and keep Calibrate/mode controls touch-accessible.
- [ ] T030 [US3] Wire profile validation and recovery routing in `VocalEyesAI/App/AppCoordinator.swift` and `VocalEyesAI/Features/Calibration/CalibrationViewModel.swift`, preserving the accepted profile during canceled or failed recalibration and preventing incompatible profiles from entering hands-free mode.

**Checkpoint**: Verify caregiver recovery remains usable when gaze, eyelid evidence, or the accepted profile is unavailable.

## Phase 6: Polish and cross-cutting verification

- [ ] T031 [P] Update `specs/002-hands-free-spelling/quickstart.md` with actual build/test/device evidence after Checkpoints A and B, distinguishing deterministic, joystick, simulated-input, and physical-iPhone results.
- [ ] T032 [P] Review `VocalEyesAI/Features/Communication/HandsFreeInputCoordinator.swift`, `VocalEyesAI/Features/Communication/LongBlinkConfirmationCoordinator.swift`, and camera services for explicit task/subscription ownership, cancellation, duplicate-delivery prevention, and privacy-safe diagnostics.
- [ ] T033 Build affected targets, run the configured lint checks and `VocalEyesAI.xctestplan`, and record any outstanding physical-iPhone checks without changing gaze or blink thresholds in `specs/002-hands-free-spelling/quickstart.md`.

## Dependencies and execution order

### Phase dependencies

- Setup T001–T002 must establish/reconfirm the existing `VocalEyesAITests` target and test-plan registration; runtime discovery remains pending until T002 actually runs.
- Foundational T003–T007 must complete before US1. T007 is gaze-only; eyelid/blink work begins in US2 at T016 and cannot block Checkpoint A.
- US1 T008–T015 is the MVP and produces the earliest installable Checkpoint A build.
- US2 T016–T025 depends on the shared gaze input path from US1 but is independently testable with injected events; its physical mode-switch check waits for US3 T028.
- US3 T026–T030 depends on the board input owner and profile validation; the minimum touch-accessible mode control exists from T014, and T028 completes its cancellation behavior before the physical check.
- Polish T031–T033 follows the desired checkpoints.

### User story dependencies

- **US1**: depends on foundational input contracts; no eyelid behavior required.
- **US2**: depends on US1's board input owner and phase boundaries; its deterministic tests can be prepared in parallel with late US1 implementation, but eyelid conversion and subscriptions do not block T015.
- **US3**: depends on the board input owner and existing coordinator; caregiver-mode tests can be prepared in parallel with US2 timing tests, while the physical mode-switch check follows T029.

## Parallel execution examples

### Setup/foundation

```text
T001 target/test-plan inspection → T002 smoke/discovery test
T003 gaze-only contract
T004 gaze/selection domain models
T005 deterministic fixtures
T006 gaze board-input owner
T007 gaze-only camera adapter
```

### User Story 1

```text
T008 gaze selection tests
T009 GA/F spelling tests
T010 phase-boundary tests
```

### User Story 2

```text
T016 eyelid/blink contracts and models
T017 camera-boundary eyelid conversion
T018 timing tests
T019 unavailable-tracking tests
T020 lifecycle/deduplication tests
T021 repeated-direction blink tests
```

### User Story 3

```text
T024 caregiver-mode tests
T025 invalid-profile tests
```

## Implementation strategy

1. Reuse and verify the existing test target (T001–T002).
2. Build the gaze input boundary and lifecycle ownership (T003–T006).
3. Deliver US1 as the MVP, stopping after T015 for the first physical-iPhone checkpoint.
4. Add timestamped blink confirmation and run its deterministic tests before device testing.
5. Finish caregiver recovery and mode controls, then run cross-cutting build/lint/device evidence.

All tasks follow the required checklist format: checkbox, sequential ID, optional `[P]`, story
label for story tasks, and an explicit repository path.

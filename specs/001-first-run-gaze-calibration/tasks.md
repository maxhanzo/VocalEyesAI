---

description: "Implementation tasks for Feature 001"
---

# Tasks: First-Run Gaze Calibration and Recovery

**Input**: Design documents from `specs/001-first-run-gaze-calibration/`

**Prerequisites**: `plan.md`, `spec.md`, `research.md`, `data-model.md`, `contracts/gaze-calibration-contract.md`, and `quickstart.md`

**Scope**: First-run calibration, live verification, safe caregiver recovery, and profile reuse. Gaze-to-board selection and long-blink confirmation remain Feature 002.

## Phase 1: Setup and Diagnostic Risk Gate

**Purpose**: Create the test target in dependency order and build a development-only diagnostic mode that can run the two-measurement physical experiment before production recognition is selected.

- [X] T001 Create the `VocalEyesAITests` unit-test target, link it to the existing project-configured iOS deployment target, and add its test source group in `VocalEyesAI.xcodeproj/project.pbxproj`
- [X] T002 Register the `VocalEyesAITests` bundle in the `VocalEyesAI` test plan at `VocalEyesAI.xctestplan`, depending on T001 and preserving the existing application scheme
- [X] T003 Add a smoke test, verify Xcode discovers and executes it through the `VocalEyesAI` test plan, and record the discovery result in `VocalEyesAITests/Feature001TestTargetSmokeTests.swift`
- [X] T004 [P] Implement a development-only shared live camera-frame pipeline that feeds both `FullImagePupilMidpointMeasurement` and `EyeRelativePupilMeasurement` from the same front-camera frames and landmarks, retaining frames and landmark traces in memory only, in `VocalEyesAI/Core/Data/Camera/DiagnosticMeasurementService.swift`
- [X] T005 Implement the development-only diagnostic route and caregiver-accessible entry from first launch, including the no-saved-profile case, without changing normal production routing, in `VocalEyesAI/App/Navigation/AppCoordinator.swift`, `VocalEyesAI/ContentView.swift`, and `VocalEyesAI/UI/Views/DiagnosticView/DiagnosticView.swift`
- [X] T006 Implement diagnostic capture and fresh-verification collection for all nine labeled directions, keeping the expected verification prompt outside both recognizers and reporting aggregate results per strategy and direction, including unavailable input, in `VocalEyesAI/Core/Domain/UseCases/DiagnosticMeasurementUseCase.swift` and `VocalEyesAI/UI/Views/DiagnosticView/DiagnosticViewModel.swift`
- [X] T006a Add a caregiver positioning state for the person's comfortable resting position and explicit `face out of frame`, `eye landmarks unavailable`, and provisional `excessive head movement` outcomes, with deterministic state tests and recovery guidance in `VocalEyesAI/Core/Domain/Models/TrackingStatus.swift`, `VocalEyesAI/Core/Domain/UseCases/PositioningUseCase.swift`, and `VocalEyesAITests/Diagnostic/PositioningStateTests.swift`
- [X] T006b Add a shared camera-preview frame contract and centralized mirrored/aspect-fill/landscape coordinate transform. Render the front-camera image, face guide, and current eye/pupil markers from the same session and processed frames used by Calibration and Diagnostic; clear markers on tracking loss and keep frames/landmarks in memory only in `VocalEyesAI/Core/Data/Camera/CameraPreviewFrame.swift`, `VocalEyesAI/Core/Data/Camera/CameraCoordinateMapper.swift`, `VocalEyesAI/Features/Calibration/CalibrationView.swift`, and `VocalEyesAI/UI/Views/DiagnosticView/DiagnosticView.swift`
- [X] T006c Add separate Diagnostic requested-direction, full-image live-recognition, eye-relative live-recognition, unavailable, and first-failing-stage aggregate displays. Add deterministic overlay/stream tests and preserve the expected prompt outside both recognizers in `VocalEyesAI/UI/Views/DiagnosticView/DiagnosticViewModel.swift` and `VocalEyesAITests/Diagnostic/DiagnosticObservabilityTests.swift`
- [ ] T007 Run the physical-iPhone comparison only after T004–T006c: collect labeled calibration captures for both strategies from the same live frames, then run a fresh verification pass in both supported landscape orientations. For each target compare eyes-moving/head-still with slight-head-movement/gaze-held, recording aggregate valid rate, dispersion, latency, confusions, unavailable input, and first failing stage in `specs/001-first-run-gaze-calibration/research.md`
- [ ] T008 Decide the production measurement and provisional threshold set only from T007 evidence in `specs/001-first-run-gaze-calibration/research.md`; if neither strategy reliably separates all nine directions, record the observed confusion and leave the production choice open rather than selecting one by assumption

**Checkpoint**: After T006c, install the observability build on an iPhone and run the exact procedure in `quickstart.md`; T007 and T008 are the physical-evidence gate and do not block independent domain, recovery, or persistence work.

## Phase 2: Foundational Domain, Presentation, and Baseline Persistence

**Purpose**: Establish constitution-compliant domain boundaries, shared presentation state, lifecycle ownership, and enough profile persistence for US1 to run end to end. Use provisional thresholds until T008.

- [ ] T009 [P] Create `ViewState<Value>` with exactly `idle`, `loading`, `loaded(Value)`, and `failed(String)` in `VocalEyesAI/UI/Shared/ViewState.swift`, and add compile/tests proving no additional cases are introduced
- [ ] T010 [P] Define the nine-target model and `GazeSample.measurement`, `GazeSample.timestamp`, `GazeSample.availability`, and `GazeSample.orientation` with their `data-model.md` constraints in `VocalEyesAI/Core/Domain/Models/CalibrationTarget.swift` and `VocalEyesAI/Core/Domain/Models/GazeSample.swift`
- [ ] T011 [P] Define `CalibrationAttempt.target`, `CalibrationAttempt.status`, `CalibrationAttempt.validSampleCount`, `CalibrationAttempt.invalidSampleCount`, `CalibrationAttempt.dispersion`, `CalibrationAttempt.measurementSummary`, `CalibrationAttempt.startedAt`, and `CalibrationAttempt.finishedAt` from `data-model.md` in `VocalEyesAI/Core/Domain/Models/CalibrationAttempt.swift`
- [ ] T012 [P] Define `CandidateCaptureSet` and its zero-or-one active-capture invariant from `data-model.md` in `VocalEyesAI/Core/Domain/Models/CandidateCaptureSet.swift`
- [ ] T013 [P] Define `CalibrationProfile.formatVersion`, `CalibrationProfile.createdAt`, `CalibrationProfile.captures`, `CalibrationProfile.measurementMetadata`, `CalibrationProfile.thresholdSet`, and `CalibrationProfile.verificationAcceptance` from `data-model.md` in `VocalEyesAI/Core/Domain/Models/CalibrationProfile.swift`
- [ ] T014 [P] Define `VerificationPrompt.stepIndex`, `VerificationPrompt.expectedTarget`, `VerificationPrompt.attemptCount`, `VerificationPrompt.mismatchCount`, `VerificationPrompt.status`, and `RecognitionResult.recognizedTarget`, `RecognitionResult.stabilityCount`, `RecognitionResult.isStable`, and `RecognitionResult.trackingStatus` from `data-model.md` in `VocalEyesAI/Core/Domain/Models/VerificationPrompt.swift` and `VocalEyesAI/Core/Domain/Models/RecognitionResult.swift`
- [ ] T015 Define domain-facing camera, speech, clock, recognizer, calibration repository, profile-validation, and navigation-event contracts in `VocalEyesAI/Core/Domain/Protocols/`, keeping expected prompts out of recognizer inputs and expressing camera conditions through service contracts
- [ ] T016 Implement deterministic capture-window transitions in `VocalEyesAI/Core/Domain/UseCases/CalibrationCaptureUseCase.swift`, with `Capturing(target)` owning spoken 3 through spoken zero and with an explicit owner/cancellation path
- [ ] T017 Implement prompt-independent recognition and verification transitions, including center, neutral, unavailable, stable match, mismatch, tracking loss, targeted retry, and candidate-profile use, in `VocalEyesAI/Core/Domain/UseCases/GazeRecognitionUseCase.swift` and `VocalEyesAI/Core/Domain/UseCases/CalibrationVerificationUseCase.swift`
- [ ] T018 Implement baseline local profile encoding/versioning, load, compatibility validation, and first accepted-profile save through the replaceable repository contract in `VocalEyesAI/Core/Data/LocalStore/CalibrationProfileStore.swift`, `VocalEyesAI/Core/Data/Repositories/Local/LocalCalibrationProfileRepository.swift`, and `VocalEyesAI/Core/Domain/UseCases/ValidateCalibrationProfileUseCase.swift`
- [ ] T019 [P] Add deterministic tests for target models, all four `GazeSample` fields, center/neutral/unavailable, stable-match timing, and `Capturing(target)` sampling from spoken 3 through spoken zero in `VocalEyesAITests/Domain/GazeCalibrationDomainTests.swift` and `VocalEyesAITests/Domain/CalibrationCaptureWindowTests.swift`
- [ ] T020 [P] Add deterministic baseline profile tests for absent, valid, incomplete, incompatible, and corrupt profiles plus first accepted-profile save in `VocalEyesAITests/Profile/BaselineProfileRepositoryTests.swift`
- [ ] T021 [P] Add deterministic candidate-isolation tests that seed saved profile A and candidate B, feed live samples matching B only, and prove A remains unchanged and usable before acceptance in `VocalEyesAITests/Domain/CandidateIsolationTests.swift`
- [ ] T022 [P] Add deterministic lifecycle tests for cancellation and reopening calibration, proving returning to calibration does not duplicate camera, speech, timer, task, or Combine event delivery in `VocalEyesAITests/Lifecycle/CalibrationReopenLifecycleTests.swift`
- [ ] T023 Define explicit ownership, main-actor presentation updates, Combine subscription cancellation, camera-session stop/resume, speech cancellation, and screen-reopening behavior in `VocalEyesAI/App/Navigation/AppCoordinator.swift`, `VocalEyesAI/UI/Views/CalibrationView/CalibrationViewModel.swift`, and `VocalEyesAI/Core/Data/Camera/CameraGazeService.swift`

**Checkpoint**: The test target runs, baseline profile load/save exists, domain logic is deterministic, and recovery/verification work can proceed without device evidence.

## Phase 3: User Story 1 - Calibrate and Verify a New User (Priority: P1) 🎯 MVP

**Goal**: A caregiver can capture all nine directions, verify live recognition independently from prompts, accept the candidate, save it, and enter the existing board.

**Independent Test**: With no usable profile, use simulated camera and speech events to complete all nine captures, deliberately prompt `up` while supplying stable `left`, complete all nine stable matches, accept the profile, and route to `VocalEyesView`.

### Tests for User Story 1

- [ ] T024 [P] [US1] Add deterministic tests for nine-direction capture, center and diagonals, usable-capture quality assumptions, zero-to-one active capture transitions, and failed/successful retry behavior in `VocalEyesAITests/Calibration/CalibrationCaptureUseCaseTests.swift`
- [ ] T025 [P] [US1] Add deterministic verification tests proving the prompt is independent from live recognition, one mismatch is counted for prompted `up` with stable `left`, all nine stable matches are required, and a candidate replacement invalidates prior verification in `VocalEyesAITests/Calibration/CalibrationVerificationUseCaseTests.swift`
- [ ] T026 [P] [US1] Add deterministic presentation tests for target prompt, GO, spoken 3–2–1–0 countdown, live result, unavailable tracking, and caregiver-only Accept Calibration in `VocalEyesAITests/Calibration/CalibrationViewModelTests.swift`
- [ ] T027 [US1] Add an end-to-end simulated first-run test using the baseline repository from T018, from no profile through accepted save and board routing, in `VocalEyesAITests/Navigation/FirstRunCalibrationRoutingTests.swift`

### Implementation for User Story 1

- [ ] T028 [US1] Implement candidate capture and retry orchestration using `CalibrationAttempt.*` and `CandidateCaptureSet` constraints from `data-model.md` in `VocalEyesAI/Core/Domain/UseCases/CalibrationCaptureUseCase.swift`
- [ ] T029 [US1] Implement the selected production camera boundary from front-camera orientation/mirroring and Vision landmarks into domain samples in `VocalEyesAI/Core/Data/Camera/CameraGazeService.swift`, using T008 only if a production strategy was supported by evidence
- [ ] T030 [US1] Implement spoken target prompts and the owned 3–2–1–0 countdown with completion and cancellation in `VocalEyesAI/Core/Data/Speech/SpeechPromptService.swift`
- [ ] T031 [US1] Implement `CalibrationViewModel` with `@Published private(set)` main-actor `ViewState` and meaningful loaded calibration/verification state in `VocalEyesAI/UI/Views/CalibrationView/CalibrationViewModel.swift`
- [ ] T032 [US1] Update `CalibrationView` to render target progress, capture outcomes, live recognized direction, tracking loss, retry guidance, and caregiver-only Accept Calibration in `VocalEyesAI/UI/Views/CalibrationView/CalibrationView.swift`
- [ ] T033 [US1] Assemble and inject clock, camera, speech, recognizer, repository, and use cases from the composition root in `VocalEyesAI/App/CompositionRoot/AppCompositionRoot.swift`
- [ ] T034 [US1] Route first launch with no usable profile to calibration and route accepted first-run calibration to the existing board through the Combine-based Coordinator in `VocalEyesAI/App/Navigation/AppCoordinator.swift` and `VocalEyesAI/ContentView.swift`

**Checkpoint**: US1 runs end to end with simulated input and baseline persistence. Physical camera recognition remains subject to T007–T008 evidence.

## Phase 4: User Story 2 - Recover from Unusable Capture or Tracking (Priority: P1)

**Goal**: The caregiver receives actionable recovery feedback for permission denial, unusable capture, tracking loss, repeated mismatches, and cancellation.

**Independent Test**: Simulate unavailable camera/landmarks, failed capture, failed retry, tracking loss, three mismatches, and cancellation; confirm no unavailable state commits a capture or verification.

- [ ] T035 [P] [US2] Add deterministic tests for permission denial, missing landmarks, interruption, cancellation, and actionable recovery messages in `VocalEyesAITests/Recovery/CameraRecoveryTests.swift`
- [ ] T036 [P] [US2] Add deterministic tests proving failed retries preserve the last usable capture and verification mismatch while successful retries replace the capture and require reverification in `VocalEyesAITests/Recovery/CalibrationRetryTests.swift`
- [ ] T037 [P] [US2] Add deterministic tests for unavailable tracking, mismatch counting, three consecutive mismatches, requested/recognized display, targeted retry, and warning clearance in `VocalEyesAITests/Recovery/VerificationRecoveryTests.swift`
- [ ] T038 [US2] Implement camera permission, interruption, missing-face, missing-eye, and incomplete-landmark mapping to `unavailable(reason)` in `VocalEyesAI/Core/Data/Camera/CameraGazeService.swift`
- [ ] T039 [US2] Implement retry, failure, cancellation, and candidate-verification invalidation in `VocalEyesAI/Core/Domain/UseCases/CalibrationCaptureUseCase.swift` and `VocalEyesAI/Core/Domain/UseCases/CalibrationVerificationUseCase.swift`
- [ ] T040 [US2] Implement caregiver-facing `ViewState.failed(String)` messages and next actions in `VocalEyesAI/UI/Views/CalibrationView/CalibrationViewModel.swift` and `VocalEyesAI/UI/Views/CalibrationView/CalibrationView.swift`
- [ ] T041 [US2] Verify camera sessions, timers, speech, tasks, and Combine subscriptions stop, cancel, or resume correctly across navigation, backgrounding, and interruption in `VocalEyesAI/Core/Data/Camera/CameraGazeService.swift`, `VocalEyesAI/Core/Data/Speech/SpeechPromptService.swift`, and `VocalEyesAI/App/Navigation/AppCoordinator.swift`

**Checkpoint**: Simulated recovery is deterministic, unavailable input cannot commit state, and reopening does not duplicate events.

## Phase 5: User Story 3 - Reuse and Replace a Profile Safely (Priority: P1)

**Goal**: A usable profile is reused on relaunch, recalibration preserves it, and a verified replacement becomes active only after a successful save.

**Independent Test**: Load profile fixtures, relaunch, start touch recalibration, cancel or fail replacement, then verify successful replacement and failed-save rollback.

- [ ] T042 [P] [US3] Add repository fixture tests for usable, missing, malformed, incomplete, incompatible, and unverified profiles using `CalibrationProfile.*` from `data-model.md` in `VocalEyesAITests/Profile/CalibrationProfileRepositoryTests.swift`
- [ ] T043 [P] [US3] Add transactional replacement tests proving the active profile remains unchanged until replacement save succeeds and remains usable after save failure in `VocalEyesAITests/Profile/TransactionalProfileReplacementTests.swift`
- [ ] T044 [P] [US3] Add routing tests for direct board launch, touch recalibration, cancel, failed replacement, and successful replacement in `VocalEyesAITests/Navigation/ProfileRecoveryRoutingTests.swift`
- [ ] T045 [P] [US3] Add the GA joystick regression test for block highlight/confirmation, letter highlight/confirmation, and reset in `VocalEyesAITests/Communication/JoystickGARegressionTests.swift`
- [ ] T046 [US3] Extend the local repository with transactional replacement and rollback while retaining the active profile on cancel or save failure in `VocalEyesAI/Core/Data/Repositories/Local/LocalCalibrationProfileRepository.swift` and `VocalEyesAI/Core/Data/LocalStore/CalibrationProfileStore.swift`
- [ ] T047 [US3] Update profile validation and `RepositoryError` presentation for replacement load/save failures in `VocalEyesAI/Core/Domain/UseCases/ValidateCalibrationProfileUseCase.swift` and `VocalEyesAI/UI/Views/CalibrationView/CalibrationViewModel.swift`
- [ ] T048 [US3] Update Coordinator and composition-root routing for direct board launch, touch recalibration, active-profile preservation, and replacement activation in `VocalEyesAI/App/Navigation/AppCoordinator.swift` and `VocalEyesAI/App/CompositionRoot/AppCompositionRoot.swift`
- [ ] T049 [US3] Add a visible, touch-accessible Calibrate control to the existing landscape board and publish its navigation request from the screen ViewModel in `VocalEyesAI/UI/Views/VocalEyesView/VocalEyesView.swift` and `VocalEyesAI/UI/Views/VocalEyesView/VocalEyesViewModel.swift`
- [ ] T050 [US3] Preserve the authoritative board mapping and existing GA joystick behavior while migrating touched board files to `VocalEyesAI/UI/Views/VocalEyesView/Subviews/` and `VocalEyesAI/Core/Domain/Models/BeckerBoard.swift`

**Checkpoint**: Profile reuse, replacement rollback, and GA joystick behavior are independently verified; gaze and blink remain disconnected from board selection.

## Phase 6: Polish and Verification

- [ ] T051 [P] Run the complete deterministic suite through the `VocalEyesAI` test plan and record discovery/execution results in `specs/001-first-run-gaze-calibration/quickstart.md`
- [ ] T052 [P] Execute the physical-iPhone end-to-end calibration, verification, relaunch, recovery, orientation, and tracking-loss procedures and label results as device-verified in `specs/001-first-run-gaze-calibration/quickstart.md`
- [ ] T053 [P] Audit Data privacy and cancellation paths to confirm frames, landmark traces, composed messages, and spoken messages are not persisted or logged in `VocalEyesAI/Core/Data/` or `VocalEyesAI/Core/Domain/`
- [ ] T054 Run the configured lint checks and build/test affected targets with the project-configured deployment target, recording results in `specs/001-first-run-gaze-calibration/quickstart.md`

## Dependencies and Execution Order

### Phase Dependencies

- **Setup**: T001 → T002 → T003. T004–T006 form an independent diagnostic-build chain and may proceed while test setup is pending.
- **Physical evidence**: T004 → T005 → T006 → T006a → T006b → T006c → T007 → T008. T008 may leave production measurement and thresholds open if neither strategy reliably separates all nine directions.
- **Foundational**: T009–T017 and T018–T023 can use provisional thresholds and proceed while T007–T008 are pending. T018 must complete before US1 acceptance can save a profile.
- **US1**: Depends on foundational domain contracts and T018. T029 depends on T008 for production strategy selection; simulated US1 work can proceed before T008.
- **US2**: Depends on foundational contracts and can proceed while device evidence is pending.
- **US3**: Depends on T018 for baseline profile behavior; replacement and rollback work remains in US3 and can proceed while device evidence is pending.
- **Polish**: Depends on the desired user stories and the relevant physical/device checks.

### Parallel Opportunities

- T004–T006 can proceed independently of T001–T003. T006a–T006c are the observability slice and must complete before T007.
- T009–T017 can be split by domain boundary; T019–T023 can proceed once their contracts are stable.
- US2 and US3 can proceed while T007–T008 are pending.
- US1 tests T024–T026 can proceed in parallel; T027–T034 then integrate them with baseline persistence.

## Exact Diagnostic Checkpoint

The smallest next build for diagnosing the physical failure is **T006c**. Use this procedure:

1. Build and run the app on a physical iPhone after T006c using the existing project deployment target.
2. On first launch with no saved profile, complete positioning at the person's comfortable resting position, then choose the development-only **Diagnostic** entry.
3. Confirm the front-camera image, face guide, eye/pupil markers, and explicit tracking state are visible and that markers clear on tracking loss.
4. Grant front-camera permission and select the full-image and eye-relative strategies for comparison.
5. For each of the nine labeled directions, start a capture and hold the gaze through spoken 3, 2, 1, and zero.
6. Complete a fresh verification pass in the diagnostic order, deliberately supplying live input that differs from the displayed prompt at least once; compare the requested direction with each separate live strategy output.
7. Repeat eyes-moving/head-still and slight-head-movement/gaze-held observations in both landscape orientations.
8. Review aggregate results per strategy and direction, including unavailable input and the first failing stage, without exporting frames or landmark traces.

## Implementation Strategy

### MVP First

1. Complete T001–T003 in order and independently build the diagnostic chain T004–T006c.
2. Run T007 and record T008 before selecting production measurement thresholds.
3. Complete foundational domain and baseline persistence work.
4. Complete US1 with simulated input and enter the existing board.

### Incremental Delivery

1. Add US2 recovery and lifecycle guarantees.
2. Add US3 replacement, rollback, direct relaunch, and Calibrate control.
3. Run the GA joystick regression and complete physical-device verification.
4. If T007 shows neither strategy is reliable, preserve the diagnostic evidence and leave production selection open; do not manufacture a threshold decision.

## Notes

- `[P]` marks work that has no dependency on an incomplete task or shared file conflict.
- All Data implementations use the constitution-required `VocalEyesAI/Core/Data/` paths.
- The existing landscape board and joystick remain the behavioral reference; gaze-to-board selection and blink confirmation are Feature 002.

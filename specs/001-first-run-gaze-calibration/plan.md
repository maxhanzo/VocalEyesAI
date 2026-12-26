# Implementation Plan: First-Run Gaze Calibration and Recovery

**Branch**: `001-first-run-gaze-calibration` | **Date**: 2026-12-18 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/001-first-run-gaze-calibration/spec.md`

**Note**: This template is filled in by the `$speckit-plan` command; its definition describes the execution workflow.

## Summary

Deliver first-run calibration and caregiver verification for nine user-relative gaze directions,
with safe candidate replacement and recovery. The highest-risk work is an on-device experiment:
determine whether the front camera can distinguish all nine directions using the current
full-image pupil midpoint or an eye-relative measurement before selecting the production
measurement path. The expected verification prompt is an independent test input; the recognizer
emits only live recognition or unavailable tracking.

The first physical-iPhone run showed that capture counts alone are not diagnostically sufficient.
The next build therefore adds observability before any threshold change: caregiver positioning at
a comfortable resting position, a preview from the same camera session used for analysis,
aligned face/eye/pupil overlays, explicit tracking states, and separate requested/live strategy
outputs.

## Technical Context

<!--
  ACTION REQUIRED: Replace the content in this section with the technical details
  for the project. The structure here is presented in advisory capacity to guide
  the iteration process.
-->

**Language/Version**: Swift 5.0, using the project-configured deployment target iOS 18.6

**Primary Dependencies**: SwiftUI, Combine, AVFoundation, Vision, AVFAudio, and existing local
profile storage; preserve the existing landscape VocalEyesView and joystick.

**Storage**: Locally persisted calibration profile with a replaceable repository contract and
transactional replacement semantics.

**Testing**: Add a unit-test target because the audit found one application target, zero tests,
and no existing unit-test target. Create it in the order target creation → test-plan registration
→ smoke-test discovery and execution. Use it for deterministic domain, state-machine, profile,
and service-contract tests; use physical-iPhone verification for camera recognition and orientation.

**Target Platform**: iPhone, using the existing iOS 18.6 deployment target; simulator and
physical iPhone are used for their appropriate evidence.

**Project Type**: SwiftUI mobile assistive-communication app.

**Performance Goals**: Initial assumption is a recognized update within 250 ms after a valid
sample and a stable match within five consecutive valid updates; measure actual latency on the
physical iPhone.

**Constraints**: Camera processing remains on device; no frames or landmark traces are persisted
or logged. Prompts never enter the recognizer. Failed replacement saves leave the previous saved
profile usable.

The camera boundary must expose the current preview image and observation status to presentation
without persisting raw frames or Vision objects. Preview and analysis in each screen share one
session and one processed-frame coordinate space. Face, eye, and pupil coordinates are transformed
once at the boundary for front-camera mirroring, aspect-fill crop, and both supported landscape
orientations. Tracking loss emits cleared observations rather than leaving old markers visible.

**Scale/Scope**: One caregiver, one person using the board, one local active profile, nine gaze
directions, and one candidate replacement at a time. Gaze-to-board selection and long-blink
confirmation are Feature 002 scope.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

The design passes the constitution gates:

- Domain owns board interpretation, calibration rules, profile state, and prompt-independent
  recognition; UI, camera, Vision, and persistence remain replaceable boundaries.
- The existing landscape VocalEyesView and joystick remain unchanged; this feature does not send
  gaze or blink events to board selection.
- Center, neutral, unavailable tracking, mismatch, stable match, and caregiver acceptance are
  distinct; tracking loss cannot accept a direction.
- The previous accepted profile remains active until a replacement is fully verified and saved.
- Camera sessions, timers, speech, tasks, and subscriptions have explicit owners and
  cancellation paths.
- Deterministic tests cover simulated gaze, tracking loss, timing, repository failure, and
  independent prompts; physical evidence is recorded separately.
- Privacy excludes frames, landmark traces, and composed/spoken messages from logs, analytics,
  and persistence.

**Pre-design gate: PASS.** The measurement question is an explicit research/device experiment,
not an unbounded design dependency. The first device run adds an observability gate before that
experiment: the caregiver must distinguish camera framing, face detection, eye/pupil landmark
availability, measurement availability, and classification failure.

## Project Structure

### Documentation (this feature)

```text
specs/001-first-run-gaze-calibration/
├── plan.md              # This file ($speckit-plan command output)
├── research.md          # Phase 0 output ($speckit-plan command)
├── data-model.md        # Phase 1 output ($speckit-plan command)
├── quickstart.md        # Phase 1 output ($speckit-plan command)
├── contracts/           # Phase 1 output ($speckit-plan command)
└── tasks.md             # Phase 2 output; not created by this plan
```

### Source Code (repository root)
<!--
  ACTION REQUIRED: Replace the placeholder tree below with the concrete layout
  for this feature. Delete unused options and expand the chosen structure with
  real paths (e.g., apps/admin, packages/something). The delivered plan must
  not include Option labels.
-->

```text
App/
  CompositionRoot/
  Navigation/
UI/
  Views/
    CalibrationView/
      CalibrationView.swift
      CalibrationViewModel.swift
    VocalEyesView/
      VocalEyesView.swift
      VocalEyesViewModel.swift
      Subviews/
  Shared/
    ViewState.swift
Core/
  Domain/
    Models/
    Protocols/
    UseCases/
    RepositoryError.swift
  Data/
    Camera/
    Speech/
    LocalStore/
    Repositories/
      Local/

Current source locations affected by this feature:
VocalEyesAI/App/AppCoordinator.swift
VocalEyesAI/ContentView.swift
VocalEyesAI/Domain/Calibration.swift
VocalEyesAI/Domain/EyeTracking.swift
VocalEyesAI/Features/Calibration/CalibrationView.swift
VocalEyesAI/Features/Calibration/CalibrationViewModel.swift
VocalEyesAI/Infrastructure/CalibrationServices.swift
VocalEyesAI/Infrastructure/Camera/CameraCalibrationCaptureService.swift
VocalEyesAI/Core/Data/Camera/DiagnosticMeasurementService.swift
VocalEyesAI/UI/Views/DiagnosticView/DiagnosticView.swift
VocalEyesAI/UI/Views/DiagnosticView/DiagnosticViewModel.swift
VocalEyesAI/Features/Communication/VocalEyesView.swift
VocalEyesAI/Features/Communication/VocalEyesViewModel.swift
VocalEyesAI/Features/Communication/JoystickView.swift
```

**Structure Decision**: Keep behavior aligned with the current source paths while each touched
feature migrates toward the constitution's App/UI/Core organization. Domain protocols and models
own contracts; camera, speech, and local persistence implementations live under
`VocalEyesAI/Core/Data/`. Add deterministic tests in the existing Xcode test configuration rather
than introducing a second test system. The development-only diagnostic view is a separate route
and does not change normal first-launch product routing.

## Risk-First Plan

The first implementation/design checkpoint is a runnable development-only diagnostic build, then
the physical-iPhone discriminability experiment. The dependency chain is diagnostic build →
physical comparison → production measurement decision. No calibration threshold or measurement
strategy is device-validated until the comparison is completed. The diagnostic mode must feed both
strategies from the same live camera frames and landmarks, collect labeled calibration captures,
then run a fresh verification pass. Compare:

1. **Current full-image pupil midpoint**: average left/right pupil centers in the mirrored,
   normalized image coordinates, as used by the current camera prototype.
2. **Eye-relative measurement**: normalize each pupil position against its eye's own landmark
   geometry, then combine both eyes. This may reduce sensitivity to translation and small head
   movements, but may be more sensitive to landmark quality.

Use the same nine-direction protocol for both candidates. Test center versus up/down, adjacent
diagonals such as upper-left versus up and left, small head movements while holding a target,
and both supported landscape orientations. Record aggregate valid-sample rate, dispersion,
stable-match latency, confusion counts, and unavailable tracking per strategy and direction. The
expected verification prompt remains outside both recognizers. The choice requires physical-iPhone
evidence; source inspection and simulator results cannot establish it. If neither strategy
reliably separates all nine directions, record the observed confusion and leave the production
choice open.

Initial assumptions to validate, not product guarantees:

- Capture begins with spoken 3, continues through spoken 2 and 1, and finishes at spoken zero.
  A usable capture initially assumes at least 30 valid gaze samples during that window, with no
  more than 20% invalid frames.
- Normalized sample dispersion is at most 0.12 radius units, subject to device evidence.
- A stable match requires five consecutive valid recognizer outputs for one direction within
  approximately 750 ms, with no unavailable sample between them.
- A mismatch attempt produces at most one mismatch count; tracking loss is inconclusive.
- Three consecutive mismatch attempts for one prompt mark that direction unreliable.

These values are starting assumptions for the experiment and may be tuned by feature evidence.

Center is a stable intentional match in the center acceptance region. Neutral is valid tracking
without a stable direction, including insufficient evidence for center. Unavailable means no
valid current tracking sample because camera, face, or landmark input is missing or interrupted.

The recognizer must use the current candidate profile during verification both on first run and
on recalibration. A deterministic test must seed an existing saved profile and a distinct
candidate, feed live samples that match only the candidate, and prove that verification uses the
candidate while the saved profile remains unchanged until acceptance.

The audit found no unit-test target. Creating one is a prerequisite for the deterministic test
suite, including the candidate-versus-existing-profile test; this is a project gap, not device
evidence. The diagnostic build is independent of that test-target setup so device evidence can
proceed while deterministic infrastructure is being created.

### Observability-first checkpoint

Before changing recognition thresholds, build the smallest camera-observability slice:

1. Add a caregiver positioning state that establishes the person's comfortable resting position
   and reports `face out of frame`, `eye landmarks unavailable`, and provisional `excessive head
   movement` separately.
2. Make Calibration's preview and capture consume the same `CameraCalibrationCaptureService`
   session and processed-frame stream. Make Diagnostic's preview, dual measurements, and
   verification windows consume the same `DiagnosticMeasurementService` session and frame stream.
3. Display the front-camera image with a centralized overlay transform for the face guide and
   eye/pupil markers. Clear markers on every unavailable observation. Test mirroring,
   aspect-fill crop, and both landscape orientations with synthetic coordinates.
4. In Diagnostic, display the requested direction in one field and each strategy's live
   recognized direction or unavailable state in separate fields. Retain only aggregate counts
   and stage-failure summaries.

This is the smallest next build the caregiver can run to determine whether the failure is before
classification or inside classification. It does not select a production measurement or alter
thresholds. The physical check immediately after it compares eyes moving with the head still
against slight head movement while gaze remains on one target, and records the first failing
stage.

The aggregate stage labels are: `camera framing`, `face detection`, `eye/pupil landmarks`,
`measurement availability`, and `direction classification`. A frame with no face clears all
face/eye/pupil overlays; a face without usable eye landmarks clears eye/pupil overlays and
reports landmark unavailability. Excessive head movement is a provisional status relative to the
comfortable resting reference, not a production rejection threshold until T007.

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| None | N/A | The feature uses the existing single application and adds no separate service or product. |

## Constitution Check — Post-Design

**Status: PASS.** The design keeps prompts outside recognition, models unavailable tracking and
candidate replacement explicitly, preserves the active profile through failed replacement saves,
and keeps gaze-to-board selection and blink confirmation out of scope. It now adds an
observability boundary for camera framing, landmarks, overlays, and stage-failure evidence while
preserving the existing VocalEyesView and joystick. No constitution violation requires an
exception or complexity waiver.

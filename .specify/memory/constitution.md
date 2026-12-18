<!--
Sync Impact Report
- Version change: template → 1.0.0
- Modified principles: placeholder principles → five VocalEyesAI principles
- Added sections: Additional Constraints; Development Workflow; Governance rules
- Removed sections: none
- Follow-up TODOs: establish the original ratification date
-->

# VocalEyesAI Constitution

## Core Principles

### I. Assistive Communication and Input Integrity

VocalEyesAI MUST preserve the user’s agency and the integrity of communication. The patient-side
board MUST have one authoritative mapping used by rendering, joystick input, and gaze input.
Board interpretation, calibration rules, and communication state MUST remain independent of
SwiftUI, Vision, AVFoundation, camera hardware, and persistence implementations. Neutral gaze,
deliberate confirmation, and unavailable tracking MUST be represented as distinct conditions.
Missing landmarks, camera interruption, and tracking loss MUST never commit a selection. A
deliberate long blink MUST confirm the last stable candidate before eye closure; one sustained
closure MUST produce at most one confirmation and reopening MUST be required before another
confirmation. This protects against accidental speech and unintended messages in an assistive
context.

### II. Explicit Architecture and Dependency Ownership

The application MUST use SwiftUI, Combine, and MVVM, with dependencies assembled and injected
from the app composition root. Coordinators MUST own navigation state and use Combine to handle
navigation requests published by screen ViewModels; Views MUST forward interactions to their
ViewModels. Camera-session ownership MUST remain separate from route decisions. Domain contracts
MUST express caller capabilities, while device services and local storage belong in Data.
Structured concurrency MAY be used for operations with a natural async lifecycle, but each
asynchronous operation MUST have a clear owner. This keeps domain behavior portable,
replaceable, and testable.

### III. State-Driven, Consistent Presentation

The shared generic `ViewState<Value>` MUST contain exactly four cases: `idle`, `loading`,
`loaded(Value)`, and `failed(String)`. Each screen ViewModel MUST own its presentation state and
expose it through `@Published private(set)`, updating it on the main actor. The `failed`
message MUST be user-facing. Loaded values MUST represent meaningful screen-specific state,
including calibration progress or board selection, and highlights and available actions MUST be
derived from that state so contradictory selections cannot be rendered. Screen Views and their
ViewModels MUST remain together, preserving the names `VocalEyesView`, `VocalEyesViewModel`,
`CalibrationView`, and `CalibrationViewModel`.

### IV. Caregiver-Supported Recovery and Privacy

Caregiver workflows MUST support setup, verification, calibration, recalibration, and recovery
when gaze input is unavailable. Calibration MUST be a reusable, locally stored capability with
a replaceable storage implementation. First-launch routing, profile validity, and
recalibration behavior MUST be defined by the feature specification. Normal camera processing
MUST remain on device. Persistence MUST contain only the calibration data needed for reuse;
camera frames, eye-landmark traces, composed messages, and spoken messages MUST be excluded from
application logs and analytics. This provides a dependable recovery path while minimizing
sensitive data exposure.

### V. Evidence-Based Verification

Automated tests MUST cover board mappings, selection transitions, confirmation behavior, profile
handling, and recovery paths without requiring a physical camera. Tests MUST use injected,
controllable clocks and simulated gaze, blink, speech, and tracking-loss events where timing or
input is involved. Affected targets MUST be built and configured lint checks MUST be run.
Physical-iPhone testing MUST evaluate recognition quality, orientation handling, and deliberate
blink detection. Verification records MUST state what was tested with the joystick, simulated
input, and front camera, and MUST distinguish intended behavior from behavior demonstrated on a
physical iPhone. This prevents prototype observations from being mistaken for product
guarantees.

## Additional Constraints

The deployment target MUST remain the deployment target configured in the existing Xcode
project. New or revised code MUST follow this organization, migrating existing files only as
the corresponding feature changes:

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
```

Domain MUST own board positions, letter mappings, selection rules, calibration models, and use
cases. Data/Camera MUST own front-camera capture, orientation handling, and Vision landmark
extraction, converting framework observations to domain inputs at that boundary. Data/Speech
MUST own spoken prompts and playback of composed text, exposing completion and cancellation
where callers depend on them. Data/LocalStore MUST own the persisted calibration representation
and its format version; local repositories MUST expose it through Domain contracts. Camera
availability, permission, and tracking conditions MUST be expressed through their service
contracts. Repository failures MUST use `RepositoryError`, preserving diagnostic causes where
useful; presentation boundaries MUST map failures to actionable messages and handle
cancellation separately.

Timing thresholds, stability criteria, detailed spelling sequences, joystick visibility, and
screen-specific behavior MUST be defined in feature specifications rather than this
constitution. Their suitability for an individual user MUST be verified on the device. The
existing `VocalEyesView` landscape and joystick are behavioral references for the patient-side
board; current camera and calibration code are prototypes until verified on a physical iPhone.

## Development Workflow

Every feature specification and plan MUST identify its affected domain contracts, state
transitions, dependency owners, privacy implications, and verification strategy. Selection
logic MUST be testable without starting the camera, and joystick and eye-tracking input MUST
exercise the same board-selection logic. Camera sessions, timers, tasks, speech playback, and
Combine subscriptions MUST have explicit owners and documented stop, cancellation, resume, and
interruption behavior across navigation and app backgrounding. Reopening a screen MUST NOT
create duplicate event delivery.

Implementation work MUST be limited to confirmed requirements and MUST preserve this
constitution. Reviewers MUST check that UI state cannot contradict domain state, that
framework-specific types do not leak into Domain, and that caregiver recovery remains
available when gaze input fails. Acceptance criteria MUST distinguish intended behavior from
physical-device evidence and MUST record material assumptions and outstanding device checks.

## Governance

This constitution is the governing document for VocalEyesAI architecture, input integrity,
privacy, lifecycle, and verification. Feature specifications, implementation plans, and code
MUST comply with it; an exception requires explicit documentation of the affected principle,
the reason, the risk, and a time-bounded remediation or amendment decision.

Amendments MUST be proposed as a constitution change, reviewed for compatibility with existing
features, and accompanied by a Sync Impact Report. The amendment MUST update the version and
last-amended date, preserve applicable rules, and identify migrations or follow-up work. The
constitution MUST be reviewed whenever a feature changes board interpretation, calibration,
navigation ownership, persistence, privacy handling, or verification obligations.

Versioning follows semantic versioning: MAJOR increments for backward-incompatible removals or
redefinitions of governance; MINOR increments for new principles or materially expanded
requirements; PATCH increments for clarifications and non-semantic refinements. Compliance
reviews MUST occur during feature planning and before completion of affected work. Build,
lint, automated-test, and physical-device evidence MUST be recorded at the scope appropriate
to the change.

**Version**: 1.0.0 | **Ratified**: TODO(RATIFICATION_DATE): original adoption date is unknown | **Last Amended**: 2026-12-18

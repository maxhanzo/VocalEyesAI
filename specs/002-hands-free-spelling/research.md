# Feature 002 Research Notes

## Current code evidence

The existing board is already a usable domain path: `VocalEyesViewModel.look(_:)` changes the
highlighted block or letter, and `confirm()` advances from block selection to letter selection
or appends the selected letter. `BeckerBoard.BlockPosition.letters` is the authoritative map.
`JoystickView` calls those same methods. The implementation therefore needs an input adapter,
not a second gaze-specific board algorithm.

Feature 001 now creates compatible profiles with `eyeRelativePupilPosition` and
`CalibrationCoordinateConvention.eyeRelativeV1`. Its production path uses
`CalibrationCandidateRecognizer` and `CalibrationRollingStability` with the latest eight usable
provisional winners and six-of-eight support. Diagnostic's full-image comparison remains a
comparison-only path. Feature 002 must inject the eye-relative production path only.

`CameraPreviewFrame` currently exposes tracking status, landmarks, pupils, timestamps, and both
measurements, but not eyelid evidence. Vision-specific eyelid extraction belongs in the camera
service; the board must receive a domain event that says whether closure is observed or whether
tracking is unavailable.

## Decisions

### One board confirmation path

Gaze produces `look(direction)` only after the production recognizer emits a stable result.
Touch and blink both produce a confirmation request that is routed to `confirm()`. This preserves
the existing joystick behavior and makes stage-one locking and stage-two composition identical
for touch and blink.

### Closure is an observed event, not a timer alone

An elapsed timer crossing 800 ms cannot prove that the eyes remained observed closed. Closure
starts only from valid face/eye evidence and an eyelid-closed observation. Reopening must be a
new valid observation. Missing landmarks or camera interruption are `unavailable`, not an open
or closed state, and cancel a pending gesture before reopening.

### Timestamp source

Use the camera frame timestamps carried by the analysis stream. The closure interval is the
timestamp difference between the accepted closed observation and the accepted reopened
observation. A controllable clock remains useful for deterministic event scheduling, but tests
must assert the timestamp values passed to the domain state machine rather than rely on sleeps.

### Repeated direction requires a new phase

`confirm()` changes the selection phase. The gaze rolling window and stable candidate are scoped
to a phase token. Samples received before the token are not eligible for the next selection. This
is required for F because both the block and letter direction are `up`.

### Center and unavailable are distinct

Center is a valid classified gaze direction and can be highlighted. It is never a confirmation.
Neutral/no-direction, missing landmarks, camera interruption, and indeterminate eyelid evidence
are unavailable or inconclusive and cannot commit a selection.

### Mode and route ownership

The board ViewModel owns selection and mode state. The camera service owns capture/analysis and
its observation task. The coordinator owns navigation and stops/cancels input subscriptions when
leaving the board. A mode switch cancels the current selection and pending closure while keeping
already composed text.

## Alternatives rejected

- **Call `confirm()` from every closed frame**: rejected because one sustained closure could
  duplicate a letter and would not require reopening.
- **Use wall-clock sleep for blink length**: rejected because it is not tied to camera evidence
  and is nondeterministic under interruption.
- **Keep the previous stable candidate after a mode switch or phase change**: rejected because
  it could confirm a stale selection and violates the clarified F behavior.
- **Use Diagnostic's full-image strategy in the board**: rejected because the accepted profile is
  explicitly eye-relative and older full-image profiles must trigger fresh calibration.

## Open device evidence

The plan deliberately leaves these values for the device checkpoints: whether eyelid landmarks
remain reliable with glasses and the available lighting, whether 800 ms is comfortable, how fast
reopening is observable, and whether tracking interruptions are distinguishable from a closed
eye. These checks do not change the production gaze threshold in this feature.

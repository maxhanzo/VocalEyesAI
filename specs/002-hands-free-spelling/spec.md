# Feature Specification: Hands-Free Spelling

**Feature Branch**: `002-hands-free-spelling`

**Created**: 2026-12-29

**Status**: Ready for planning

**Input**: User description: "Specify Feature 002: Hands-free spelling on the existing patient-side VocalEyesView using the accepted Feature 001 calibration profile."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Gaze selection with touch confirmation (Priority: P1)

The person using the board looks deliberately toward a board direction. The app highlights
the direction only after gaze is stable. A caregiver or tester confirms the highlighted choice
by touch, and the selected letter is composed using the existing patient-side board mapping.

**Why this priority**: This isolates gaze selection from blink recognition and provides the first
independently testable hands-free input checkpoint while retaining a reliable touch fallback.

**Independent Test**: With an accepted Feature 001 profile, use simulated stable gaze and touch
confirmation to compose G then A. Verify the expected blocks and letters are selected exactly once,
and the board clears its highlights after each confirmation.

**Acceptance Scenarios**:

1. **Given** the accepted profile is active and the board is idle, **when** stable gaze selects
   a block direction such as `up` and the caregiver touches confirm, **then** the selected blue
   block highlight locks, the text remains unchanged, and letter selection begins.
2. **Given** the up block is locked and stable gaze selects `right`, **when** the caregiver
   touches confirm, **then** G is appended exactly once and the board resets its block and letter
   highlights.
3. **Given** the board is idle, **when** stable gaze selects `upper left` and the caregiver
   touches confirm, **then** the upper-left blue block highlight locks, the text remains unchanged,
   and letter selection begins with the locked block identifiable.
4. **Given** the upper-left block is locked and stable gaze selects `left`, **when** the caregiver
   touches confirm, **then** A is appended exactly once and the board resets its highlights.
5. **Given** the up block is locked, **when** stable gaze selects `up` again and the caregiver
   touches confirm, **then** F is appended exactly once and the board resets its highlights.
6. **Given** gaze is at center, **when** the caregiver touches confirm, **then** center is treated
   as a gaze direction and does not confirm a selection by itself.
7. **Given** gaze is unstable, tracking is lost, or landmarks are missing, **when** the caregiver
   touches confirm, **then** no new gaze selection is committed unless the existing touch-driven
   board state is already explicitly selected.

---

### User Story 2 - Long-blink confirmation (Priority: P1)

The person using the board looks toward a direction until it is stable, then deliberately closes
their eyes for the agreed long-blink interval. The app confirms the last stable candidate that was
present immediately before eyelid closure.

**Why this priority**: Long-blink confirmation is the core hands-free interaction required for
communication without touching the phone.

**Independent Test**: Inject stable gaze and eyelid events for the GA sequence, then verify that
G and A are each composed exactly once without touch input.

**Acceptance Scenarios**:

1. **Given** stable gaze selects `up`, **when** the user performs one qualifying long blink and
   reopens their eyes, **then** the blue up block locks, the text remains unchanged, and the
   locked block remains identifiable for letter selection.
2. **Given** the up block is locked and stable gaze selects `right`, **when** the user performs a
   second qualifying long blink and reopens their eyes, **then** G is appended exactly once and
   the board resets its highlights.
3. **Given** stable gaze selects `upper left` and the user performs a qualifying long blink,
   **then** the upper-left block locks without changing text; **when** fresh stable gaze selects
   `left` and the user performs a second qualifying long blink, **then** A is appended exactly
   once and the board resets its highlights.
4. **Given** the up block is locked, **when** fresh stable gaze selects `up` again and the user
   performs a second qualifying long blink followed by reopening, **then** F is appended exactly
   once and the board resets its highlights.
5. **Given** the eyelids remain closed continuously, **when** the minimum closure duration is
   reached, **then** no confirmation is committed until observed reopening, and exactly one
   confirmation is committed on that reopening.
6. **Given** an ordinary short blink, neutral gaze, tracking loss, or missing landmarks, **when**
   the event ends, **then** the attempt is inconclusive and no confirmation occurs.

---

### User Story 3 - Caregiver recovery and mode control (Priority: P2)

The caregiver can continue testing with the joystick, switch to hands-free mode, and return to
calibration by touch when the user needs a new profile or gaze input is unavailable.

**Why this priority**: Caregiver access is required to recover from recognition problems and to
avoid trapping the user in a mode that cannot be operated safely.

**Independent Test**: Switch between caregiver joystick testing and hands-free mode, confirm that
joystick visibility follows the selected mode, and open Calibration by touch without requiring a
gaze or blink event.

**Acceptance Scenarios**:

1. **Given** the board is in caregiver testing mode, **when** the caregiver uses the joystick,
   **then** the existing joystick selection logic and letter map remain unchanged.
2. **Given** hands-free mode is enabled, **when** the board is displayed, **then** the joystick
   is hidden while gaze selection and long-blink confirmation remain available.
3. **Given** the board is in hands-free mode, **when** the caregiver taps Calibrate, **then**
   Calibration opens by touch and the current accepted profile remains available until a verified
   replacement is saved.
4. **Given** gaze input becomes unavailable, **when** the caregiver needs recovery, **then** the
   caregiver can return to calibration or caregiver testing without a gaze confirmation.

### Edge Cases

- A long blink begins before a stable candidate exists; it must not confirm a selection.
- A stable candidate changes during the eyelid-closing transition; confirmation uses the last
  stable candidate before closure, not a new or provisional direction.
- Tracking becomes indeterminate before observed reopening; the pending closure gesture is
  canceled and no confirmation occurs.
- A single sustained closure produces one confirmation even if multiple camera frames arrive
  while the eyes remain closed; a qualifying closure commits on observed reopening only.
- Reopening without a fresh stable candidate cannot confirm again.
- Touch confirmation and long-blink confirmation arrive close together; the same candidate must
  be committed at most once.
- A block is locked by the first-stage confirmation and remains visibly identifiable while the
  second-stage letter candidate is selected.
- Repeated-direction spelling is valid: up plus up produces F after the second confirmation.
- A mode switch cancels the pending blink gesture and active selection while preserving text that
  was already composed.
- The accepted profile is missing, incompatible, or invalid; the board must not enter hands-free
  recognition and must preserve caregiver access to calibration.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The system MUST use the accepted Feature 001 calibration profile for patient-side
  gaze recognition and MUST refuse hands-free recognition when the profile is missing or invalid.
- **FR-002**: The existing patient-side letter map, board layout, joystick selection logic, and
  block/letter selection sequence MUST remain unchanged.
- **FR-003**: Stable gaze MUST drive the existing board selection operation for the recognized
  direction; a highlighted candidate MUST remain distinct from a confirmed selection.
- **FR-004**: Looking at center MUST be represented as a valid gaze direction and MUST NOT confirm
  a candidate or compose a letter by itself.
- **FR-005**: The feature MUST provide a touch-confirmation checkpoint in which gaze selection can
  be tested independently from long-blink confirmation.
- **FR-006**: A deliberate long blink MUST drive the existing board confirmation operation using
  the last stable candidate present immediately before eyelid closure.
- **FR-007**: The caregiver MUST be able to adjust the long-blink threshold by touch before or
  during hands-free testing. The initial threshold MUST default to 800 ms, remain adjustable
  within the provisional 600–1200 ms range, and require a valid reopening event before another
  confirmation.
- **FR-008**: A qualifying closure MUST commit the last stable pre-closure candidate exactly once
  on observed reopening. One sustained eyelid closure MUST produce at most one confirmation.
  Another confirmation MUST require reopening and a fresh stable candidate in a new selection
  phase.
- **FR-009**: Ordinary blinks, neutral gaze, tracking loss, and missing eye landmarks MUST be
  inconclusive and MUST NOT confirm or compose a selection.
- **FR-010**: The system MUST keep the expected board direction independent from gaze recognition
  and MUST NOT substitute the expected target for live input.
- **FR-011**: The system MUST preserve the last stable candidate immediately before closure even
  when the current frame no longer provides a gaze measurement.
- **FR-012**: A candidate MUST be committed at most once when touch confirmation and long-blink
  confirmation occur for the same selection.
- **FR-013**: Stage one MUST lock whichever block is selected, preserve that block's blue
  highlight, leave composed text unchanged, and keep the locked block identifiable during letter
  selection.
- **FR-014**: The second confirmation MUST append the selected letter exactly once and reset the
  board's transient block and letter highlights. The existing mapping MUST produce G from up then
  right, A from upper left then left, and F from up then up.
- **FR-015**: The system MUST preserve touch access to Calibrate from VocalEyesView and MUST keep
  the accepted profile active during an unsuccessful or canceled recalibration.
- **FR-016**: The caregiver MUST be able to choose caregiver testing with the joystick or
  hands-free mode. The joystick MUST remain visible in caregiver testing mode and MUST be hidden
  in hands-free mode.
- **FR-017**: Calibrate and a caregiver mode switch MUST remain touch-accessible during hands-free
  use. Switching modes MUST cancel the active selection and clear transient highlights before the
  new mode becomes active.
- **FR-018**: The system MUST provide an explicit unavailable or inconclusive state whenever
  tracking cannot support a stable candidate or deliberate blink decision.
- **FR-019**: The feature MUST support the physical-iPhone acceptance sequence without touching
  the phone: G = up, long blink, right, long blink; A = upper left, long blink, left, long blink.
- **FR-020**: The feature MUST record or expose enough state for deterministic tests to distinguish
  stable selection, eyelid closure, confirmation, reopening, and reset without requiring a
  physical camera.
- **FR-021**: The feature MUST keep camera frames, eye-landmark traces, and composed or spoken
  messages out of persistence, logs, and analytics.

### Key Entities

- **Accepted calibration profile**: The locally stored, verified nine-direction profile from
  Feature 001 used to classify live gaze.
- **Stable gaze candidate**: The most recent direction that satisfies the profile’s stability
  rule and is eligible for confirmation.
- **Selection phase**: The state in which the board may highlight a stable candidate before a
  confirmation occurs.
- **Eyelid state**: Open, closing/closed, or reopened tracking state used to ensure one
  confirmation per sustained closure.
- **Confirmation event**: A touch or accepted deliberate long-blink event that commits the
  current stable candidate through the existing board logic.
- **Hands-free mode**: Patient-side mode in which joystick controls are hidden and gaze plus
  long-blink input is enabled.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: In deterministic tests, a stable gaze candidate can be highlighted and committed
  with touch without starting or depending on long-blink recognition.
- **SC-002**: In deterministic tests, the two-stage touch and blink paths both lock the first
  block without changing text, then append exactly one letter on the second confirmation and
  reset highlights. The paths cover G (up/right), A (upper-left/left), and F (up/up).
- **SC-003**: In deterministic tests, one sustained eyelid closure commits the pre-closure
  candidate exactly once on observed reopening; a second confirmation is impossible until a fresh
  stable candidate is selected.
- **SC-004**: In deterministic tests, center gaze, ordinary blinks, tracking loss, and missing
  landmarks produce zero unintended confirmations.
- **SC-005**: In deterministic tests, the complete GA sequence follows the two-stage rule:
  stage one locks whichever selected block and leaves text unchanged; stage two appends exactly
  one letter and clears the highlights. The sequence produces exactly G followed by A, with no
  duplicate letter.
- **SC-006**: In physical-iPhone acceptance testing, the caregiver spells GA without touching the
  phone using the specified four gaze/long-blink pairs.
- **SC-007**: In physical-iPhone acceptance testing, each stage-one confirmation preserves the
  selected block highlight without changing text, and each stage-two confirmation appends exactly
  one letter and clears the highlights.
- **SC-008**: In recovery testing, Calibrate remains reachable by touch and the accepted profile
  remains usable after canceled or failed recalibration.
- **SC-009**: In caregiver testing mode, the joystick remains usable; in hands-free mode, it is
  hidden and cannot receive accidental patient-side input.

## Assumptions

- Feature 001 has produced an accepted, compatible calibration profile before hands-free mode is
  entered.
- Existing `look(_:)`, `confirm()`, board mapping, and joystick behavior are the behavioral
  reference for this feature.
- Direction stability uses the accepted profile’s current recognition behavior; this feature does
  not retune gaze thresholds.
- The caregiver can operate touch controls during setup and recovery even when gaze recognition
  is unavailable.
- The caregiver-adjustable long-blink threshold starts at 800 ms, with 600–1200 ms treated as a
  provisional device-testing range.
- Changing between caregiver testing and hands-free mode is a caregiver action that cancels the
  active selection rather than preserving it across modes.
- Physical-iPhone recognition quality, blink reliability, and orientation behavior remain device
  evidence rather than guarantees from deterministic tests.

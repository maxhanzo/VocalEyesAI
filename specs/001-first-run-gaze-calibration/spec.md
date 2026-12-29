# Feature Specification: First-Run Gaze Calibration and Recovery

**Feature Branch**: `001-first-run-gaze-calibration`

**Created**: 2026-12-18

**Status**: Draft

**Input**: User description: "First-run gaze calibration, verification, and caregiver recovery"

## Clarifications

### Session 2026-12-18

- Q: During live verification, should the expected direction come from a fixed nine-direction sequence that the caregiver advances, or should the caregiver select each expected direction manually? → A: Use a fixed nine-direction verification sequence in a different order from calibration; record the prompted direction separately, derive the recognized direction solely from live gaze, and allow a mismatched direction to be retried without restarting the sequence.
- Q: Who must accept a successfully verified calibration profile before it can be saved and used? → A: The caregiver alone accepts it by tapping Accept Calibration; saving occurs only after successful verification, and any previously accepted profile remains active until then.
- Q: Must all nine verification directions produce a matching live recognition before the caregiver can tap Accept Calibration? → A: Yes. All nine directions must achieve a stable live match; a mismatch or tracking loss leaves that direction pending, while the caregiver can retry it without losing other successful matches.
- Q: When the recognizer repeatedly confuses two directions, what should happen? → A: After three consecutive mismatched attempts for the same prompt, mark that direction unreliable and keep Accept Calibration disabled; count at most one mismatch per caregiver-started attempt, treat tracking loss as inconclusive, show both directions, offer targeted retry or recalibration, clear the warning after a stable retry match, and keep any previously accepted profile available throughout recovery.
- Q: If a previously usable calibration target is retried and the new attempt fails, should the candidate profile keep the previous usable attempt while marking the failed retry separately? → A: Keep the last usable capture active; show the failed retry and allow another attempt. Only a successful retry replaces the active capture, so each target contributes at most one capture. A failed retry does not clear a verification mismatch; after a successful candidate change, reverify all nine directions before enabling Accept Calibration, while the previously saved profile remains available.

## User Scenarios & Testing *(mandatory)*

### First physical-iPhone run evidence

The first physical-iPhone run is owner-reported evidence: the build succeeded and the app
reported calibration captures, but the caregiver could not tell whether the front camera framed
the person's face, whether Vision detected both pupils, or whether either measurement strategy
recognized changes in gaze. The cause of the calibration failure is unknown. This does not
establish camera framing, landmark detection, recognition quality, orientation correctness, or a
production measurement choice.

Source inspection confirms that CalibrationView uses the injected
`CameraCalibrationCaptureService` for both `CalibrationCapturing` and `EyeTrackingStreaming`.
During capture, its Vision request requires a face, both pupil regions, and valid pupil points
before appending a normalized full-image pupil midpoint; invalid frames are silently dropped.
Calibration preview consumes that service's `EyeTrackingSample` stream through
`CalibrationPreviewMapper` and `CalibrationViewModel`, but has no camera image, face guide,
landmark markers, or explicit tracking-loss state. Calibration has no independent live direction
recognizer: capture stores sample statistics, while preview maps the normalized sample to a
highlighted target using the stored profile.

DiagnosticView uses the separately injected `DiagnosticMeasurementService`, which owns a
different camera session. It emits one `DiagnosticFrame` per processed frame, including
full-image and eye-relative measurements or unavailable values, and classifies completed
verification windows against labeled captures. It currently exposes numeric strategy values and
aggregate verification reports, but no camera image, face/eye/pupil landmarks, or separate live
recognized direction for each strategy during the requested prompt. Its direction classification
currently occurs when a verification window finishes by nearest-distance comparison to the
labeled capture means; the live cards show measurements, not a continuously recognized direction.

These findings are source-confirmed. The physical run is owner-reported; no device-verified
recognition or landmark result is available yet.

### User Story 1 - Calibrate and verify a new user (Priority: P1)

On first launch, a caregiver guides the person using the board through a visual and spoken
calibration sequence. The caregiver starts each target capture while the person holds the
requested gaze, then verifies that live gaze recognition agrees with independently requested
directions.

**Why this priority**: A trusted profile is the prerequisite for safe hands-free communication.

**Independent Test**: Start with no usable profile, complete all nine target captures, verify
live recognition for each direction, and confirm that the caregiver can enter the existing board.

**Acceptance Scenarios**:

1. **Given** no saved profile exists, **when** the app launches, **then** it opens CalibrationView
   and presents the center, left, right, up, down, upper-left, upper-right, lower-left, and
   lower-right targets in a caregiver-operable sequence.
2. **Given** a target is displayed and spoken, **when** the caregiver presses GO and the person
   holds that gaze during the spoken 3–2–1 countdown, **then** capture begins with the spoken 3
   and finishes at zero, and the app reports whether the attempt is usable.
3. **Given** calibration or recalibration is about to begin, **when** the caregiver completes the
   positioning step, **then** the person can settle into a comfortable resting position while the
   caregiver sees the front-camera image, face guide, eye/pupil markers, and a clear state for
   face framing and landmark availability before continuing.
4. **Given** the face leaves the frame, eye landmarks disappear, or head movement exceeds the
   provisional tolerance during capture, **then** the app clears stale markers, identifies the
   specific tracking state, and offers positioning or retry guidance without accepting the
   attempt.
5. **Given** all nine attempts are usable, **when** the caregiver begins verification, **then**
   the app advances through a fixed nine-direction sequence in an order different from
   calibration, records each prompted direction, and displays a live recognized direction while
   making clear when tracking is unavailable.
6. **Given** a prompted direction is recorded for the current verification step, **when** the
   person looks elsewhere, **then** the displayed recognized result follows live input rather
   than the prompted direction.
7. **Given** the recognized direction does not match the prompted direction, **when** the
   caregiver retries that step, **then** the app rechecks the same prompted direction without
   restarting or changing the remaining verification sequence.
8. **Given** all nine prompted directions have achieved stable live matches, **when** the
   caregiver taps Accept Calibration, **then** the candidate profile is saved locally and the
   caregiver can enter VocalEyesView.

**Physical-iPhone requirement**: Scenarios 2–5 require a physical iPhone with the front camera.
The launch and screen-routing portions can also be tested without a camera.

---

### User Story 2 - Recover from unusable capture or tracking (Priority: P1)

When capture or verification cannot observe the eyes reliably, the caregiver receives a clear
status and a next action. The caregiver can retry the affected target or leave calibration
without accidentally accepting an unusable result.

**Why this priority**: A person who relies on the board must not be left with a misleading
profile or an unexplained failure.

**Independent Test**: Simulate missing or unusable eye input during capture and verification,
observe the visible recovery state, retry a target, and verify that unavailable tracking cannot
be accepted as a direction.

**Acceptance Scenarios**:

1. **Given** camera permission has been denied, **when** calibration attempts to begin, **then**
   the app explains that camera access is required and tells the caregiver how to grant access
   or return to the board when an existing profile is available.
2. **Given** the eyes are not visible or the capture is unusable, **when** the attempt ends,
   **then** the app identifies the attempt as unusable, explains what the caregiver can do next,
   and does not count it as an accepted target.
3. **Given** a target has a usable capture, **when** the caregiver chooses Repeat Step and the
   new attempt fails, **then** the last usable capture remains active, the failed retry is shown
   to the caregiver, and the caregiver can attempt that target again. Only a successful retry
   replaces the active capture.
4. **Given** tracking is lost during verification, **when** the app can no longer recognize the
   eyes, **then** it shows an unavailable-tracking state, does not silently retain the prior
   recognized direction as current input, and prevents acceptance until live tracking resumes.
5. **Given** a capture or verification failure occurs, **when** the caregiver chooses to cancel,
   **then** the app returns to the board if a previous usable profile exists, or remains in
   calibration if no usable profile exists.

**Physical-iPhone requirement**: Scenarios 1, 2, and 4 require a physical iPhone to validate
permission behavior, landmark loss, and real tracking interruption. Scenario 3 can be tested
with simulated capture results.

---

### User Story 3 - Reuse and replace a profile safely (Priority: P1)

After a successful verification, the caregiver can relaunch the app and go directly to the
existing patient-side board. The caregiver can touch Calibrate at any time, but the previously
accepted profile remains available until its replacement is verified and saved.

**Why this priority**: Calibration is a caregiver capability and must support recovery without
destroying a working setup prematurely.

**Independent Test**: Save an accepted profile, relaunch into the board, start recalibration,
cancel or fail it, and verify that the original profile and board route remain available.

**Acceptance Scenarios**:

1. **Given** a usable accepted profile is saved, **when** the app is relaunched, **then** it
   opens VocalEyesView directly without requiring calibration again.
2. **Given** a saved profile is missing required directions, cannot be read, or is otherwise
   incompatible with the current feature, **when** the app launches, **then** it treats the
   profile as unusable and opens CalibrationView with an actionable explanation.
3. **Given** VocalEyesView is open, **when** the caregiver taps the visible touch-accessible
   Calibrate control, **then** recalibration begins while the previously accepted profile remains
   available as the active recovery profile.
4. **Given** recalibration has started, **when** the caregiver cancels or the replacement fails
   capture or verification, **then** the old profile remains saved and the caregiver can return
   to VocalEyesView using it.
5. **Given** a replacement completes successful verification, **when** the caregiver accepts
   it and enters VocalEyesView, **then** the replacement becomes the profile used on the next
   launch.
6. **Given** the board is entered after calibration or recovery, **then** the existing landscape
   VocalEyesView and its working joystick remain available and their current interaction is
   unchanged by this feature.

**Physical-iPhone requirement**: Scenarios 1 and 5 require a physical iPhone to establish a
real accepted profile and verify the replacement. Scenarios 2–4 can be tested with persisted
profile fixtures and simulated failures, with relaunch behavior additionally checked on-device.

### Edge Cases

- Camera permission is denied, restricted, revoked, or unavailable after previously being
  granted.
- No face, one eye, incomplete pupil landmarks, or unstable landmarks are visible during a
  countdown or verification.
- The camera is interrupted, the app backgrounds, or the user moves out of the camera view.
- A target is repeated multiple times, including center and the final target.
- A previously usable target receives a failed retry; the prior capture remains active and the
  failed retry does not clear any verification mismatch.
- A verification result is neutral, unavailable, or repeatedly confused with another direction.
- A direction reaches three consecutive mismatches; the app shows the requested and recognized
  directions and offers targeted retry or recalibration.
- A saved profile is absent, unreadable, incomplete, incompatible, or valid but not yet verified
  for this feature.
- Recalibration is canceled after some targets have been captured but before replacement
  acceptance.
- The app is relaunched while calibration is incomplete or while a replacement is pending.
- A direction is requested repeatedly, but live input consistently reports a neighboring or
  opposite direction.
- The person's comfortable resting position is not centered or the face is partly outside the
  camera image before capture begins.
- The camera image is visible but the face is out of frame, eye landmarks are unavailable, or
  head movement exceeds the provisional tolerance while the person is holding a gaze.
- A tracking-loss frame leaves an old face, eye, or pupil marker visible.
- The displayed camera preview is mirrored or aspect-fill cropped differently from the
  coordinates used for overlays in either supported landscape orientation.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The app MUST open CalibrationView on launch when no usable saved calibration
  profile exists.
- **FR-002**: The app MUST define a usable profile as one containing an accepted, usable capture
  for center, left, right, up, down, upper-left, upper-right, lower-left, and lower-right, plus
  a successful live verification outcome for the profile.
- **FR-003**: The calibration flow MUST show and speak the current target before capture and MUST
  cover all nine directions exactly once in the initial sequence unless the caregiver retries a
  target.
- **FR-004**: The caregiver MUST be able to start capture for any target, including center, by
  pressing GO.
- **FR-005**: During capture, the app MUST indicate the active target, begin collecting gaze
  input with the spoken 3, continue through spoken 2 and 1, and finish capture at spoken zero.
- **FR-006**: The app MUST classify a capture as unusable when the eyes cannot be observed
  sufficiently to produce a valid target sample, and MUST not treat an unusable attempt as
  accepted.
- **FR-007**: For every target, the caregiver MUST be able to retry after capture; the retry MUST
  show the retry outcome, MUST keep the last usable capture active when the retry is unusable,
  and MUST replace the active capture only when the retry is usable. Each target MUST contribute
  at most one active capture to the candidate profile.
- **FR-007a**: If a successful retry changes the candidate profile, the app MUST require all nine
  directions to be verified again before enabling `Accept Calibration`.
- **FR-008**: When capture is unusable or tracking is lost, the app MUST show a visible
  explanation and a next action such as retrying, restoring camera access, or canceling.
- **FR-009**: After all nine targets have accepted captures, the app MUST provide a fixed
  nine-step live verification sequence in this order: left, right, up, down, center, upper-left,
  upper-right, lower-left, lower-right. This order differs from the calibration capture order.
  The
  recognizer MUST verify the current candidate profile on both first-run setup and recalibration;
  it MUST NOT verify the previously saved profile when a replacement candidate is being tested.
- **FR-010**: For each verification step, the app MUST record the prompted direction separately
  from the recognized direction; the recognized direction MUST be derived solely from current
  live gaze input and MUST NOT be copied from or forced toward the prompt.
- **FR-010a**: When the recognized direction does not match the prompted direction, the app MUST
  let the caregiver retry that step or advance to the next prompt without restarting the
  verification sequence. Advancing MUST leave the unresolved prompt pending and MUST NOT block
  testing later directions.
- **FR-010b**: The app MUST count a verification direction as verified only after the live
  recognizer reports a stable match for that prompt; a mismatch or unavailable tracking MUST
  leave that direction pending while preserving other successful matches.
- **FR-010c**: The app MUST count at most one mismatch for each caregiver-started verification
  attempt; tracking loss MUST leave that attempt inconclusive rather than counting as a mismatch.
- **FR-010d**: After three consecutive mismatches for the same prompt, the app MUST mark that
  direction unreliable, show the caregiver both the requested and recognized directions, keep
  `Accept Calibration` unavailable, and offer a targeted retry or recalibration.
- **FR-010e**: A stable live match on a targeted retry MUST clear that direction's unreliable
  warning and return it to the verified state; any previously accepted profile MUST remain
  available throughout this recovery.
- **FR-010f**: A failed calibration retry MUST NOT clear an existing verification mismatch or
  unreliable-direction warning.
- **FR-011**: The app MUST show a distinct unavailable-tracking state during verification when
  current gaze input cannot be recognized, MUST leave the affected direction pending, and MUST
  prevent profile acceptance while any direction is pending or tracking is unavailable.
- **FR-011a**: The app MUST distinguish these classification states: `center` means valid live
  tracking that stably recognizes intentional center gaze; `neutral` means valid live tracking
  without a stable direction, including insufficient evidence for center; and `unavailable`
  means no valid current tracking sample is available because camera, face, or landmark input is
  missing or interrupted.
- **FR-011b**: After each caregiver-started attempt, the app MUST show the requested direction
  and exactly one observed outcome: `stable match`, `stable mismatch` with the detected direction,
  or `inconclusive`. The expected prompt MUST remain outside the recognizer.
- **FR-011c**: After the first four cardinal prompts (left, right, up, and down) have each had
  an attempt, the app MUST show a compact summary with one result per cardinal direction.
  Successful matches MUST remain verified when a pending direction is revisited, and the summary
  MUST remain separate from the all-nine acceptance gate.
- **FR-012**: After the verification acceptance rule succeeds, the app MUST provide an
  `Accept Calibration` action that only the caregiver operates, and MUST save the candidate
  profile locally only after that action.
- **FR-012a**: The app MUST keep `Accept Calibration` disabled or unavailable until all nine
  prompted directions have stable live matches.
- **FR-013**: The app MUST open VocalEyesView directly on a later launch when the saved profile is
  usable and compatible.
- **FR-014**: The app MUST treat a missing, unreadable, incomplete, or incompatible saved profile
  as unusable and route to CalibrationView with an actionable explanation.
- **FR-015**: VocalEyesView MUST retain a visible, touch-accessible Calibrate control.
- **FR-016**: Starting recalibration MUST create a replacement candidate without removing or
  invalidating the previously accepted profile; the previous profile MUST remain active until
  the caregiver accepts a successfully verified replacement.
- **FR-017**: If recalibration is canceled or fails before replacement acceptance, the app MUST
  preserve the previous profile and allow the caregiver to return to VocalEyesView using it.
- **FR-018**: If replacement verification is accepted, the app MUST save the replacement as the
  new usable profile and use it on the next launch.
- **FR-019**: The app MUST preserve the existing landscape VocalEyesView, its joystick, its
  current board mapping, and its current touch interaction for this feature.
- **FR-020**: This feature MUST NOT connect live gaze or long-blink confirmation to board
  selection, and MUST NOT define when the joystick is hidden; those decisions belong to the next
  feature.
- **FR-021**: The app MUST process normal camera input on device and MUST NOT persist camera
  frames, eye-landmark traces, or composed or spoken messages as part of this feature.
- **FR-022**: The feature MUST provide deterministic automated coverage for profile validity,
  target sequencing, retry replacement, unavailable tracking, launch routing, and canceled or
  failed recovery paths without requiring a physical camera.
- **FR-023**: The feature MUST record verification evidence separately for simulated input,
  joystick behavior, and physical-iPhone camera behavior, and MUST not describe simulated or
  owner-reported behavior as device-verified.
- **FR-024**: Before the first target capture and before any recalibration capture, the app MUST
  provide a caregiver-operated positioning step that asks the person to settle into a comfortable
  resting position, shows the live front-camera image, and allows the caregiver to confirm that
  the face is suitably framed. The confirmed resting position MUST be the reference for later
  gaze observations; movement tolerances are provisional until physical-iPhone testing validates
  them.
- **FR-025**: During positioning and every capture window, the app MUST show a front-camera
  preview produced from the same camera session and processed frame stream used for the analysis
  samples in that flow. It MUST overlay a face-position guide and current eye/pupil markers when
  those observations are available.
- **FR-026**: Face guides and eye/pupil markers MUST remain aligned with the displayed camera
  image through front-camera mirroring, aspect-fill cropping, and both supported landscape
  orientations. The coordinate conversion MUST be centralized and testable without a camera.
- **FR-027**: The app MUST clear face, eye, and pupil markers immediately when the current frame
  loses the corresponding tracking observations; it MUST not leave stale markers that imply
  current tracking.
- **FR-028**: The caregiver-facing tracking state MUST distinguish at least `face out of frame`,
  `eye landmarks unavailable`, and `excessive head movement`. Each state MUST explain the next
  positioning or retry action and MUST not commit a usable capture by itself.
- **FR-029**: DiagnosticView MUST show the requested direction as a prompt-owned value separate
  from each strategy's live recognized direction. Both strategy outputs MUST be derived only from
  current live input, and unavailable input MUST remain visible per strategy.
- **FR-030**: Physical-device validation MUST include paired observations for each tested target:
  eyes moving while the head remains still, and the head moving slightly while gaze is held on
  one target. The evidence record MUST identify the first failing stage among camera framing,
  face detection, eye/pupil landmarks, measurement availability, and direction classification,
  while retaining only aggregate results and no frames or landmark traces.
- **FR-031**: In landscape CalibrationView, the front-camera preview MUST fill the screen behind
  the calibration overlays and the navigation bar MUST use the inline title `Calibration`. The
  positioning overlay MUST show an upright, centered face-shaped oval with subtle dimming outside
  the oval to guide the caregiver while the person settles into the comfortable resting position.
- **FR-032**: Eye and pupil markers MUST remain live during positioning and capture, use small green
  dots approximately 6–8 points in diameter with a thin contrasting outline, and be mapped through
  the actual displayed preview bounds using the centralized mirroring and aspect-fill conversion.
  The mapping MUST remain correct in both supported landscape orientations and after the preview is
  resized.
- **FR-033**: CalibrationView MUST show all nine noninteractive gaze indicators simultaneously in
  a fixed 3×3 arrangement across the usable landscape screen, with the center target at screen
  center. Inactive indicators MUST use quiet translucent styling and the requested target MUST be
  immediately distinguishable. The caregiver MUST operate the phase action separately from these
  visual gaze targets.
- **FR-034**: CalibrationView MUST reserve one safe-area-aware primary-action region separate from
  the nine targets. Confirm Resting Position, GO, Verify / Retry, Accept Calibration, and the
  capture countdown MUST use that same region. Instructions and verification feedback MUST occupy
  reserved overlay regions; longer messages MUST not move a target or the primary action offscreen.
- **FR-035**: The landscape calibration presentation MUST keep the camera preview and its overlay
  geometry edge to edge in the same coordinate space. It MUST show one thin upright oval without
  a large rectangular dimming panel, place the eight arrow glyphs outside the oval, and render the
  center as a bare crosshair. Target glyphs MUST have no tile backgrounds or borders; only the
  requested glyph may use the emphasized color and stroke weight.
- **FR-036**: The prompt MUST remain in a short reserved region beneath the navigation title and
  away from the eye markers. Diagnostic access MUST be placed in the toolbar overflow. The fixed
  primary action MUST use a safe-area corner clear of the target glyphs, and its button touch area
  MUST remain available in every calibration phase.
- **FR-037**: The face guide MUST use one shared oval geometry for positioning logic and its
  displayed overlay. The default landscape presentation SHOULD target approximately 70% of the
  viewport height and a width approximately 70% of its height, subject to keeping the guide,
  targets, instruction rows, and primary action visible on the shortest supported viewport.
- **FR-038**: The top safe-area presentation MUST use a centered `Calibration` title at
  approximately 24 points semibold, with Tracking at the leading side and the toolbar overflow at
  the trailing side. The instruction MUST occupy a separate row below the title. Capture prompts
  MUST use human-readable text such as `Look upper right.`; verification MUST show a separate line
  such as `Detected: lower right`, or `Detected: no stable direction` when no stable result exists.
- **FR-039**: DiagnosticView MUST retain one completed-hold row per verification attempt. Each
  row MUST show the requested target, the nine-direction and five-direction outcomes, usable and
  received sample counts, the positioning status recorded during that hold, and the actual reason
  for any inconclusive result. Both outcomes MUST be computed from the same hold samples and the
  same labeled candidate profile; the prompt MUST remain outside both classifiers.
- **FR-040**: DiagnosticView MUST expose the eye-relative distances from a held measurement to
  the calibrated left and up references so a left-to-up confusion can be compared before any
  threshold change. Capture and verification MUST use the same axis order, orientation, and
  target labels for that comparison.
- **FR-041**: The development-only DiagnosticView MUST provide an `Export Diagnostic Session`
  action through the iOS share sheet. The exported, versioned JSON MUST contain only aggregate
  calibration captures and completed or failed verification attempts, preserving each attempt
  before Retry or Next changes the active state. Each attempt MUST identify the candidate revision,
  calibration reference summaries, requested target, active measurement strategy, coordinate
  convention, classifier settings, frame and exclusion counts, same-unit verification measurements,
  nine- and five-direction outcomes, top-two score meanings, provisional winner counts, longest
  stable run, required stability rule, and final decision reason. Frames, landmark traces, raw eye
  crops, and composed or spoken messages MUST NOT be exported; session data remains in memory until
  the caregiver explicitly exports it.
- **FR-042**: After labeled captures exist, DiagnosticView MUST provide a development-only repeat
  comparison that keeps the active candidate revision unchanged and records fresh left, center, and
  right holds without recalibration. Each repeat row MUST show the hold mean and its original target
  reference in the same units. The existing classifier thresholds MUST remain unchanged during this
  comparison.
- **FR-043**: Diagnostic live gaze and completed-attempt stable output MUST use a rolling temporal
  rule that can replace an earlier direction when a new direction is sustained. The current
  development rule is provisional: evaluate the latest eight usable samples and accept a direction
  only when at least six provisional winners support it and the newest sample agrees. The UI MUST
  cue the tester to hold steadily, score the settled interval, and report inconclusive when the
  support criterion is not met. The requested prompt MUST remain outside scoring. The interval and
  support values MUST be exported per attempt and remain subject to physical-device validation.

### Key Entities

- **Calibration target**: One of the nine directions the person is asked to look toward: center,
  four cardinals, or four diagonals.
- **Calibration attempt**: The caregiver-started observation period for one target, including its
  usability result and replacement status.
- **Calibration profile**: The locally retained set of accepted target captures and the associated
  verification outcome that makes the profile usable for launch routing.
- **Verification prompt**: The direction expected for the current verification step, recorded
  from the fixed sequence and kept independent of recognition.
- **Verification result**: The direction currently recognized from live gaze input, or an
  explicitly classified `center`, `neutral`, or `unavailable` state. `center` is a stable
  intentional center match; `neutral` has valid tracking but no stable direction; `unavailable`
  has no valid current tracking sample.
- **Replacement candidate**: A new profile being calibrated while the previously accepted profile
  remains available for recovery.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: On a physical iPhone, a caregiver can complete a fresh nine-direction calibration,
  reach live verification, tap Accept Calibration, and enter the existing board without manually
  editing or deleting stored data.
- **SC-002**: In a deterministic test suite, 100% of target cases have zero active captures
  until the first usable capture succeeds, then exactly one active capture; an unusable retry
  preserves the last usable capture, if any, and a usable retry replaces it.
- **SC-002a**: In a deterministic test suite, 100% of successful retries that change a candidate
  require all nine directions to be reverified before acceptance, while failed retries preserve
  the prior verification mismatch and the previously saved profile.
- **SC-002b**: In a deterministic test suite, verification of a replacement candidate recognizes
  stable live input from that candidate rather than the existing saved profile, while the saved
  profile remains unchanged until caregiver acceptance and a successful replacement save.
- **SC-003**: In a deterministic test suite, 100% of unavailable-input events during capture or
  verification leave the profile unaccepted and expose a recovery action.
- **SC-008**: On a physical iPhone, the caregiver can see the camera image, face-position guide,
  eye/pupil markers, and explicit tracking state during positioning and capture, with no stale
  marker remaining after a tracking-loss frame.
- **SC-009**: In deterministic coordinate tests, the face guide and eye/pupil markers map to the
  same displayed locations for mirrored front-camera input, aspect-fill crop offsets, and both
  supported landscape orientations.
- **SC-010**: In physical-iPhone comparison runs, each tested direction records separate aggregate
  outcomes for eyes-moving/head-still and head-moving/gaze-held observations, including the first
  failing stage when recognition cannot be evaluated. No production measurement or threshold is
  selected until these observations are recorded.
- **SC-011**: In deterministic layout tests using the smallest supported landscape viewport, both
  supported landscape orientations keep the full face guide, all nine indicators, and the primary
  action within the usable safe area without overlap, including the longest positioning,
  countdown, and verification status messages.
- **SC-012**: In deterministic overlay mapping tests, pupil markers use the same full-screen
  aspect-fill bounds as the camera preview; each available pupil is mapped independently and a
  missing pupil has no marker. The result remains aligned in both supported landscape orientations
  without changing recognition thresholds.
- **SC-013**: In deterministic layout tests for both supported landscape orientations, the enlarged
  oval, eight arrows, center crosshair, title row, instruction row, and primary action remain
  visible at the shortest supported viewport, with the arrows outside the oval and the action
  clear of the targets.
- **SC-014**: In deterministic Diagnostic tests, four completed holds remain visible together;
  each row contains requested target, nine-direction result, five-direction result, usable/
  received counts, positioning status, and an inconclusive reason when applicable. The reports
  use the same samples and candidate references for both direction sets.
- **SC-015**: In a deterministic export test, a completed left-prompt hold classified as up remains
  in the versioned JSON after the caregiver advances to the next prompt, and its candidate revision
  and calibration reference are unchanged and independently identifiable from the next prompt.
- **SC-004**: In a deterministic test suite, 100% of launches with a usable profile route to the
  board, and 100% of launches with an absent or incompatible profile route to calibration.
- **SC-005**: On a physical iPhone, live verification begins with left, right, up, and down,
  then continues with center, upper-left, upper-right, lower-left, and lower-right; it displays
  the recognized direction from current gaze and
  visibly reports tracking loss when the eyes are not recognized; each direction remains pending
  until a stable live match occurs, and requested-target prompts alone never cause acceptance.
- **SC-005b**: In deterministic verification tests, the first four prompts can produce left and
  right stable matches, an up stable mismatch detected as down, and an inconclusive down attempt;
  the compact summary shows all four outcomes and `Accept Calibration` remains unavailable.
- **SC-005a**: In deterministic verification tests, three consecutive mismatches for one prompt
  produce one unreliable-direction warning, show both directions, do not enable acceptance, and
  are cleared by a stable targeted retry; tracking-loss attempts do not increment the mismatch
  count.
- **SC-006**: In recovery tests, 100% of canceled or failed replacement calibrations preserve the
  prior usable profile and return the caregiver to the board without requiring recalibration.
- **SC-007**: Caregiver review confirms that the existing landscape board and joystick sequence
  remains usable after successful calibration, relaunch, and canceled or failed recalibration.

## Assumptions

- The caregiver is the operator who starts captures, advances the fixed verification sequence,
  decides whether a live verification is satisfactory, and accepts the profile by tapping Accept
  Calibration.
- The provisional safety rule for repeated confusion is to block acceptance, explain that the
  result is not reliable, and offer retry or recalibration. No automatic remapping or silent
  acceptance is assumed.
- A profile has no automatic expiration in this feature; it remains usable until replaced,
  removed, or found incompatible with the current profile rules.
- The existing deployment target configured in the project remains unchanged for this feature.
- The existing board and joystick are the behavioral reference; this feature does not alter
  board spelling, joystick visibility, gaze-to-board input, blink confirmation, or speech of
  composed messages.
- Camera input is evaluated on-device. Persisted data is limited to the calibration profile
  needed for reuse.
- Physical-iPhone validation is required for camera permission, orientation and mirroring,
  landmark quality, live direction recognition, and tracking-loss behavior. Simulated input is
  sufficient for domain and recovery logic tests.
- The current-state audit identified no Becker chart or earlier prototype document; the current
  board implementation remains the available reference until the owner supplies another source.
- Capture timing and quality thresholds are provisional assumptions until the physical-iPhone
  experiment validates or changes them; capture runs from spoken 3 through spoken zero.

## Resolved Product Decisions

- **Verification authority**: The caregiver alone accepts a successful verification by tapping
  Accept Calibration. No gaze or blink confirmation is required for this milestone.
- **Repeated direction confusion**: Three consecutive mismatches for the same prompt mark the
  direction unreliable, keep Accept Calibration disabled, show requested and recognized
  directions, and offer targeted retry or recalibration. A stable retry match clears the warning;
  caregiver override is not part of this feature.
- **Acceptance coverage**: All nine directions must achieve a stable live match before Accept
  Calibration is enabled. A mismatch or tracking loss leaves that direction pending, while other
  successful matches are retained.

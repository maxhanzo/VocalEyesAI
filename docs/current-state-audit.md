# VocalEyesAI Current-State Audit

## Scope and evidence

This audit describes the current checkout before Feature 001 is specified. It traces the
running app's source paths, not an intended future architecture. Findings are labelled as:

- **Source-confirmed** — directly shown by the current source, project metadata, or Git history.
- **Owner-reported** — supplied in the audit request; not independently reproduced here.
- **Device-verified** — observed on an actual iPhone during this audit. No device session was
  available, so no finding has this label.
- **Hypothesis** — a likely explanation or consequence that requires device or focused test
  verification.

The constitution was read first from `.specify/memory/constitution.md` (v1.0.0). It requires
input integrity, dependency ownership, caregiver recovery, privacy, deterministic testing, and
explicit separation between intended behavior and physical-device evidence. This document is
an audit only; it does not choose Feature 001 requirements or implementation details.

## Checkout inventory

### Application structure

**Source-confirmed.** The checkout contains one application target and the following active
source areas:

- `App/AppCoordinator.swift`, `ContentView.swift`, and `VocalEyesAIApp.swift` provide launch and
  routing.
- `Domain/BeckerBoard.swift`, `Calibration.swift`, `EyeMovement.swift`, `EyeTracking.swift`,
  and `WordPredicting.swift` provide board and calibration models and mapping logic.
- `Features/Calibration/CalibrationView.swift` and `CalibrationViewModel.swift` provide the
  caregiver calibration flow.
- `Features/Communication/VocalEyesView.swift`, `VocalEyesViewModel.swift`, `JoystickView.swift`,
  `LetterGridView.swift`, and `ComposerBar.swift` provide the patient-side board and composer.
- `Infrastructure/Camera/CameraCalibrationCaptureService.swift` provides the AVFoundation and
  Vision prototype; `CalibrationServices.swift` provides contracts, mocks, and local storage;
  `OfflineSpeechAnnouncer.swift` provides AVSpeechSynthesizer playback.

**Source-confirmed.** `VocalEyesAI.xcodeproj` has one shared `VocalEyesAI` scheme and one
application target. The active test plan is also named `VocalEyesAI`, but Xcode reports zero
tests. No test source files or fixtures are present in the checkout inventory.

**Source-confirmed.** Relevant evaluated target settings are:

- `IPHONEOS_DEPLOYMENT_TARGET = 18.6`.
- `SUPPORTED_PLATFORMS = iphoneos iphonesimulator`.
- `TARGETED_DEVICE_FAMILY = 1,2` (iPhone and iPad), despite the product goal being iPhone-only.
- Swift 5.0, default actor isolation `MainActor`, and minimal strict concurrency.
- Camera usage description is present: “Vocal Eyes uses the front camera to detect eye
  movements during calibration and communication.”
- Code coverage is enabled, but there are no tests to exercise it.

**Source-confirmed.** There is no repository lint configuration or lint script visible in the
checkout inventory. The constitution's configured-lint requirement therefore has no currently
identified command to run.

### Reference material and history

**Source-confirmed.** No Becker chart, design reference, feature specification, acceptance
criteria, or earlier prototype document is present in the checkout inventory. The only board
reference in the current source is the implementation in `Domain/BeckerBoard.swift` and the
rendering in `LetterGridView.swift`.

**Source-confirmed.** Git history records three relevant stages:

- `236435b` (on `main`): “Calibration, eye gaze up and down”; introduced the original app,
  calibration, camera prototype, and communication prototype.
- `83b57d2`: “Left and Right gaze calibration”; extended the calibration domain and view model.
- `779ab00` (current `HEAD`): “Gary Becker's grid implemented with Joystick - VocalEyesView”;
  replaced the earlier communication implementation with the current grid and joystick.

These commits document previous implementation attempts, but they do not document a successful
physical-iPhone result. **Device-verified:** none available.

## Flow 1 — Launch and recovery

### Entry points and route decision

The entry point is `VocalEyesAIApp.body`, which presents `ContentView` inside a `WindowGroup`
(`VocalEyesAI/VocalEyesAI/VocalEyesAIApp.swift:10-16`). `ContentView` creates one
`AppCoordinator` in `@State` and switches on `coordinator.route`
(`ContentView.swift:3-20`).

`AppCoordinator.init` constructs the production dependencies and immediately calls
`profileStore.load()`. A nil result routes to `.calibration`; any non-nil result routes to
`.communication` (`AppCoordinator.swift:19-31`). The route decision is therefore based only on
whether JSON decoding returns a profile, not on profile completeness, schema version, sample
quality, camera availability, or successful live verification.

**Source-confirmed.** The production coordinator injects `UserDefaultsCalibrationProfileStore`,
one `CameraCalibrationCaptureService`, and `OfflineSpeechAnnouncer`. It constructs
`CalibrationViewModel` with that camera service for both capture and preview, but constructs
`VocalEyesViewModel` without any gaze, blink, or tracking service
(`AppCoordinator.swift:12-31`).

### Save, load, validation, replacement, and removal

`UserDefaultsCalibrationProfileStore` stores a JSON-encoded `CalibrationProfile` under the key
`calibration.profile`. `load()` returns nil when the key is absent or decoding fails; `save`
overwrites the key; `remove` deletes it (`Infrastructure/CalibrationServices.swift:50-82`).
There is no explicit profile version, structural validation, minimum sample validation, or
per-target completeness validation in the store.

`CalibrationViewModel.saveProfileIfComplete()` creates and saves a profile only when the current
step is the last step and `captures.count == plan.steps.count`
(`CalibrationViewModel.swift:329-340`). `profileWasSaved()` is a count check over in-memory
captures and is not used by the coordinator or view to validate the persisted profile
(`CalibrationViewModel.swift:195-197`).

The caregiver-facing `Calibrate` button in `VocalEyesView` calls the coordinator closure
(`VocalEyesView.swift:8-15`). `ContentView` wires that closure to `coordinator.resetCalibration`
(`ContentView.swift:16-19`), not merely to `showCalibration`. Therefore, as soon as the
caregiver taps Calibrate, `resetCalibration()` removes the previous UserDefaults profile,
resets the calibration view model, and changes the route to `.calibration`
(`AppCoordinator.swift:48-52`). The previous valid profile is not retained as a recovery
fallback while recalibration is in progress.

`enterCommunication()` stops preview tracking, calls `profileStore.load()` again, and refuses to
change route when it returns nil (`AppCoordinator.swift:34-42`). The source does not show a
visible failure route or a distinction between a missing profile and a corrupt/invalid profile.

### Flow assessment

**Source-confirmed gap.** Launch recovery treats decodable JSON as valid, while the constitution
requires profile validity and caregiver recovery to be defined and preserved when gaze input is
unavailable.

**Source-confirmed gap.** Recalibration is destructive at button tap. A failed or abandoned
calibration leaves no previous profile to restore.

**Hypothesis.** A repeat on the final calibration step can prevent saving permanently in that
calibration run, because repeat does not remove the prior capture and saving requires exact
count equality. The mechanics are source-confirmed; the user-visible consequence needs a
focused test.

## Flow 2 — Camera to calibration preview

### Running plan and capture sequence

`CalibrationPlan` defines a `standard` plan with center, two samples each for left/right/up/down,
and two samples for each diagonal, plus a shorter `testing` plan with center and two samples
each for up/down/left/right (`Domain/Calibration.swift:51-72`). However,
`CalibrationViewModel` defaults to `.testing` (`CalibrationViewModel.swift:41-46`), and the
production `AppCoordinator` does not override that default (`AppCoordinator.swift:25-30`).

**Source-confirmed.** The running app therefore uses the eight-step testing plan:
center, up, up, down, down, left, left, right, right. It does not capture diagonal targets in
the production route, although the domain and UI define them.

For each step, `primaryAction()` transitions from ready to a task. The task announces “Ready,”
waits 0.5 seconds, starts a `CalibrationCaptureSession`, announces 3/2/1 with approximately
350 ms waits, finishes the session, waits 0.2 seconds, announces “Done,” appends the capture,
and moves to `waitingForNext` (`CalibrationViewModel.swift:98-128`, `270-325`). The final capture
immediately saves the profile through `saveProfileIfComplete`.

### Frame path, orientation, and sample creation

`CameraCalibrationCaptureService.startCapture(target:)` requests camera access, configures a
front `builtInWideAngleCamera`, uses a VGA 640x480 session, installs itself as the video output
delegate, starts the session, and records an `ActiveCapture` for the requested target
(`CameraCalibrationCaptureService.swift:27-55`, `123-156`).

For each sample buffer, `processFrame` runs only while capture or preview is active. It creates a
`VNDetectFaceLandmarksRequest` and uses `VNImageRequestHandler` with orientation
`.upMirrored` (`CameraCalibrationCaptureService.swift:200-216`). No separate
`AVCaptureConnection` orientation or mirroring configuration is set in this service. It requires
the first face observation, both left and right pupil regions, and non-empty averaged pupil
points. It averages the two pupil centers, normalizes x to approximately -1...1 and y to
approximately -1...1 with image y inverted, and creates an `EyeTrackingSample`
(`CameraCalibrationCaptureService.swift:219-255`).

During calibration, every frame meeting those landmark guards is appended to the active capture.
There is no threshold on landmark confidence, pupil geometry, face pose, movement stability,
sample dispersion, or minimum sample count at capture time. `finishCapture` rejects only an
empty sample array; otherwise it calculates mean x/y, average radial dispersion, and records
the sample count (`CameraCalibrationCaptureService.swift:158-195`).

**Source-confirmed.** “Acceptable sample” currently means “a frame has both pupil landmark
regions with at least one point,” and a capture is acceptable if at least one such frame was
collected. `dispersion` is measured and persisted, but does not reject a capture.

### Repeat Step

The view enables Repeat Step only in `waitingForNext` and only for non-center targets
(`CalibrationView.swift:101-107`). `repeatCurrentStep()` returns the view model to ready and
announces the instruction; it does not delete or replace the previously appended capture
(`CalibrationViewModel.swift:120-128`). A new capture is appended later. Since final saving
requires `captures.count == plan.steps.count`, repeated steps can make the count exceed the
plan count and block persistence. **Hypothesis:** this is the likely source of the final-step
repeat failure; no automated test or device result confirms it.

### Preview classification and tracking loss

After the last step, the caregiver advances to preview. `startPreviewTracking()` loads the
stored profile, constructs `CalibrationPreviewMapper`, records whether diagonal captures exist,
starts the preview stream, maps each sample, and calls `updatePreview`
(`CalibrationViewModel.swift:98-118`, `199-235`). Preview smooths x/y with factor 0.16, clamps
the radius to 0.85, classifies a candidate after a five-update stability count, and displays
the candidate target (`CalibrationViewModel.swift:130-164`). The classifier threshold is 0.24
per axis (`CalibrationViewModel.swift:242-267`).

`CalibrationPreviewMapper` uses only center, left, right, up, and down captures to map each axis;
diagonal captures are not read at all (`Domain/EyeTracking.swift:8-80`). If a profile contains
diagonal captures, `CalibrationViewModel` sets `previewSupportsDiagonals`, and the classifier
can label diagonal quadrants, but the measured diagonal values never influence the mapped x/y.
The diagonal flag changes only whether both axes above threshold are called diagonal.

**Source-confirmed.** The running production plan does not create diagonal captures, so preview
will normally leave `previewSupportsDiagonals` false and collapse diagonal input to the dominant
cardinal axis. Even with the standard plan, diagonal samples do not influence coordinate mapping.

When Vision cannot find required landmarks, `processFrame` simply returns without yielding a
sample (`CameraCalibrationCaptureService.swift:219-223`). The preview therefore retains its
last smoothed coordinate and highlighted target. If the stream throws, the view model displays
“Preview unavailable. Please recalibrate.” (`CalibrationViewModel.swift:217-234`). There is no
explicit camera-interruption event, tracking-loss state, timeout, neutral reset, or unavailable
tracking signal. If a stream ends quietly, the source has no separate handling for that case.

**Source-confirmed gap.** The constitution requires unavailable tracking to be distinct from a
neutral gaze and requires tracking loss never to commit a selection. The current preview has no
unavailable condition; it freezes the last state on missing landmarks.

### Production dependencies versus mocks and previews

The production composition root uses `CameraCalibrationCaptureService`,
`UserDefaultsCalibrationProfileStore`, and `OfflineSpeechAnnouncer`. The default initializer of
`CalibrationViewModel` instead uses `MockCalibrationCaptureService`,
`MockEyeTrackingStreamService`, `UserDefaultsCalibrationProfileStore`, and
`SilentSpeechAnnouncer` (`CalibrationViewModel.swift:41-53`). SwiftUI previews construct these
defaults (`CalibrationView.swift:124-129`, `ContentView.swift:25-27`). The mock capture always
returns 30 samples at (0,0), and the mock preview emits one neutral sample
(`Infrastructure/CalibrationServices.swift:18-47`).

**Source-confirmed.** Preview and default-initializer behavior are not evidence that the camera
works. The owner reports that eye tracking and calibration do not work as expected; the precise
device failure and cause remain unknown. **Owner-reported; device-verified:** not available.

## Flow 3 — Joystick to composed letter

### Authoritative board mapping

`BeckerBoard.BlockPosition.init(direction:)` maps the six block directions to the two-row,
three-column board. Each block's `letters` dictionary maps joystick directions to letters
(`Domain/BeckerBoard.swift:2-29`). For example, the upper-middle block maps up/left/right/down
to F/E/G/H; the upper-left block maps up/left/right/down to B/A/C/D.

`VocalEyesViewModel.Selection` is the communication state: `choosingBlock(candidate)` or
`choosingLetter(confirmedBlock, candidateLetter)` (`VocalEyesViewModel.swift:6-20`).
`LetterGridView` derives block and letter highlights from that state and obtains each block's
letters from `BeckerBoard` (`LetterGridView.swift:22-47`). The view separately defines visual
letter positions by direction (`LetterGridView.swift:52-60`), so board content mapping is
centralized but visual placement is a second mapping.

### GA sequence

The current joystick offers eight direction buttons and a center confirm button
(`JoystickView.swift:8-25`). The patient-side sequence for “GA” is:

1. Press **Up**. `look(.up)` maps to `BlockPosition.upperMiddle`; the upper-middle block is
   highlighted (`VocalEyesViewModel.swift:39-49`).
2. Press the center confirm. `confirm()` changes state to
   `choosingLetter(.upperMiddle, nil)`; the block remains highlighted and no letter is yet
   committed (`VocalEyesViewModel.swift:52-61`).
3. Press **Right**. The upper-middle dictionary returns `G`; the letter candidate is highlighted.
4. Press the green letter-confirm button. `confirm()` appends G and resets to
   `choosingBlock(nil)`.
5. Press **Upper left**. `look(.upperLeft)` selects the upper-left block.
6. Confirm the block, press **Left** to select A, then confirm the letter. A is appended and the
   state resets to block selection.

**Owner-reported.** The owner reports that the landscape VocalEyesView works as intended with
its joystick. **Source-confirmed.** The source supports the stated block/letter transition;
**device-verified:** no physical-iPhone result was collected during this audit.

### Existing inputs and missing live path

The existing communication input method is direct calls to `VocalEyesViewModel.look(_:)` and
`confirm()`, supplied by `JoystickView`. Composer actions call `space`, `backspace`, and `speak`
through `ComposerBar` (`VocalEyesView.swift:17-23`). The domain also defines `UserSignal.gaze`,
`confirm`, `reject`, and other signals (`Domain/EyeMovement.swift:17-23`), but no production
consumer routes those signals into `VocalEyesViewModel`.

`AppCoordinator` does not inject a tracking service into `VocalEyesViewModel`, and the camera
service is used only by `CalibrationViewModel` for calibration capture and preview
(`AppCoordinator.swift:25-31`). There is no blink detector, long-blink confirmation path,
tracking-loss event path, or camera event subscription in the communication feature.

**Source-confirmed.** Current live camera or blink events do not reach the board selection
methods. Hands-free spelling is therefore not implemented in the current communication flow.
**Hypothesis:** the owner-reported joystick success is isolated from the camera failure because
the joystick exercises the board state machine directly while the camera never enters it.

## Constitution alignment and first-feature gaps

The following gaps affect Feature 001 without prescribing its solution:

| Constitution area | Current evidence | Audit impact |
| --- | --- | --- |
| One authoritative mapping | `BeckerBoard` is shared for content and selection, but `LetterGridView.location` separately maps visual positions. | Verify camera/user-perspective direction and visual placement together. |
| Neutral/unavailable distinction | `EyeMovement.neutral` exists, but camera drops missing landmarks and preview retains the last state. | A tracking-loss condition is not represented end to end. |
| Deliberate blink confirmation | No blink or eye-closure implementation exists. | Confirmation is joystick-only. |
| SwiftUI/Combine/MVVM and composition root | Communication uses Combine/MVVM; coordinator uses `@Observable`, not Combine, and calibration uses `@Observable` rather than the constitution's required `@Published ViewState`. | Architecture is only partially aligned. |
| Profile validity and recovery | UserDefaults decode-or-nil is the only validation; Calibrate removes the old profile immediately. | Caregiver recovery can be lost before a replacement is verified. |
| Domain/Data boundary | Camera and storage contracts are in `Infrastructure`, and production camera service exposes framework-adjacent behavior there. | The intended Core/Domain and Data separation is not adopted yet. |
| Deterministic automated testing | Xcode reports zero tests and no fixtures. | Board, calibration, profile, timing, and recovery behavior are unverified automatically. |
| Lifecycle ownership | Capture and preview tasks exist, but interruption/background behavior and all cancellation paths are not modeled. | Duplicate delivery, frozen preview, and session recovery remain open. |
| Privacy | Camera processing is local and UserDefaults stores calibration JSON; no analytics code is present. | This is consistent with the privacy intent, but logging/analytics behavior has not been exercised. |
| iPhone-only scope | Target family is `1,2`, not iPhone-only. | Confirm whether the product scope requires a project-setting change in a later task. |

## Behavior to preserve

- The landscape `VocalEyesView` patient-side interaction and joystick flow (owner-reported).
- The two-stage distinction between block highlight/confirmation and letter highlight/confirmation
  (`VocalEyesViewModel.Selection`).
- The current `BeckerBoard` letter relationships and reset-after-letter behavior.
- Caregiver-visible calibration entry and spoken calibration prompts where they remain useful.

## Gaps Feature 001 must address

- A verified camera-to-domain input path that can reach the same board-selection logic as the
  joystick.
- Explicit neutral, unavailable tracking, deliberate blink, reopening, and confirmation states.
- Calibration profile validity, non-destructive replacement/recovery behavior, and a defined
  repeat-step outcome.
- A clear orientation/mirroring contract and a decision about whether measured diagonals affect
  classification.
- Deterministic tests and controllable clock/input seams for the selection and blink rules.

## Questions and physical-iPhone checks still needed

- On the target iPhone and iOS 18.6 deployment target, does `.upMirrored` match the intended
  user-perspective direction in portrait and landscape, or is the sample axis reversed?
- What exact failure occurs during camera permission, face/pupil landmark detection, capture,
  preview, or profile save on the owner’s device?
- Does the front camera deliver the expected landmark coordinates while the user looks in each
  cardinal and diagonal direction, and are they stable enough for the current thresholds?
- What should happen to the last valid profile if recalibration is abandoned, interrupted, or
  produces an invalid replacement?
- Can a sustained eye closure be detected reliably on the physical iPhone, and can reopening
  gate exactly one confirmation without accidental commits?
- Is the intended product truly iPhone-only, requiring `TARGETED_DEVICE_FAMILY` to be narrowed,
  or is iPad support intentional?
- What Becker chart or earlier prototype should be treated as the authoritative visual reference?


# Feature 001 Research

## Decision: Build a diagnostic mode before validating gaze measurement on a physical iPhone

The comparison requires a runnable development-only diagnostic mode. It must consume one shared
front-camera frame and landmark stream, evaluate both the current full-image pupil midpoint and an
eye-relative pupil position, collect labeled captures for all nine directions, and run a fresh
verification pass for both strategies. The caregiver must be able to open this mode by touch on
first launch even when no saved profile exists. Aggregate results may be retained for analysis;
frames and landmark traces remain in memory only.

The expected verification direction is recorded by the diagnostic coordinator and is never passed
to either recognizer. The diagnostic mode is not a production calibration acceptance path.

## Decision: Validate gaze measurement on a physical iPhone before choosing the production path

**Rationale:** The audit found no device-verified result and identified orientation, head movement,
and diagonal recognition as unknowns. The feature cannot safely claim all nine user-relative
directions from source inspection alone.

**Alternatives considered:**

- Keep the current full-image pupil midpoint without comparison: rejected because it leaves the
  highest-risk recognition assumption untested.
- Select eye-relative measurement from theory alone: rejected because landmark quality and actual
  device geometry may make it worse for this user.
- Compare both measurements from the same live frames with the same device protocol, then choose
  based on observed confusion and stability: selected. If neither strategy reliably separates all
  nine directions, record the confusion and leave the production choice open.

## Decision: Run a nine-direction, user-relative device experiment

The experiment must cover center, up, down, left, right, upper-left, upper-right, lower-left, and
lower-right. For every target, repeat the following under both measurement candidates:

1. Center the user and capture a stable target without head movement.
2. Repeat while making small, controlled head translations and rotations while keeping gaze on
   the target.
3. Test adjacent distinctions, especially center versus up/down and upper-left versus up/left.
4. Repeat the full matrix in both supported landscape orientations and verify user-relative
   labels.

Record valid-sample rate, dispersion, stable-match latency, direction confusion counts, and
whether missing landmarks become unavailable rather than a stale direction. Deliberately prompt
one direction and provide stable live input for another, such as prompt up/input left, to verify
prompt/recognizer independence.

**Device evidence boundary:** Only a physical iPhone can establish orientation, mirroring,
recognition quality, head-movement tolerance, diagonal separation, and useful thresholds.
Simulator and deterministic tests can establish state transitions and prompt independence, but
not camera recognition quality.

## Decision: Define usable capture and stable match as explicit domain outcomes

Initial measurable assumptions are 30 valid samples captured from spoken 3 through spoken zero,
no more than 20% invalid frames, and dispersion no greater than 0.12 normalized radius units.
A stable match is five consecutive valid outputs for the same direction within approximately
750 ms, with no unavailable sample between outputs. These are starting values for the experiment,
not hardcoded conclusions.

The recognizer must classify valid tracking with a stable intentional center result as `center`;
valid tracking without a stable direction as `neutral`; and no valid current camera/face/landmark
sample as `unavailable`. These state boundaries are part of the deterministic contract and their
numeric thresholds remain provisional until device testing.

**Alternatives considered:**

- Accept any non-empty sample set: rejected because the audit showed the prototype currently
  accepts this and provides no reliability boundary.
- Use only a fixed duration: rejected because duration does not distinguish noisy from stable
  observations.
- Combine sample count, invalid-rate, dispersion, and stable-output count: selected as a
  testable baseline that can be tuned from device evidence.

## Decision: Keep prompt and recognition as separate inputs

The verification flow owns a fixed nine-direction permutation distinct from calibration. The
recognizer receives only live camera-derived samples and returns a direction or unavailable
tracking. The prompt is stored beside, but never passed into, recognition. A test can therefore
prompt up, provide stable left input, and assert exactly one mismatch for that caregiver-started
attempt.

**Alternative rejected:** Letting the prompt bias classification or using the requested target as
a fallback would make verification unable to detect confusion.

## Decision: Use transactional candidate replacement

The active profile and replacement candidate are separate lifecycles. A target has zero active
captures before its first usable capture, exactly one active capture afterward, and a failed retry
does not replace the last usable capture. A successful retry replaces it. If a successful retry
changes the candidate, all nine directions require verification again. The active saved profile
remains usable throughout.

Verification must recognize the current candidate on both first run and recalibration. A
deterministic test must seed saved profile A and candidate profile B, feed stable samples that
match B but not A, and assert that verification succeeds against B while A remains unchanged
until caregiver acceptance.

Saving an accepted replacement must be all-or-nothing. If it fails, the old profile remains
stored and active, and the caregiver sees an actionable save-failure state.

## Decision: Add a unit-test target before deterministic coverage

The audit found one application target, an active test plan with zero tests, and no unit-test
target. The implementation plan therefore includes creating a unit-test target before adding
deterministic calibration, recognizer, profile, and candidate-versus-active-profile tests.

This is repository evidence, not a device finding. Physical-iPhone recognition conclusions remain
blocked on the risk-first experiment.

## Decision: Keep Feature 002 out of this plan

The plan does not connect gaze recognition to `VocalEyesViewModel`, implement long-blink
confirmation, or hide the joystick. The existing joystick and landscape board are the regression
reference, including the GA sequence.

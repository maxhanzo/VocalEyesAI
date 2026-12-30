# Feature 002 Data Model and State Transitions

## Domain values

### `GazeInput`

`GazeInput` is a domain event containing:

- `direction`: a user-relative `EyeMovement`, including `neutral` when appropriate;
- `measurement`: the eye-relative displacement in the profile's coordinate convention;
- `sampleSequence` and `timestamp`;
- `availability`: usable or unavailable, with a reason such as missing landmarks, interruption,
  or incompatible profile.

The expected board direction is not a field of this event and is never passed to the recognizer.

### `EyelidObservation`

An eyelid event contains:

- `state`: `open`, `closed`, or `unavailable`;
- `timestamp` from the camera frame;
- `trackingEvidence`: valid face and eye landmarks, or a concrete unavailable reason;
- an optional frame/sample sequence for ordering.

`closed` means the camera service had sufficient evidence to observe eyelid closure. `unavailable`
means the service cannot distinguish closure from missing tracking. It is not treated as open.

### `SelectionPhase`

```text
blockSelection(token, boundarySequence)
letterSelection(lockedBlock, token, boundarySequence)
```

The token increments after stage-one confirmation. The boundary is the first sample sequence or
timestamp eligible for the new phase. The locked block is retained for rendering and letter
lookup; composed text is unchanged.

### `StableGazeCandidate`

Contains `direction`, the phase token, the supporting sample interval, support count, and the
timestamp at which the six-of-eight rule became true. A candidate from another phase is stale and
cannot be confirmed.

### `PendingLongBlink`

Contains:

- the last stable pre-closure candidate and its phase token;
- `closedAt` camera timestamp;
- minimum duration in milliseconds;
- whether the closure has been invalidated by unavailable tracking or mode change;
- whether reopening has already consumed the gesture.

No confirmation is emitted while this object is merely active. Reopening consumes it once if it
was not invalidated and `reopenedAt - closedAt >= minimumDuration`.

### `ConfirmationRequest`

Contains source (`touch` or `longBlink`), phase token, candidate direction, and event timestamp.
The board applies it through the existing `confirm()` operation. A request whose phase token is
stale is ignored.

## State transitions

```text
blockSelection
  --stable gaze--> highlighted block
  --touch or qualifying blink on reopening--> lockedBlock(letterSelection, new token)

letterSelection
  --new-phase stable gaze--> highlighted letter
  --touch or qualifying blink on reopening--> append one letter; blockSelection(new token)
```

Stage one locks whichever block was selected, preserves the blue block highlight, and leaves text
unchanged. Stage two appends exactly one letter and clears transient block and letter highlights.

## Long-blink transitions

```text
open + stable pre-closure candidate
  --closed observation--> pendingLongBlink
pendingLongBlink
  --closed frames--> pendingLongBlink (no commit)
pendingLongBlink
  --unavailable before reopening--> canceled; no commit
pendingLongBlink
  --mode switch / route exit--> canceled; clear selection; preserve composed text
pendingLongBlink
  --open observation after threshold--> one ConfirmationRequest; consumed
pendingLongBlink
  --open observation before threshold--> canceled; inconclusive
```

Ordinary blinks, neutral gaze, missing landmarks, and unavailable tracking produce no confirmation.
After a consumed gesture, another confirmation requires reopening and a fresh stable candidate in
the new selection phase.

## Invariants

1. Only a compatible accepted eye-relative profile can feed production gaze selection.
2. Center may be highlighted but never confirms.
3. A sustained closure produces at most one confirmation.
4. A phase boundary excludes all old gaze samples from the next selection.
5. Touch and blink use the same board confirmation operation.
6. Camera frames, landmarks, eyelid observations, and composed messages remain in memory only.

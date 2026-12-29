import Foundation
import Observation

enum CalibrationVerificationOutcome: Equatable, Sendable {
    case stableMatch
    case stableMismatch(CalibrationTarget)
    case inconclusive

    var displayText: String {
        switch self {
        case .stableMatch:
            return "stable match"
        case .stableMismatch(let detected):
            return "stable mismatch (detected \(detected.displayName))"
        case .inconclusive:
            return "inconclusive"
        }
    }
}

struct CalibrationVerificationSummaryEntry: Identifiable, Equatable, Sendable {
    let target: CalibrationTarget
    let outcome: CalibrationVerificationOutcome?

    var id: CalibrationTarget { target }
    var displayText: String { outcome?.displayText ?? "pending" }
}

@MainActor
@Observable
final class CalibrationViewModel {
    enum Phase: Equatable {
        case positioning, ready, countingDown, capturing, waitingForNext
        case verificationReady, verifying, verificationComplete, accepted
    }

    private let plan: CalibrationPlan
    private let captureService: any CalibrationCapturing
    private let observationService: any CameraObservationStreaming
    private let profileStore: any CalibrationProfileStoring
    private let announcer: any SpeechAnnouncing

    private(set) var phase: Phase = .positioning
    private(set) var stepIndex = 0
    private(set) var countdownValue: Int?
    private(set) var statusMessage = "Position the stand around the person's comfortable resting position."
    private(set) var captures: [CalibrationCapture] = []
    private(set) var previewX = 0.0
    private(set) var previewY = 0.0
    private(set) var previewTarget: CalibrationTarget = .center
    private(set) var requestedVerificationTarget: CalibrationTarget?
    private(set) var detectedVerificationTarget: CalibrationTarget?
    private(set) var liveGazeTarget: CalibrationTarget?
    private(set) var lastVerificationTarget: CalibrationTarget?
    private(set) var verifiedDirections: Set<CalibrationTarget> = []
    private(set) var verificationOutcomes: [CalibrationTarget: CalibrationVerificationOutcome] = [:]
    private(set) var showsCardinalVerificationSummary = false
    private(set) var latestFrame = CameraPreviewFrame.awaitingCalibration

    private var captureTask: Task<Void, Never>?
    private var observationTask: Task<Void, Never>?
    private var verificationTask: Task<Void, Never>?
    private var smoothedPreviewX = 0.0
    private var smoothedPreviewY = 0.0
    private var pendingPreviewTarget: CalibrationTarget?
    private var pendingPreviewTargetCount = 0
    private var previewSupportsDiagonals = false
    private var restingPositionConfirmed = false
    private var verificationOrderIndex = 0
    private var stableDetectedTarget: CalibrationTarget?
    private var stableDetectedTargetCount = 0
    private var verificationWinners: [CalibrationTarget] = []

    static let cardinalVerificationOrder: [CalibrationTarget] = [.left, .right, .up, .down]
    static let verificationOrder: [CalibrationTarget] = [
        .left, .right, .up, .down, .center,
        .upperLeft, .upperRight, .lowerLeft, .lowerRight
    ]

    let captureStartDelay: TimeInterval = 0.5
    let captureEndDelayBeforeDone: TimeInterval = 0.2
    let previewRadius = 0.85

    init(
        plan: CalibrationPlan = .testing,
        captureService: any CalibrationCapturing = MockCalibrationCaptureService(),
        observationService: any CameraObservationStreaming = MockCameraObservationService(),
        profileStore: any CalibrationProfileStoring = UserDefaultsCalibrationProfileStore(),
        announcer: (any SpeechAnnouncing)? = nil,
        initialCandidate: [CalibrationCapture] = [],
        initialVerificationTarget: CalibrationTarget? = nil
    ) {
        self.plan = plan
        self.captureService = captureService
        self.observationService = observationService
        self.profileStore = profileStore
        self.announcer = announcer ?? SilentSpeechAnnouncer()
        if !initialCandidate.isEmpty {
            captures = initialCandidate
            if let initialVerificationTarget,
               let index = Self.verificationOrder.firstIndex(of: initialVerificationTarget) {
                verificationOrderIndex = index
                requestedVerificationTarget = initialVerificationTarget
                phase = .verificationReady
                statusMessage = "Ready to verify \(initialVerificationTarget.displayName)."
            }
        }
    }

    private var distinctTargets: [CalibrationTarget] {
        var seen = Set<CalibrationTarget>()
        return plan.steps.filter { seen.insert($0).inserted }
    }

    private var missingTargets: [CalibrationTarget] {
        distinctTargets.filter { target in !captures.contains { $0.target == target } }
    }

    var currentTarget: CalibrationTarget { plan.steps[stepIndex] }
    var progressText: String { "Targets \(captures.count) of \(distinctTargets.count)" }
    var progress: Double { Double(captures.count) / Double(max(distinctTargets.count, 1)) }
    var isPositioning: Bool { phase == .positioning }
    var canConfirmPosition: Bool { phase == .positioning && latestFrame.status == .tracking }

    var trackingStatusText: String {
        switch latestFrame.status {
        case .awaitingCalibration: "Awaiting calibration data."
        case .positioning: "Adjust the stand until the face is inside the guide."
        case .tracking: "Face and eye landmarks visible."
        case .faceNotDetected: "No face detected."
        case .faceOutsideGuide:
            CameraObservationBuilder.positioningMessage(for: latestFrame.faceBounds)
        case .eyeLandmarksUnavailable: "Face detected; eye landmarks unavailable."
        case .excessiveHeadMovement: "Head movement is excessive; return to the resting position."
        }
    }

    var capturedSampleCount: Int { captures.reduce(0) { $0 + $1.validSampleCount } }
    var captureSummary: String {
        let suffix = captures.count == 1 ? "" : "s"
        return "\(captures.count) distinct usable capture\(suffix), \(capturedSampleCount) valid samples"
    }

    var missingTargetsText: String? {
        guard !missingTargets.isEmpty else { return nil }
        return "Missing: " + missingTargets.map(\.rawValue).joined(separator: ", ")
    }

    var primaryButtonTitle: String {
        switch phase {
        case .positioning: "CONFIRM POSITION"
        case .ready: "GO"
        case .waitingForNext: "NEXT MISSING TARGET"
        case .verificationReady: verificationOutcome == nil ? "START VERIFICATION" : "VERIFY / RETRY"
        case .verificationComplete: "ACCEPT CALIBRATION"
        case .accepted: "ENTER COMMUNICATION"
        case .verifying: "VERIFYING…"
        case .countingDown, .capturing: "WAIT"
        }
    }

    var primaryActionDisabledReason: String? {
        switch phase {
        case .positioning: canConfirmPosition ? nil : trackingStatusText
        case .countingDown, .capturing: "Capture in progress."
        case .verifying: "Looking for a stable live direction."
        case .verificationComplete:
            verifiedDirections.count == distinctTargets.count ? nil : "Verify every direction before accepting."
        default: nil
        }
    }

    var canRepeatCurrentStep: Bool { phase == .waitingForNext }
    private(set) var verificationOutcome: CalibrationVerificationOutcome?
    var canAdvanceVerification: Bool {
        phase == .verificationReady && verificationOutcome != nil
    }
    var cardinalVerificationSummary: [CalibrationVerificationSummaryEntry] {
        Self.cardinalVerificationOrder.map {
            CalibrationVerificationSummaryEntry(target: $0, outcome: verificationOutcomes[$0])
        }
    }
    var verificationOutcomeText: String {
        verificationOutcome?.displayText ?? "awaiting attempt"
    }
    var verificationStatusText: String {
        guard let requestedVerificationTarget else { return "Verification is ready." }
        return "Requested: \(requestedVerificationTarget.displayName). Outcome: \(verificationOutcomeText). Verified \(verifiedDirections.count) of \(distinctTargets.count)."
    }
    var isTrackingUnavailable: Bool {
        latestFrame.status != .tracking || latestFrame.eyeRelativeMeasurement == nil
    }

    func startPositioning() {
        guard observationTask == nil else { return }
        observationTask = Task { [weak self] in
            guard let self else { return }
            do {
                let stream = try await observationService.startObservationStream()
                for await frame in stream {
                    guard !Task.isCancelled else { break }
                    latestFrame = frame
                    updateStatus(from: frame)
                }
            } catch {
                statusMessage = "Camera unavailable. Check camera permission and try again."
                latestFrame = CameraPreviewFrame(
                    timestamp: Date(), status: .faceNotDetected, orientation: .landscapeRight,
                    faceBounds: nil, leftEye: nil, rightEye: nil, leftPupil: nil, rightPupil: nil,
                    fullImageMeasurement: nil, eyeRelativeMeasurement: nil
                )
            }
        }
    }

    func confirmRestingPosition() {
        guard canConfirmPosition else { return }
        observationService.setRestingFaceReference(latestFrame.faceBounds?.center)
        restingPositionConfirmed = true
        phase = .ready
        statusMessage = currentTarget.instruction
        announcer.announce(currentTarget.instruction)
    }

    func primaryAction() {
        switch phase {
        case .positioning: confirmRestingPosition()
        case .ready: beginCapture()
        case .waitingForNext:
            guard let nextTarget = missingTargets.first,
                  let nextIndex = plan.steps.firstIndex(of: nextTarget) else { return }
            stepIndex = nextIndex
            phase = .ready
            statusMessage = currentTarget.instruction
            announcer.announce(currentTarget.instruction)
        case .verificationReady: beginVerificationAttempt()
        case .verificationComplete: acceptCandidate()
        case .accepted, .verifying, .countingDown, .capturing: break
        }
    }

    func advanceVerification() {
        guard phase == .verificationReady, verificationOutcome != nil else { return }
        if let nextIndex = nextVerificationIndex() {
            verificationOrderIndex = nextIndex
            requestedVerificationTarget = Self.verificationOrder[nextIndex]
            verificationOutcome = nil
            detectedVerificationTarget = nil
            liveGazeTarget = nil
            lastVerificationTarget = nil
            stableDetectedTarget = nil
            stableDetectedTargetCount = 0
            statusMessage = "Ready to verify \(requestedVerificationTarget!.displayName)."
            announcer.announce(requestedVerificationTarget!.instruction)
        } else {
            statusMessage = "All prompts reviewed. Retry a pending direction."
        }
    }

    func repeatCurrentStep() {
        guard canRepeatCurrentStep else { return }
        phase = .ready
        statusMessage = currentTarget.instruction
        announcer.announce("Repeat step. \(currentTarget.instruction)")
    }

    func acceptCandidate() {
        guard phase == .verificationComplete,
              verifiedDirections.count == distinctTargets.count else { return }
        do {
            try profileStore.save(CalibrationProfile(createdAt: Date(), captures: captures, previewRadius: previewRadius))
            phase = .accepted
            statusMessage = "Calibration accepted. The profile is saved."
            announcer.announce("Calibration accepted.")
        } catch {
            statusMessage = "Could not save calibration. The previous profile remains active. Try again."
        }
    }

    func updatePreview(x: Double, y: Double) {
        let smoothingFactor = 0.16
        smoothedPreviewX += (x - smoothedPreviewX) * smoothingFactor
        smoothedPreviewY += (y - smoothedPreviewY) * smoothingFactor
        let distance = hypot(smoothedPreviewX, smoothedPreviewY)
        let scale = distance > previewRadius ? previewRadius / distance : 1
        let clampedX = smoothedPreviewX * scale
        let clampedY = smoothedPreviewY * scale
        let candidate = target(for: clampedX, y: clampedY)
        previewX = clampedX
        previewY = clampedY
        guard candidate != previewTarget else {
            pendingPreviewTarget = nil
            pendingPreviewTargetCount = 0
            return
        }
        if pendingPreviewTarget == candidate {
            pendingPreviewTargetCount += 1
        } else {
            pendingPreviewTarget = candidate
            pendingPreviewTargetCount = 1
        }
        guard pendingPreviewTargetCount >= 5 else { return }
        previewTarget = candidate
        pendingPreviewTarget = nil
        pendingPreviewTargetCount = 0
    }

    func resetPreview() {
        smoothedPreviewX = 0
        smoothedPreviewY = 0
        pendingPreviewTarget = nil
        pendingPreviewTargetCount = 0
        previewSupportsDiagonals = false
        previewX = 0
        previewY = 0
        previewTarget = .center
    }

    func stopPreviewTracking() {
        observationTask?.cancel()
        verificationTask?.cancel()
        observationTask = nil
        verificationTask = nil
        observationService.stopObservationStream()
    }

    func reset() {
        captureTask?.cancel()
        verificationTask?.cancel()
        stopPreviewTracking()
        captureTask = nil
        phase = .positioning
        stepIndex = 0
        countdownValue = nil
        statusMessage = "Position the stand around the person's comfortable resting position."
        captures = []
        restingPositionConfirmed = false
        requestedVerificationTarget = nil
        detectedVerificationTarget = nil
        liveGazeTarget = nil
        lastVerificationTarget = nil
        verifiedDirections = []
        verificationOutcomes = [:]
        verificationOutcome = nil
        showsCardinalVerificationSummary = false
        verificationOrderIndex = 0
        latestFrame = .awaitingCalibration
        resetPreview()
    }

    func profileWasSaved() -> Bool {
        phase == .accepted && profileStore.load()?.isCompatibleWithCurrentRecognizer == true
    }

    private func updateStatus(from frame: CameraPreviewFrame) {
        guard phase == .positioning || phase == .ready || phase == .capturing || phase == .verifying else { return }
        if frame.status != .tracking {
            statusMessage = trackingStatusText
        } else if phase == .positioning {
            statusMessage = "Face and eye landmarks visible. Confirm the comfortable resting position."
        }
        if phase == .verifying {
            if frame.status == .excessiveHeadMovement {
                statusMessage = "Head movement excessive. Movement frames excluded; stability reset. Retry this direction."
            }
            updateVerificationRecognition(frame: frame)
        }
    }

    private func target(for x: Double, y: Double) -> CalibrationTarget {
        let threshold = 0.24
        switch (abs(x) >= threshold, abs(y) >= threshold) {
        case (false, false): return .center
        case (true, false): return x < 0 ? .left : .right
        case (false, true): return y < 0 ? .up : .down
        case (true, true):
            guard previewSupportsDiagonals else {
                return abs(x) >= abs(y) ? (x < 0 ? .left : .right) : (y < 0 ? .up : .down)
            }
            switch (x < 0, y < 0) {
            case (true, true): return .upperLeft
            case (false, true): return .upperRight
            case (true, false): return .lowerLeft
            case (false, false): return .lowerRight
            }
        }
    }

    private func beginCapture() {
        guard phase == .ready, restingPositionConfirmed else { return }
        phase = .countingDown
        statusMessage = "Ready."
        countdownValue = nil
        captureTask = Task { [weak self] in
            guard let self else { return }
            await announcer.announceAndWait("Ready.")
            try? await Task.sleep(nanoseconds: UInt64(captureStartDelay * 1_000_000_000))
            guard phase == .countingDown else { return }
            do {
                let captureSession = try await captureService.startCapture(target: currentTarget)
                phase = .capturing
                statusMessage = "Capturing gaze samples."
                for value in stride(from: 3, through: 0, by: -1) {
                    countdownValue = value
                    await announcer.announceAndWait(String(value))
                    try? await Task.sleep(nanoseconds: 350_000_000)
                    guard phase == .capturing else { return }
                }
                countdownValue = nil
                let capture = try await captureSession.finish()
                try? await Task.sleep(nanoseconds: UInt64(captureEndDelayBeforeDone * 1_000_000_000))
                await announcer.announceAndWait("Done.")
                captures.removeAll { $0.target == capture.target }
                captures.append(capture)
                if missingTargets.isEmpty {
                    beginCandidateVerification()
                } else {
                    phase = .waitingForNext
                    statusMessage = "Capture complete. Press NEXT when ready."
                }
            } catch {
                phase = .ready
                statusMessage = "Capture failed. Please try again."
            }
        }
    }

    private func beginCandidateVerification() {
        verificationOrderIndex = 0
        requestedVerificationTarget = Self.verificationOrder[verificationOrderIndex]
        detectedVerificationTarget = nil
        liveGazeTarget = nil
        lastVerificationTarget = nil
        verifiedDirections = []
        verificationOutcomes = [:]
        verificationOutcome = nil
        showsCardinalVerificationSummary = false
        stableDetectedTarget = nil
        stableDetectedTargetCount = 0
        verificationWinners = []
        phase = .verificationReady
        statusMessage = "All nine targets captured. Verify the live direction."
        announcer.announce("Verification. \(requestedVerificationTarget!.instruction)")
    }

    private func beginVerificationAttempt() {
        guard phase == .verificationReady, let requestedVerificationTarget else { return }
        phase = .verifying
        detectedVerificationTarget = nil
        liveGazeTarget = nil
        verificationOutcome = nil
        stableDetectedTarget = nil
        stableDetectedTargetCount = 0
        verificationWinners = []
        statusMessage = "Look at the requested target. Checking live input…"
        announcer.announce(requestedVerificationTarget.instruction)
        verificationTask?.cancel()
        verificationTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard let self, !Task.isCancelled, phase == .verifying else { return }
            finishVerificationAttempt(requested: requestedVerificationTarget)
        }
    }

    private func updateVerificationRecognition(frame: CameraPreviewFrame) {
        guard frame.status == .tracking,
              let measurement = frame.eyeRelativeMeasurement,
              let candidate = CalibrationCandidateRecognizer(captures: captures).classify(measurement) else {
            detectedVerificationTarget = nil
            liveGazeTarget = nil
            stableDetectedTarget = nil
            stableDetectedTargetCount = 0
            verificationWinners.removeAll()
            return
        }
        detectedVerificationTarget = candidate
        verificationWinners.append(candidate)
        verificationWinners = Array(verificationWinners.suffix(CalibrationRollingStability.windowSamples))
        stableDetectedTarget = CalibrationRollingStability.latestResult(from: verificationWinners)
        liveGazeTarget = stableDetectedTarget
        stableDetectedTargetCount = stableDetectedTarget == candidate ? CalibrationRollingStability.requiredSupport : 0
    }

    private func finishVerificationAttempt(requested: CalibrationTarget) {
        guard phase == .verifying else { return }
        liveGazeTarget = nil
        detectedVerificationTarget = nil
        guard let detected = CalibrationRollingStability.latestResult(from: verificationWinners) else {
            lastVerificationTarget = nil
            verificationOutcome = .inconclusive
            verificationOutcomes[requested] = .inconclusive
            if requested == .down { showsCardinalVerificationSummary = true }
            phase = .verificationReady
            statusMessage = "No stable direction. Keep the face positioned and retry."
            return
        }
        lastVerificationTarget = detected
        if detected == requested {
            verificationOutcome = .stableMatch
            verificationOutcomes[requested] = .stableMatch
            verifiedDirections.insert(requested)
            if requested == .down { showsCardinalVerificationSummary = true }
            if verifiedDirections.count == distinctTargets.count {
                phase = .verificationComplete
                statusMessage = "All nine directions verified. Accept this calibration."
            } else {
                phase = .verificationReady
                statusMessage = "Stable match for \(requested.displayName). Retry or advance."
            }
        } else {
            verificationOutcome = .stableMismatch(detected)
            verificationOutcomes[requested] = .stableMismatch(detected)
            if requested == .down { showsCardinalVerificationSummary = true }
            phase = .verificationReady
            statusMessage = "Requested \(requested.rawValue), detected \(detected.rawValue). Retry this direction."
        }
    }

    private func nextVerificationIndex() -> Int? {
        let next = verificationOrderIndex + 1
        guard next < Self.verificationOrder.count else {
            return Self.verificationOrder.firstIndex { !verifiedDirections.contains($0) }
        }
        return next
    }

}

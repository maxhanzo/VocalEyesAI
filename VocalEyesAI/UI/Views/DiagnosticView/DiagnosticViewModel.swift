import Foundation
import Observation

enum DiagnosticRingLightCondition: String, CaseIterable, Sendable {
    case off = "Ring light off"
    case on = "Ring light on"
}

struct DiagnosticCandidateScoreRecord: Codable, Sendable {
    let target: String
    let distance: Double
    let meaning: String
}

struct DiagnosticCalibrationReferenceRecord: Codable, Sendable {
    let target: String
    let candidateRevision: Int
    let fullImageMean: DiagnosticMeasurement?
    let eyeRelativeMean: DiagnosticMeasurement?
    let fullImageSpread: Double?
    let eyeRelativeSpread: Double?
    let fullImageValidSamples: Int
    let eyeRelativeValidSamples: Int
}

struct DiagnosticCaptureRecord: Codable, Identifiable, Sendable {
    let id: UUID
    let target: String
    let candidateRevision: Int
    let outcome: String
    let reason: String?
    let framesReceived: Int
    let positioningStatus: String
    let fullImageUsableMeasurements: Int
    let eyeRelativeUsableMeasurements: Int
    let diagnosticWarning: String?
    let requiresCaregiverRetry: Bool
    let eyeRelativeSpread: Double?
    let eyeRelativeSeparationFromLeft: Double?
}

struct DiagnosticVerificationExportRecord: Codable, Identifiable, Sendable {
    let id: UUID
    let step: Int
    let requestedTarget: String
    let candidateRevision: Int
    let ringLightCondition: String
    let positioningStatus: String
    let framesReceived: Int
    let movementExcludedCount: Int
    let fullImageNineDirectionOutcome: String?
    let fullImageFiveDirectionOutcome: String?
    let eyeRelativeNineDirectionOutcome: String?
    let eyeRelativeFiveDirectionOutcome: String?
    let fullImageUsableMeasurements: Int
    let eyeRelativeUsableMeasurements: Int
    let fullImageUnavailableCount: Int
    let eyeRelativeUnavailableCount: Int
    let fullImageMean: DiagnosticMeasurement?
    let eyeRelativeMean: DiagnosticMeasurement?
    let fullImageTopTwoCandidateScores: [DiagnosticCandidateScoreRecord]
    let eyeRelativeTopTwoCandidateScores: [DiagnosticCandidateScoreRecord]
    let fullImageProvisionalWinnerCounts: [String: Int]
    let eyeRelativeProvisionalWinnerCounts: [String: Int]
    let fullImageLongestStableRun: Int
    let eyeRelativeLongestStableRun: Int
    let requiredStabilitySamples: Int
    let requiredStabilityDuration: String
    let fullImageAmbiguousMeasurementCount: Int
    let eyeRelativeAmbiguousMeasurementCount: Int
    let fullImageSelectionRule: String
    let eyeRelativeSelectionRule: String
    let fullImageStableOutput: String?
    let eyeRelativeStableOutput: String?
    let caregiverFacingDecisionSource: String
    let caregiverFacingDecisionRule: String
    let caregiverFacingDecision: String
    let profileAcceptanceRule: String
    let fullImageFinalEightMean: DiagnosticMeasurement?
    let eyeRelativeFinalEightMean: DiagnosticMeasurement?
    let fullImageFinalEightWinnerCounts: [String: Int]
    let eyeRelativeFinalEightWinnerCounts: [String: Int]
    let fullImageFinalEightDistanceToDown: Double?
    let fullImageFinalEightDistanceToLowerLeft: Double?
    let eyeRelativeFinalEightDistanceToDown: Double?
    let eyeRelativeFinalEightDistanceToLowerLeft: Double?
    let fullImageFinalDecisionReason: String
    let eyeRelativeFinalDecisionReason: String
    let eyeRelativeLeftUpComparison: String
    let calibrationReferences: [DiagnosticCalibrationReferenceRecord]
}

struct DiagnosticFailedVerificationRecord: Codable, Identifiable, Sendable {
    let id: UUID
    let step: Int
    let requestedTarget: String
    let candidateRevision: Int
    let positioningStatus: String
    let framesReceived: Int
    let reason: String
    let calibrationReferences: [DiagnosticCalibrationReferenceRecord]
}

struct DiagnosticAcceptedProfileSampleRecord: Codable, Identifiable, Sendable {
    let sampleIndex: Int
    let x: Double
    let y: Double
    let nearestDirection: String?
    let nearestDistance: Double?
    let distanceToCenter: Double?
    let distanceToRight: Double?
    let provisionalWinner: String?
    let decisionRule: String

    var id: Int { sampleIndex }
}

struct DiagnosticAcceptedProfileHoldRecord: Codable, Identifiable, Sendable {
    let id: UUID
    let step: Int
    let requestedTarget: String
    let acceptedProfileCreatedAt: Date
    let framesReceived: Int
    let usableMeasurements: Int
    let positioningStatus: String
    let boardPhase: String
    let lockedBlock: String?
    let nearestCalibratedDirection: String?
    let nearestCalibratedDistance: Double?
    let perSample: [DiagnosticAcceptedProfileSampleRecord]
    let finalEightWinnerCounts: [String: Int]
    let rollingResult: String?
    let deliveredDirection: String?
    let decisionRule: String
    let finalDecisionReason: String
}

struct DiagnosticSessionExport: Codable, Sendable {
    let schemaVersion: String
    let exportedAt: Date
    let activeMeasurementStrategies: [String]
    let coordinateConventions: [String: String]
    let classifierSettings: [String: String]
    let candidateRevision: Int
    let calibrationCaptures: [DiagnosticCaptureRecord]
    let verificationAttempts: [DiagnosticVerificationExportRecord]
    let failedVerificationAttempts: [DiagnosticFailedVerificationRecord]
    let caregiverFacingDecisionSource: String
    let caregiverFacingDecisionRule: String
    let profileAcceptanceRule: String
    let acceptedProfileReverificationAttempts: [DiagnosticAcceptedProfileHoldRecord]
}

struct DiagnosticVerificationReport: Identifiable, Sendable {
    let id = UUID()
    let step: Int
    let expected: CalibrationTarget
    let ringLightCondition: DiagnosticRingLightCondition
    let framesReceived: Int
    let positioningStatus: TrackingStatus
    let measurementsExcludedForMovement: Int
    let fullImageNineDirectionResult: CalibrationTarget?
    let fullImageFiveDirectionResult: CalibrationTarget?
    let fullImageRecognized: CalibrationTarget?
    let fullImageStableResult: CalibrationTarget?
    let fullImageClassificationCounts: [CalibrationTarget: Int]
    let fullImageUsableMeasurements: Int
    let fullImageUnavailableCount: Int
    let fullImageMean: DiagnosticMeasurement?
    let fullImageNearestDirections: [CalibrationTarget]
    let fullImageStabilityExplanation: String
    let fullImageCandidateScores: String
    let fullImageInconclusiveReason: String
    let eyeRelativeRecognized: CalibrationTarget?
    let eyeRelativeStableResult: CalibrationTarget?
    let eyeRelativeClassificationCounts: [CalibrationTarget: Int]
    let eyeRelativeUsableMeasurements: Int
    let eyeRelativeUnavailableCount: Int
    let eyeRelativeMean: DiagnosticMeasurement?
    let eyeRelativeNearestDirections: [CalibrationTarget]
    let eyeRelativeStabilityExplanation: String
    let eyeRelativeCandidateScores: String
    let eyeRelativeNineDirectionResult: CalibrationTarget?
    let eyeRelativeFiveDirectionResult: CalibrationTarget?
    let eyeRelativeInconclusiveReason: String
    let eyeRelativeLeftUpComparison: String
    let candidateRevision: Int
    let calibrationReferences: [DiagnosticCalibrationReferenceRecord]
    let fullImageTopTwoCandidateScores: [DiagnosticCandidateScoreRecord]
    let eyeRelativeTopTwoCandidateScores: [DiagnosticCandidateScoreRecord]
    let fullImageLongestStableRun: Int
    let eyeRelativeLongestStableRun: Int
    let requiredStabilitySamples: Int
    let requiredStabilityDuration: String
    let fullImageAmbiguousMeasurementCount: Int
    let eyeRelativeAmbiguousMeasurementCount: Int
    let fullImageSelectionRule: String
    let eyeRelativeSelectionRule: String
    let fullImageFinalEightMean: DiagnosticMeasurement?
    let eyeRelativeFinalEightMean: DiagnosticMeasurement?
    let fullImageFinalEightWinnerCounts: [CalibrationTarget: Int]
    let eyeRelativeFinalEightWinnerCounts: [CalibrationTarget: Int]
    let fullImageFinalEightDistanceToDown: Double?
    let fullImageFinalEightDistanceToLowerLeft: Double?
    let eyeRelativeFinalEightDistanceToDown: Double?
    let eyeRelativeFinalEightDistanceToLowerLeft: Double?
}

@MainActor
@Observable
final class DiagnosticViewModel {
    enum Phase: Equatable {
        case ready
        case capturing
        case readyForVerification
        case verifying
        case complete
    }

    private let service: any DiagnosticMeasuring
    private let announcer: any SpeechAnnouncing
    private let profileStore: any CalibrationProfileStoring
    private let boardViewModel: VocalEyesViewModel
    private var streamTask: Task<Void, Never>?
    private var captureTask: Task<Void, Never>?
    private var captureResults: [CalibrationTarget: DiagnosticWindowResult] = [:]
    private var candidateRevision = 0
    private let verificationOrder: [CalibrationTarget] = [
        .upperRight, .left, .lowerLeft, .center, .up,
        .lowerRight, .right, .upperLeft, .down
    ]
    private let ringLightOrder: [CalibrationTarget] = [.upperRight, .lowerRight, .right]
    private let fiveDirectionTargets: [CalibrationTarget] = [.left, .right, .up, .down, .center]
    private var activeVerificationOrder: [CalibrationTarget] = []
    private var isRepeatComparison = false
    private var liveFullImageSamples: [DiagnosticMeasurement] = []
    private var liveEyeRelativeSamples: [DiagnosticMeasurement] = []
    private var acceptedProfile: CalibrationProfile?
    private var isAcceptedProfileReverification = false
    private var finishAcceptedHoldRequested = false
    private var retryTarget: CalibrationTarget?

    private(set) var ringLightCondition: DiagnosticRingLightCondition = .off
    private(set) var phase: Phase = .ready
    private(set) var targetIndex = 0
    private(set) var verificationIndex = 0
    private(set) var statusMessage = "Diagnostic is ready."
    private(set) var latestFrame: DiagnosticFrame?
    private(set) var latestAttemptLeftEyeCrop: DiagnosticEyeCrop?
    private(set) var latestAttemptRightEyeCrop: DiagnosticEyeCrop?
    private(set) var reports: [DiagnosticVerificationReport] = []
    private(set) var repeatReports: [DiagnosticVerificationReport] = []
    private(set) var captureHistory: [DiagnosticCaptureRecord] = []
    private(set) var failedVerificationAttempts: [DiagnosticFailedVerificationRecord] = []
    private(set) var mismatchRecords: [String] = []
    private(set) var acceptedProfileReports: [DiagnosticAcceptedProfileHoldRecord] = []
    private(set) var latestCaptureWarning: String?

    init(
        service: any DiagnosticMeasuring,
        announcer: any SpeechAnnouncing,
        profileStore: any CalibrationProfileStoring,
        boardViewModel: VocalEyesViewModel
    ) {
        self.service = service
        self.announcer = announcer
        self.profileStore = profileStore
        self.boardViewModel = boardViewModel
        self.activeVerificationOrder = verificationOrder
    }

    var target: CalibrationTarget {
        retryTarget ?? CalibrationTarget.allCases[targetIndex]
    }

    var prompt: CalibrationTarget {
        activeVerificationOrder[verificationIndex]
    }

    var progressText: String {
        if phase == .readyForVerification || phase == .verifying || phase == .complete {
            return "Verification \(min(verificationIndex + 1, activeVerificationOrder.count)) of \(activeVerificationOrder.count)"
        }
        return "Capture \(targetIndex + 1) of \(CalibrationTarget.allCases.count)"
    }

    var canCapture: Bool { phase == .ready }
    var canRetryCapture: Bool { canCapture && retryTarget != nil && latestCaptureWarning != nil }
    var captureDiagnosticSummaries: [String] {
        captureHistory.compactMap { record in
            if let warning = record.diagnosticWarning {
                return "\(record.target): \(warning)"
            }
            guard record.target == CalibrationTarget.upperLeft.displayName,
                  let spread = record.eyeRelativeSpread,
                  let separation = record.eyeRelativeSeparationFromLeft else { return nil }
            return "upper left: separation from left \(String(format: "%.3f", separation)); capture spread \(String(format: "%.3f", spread))"
        }
    }
    var canVerify: Bool { phase == .readyForVerification }
    var canRunRingLightExperiment: Bool { phase == .readyForVerification || phase == .complete }
    var repeatComparisonSummaries: [String] {
        repeatReports.map { report in
            let fullReference = referenceMeanText(target: report.expected, strategy: .fullImagePupilMidpoint)
            let eyeReference = referenceMeanText(target: report.expected, strategy: .eyeRelativePupilPosition)
            let fullMean = report.fullImageFinalEightMean.map(format) ?? "unavailable"
            let eyeMean = report.eyeRelativeFinalEightMean.map(format) ?? "unavailable"
            return "\(report.expected.displayName), final 8: full \(fullMean) vs ref \(fullReference); eye-relative \(eyeMean) vs ref \(eyeReference)"
        }
    }
    var caregiverFacingDecisionText: String {
        guard reports.last != nil else {
            return "Caregiver-facing decision: Calibration uses full-image recognition; Diagnostic results do not accept profiles."
        }
        return "This Diagnostic hold is comparison-only. Production decision: full-image recognition with three consecutive identical winners."
    }
    var fullImageRollingLiveText: String {
        rollingLiveText(for: liveFullImageSamples, strategy: .fullImagePupilMidpoint)
    }
    var eyeRelativeRollingLiveText: String {
        rollingLiveText(for: liveEyeRelativeSamples, strategy: .eyeRelativePupilPosition)
    }
    var fullImageLiveText: String { liveText(for: latestFrame?.fullImage) }
    var eyeRelativeLiveText: String { liveText(for: latestFrame?.eyeRelative) }
    var requestedDirectionText: String {
        phase == .ready || phase == .capturing ? target.rawValue : prompt.rawValue
    }
    var fullImageClassificationText: String {
        classify(latestFrame?.fullImage, strategy: .fullImagePupilMidpoint)
    }
    var eyeRelativeClassificationText: String {
        classify(latestFrame?.eyeRelative, strategy: .eyeRelativePupilPosition)
    }
    var fullImageDisplacementText: String {
        displacementText(for: latestFrame?.fullImage)
    }
    var eyeRelativeDisplacementText: String {
        displacementText(for: latestFrame?.eyeRelative)
    }
    var fullImageNearestDirectionsText: String {
        nearestTargets(for: latestFrame?.fullImage, strategy: .fullImagePupilMidpoint)
            .map(\.displayName)
            .joined(separator: ", ")
            .ifEmpty("none")
    }
    var eyeRelativeNearestDirectionsText: String {
        nearestTargets(for: latestFrame?.eyeRelative, strategy: .eyeRelativePupilPosition)
            .map(\.displayName)
            .joined(separator: ", ")
            .ifEmpty("none")
    }
    var fullImageCandidateScoresText: String {
        candidateScoreText(for: latestFrame?.fullImage, strategy: .fullImagePupilMidpoint)
    }
    var eyeRelativeCandidateScoresText: String {
        candidateScoreText(for: latestFrame?.eyeRelative, strategy: .eyeRelativePupilPosition)
    }
    var measurementAvailabilityText: String {
        guard !captureResults.isEmpty else { return "Awaiting calibration: no labeled captures yet." }
        return "Measurement availability — full-image: \(latestFrame?.fullImage == nil ? "unavailable" : "available"); eye-relative: \(latestFrame?.eyeRelative == nil ? "unavailable" : "available")."
    }
    var firstFailingStageText: String {
        switch latestFrame?.observation.status {
        case .faceNotDetected: "First failing stage: face detection."
        case .faceOutsideGuide: "First failing stage: face positioning."
        case .eyeLandmarksUnavailable: "First failing stage: eye landmarks."
        case .excessiveHeadMovement: "First failing stage: head stability."
        case .awaitingCalibration: "First failing stage: calibration labels are absent."
        default: "First failing stage: none observed."
        }
    }

    var captureSummary: String {
        "\(captureResults.count) of \(CalibrationTarget.allCases.count) labeled captures"
    }

    var canExportSession: Bool {
        !captureHistory.isEmpty || !reports.isEmpty || !acceptedProfileReports.isEmpty
    }

    var canReverifyAcceptedProfile: Bool {
        profileStore.load()?.isCompatibleWithCurrentRecognizer == true
    }

    var isReverifyingAcceptedProfile: Bool {
        isAcceptedProfileReverification
    }

    func exportSessionData() throws -> Data {
        let export = DiagnosticSessionExport(
            schemaVersion: "diagnostic-session.v1",
            exportedAt: Date(),
            activeMeasurementStrategies: DiagnosticMeasurementStrategy.allCases.map(\.rawValue),
            coordinateConventions: [
                "x": "positive follows image-space right; with the mirrored front-camera presentation kept separate, this is user-left in the current unmirrored recognition coordinates",
                "y": "full-image y is inverted from the Vision image coordinate so positive is image-space down; eye-relative y follows the local Vision eye axis and is positive toward the user's up direction in the captured reference set",
                "fullImagePupilMidpoint": "normalized camera image midpoint with y inverted",
                "eyeRelativePupilPosition": "pupil relative to the image-space eye-corner axis, scaled by eye width; x positive follows image-left to image-right and y positive follows the Vision image-space vertical axis; preview mirroring is not applied"
            ],
            classifierSettings: [
                "candidateDistance": "Euclidean distance in normalized measurement units; lower is closer",
                "stability": DiagnosticRollingStability.supportDescription,
                "stabilityDuration": DiagnosticRollingStability.intervalDescription,
                "ambiguity": "0.05 normalized distance gap is reported as ambiguous",
                "prompt": "requested target is recorded separately and never supplied to either classifier"
            ],
            candidateRevision: candidateRevision,
            calibrationCaptures: captureHistory,
            verificationAttempts: reports.map(exportRecord(for:)),
            failedVerificationAttempts: failedVerificationAttempts,
            caregiverFacingDecisionSource: "CalibrationViewModel.updateVerificationRecognition",
            caregiverFacingDecisionRule: "CalibrationViewModel uses eyeRelativeMeasurement with the shared rolling 6-of-8 stable output; the requested prompt is never passed to the recognizer",
            profileAcceptanceRule: "CalibrationViewModel enables acceptance only after all nine requested directions have stable eye-relative matches; an incompatible legacy full-image profile routes to fresh calibration",
            acceptedProfileReverificationAttempts: acceptedProfileReports
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(export)
    }

    func exportSessionFile() throws -> URL {
        let filename = "VocalEyesAI-Diagnostic-Session-v1-" + String(Int(Date().timeIntervalSince1970)) + ".json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try exportSessionData().write(to: url, options: .atomic)
        return url
    }

    func start() {
        guard streamTask == nil else { return }

        streamTask = Task { [weak self] in
            guard let self else { return }

            do {
                let stream = try await service.startStream()
                for await frame in stream {
                    guard !Task.isCancelled else { break }
                    latestFrame = frame
                    if let measurement = frame.fullImage {
                        liveFullImageSamples.append(measurement)
                        liveFullImageSamples = Array(liveFullImageSamples.suffix(DiagnosticRollingStability.windowSamples))
                    } else {
                        liveFullImageSamples.removeAll()
                    }
                    if let measurement = frame.eyeRelative {
                        liveEyeRelativeSamples.append(measurement)
                        liveEyeRelativeSamples = Array(liveEyeRelativeSamples.suffix(DiagnosticRollingStability.windowSamples))
                    } else {
                        liveEyeRelativeSamples.removeAll()
                    }
                }
            } catch {
                statusMessage = error.localizedDescription
            }
        }
    }

    func stop() {
        streamTask?.cancel()
        captureTask?.cancel()
        streamTask = nil
        captureTask = nil
        service.stop()
    }

    func announceCurrentTarget() {
        announcer.announce(target.instruction)
    }

    func beginCapture() {
        guard canCapture else { return }

        phase = .capturing
        statusMessage = "Hold \(target.rawValue) through the spoken countdown."
        let target = target

        captureTask = Task { [weak self] in
            guard let self else { return }

            do {
                try await service.beginWindow(target: target)
                for value in stride(from: 3, through: 0, by: -1) {
                    await announcer.announceAndWait(String(value))
                }

                let result = try await service.finishWindow()
                let warning = lowerDiagonalWarning(for: target, result: result)
                if warning == nil {
                    captureResults[target] = result
                    candidateRevision += 1
                }
                latestCaptureWarning = warning
                captureHistory.append(
                    DiagnosticCaptureRecord(
                        id: UUID(),
                        target: target.displayName,
                        candidateRevision: candidateRevision,
                        outcome: "completed",
                        reason: nil,
                        framesReceived: result.framesReceived,
                        positioningStatus: result.positioningStatus.rawValue,
                        fullImageUsableMeasurements: result.fullImageSamples.count,
                        eyeRelativeUsableMeasurements: result.eyeRelativeSamples.count,
                        diagnosticWarning: warning,
                        requiresCaregiverRetry: warning != nil,
                        eyeRelativeSpread: spread(of: result.eyeRelativeSamples),
                        eyeRelativeSeparationFromLeft: target == .upperLeft ? separationFromLeft(result: result) : nil
                    )
                )

                if let warning {
                    retryTarget = target
                    phase = .ready
                    statusMessage = "\(warning) Tap Retry flagged capture."
                } else if captureResults.count == CalibrationTarget.allCases.count {
                    retryTarget = nil
                    phase = .readyForVerification
                    verificationIndex = 0
                    statusMessage = "All labeled captures collected. Start fresh verification."
                } else {
                    retryTarget = nil
                    latestCaptureWarning = nil
                    targetIndex += 1
                    phase = .ready
                    statusMessage = "Capture saved. \(CalibrationTarget.allCases[targetIndex].instruction)"
                    announcer.announce(CalibrationTarget.allCases[targetIndex].instruction)
                }
            } catch {
                captureHistory.append(
                    DiagnosticCaptureRecord(
                        id: UUID(),
                        target: target.displayName,
                        candidateRevision: candidateRevision,
                        outcome: "failed",
                        reason: error.localizedDescription,
                        framesReceived: 0,
                        positioningStatus: latestFrame?.observation.status.rawValue ?? TrackingStatus.awaitingCalibration.rawValue,
                        fullImageUsableMeasurements: 0,
                        eyeRelativeUsableMeasurements: 0,
                        diagnosticWarning: nil,
                        requiresCaregiverRetry: false,
                        eyeRelativeSpread: nil,
                        eyeRelativeSeparationFromLeft: nil
                    )
                )
                phase = .ready
                statusMessage = error.localizedDescription
                service.stop()
            }
        }
    }

    func retryFlaggedCapture() {
        guard canRetryCapture else { return }
        latestCaptureWarning = nil
        statusMessage = "Retry \(target.displayName). Hold through the spoken countdown."
        beginCapture()
    }

    private func separationFromLeft(result: DiagnosticWindowResult) -> Double? {
        guard let upperLeft = mean(of: result.eyeRelativeSamples),
              let leftResult = captureResults[.left],
              let left = mean(of: leftResult.eyeRelativeSamples) else {
            return nil
        }
        return hypot(upperLeft.x - left.x, upperLeft.y - left.y)
    }

    private func lowerDiagonalWarning(
        for target: CalibrationTarget,
        result: DiagnosticWindowResult
    ) -> String? {
        let horizontalTarget: CalibrationTarget
        switch target {
        case .lowerLeft: horizontalTarget = .left
        case .lowerRight: horizontalTarget = .right
        default: return nil
        }

        guard let diagonal = mean(of: result.eyeRelativeSamples),
              let centerResult = captureResults[.center],
              let cardinalResult = captureResults[horizontalTarget],
              let center = mean(of: centerResult.eyeRelativeSamples),
              let cardinal = mean(of: cardinalResult.eyeRelativeSamples) else {
            return nil
        }

        let diagonalSide = diagonal.x - center.x
        let cardinalSide = cardinal.x - center.x
        guard abs(diagonalSide) > 0.000001,
              abs(cardinalSide) > 0.000001,
              diagonalSide.sign != cardinalSide.sign else {
            return nil
        }

        return "\(target.displayName) is on the opposite horizontal side of center from \(horizontalTarget.displayName). Preserve the \(target.displayName) label and retry this target."
    }

    func setRingLightCondition(_ condition: DiagnosticRingLightCondition) {
        guard phase != .verifying else { return }
        ringLightCondition = condition
    }

    func beginVerification() {
        guard canVerify else { return }
        isAcceptedProfileReverification = false
        acceptedProfile = nil
        activeVerificationOrder = verificationOrder
        isRepeatComparison = false
        reports = []
        mismatchRecords = []
        verificationIndex = 0
        phase = .verifying
        runVerificationStep()
    }

    func beginAcceptedProfileReverification() {
        guard canReverifyAcceptedProfile,
              let profile = profileStore.load(),
              profile.isCompatibleWithCurrentRecognizer else { return }
        acceptedProfile = profile
        acceptedProfileReports = []
        activeVerificationOrder = CalibrationViewModel.verificationOrder
        isAcceptedProfileReverification = true
        finishAcceptedHoldRequested = false
        isRepeatComparison = false
        verificationIndex = 0
        phase = .verifying
        statusMessage = "Accepted profile re-verification: hold each target until the result freezes."
        runVerificationStep()
    }

    func beginRingLightComparison() {
        guard canRunRingLightExperiment else { return }
        activeVerificationOrder = ringLightOrder
        isRepeatComparison = false
        reports = []
        mismatchRecords = []
        verificationIndex = 0
        phase = .verifying
        statusMessage = "Ring-light check: hold each requested direction steadily."
        runVerificationStep()
    }

    func beginRepeatComparison() {
        beginFreshComparison(order: [.left, .center, .right], message: "Repeat comparison: hold left, center, and right.")
    }

    func beginDownLowerLeftComparison() {
        beginFreshComparison(order: [.down, .lowerLeft], message: "Repeat comparison: alternate down and lower left.")
    }

    private func beginFreshComparison(order: [CalibrationTarget], message: String) {
        guard canRunRingLightExperiment, !captureResults.isEmpty else { return }
        activeVerificationOrder = order
        repeatReports = []
        isRepeatComparison = true
        verificationIndex = 0
        phase = .verifying
        statusMessage = message
        runVerificationStep()
    }

    private func runVerificationStep() {
        if isAcceptedProfileReverification {
            runAcceptedProfileVerificationStep()
            return
        }
        let expected = prompt
        statusMessage = "Requested \(expected.rawValue). Recognition is live and independent."

        captureTask = Task { [weak self] in
            guard let self else { return }

            do {
                try await service.beginWindow(target: expected)
                await announcer.announceAndWait(expected.instruction)
                try await Task.sleep(nanoseconds: 1_500_000_000)
                let result = try await service.finishWindow()
                latestAttemptLeftEyeCrop = result.leftEyeCrop
                latestAttemptRightEyeCrop = result.rightEyeCrop
                let report = makeReport(result: result, expected: expected)
                reports.append(report)
                if isRepeatComparison {
                    repeatReports.append(report)
                }

                if let full = report.fullImageRecognized, full != expected {
                    mismatchRecords.append(
                        "Prompt/input mismatch — full-image requested \(expected.rawValue), recognized \(full.rawValue)."
                    )
                }
                if let eye = report.eyeRelativeRecognized, eye != expected {
                    mismatchRecords.append(
                        "Prompt/input mismatch — eye-relative requested \(expected.rawValue), recognized \(eye.rawValue)."
                    )
                }

                if verificationIndex == activeVerificationOrder.count - 1 {
                    phase = .complete
                    statusMessage = "Fresh verification complete. Review accuracy and prompt mismatches separately."
                } else {
                    verificationIndex += 1
                    statusMessage = "Verification result recorded. Tap Verify Next Prompt."
                    phase = .readyForVerification
                }
            } catch {
                failedVerificationAttempts.append(
                    DiagnosticFailedVerificationRecord(
                        id: UUID(),
                        step: verificationIndex + 1,
                        requestedTarget: expected.displayName,
                        candidateRevision: candidateRevision,
                        positioningStatus: latestFrame?.observation.status.rawValue ?? TrackingStatus.awaitingCalibration.rawValue,
                        framesReceived: 0,
                        reason: error.localizedDescription,
                        calibrationReferences: calibrationReferenceRecords()
                    )
                )
                phase = .readyForVerification
                statusMessage = error.localizedDescription
            }
        }
    }

    private func runAcceptedProfileVerificationStep() {
        guard let profile = acceptedProfile else { return }
        let expected = prompt
        finishAcceptedHoldRequested = false
        let boardPhase = boardPhase(for: boardViewModel.selection)
        let lockedBlock = lockedBlock(for: boardViewModel.selection)
        statusMessage = "Requested (expected.displayName). Keep looking until the hold freezes."

        captureTask = Task { [weak self] in
            guard let self else { return }
            do {
                try await service.beginWindow(target: expected)
                await announcer.announceAndWait(expected.instruction)
                _ = await waitForAcceptedProfileStability(profile: profile)
                let result = try await service.finishWindow()
                let record = makeAcceptedProfileHoldRecord(
                    result: result,
                    expected: expected,
                    profile: profile,
                    boardPhase: boardPhase,
                    lockedBlock: lockedBlock
                )
                acceptedProfileReports.append(record)

                if verificationIndex == activeVerificationOrder.count - 1 {
                    phase = .complete
                    statusMessage = "Accepted profile re-verification complete. Review all nine holds."
                } else {
                    verificationIndex += 1
                    phase = .readyForVerification
                    statusMessage = "Hold frozen. Tap Verify Next Prompt for (prompt.displayName)."
                }
            } catch {
                phase = .readyForVerification
                statusMessage = error.localizedDescription
            }
        }
    }

    func finishAcceptedProfileHold() {
        guard isAcceptedProfileReverification, phase == .verifying else { return }
        finishAcceptedHoldRequested = true
    }

    private func waitForAcceptedProfileStability(profile: CalibrationProfile) async -> Bool {
        let recognizer = CalibrationCandidateRecognizer(captures: profile.captures)
        var winners: [CalibrationTarget] = []
        var lastTimestamp: Date?
        let deadline = Date().addingTimeInterval(8)

        while !Task.isCancelled && !finishAcceptedHoldRequested && Date() < deadline {
            if let frame = latestFrame,
               frame.timestamp != lastTimestamp,
               let measurement = frame.eyeRelative {
                lastTimestamp = frame.timestamp
                if let winner = recognizer.classifyCandidate(measurement) {
                    winners.append(winner)
                    winners = Array(winners.suffix(CalibrationRollingStability.windowSamples))
                    if CalibrationRollingStability.latestResult(from: winners) != nil {
                        return true
                    }
                } else {
                    winners.removeAll()
                }
            }
            try? await Task.sleep(for: .milliseconds(40))
        }
        return false
    }

    func verifyNextPrompt() {
        guard phase == .readyForVerification else { return }
        phase = .verifying
        runVerificationStep()
    }

    private func makeReport(
        result: DiagnosticWindowResult,
        expected: CalibrationTarget
    ) -> DiagnosticVerificationReport {
        DiagnosticVerificationReport(
            step: verificationIndex + 1,
            expected: expected,
            ringLightCondition: ringLightCondition,
            framesReceived: result.framesReceived,
            positioningStatus: result.positioningStatus,
            measurementsExcludedForMovement: result.movementExcludedCount,
            fullImageNineDirectionResult: nearestTarget(
                for: result.fullImageSamples,
                strategy: .fullImagePupilMidpoint,
                allowedTargets: CalibrationTarget.allCases
            ),
            fullImageFiveDirectionResult: nearestTarget(
                for: result.fullImageSamples,
                strategy: .fullImagePupilMidpoint,
                allowedTargets: fiveDirectionTargets
            ),
            fullImageRecognized: nearestTarget(
                for: result.fullImageSamples,
                strategy: .fullImagePupilMidpoint
            ),
            fullImageStableResult: stableTarget(
                for: result.fullImageSamples,
                strategy: .fullImagePupilMidpoint
            ),
            fullImageClassificationCounts: classificationCounts(
                for: result.fullImageSamples,
                strategy: .fullImagePupilMidpoint
            ),
            fullImageUsableMeasurements: result.fullImageSamples.count,
            fullImageUnavailableCount: result.fullImageUnavailableCount,
            fullImageMean: mean(of: result.fullImageSamples),
            fullImageNearestDirections: nearestTargets(
                for: mean(of: result.fullImageSamples),
                strategy: .fullImagePupilMidpoint
            ),
            fullImageStabilityExplanation: stabilityExplanation(
                for: result.fullImageSamples,
                unavailableCount: result.fullImageUnavailableCount,
                strategy: .fullImagePupilMidpoint
            ),
            fullImageCandidateScores: candidateScoreText(
                for: mean(of: result.fullImageSamples),
                strategy: .fullImagePupilMidpoint
            ),
            fullImageInconclusiveReason: inconclusiveReason(
                for: result.fullImageSamples,
                unavailableCount: result.fullImageUnavailableCount,
                movementExcludedCount: result.movementExcludedCount,
                strategy: .fullImagePupilMidpoint
            ),
            eyeRelativeRecognized: nearestTarget(
                for: result.eyeRelativeSamples,
                strategy: .eyeRelativePupilPosition
            ),
            eyeRelativeStableResult: stableTarget(
                for: result.eyeRelativeSamples,
                strategy: .eyeRelativePupilPosition
            ),
            eyeRelativeClassificationCounts: classificationCounts(
                for: result.eyeRelativeSamples,
                strategy: .eyeRelativePupilPosition
            ),
            eyeRelativeUsableMeasurements: result.eyeRelativeSamples.count,
            eyeRelativeUnavailableCount: result.eyeRelativeUnavailableCount,
            eyeRelativeMean: mean(of: result.eyeRelativeSamples),
            eyeRelativeNearestDirections: nearestTargets(
                for: mean(of: result.eyeRelativeSamples),
                strategy: .eyeRelativePupilPosition
            ),
            eyeRelativeStabilityExplanation: stabilityExplanation(
                for: result.eyeRelativeSamples,
                unavailableCount: result.eyeRelativeUnavailableCount,
                strategy: .eyeRelativePupilPosition
            ),
            eyeRelativeCandidateScores: candidateScoreText(
                for: mean(of: result.eyeRelativeSamples),
                strategy: .eyeRelativePupilPosition
            ),
            eyeRelativeNineDirectionResult: nearestTarget(
                for: result.eyeRelativeSamples,
                strategy: .eyeRelativePupilPosition,
                allowedTargets: CalibrationTarget.allCases
            ),
            eyeRelativeFiveDirectionResult: nearestTarget(
                for: result.eyeRelativeSamples,
                strategy: .eyeRelativePupilPosition,
                allowedTargets: fiveDirectionTargets
            ),
            eyeRelativeInconclusiveReason: inconclusiveReason(
                for: result.eyeRelativeSamples,
                unavailableCount: result.eyeRelativeUnavailableCount,
                movementExcludedCount: result.movementExcludedCount,
                strategy: .eyeRelativePupilPosition
            ),
            eyeRelativeLeftUpComparison: referenceComparison(
                for: mean(of: result.eyeRelativeSamples),
                strategy: .eyeRelativePupilPosition,
                targets: [.left, .up]
            ),
            candidateRevision: candidateRevision,
            calibrationReferences: calibrationReferenceRecords(),
            fullImageTopTwoCandidateScores: topCandidateScores(
                for: mean(of: result.fullImageSamples),
                strategy: .fullImagePupilMidpoint
            ),
            eyeRelativeTopTwoCandidateScores: topCandidateScores(
                for: mean(of: result.eyeRelativeSamples),
                strategy: .eyeRelativePupilPosition
            ),
            fullImageLongestStableRun: longestStableRun(
                for: result.fullImageSamples,
                strategy: .fullImagePupilMidpoint
            ),
            eyeRelativeLongestStableRun: longestStableRun(
                for: result.eyeRelativeSamples,
                strategy: .eyeRelativePupilPosition
            ),
            requiredStabilitySamples: DiagnosticRollingStability.requiredSupport,
            requiredStabilityDuration: DiagnosticRollingStability.intervalDescription,
            fullImageAmbiguousMeasurementCount: ambiguousMeasurementCount(
                for: result.fullImageSamples,
                strategy: .fullImagePupilMidpoint
            ),
            eyeRelativeAmbiguousMeasurementCount: ambiguousMeasurementCount(
                for: result.eyeRelativeSamples,
                strategy: .eyeRelativePupilPosition
            ),
            fullImageSelectionRule: "nine-direction outcome uses the hold mean ranked by Euclidean distance to full-image calibration references; rolling stable output uses the latest 8-sample interval with at least 6 matching per-frame provisional winners",
            eyeRelativeSelectionRule: "nine-direction outcome uses the hold mean ranked by Euclidean distance to eye-relative calibration references; rolling stable output uses the latest 8-sample interval with at least 6 matching per-frame provisional winners",
            fullImageFinalEightMean: finalEightMean(of: result.fullImageSamples),
            eyeRelativeFinalEightMean: finalEightMean(of: result.eyeRelativeSamples),
            fullImageFinalEightWinnerCounts: finalEightWinnerCounts(of: result.fullImageSamples, strategy: .fullImagePupilMidpoint),
            eyeRelativeFinalEightWinnerCounts: finalEightWinnerCounts(of: result.eyeRelativeSamples, strategy: .eyeRelativePupilPosition),
            fullImageFinalEightDistanceToDown: finalEightDistance(of: result.fullImageSamples, strategy: .fullImagePupilMidpoint, target: .down),
            fullImageFinalEightDistanceToLowerLeft: finalEightDistance(of: result.fullImageSamples, strategy: .fullImagePupilMidpoint, target: .lowerLeft),
            eyeRelativeFinalEightDistanceToDown: finalEightDistance(of: result.eyeRelativeSamples, strategy: .eyeRelativePupilPosition, target: .down),
            eyeRelativeFinalEightDistanceToLowerLeft: finalEightDistance(of: result.eyeRelativeSamples, strategy: .eyeRelativePupilPosition, target: .lowerLeft)
        )
    }

    private func exportRecord(for report: DiagnosticVerificationReport) -> DiagnosticVerificationExportRecord {
        DiagnosticVerificationExportRecord(
            id: report.id,
            step: report.step,
            requestedTarget: report.expected.displayName,
            candidateRevision: report.candidateRevision,
            ringLightCondition: report.ringLightCondition.rawValue,
            positioningStatus: report.positioningStatus.rawValue,
            framesReceived: report.framesReceived,
            movementExcludedCount: report.measurementsExcludedForMovement,
            fullImageNineDirectionOutcome: report.fullImageNineDirectionResult?.displayName,
            fullImageFiveDirectionOutcome: report.fullImageFiveDirectionResult?.displayName,
            eyeRelativeNineDirectionOutcome: report.eyeRelativeNineDirectionResult?.displayName,
            eyeRelativeFiveDirectionOutcome: report.eyeRelativeFiveDirectionResult?.displayName,
            fullImageUsableMeasurements: report.fullImageUsableMeasurements,
            eyeRelativeUsableMeasurements: report.eyeRelativeUsableMeasurements,
            fullImageUnavailableCount: report.fullImageUnavailableCount,
            eyeRelativeUnavailableCount: report.eyeRelativeUnavailableCount,
            fullImageMean: report.fullImageMean,
            eyeRelativeMean: report.eyeRelativeMean,
            fullImageTopTwoCandidateScores: report.fullImageTopTwoCandidateScores,
            eyeRelativeTopTwoCandidateScores: report.eyeRelativeTopTwoCandidateScores,
            fullImageProvisionalWinnerCounts: report.fullImageClassificationCounts.reduce(into: [:]) { result, item in
                result[item.key.displayName] = item.value
            },
            eyeRelativeProvisionalWinnerCounts: report.eyeRelativeClassificationCounts.reduce(into: [:]) { result, item in
                result[item.key.displayName] = item.value
            },
            fullImageLongestStableRun: report.fullImageLongestStableRun,
            eyeRelativeLongestStableRun: report.eyeRelativeLongestStableRun,
            requiredStabilitySamples: report.requiredStabilitySamples,
            requiredStabilityDuration: DiagnosticRollingStability.intervalDescription,
            fullImageAmbiguousMeasurementCount: report.fullImageAmbiguousMeasurementCount,
            eyeRelativeAmbiguousMeasurementCount: report.eyeRelativeAmbiguousMeasurementCount,
            fullImageSelectionRule: report.fullImageSelectionRule,
            eyeRelativeSelectionRule: report.eyeRelativeSelectionRule,
            fullImageStableOutput: report.fullImageStableResult?.displayName,
            eyeRelativeStableOutput: report.eyeRelativeStableResult?.displayName,
            caregiverFacingDecisionSource: "CalibrationViewModel.updateVerificationRecognition",
            caregiverFacingDecisionRule: "eyeRelativeMeasurement with the production rolling 6-of-8 rule; this Diagnostic attempt is comparison-only",
            caregiverFacingDecision: "production Calibration uses the eye-relative rolling stable output; Diagnostic comparison results do not accept a profile",
            profileAcceptanceRule: "all nine production Calibration directions must be stable eye-relative matches",
            fullImageFinalEightMean: report.fullImageFinalEightMean,
            eyeRelativeFinalEightMean: report.eyeRelativeFinalEightMean,
            fullImageFinalEightWinnerCounts: report.fullImageFinalEightWinnerCounts.reduce(into: [:]) { result, item in
                result[item.key.displayName] = item.value
            },
            eyeRelativeFinalEightWinnerCounts: report.eyeRelativeFinalEightWinnerCounts.reduce(into: [:]) { result, item in
                result[item.key.displayName] = item.value
            },
            fullImageFinalEightDistanceToDown: report.fullImageFinalEightDistanceToDown,
            fullImageFinalEightDistanceToLowerLeft: report.fullImageFinalEightDistanceToLowerLeft,
            eyeRelativeFinalEightDistanceToDown: report.eyeRelativeFinalEightDistanceToDown,
            eyeRelativeFinalEightDistanceToLowerLeft: report.eyeRelativeFinalEightDistanceToLowerLeft,
            fullImageFinalDecisionReason: finalDecisionReason(
                reported: report.fullImageNineDirectionResult,
                stable: report.fullImageStableResult,
                strategy: .fullImagePupilMidpoint,
                inconclusiveReason: report.fullImageInconclusiveReason
            ),
            eyeRelativeFinalDecisionReason: finalDecisionReason(
                reported: report.eyeRelativeNineDirectionResult,
                stable: report.eyeRelativeStableResult,
                strategy: .eyeRelativePupilPosition,
                inconclusiveReason: report.eyeRelativeInconclusiveReason
            ),
            eyeRelativeLeftUpComparison: report.eyeRelativeLeftUpComparison,
            calibrationReferences: report.calibrationReferences
        )
    }

    private func makeAcceptedProfileHoldRecord(
        result: DiagnosticWindowResult,
        expected: CalibrationTarget,
        profile: CalibrationProfile,
        boardPhase: String,
        lockedBlock: String?
    ) -> DiagnosticAcceptedProfileHoldRecord {
        let samples = result.eyeRelativeSamples
        let recognizer = CalibrationCandidateRecognizer(captures: profile.captures)
        let perSample = samples.enumerated().map { index, measurement in
            let ranked = recognizer.rankedCandidates(measurement)
            let nearest = ranked.first
            let provisional = recognizer.classifyCandidate(measurement)
            let rule: String
            if provisional == nil, nearest != nil {
                rule = "nearest candidate suppressed: runner-up gap below 0.05"
            } else if provisional == nearest?.target {
                rule = "nearest calibrated reference"
            } else {
                rule = "no usable calibrated candidate"
            }
            return DiagnosticAcceptedProfileSampleRecord(
                sampleIndex: index,
                x: measurement.x,
                y: measurement.y,
                nearestDirection: nearest?.target.displayName,
                nearestDistance: nearest?.distance,
                distanceToCenter: profileReferenceDistance(profile, from: measurement, to: .center),
                distanceToRight: profileReferenceDistance(profile, from: measurement, to: .right),
                provisionalWinner: provisional?.displayName,
                decisionRule: rule
            )
        }
        let finalEight = Array(perSample.suffix(CalibrationRollingStability.windowSamples))
        let finalWinners = finalEight.compactMap { $0.provisionalWinner }.compactMap(CalibrationTarget.init(rawValue:))
        let finalEightWinnerCounts = CalibrationTarget.allCases.reduce(into: [String: Int]()) { counts, target in
            let count = finalWinners.filter { $0 == target }.count
            if count > 0 {
                counts[target.displayName] = count
            }
        }
        let rolling = CalibrationRollingStability.latestResult(from: finalWinners)
        let delivered = rolling.map(eyeMovement)
        if let delivered {
            boardViewModel.look(delivered)
        }
        let nearest = samples.isEmpty ? nil : nearestTarget(
            for: samples,
            profile: profile
        )
        let finalReason: String
        if samples.count < CalibrationRollingStability.windowSamples {
            finalReason = "inconclusive: fewer than (CalibrationRollingStability.windowSamples) usable eye-relative samples"
        } else if rolling == nil {
            finalReason = "inconclusive: final eight provisional winners did not provide (CalibrationRollingStability.supportDescription)"
        } else {
            finalReason = "settled by the final eight eye-relative samples with (CalibrationRollingStability.supportDescription)"
        }
        return DiagnosticAcceptedProfileHoldRecord(
            id: UUID(),
            step: acceptedProfileReports.count + 1,
            requestedTarget: expected.displayName,
            acceptedProfileCreatedAt: profile.createdAt,
            framesReceived: result.framesReceived,
            usableMeasurements: samples.count,
            positioningStatus: result.positioningStatus.rawValue,
            boardPhase: boardPhase,
            lockedBlock: lockedBlock,
            nearestCalibratedDirection: nearest?.target.displayName,
            nearestCalibratedDistance: nearest?.distance,
            perSample: finalEight,
            finalEightWinnerCounts: finalEightWinnerCounts,
            rollingResult: rolling?.displayName,
            deliveredDirection: delivered.map(displayName),
            decisionRule: "Calibration verification and the communication board use the accepted eye-relative profile with the shared rolling 6-of-8 recognizer; the requested target is not an input",
            finalDecisionReason: finalReason
        )
    }

    private func nearestTarget(
        for samples: [DiagnosticMeasurement],
        profile: CalibrationProfile
    ) -> CalibrationCandidateScore? {
        guard let mean = mean(of: samples) else { return nil }
        return CalibrationCandidateRecognizer(captures: profile.captures)
            .rankedCandidates(mean)
            .first
    }

    private func profileReferenceDistance(
        _ profile: CalibrationProfile,
        from measurement: DiagnosticMeasurement,
        to target: CalibrationTarget
    ) -> Double? {
        guard let reference = profile.captures.first(where: { $0.target == target }) else {
            return nil
        }
        let dx = measurement.x - reference.meanX
        let dy = measurement.y - reference.meanY
        return hypot(dx, dy)
    }

    private func eyeMovement(for target: CalibrationTarget) -> EyeMovement {
        switch target {
        case .center: .neutral
        case .left: .left
        case .right: .right
        case .up: .up
        case .down: .down
        case .upperLeft: .upperLeft
        case .upperRight: .upperRight
        case .lowerLeft: .lowerLeft
        case .lowerRight: .lowerRight
        }
    }

    private func displayName(_ movement: EyeMovement) -> String {
        switch movement {
        case .neutral: "center"
        case .up: "up"
        case .down: "down"
        case .left: "left"
        case .right: "right"
        case .upperLeft: "upper left"
        case .upperMiddle: "up"
        case .upperRight: "upper right"
        case .lowerLeft: "lower left"
        case .lowerMiddle: "down"
        case .lowerRight: "lower right"
        }
    }

    private func boardPhase(for selection: VocalEyesViewModel.Selection) -> String {
        switch selection {
        case .choosingBlock: "block selection"
        case .choosingLetter: "letter selection"
        }
    }

    private func lockedBlock(for selection: VocalEyesViewModel.Selection) -> String? {
        guard case .choosingLetter(let block, _) = selection else { return nil }
        switch block {
        case .upperLeft: return "upper left"
        case .upperMiddle: return "upper middle"
        case .upperRight: return "upper right"
        case .lowerLeft: return "lower left"
        case .lowerMiddle: return "lower middle"
        case .lowerRight: return "lower right"
        }
    }

    private func calibrationReferenceRecords() -> [DiagnosticCalibrationReferenceRecord] {
        CalibrationTarget.allCases.compactMap { target in
            guard let result = captureResults[target] else { return nil }
            return DiagnosticCalibrationReferenceRecord(
                target: target.displayName,
                candidateRevision: candidateRevision,
                fullImageMean: mean(of: result.fullImageSamples),
                eyeRelativeMean: mean(of: result.eyeRelativeSamples),
                fullImageSpread: spread(of: result.fullImageSamples),
                eyeRelativeSpread: spread(of: result.eyeRelativeSamples),
                fullImageValidSamples: result.fullImageSamples.count,
                eyeRelativeValidSamples: result.eyeRelativeSamples.count
            )
        }
    }

    private func finalDecisionReason(
        reported: CalibrationTarget?,
        stable: CalibrationTarget?,
        strategy: DiagnosticMeasurementStrategy,
        inconclusiveReason: String
    ) -> String {
        let reportedText = reported?.displayName ?? "no hold-mean result"
        let stableText = stable?.displayName ?? "no stable output"
        return "\(strategy.rawValue): reported \(reportedText) by hold-mean Euclidean ranking; rolling stable stream output \(stableText) by the latest 8-sample interval with at least 6 matching provisional winners; ambiguity is diagnostic and does not veto a provisional winner. \(inconclusiveReason)"
    }

    private func finalEightSamples(of samples: [DiagnosticMeasurement]) -> [DiagnosticMeasurement] {
        guard samples.count >= DiagnosticRollingStability.windowSamples else { return [] }
        return Array(samples.suffix(DiagnosticRollingStability.windowSamples))
    }

    private func finalEightMean(of samples: [DiagnosticMeasurement]) -> DiagnosticMeasurement? {
        mean(of: finalEightSamples(of: samples))
    }

    private func finalEightWinnerCounts(
        of samples: [DiagnosticMeasurement],
        strategy: DiagnosticMeasurementStrategy
    ) -> [CalibrationTarget: Int] {
        classificationCounts(for: finalEightSamples(of: samples), strategy: strategy)
    }

    private func finalEightDistance(
        of samples: [DiagnosticMeasurement],
        strategy: DiagnosticMeasurementStrategy,
        target: CalibrationTarget
    ) -> Double? {
        guard let finalMean = finalEightMean(of: samples),
              let reference = captureResults[target].map({ mean(of: $0, strategy: strategy) }) else {
            return nil
        }
        return distance(from: finalMean, to: reference)
    }

    private func topCandidateScores(
        for measurement: DiagnosticMeasurement?,
        strategy: DiagnosticMeasurementStrategy
    ) -> [DiagnosticCandidateScoreRecord] {
        guard let measurement else { return [] }
        return captureResults
            .map { target, result in
                DiagnosticCandidateScoreRecord(
                    target: target.displayName,
                    distance: distance(from: measurement, to: mean(of: result, strategy: strategy)),
                    meaning: "Euclidean distance from the hold mean to the calibrated \(strategy.rawValue) reference; lower is closer"
                )
            }
            .sorted { $0.distance < $1.distance }
            .prefix(2)
            .map { $0 }
    }

    private func longestStableRun(
        for samples: [DiagnosticMeasurement],
        strategy: DiagnosticMeasurementStrategy
    ) -> Int {
        var previous: CalibrationTarget?
        var current = 0
        var longest = 0
        for sample in samples {
            guard let target = nearestTarget(for: [sample], strategy: strategy) else {
                previous = nil
                current = 0
                continue
            }
            current = previous == target ? current + 1 : 1
            previous = target
            longest = max(longest, current)
        }
        return longest
    }

    private func spread(of samples: [DiagnosticMeasurement]) -> Double? {
        guard let average = mean(of: samples) else { return nil }
        return samples.map { distance(from: $0, to: average) }.max()
    }

    private func ambiguousMeasurementCount(
        for samples: [DiagnosticMeasurement],
        strategy: DiagnosticMeasurementStrategy
    ) -> Int {
        samples.filter { sample in
            let distances = captureResults.values
                .map { distance(from: sample, to: mean(of: $0, strategy: strategy)) }
                .sorted()
            return distances.count > 1 && distances[1] - distances[0] < 0.05
        }.count
    }

    private func referenceMeanText(
        target: CalibrationTarget,
        strategy: DiagnosticMeasurementStrategy
    ) -> String {
        guard let result = captureResults[target] else { return "unavailable" }
        return format(mean(of: result, strategy: strategy))
    }

    private func nearestTarget(
        for samples: [DiagnosticMeasurement],
        strategy: DiagnosticMeasurementStrategy,
        allowedTargets: [CalibrationTarget] = CalibrationTarget.allCases
    ) -> CalibrationTarget? {
        guard !samples.isEmpty else { return nil }
        let sampleMean = DiagnosticMeasurement(
            x: samples.map(\.x).reduce(0, +) / Double(samples.count),
            y: samples.map(\.y).reduce(0, +) / Double(samples.count)
        )

        return captureResults.filter { allowedTargets.contains($0.key) }.min { lhs, rhs in
            distance(from: sampleMean, to: mean(of: lhs.value, strategy: strategy))
                < distance(from: sampleMean, to: mean(of: rhs.value, strategy: strategy))
        }?.key
    }

    private func inconclusiveReason(
        for samples: [DiagnosticMeasurement],
        unavailableCount: Int,
        movementExcludedCount: Int,
        strategy: DiagnosticMeasurementStrategy
    ) -> String {
        let stable = stableTarget(for: samples, strategy: strategy)
        guard stable == nil else { return "none; stable result available" }
        if samples.isEmpty && movementExcludedCount > 0 {
            return "no usable measurements; movement excluded " + String(movementExcludedCount) + " frame-strategy observations"
        }
        if samples.isEmpty {
            return unavailableCount > 0
                ? "no usable measurements; " + String(unavailableCount) + " unavailable"
                : "no usable measurements"
        }
        return stabilityExplanation(
            for: samples,
            unavailableCount: unavailableCount,
            strategy: strategy
        )
    }

    private func referenceComparison(
        for measurement: DiagnosticMeasurement?,
        strategy: DiagnosticMeasurementStrategy,
        targets: [CalibrationTarget]
    ) -> String {
        guard let measurement else { return "measurement unavailable" }
        return targets.map { target in
            guard let reference = captureResults[target] else {
                return "\(target.displayName) reference unavailable"
            }
            let point = mean(of: reference, strategy: strategy)
            return "\(target.displayName) ref \(format(point)), distance \(String(format: "%.3f", distance(from: measurement, to: point)))"
        }.joined(separator: "; ")
    }

    private func format(_ measurement: DiagnosticMeasurement) -> String {
        String(format: "(%+.3f, %+.3f)", measurement.x, measurement.y)
    }

    private func classificationCounts(
        for samples: [DiagnosticMeasurement],
        strategy: DiagnosticMeasurementStrategy
    ) -> [CalibrationTarget: Int] {
        var counts: [CalibrationTarget: Int] = [:]
        for sample in samples {
            if let target = nearestTarget(for: [sample], strategy: strategy) {
                counts[target, default: 0] += 1
            }
        }
        return counts
    }

    private func stableTarget(
        for samples: [DiagnosticMeasurement],
        strategy: DiagnosticMeasurementStrategy
    ) -> CalibrationTarget? {
        let provisionalWinners = samples.compactMap {
            nearestTarget(for: [$0], strategy: strategy)
        }
        return DiagnosticRollingStability.latestResult(from: provisionalWinners)
    }

    private func candidateScoreText(
        for measurement: DiagnosticMeasurement?,
        strategy: DiagnosticMeasurementStrategy
    ) -> String {
        guard let measurement else { return "unavailable" }
        return captureResults
            .map { target, result in
                let distance = distance(from: measurement, to: mean(of: result, strategy: strategy))
                return (target.displayName, distance)
            }
            .sorted { $0.1 < $1.1 }
            .prefix(2)
            .map { "\($0.0) score \(String(format: "%.3f", $0.1))" }
            .joined(separator: ", ")
    }

    private func stabilityExplanation(
        for samples: [DiagnosticMeasurement],
        unavailableCount: Int,
        strategy: DiagnosticMeasurementStrategy
    ) -> String {
        guard !samples.isEmpty else {
            return unavailableCount > 0
                ? "Inconclusive: no usable measurements (unavailable: \(unavailableCount))."
                : "Inconclusive: no usable measurements."
        }
        let counts = classificationCounts(for: samples, strategy: strategy)
        let ambiguousCount = samples.filter { sample in
            let distances = captureResults.values
                .map { distance(from: sample, to: mean(of: $0, strategy: strategy)) }
                .sorted()
            return distances.count > 1 && distances[1] - distances[0] < 0.05
        }.count
        let provisionalWinners = samples.compactMap {
            nearestTarget(for: [$0], strategy: strategy)
        }
        let stable = DiagnosticRollingStability.latestResult(from: provisionalWinners)
        let winner = counts.max { $0.value < $1.value }?.key.displayName ?? "none"
        guard let stable else {
            let reason = ambiguousCount > 0
                ? "ambiguous candidates in \(ambiguousCount) measurements"
                : "no rolling interval met the support criterion"
            return "Inconclusive: \(samples.count) usable measurements; most common \(winner); \(reason); need \(DiagnosticRollingStability.supportDescription)."
        }
        return "Stable \(stable.displayName) from \(DiagnosticRollingStability.intervalDescription), with \(DiagnosticRollingStability.supportDescription)."
    }

    private func mean(of samples: [DiagnosticMeasurement]) -> DiagnosticMeasurement? {
        guard !samples.isEmpty else { return nil }
        return DiagnosticMeasurement(
            x: samples.map(\.x).reduce(0, +) / Double(samples.count),
            y: samples.map(\.y).reduce(0, +) / Double(samples.count)
        )
    }

    private func nearestTargets(
        for measurement: DiagnosticMeasurement?,
        strategy: DiagnosticMeasurementStrategy
    ) -> [CalibrationTarget] {
        guard let measurement else { return [] }
        return captureResults
            .map { target, result in
                (target, distance(from: measurement, to: mean(of: result, strategy: strategy)))
            }
            .sorted { $0.1 < $1.1 }
            .prefix(2)
            .map(\.0)
    }

    private func displacementText(for measurement: DiagnosticMeasurement?) -> String {
        guard let measurement else { return "unavailable" }
        return String(format: "horizontal %+.2f, vertical %+.2f", measurement.x, measurement.y)
    }

    private func mean(
        of result: DiagnosticWindowResult,
        strategy: DiagnosticMeasurementStrategy
    ) -> DiagnosticMeasurement {
        let samples = strategy == .fullImagePupilMidpoint
            ? result.fullImageSamples
            : result.eyeRelativeSamples
        guard !samples.isEmpty else { return DiagnosticMeasurement(x: 0, y: 0) }
        return DiagnosticMeasurement(
            x: samples.map(\.x).reduce(0, +) / Double(samples.count),
            y: samples.map(\.y).reduce(0, +) / Double(samples.count)
        )
    }

    private func distance(from lhs: DiagnosticMeasurement, to rhs: DiagnosticMeasurement) -> Double {
        hypot(lhs.x - rhs.x, lhs.y - rhs.y)
    }

    private func classify(
        _ measurement: DiagnosticMeasurement?,
        strategy: DiagnosticMeasurementStrategy
    ) -> String {
        guard let measurement else { return "unavailable" }
        guard !captureResults.isEmpty else { return "awaiting calibration" }
        return nearestTarget(for: [measurement], strategy: strategy)?.rawValue ?? "unavailable"
    }

    private func rollingLiveText(
        for samples: [DiagnosticMeasurement],
        strategy: DiagnosticMeasurementStrategy
    ) -> String {
        guard !captureResults.isEmpty else { return "awaiting calibration" }
        let provisionalWinners = samples.compactMap {
            nearestTarget(for: [$0], strategy: strategy)
        }
        return DiagnosticRollingStability.latestResult(from: provisionalWinners)?.displayName ?? "no stable direction"
    }

    private func liveText(for measurement: DiagnosticMeasurement?) -> String {
        guard let measurement else { return "unavailable" }
        return String(format: "x %.2f, y %.2f", measurement.x, measurement.y)
    }
}

private extension String {
    func ifEmpty(_ fallback: String) -> String {
        isEmpty ? fallback : self
    }
}

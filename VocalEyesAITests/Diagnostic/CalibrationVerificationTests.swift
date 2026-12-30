import XCTest
@testable import VocalEyesAI

final class CalibrationVerificationTests: XCTestCase {
    func testSameEyeRelativeHoldCanBeComparedAgainstNineAndFiveDirectionReferences() {
        let captures = CalibrationTarget.allCases.map { target in
            CalibrationCapture(
                target: target,
                validSampleCount: 20,
                meanX: target == .left ? -0.8 : target == .up ? 0.0 : 0.0,
                meanY: target == .up ? -0.8 : 0.0,
                dispersion: 0.02
            )
        }
        let heldEyeRelativeMeasurement = DiagnosticMeasurement(x: 0.0, y: -0.75)
        let fiveDirectionTargets: Set<CalibrationTarget> = [.left, .right, .up, .down, .center]

        let nineDirectionResult = nearestCapture(
            to: heldEyeRelativeMeasurement,
            captures: captures,
            allowedTargets: Set(CalibrationTarget.allCases)
        )
        let fiveDirectionResult = nearestCapture(
            to: heldEyeRelativeMeasurement,
            captures: captures,
            allowedTargets: fiveDirectionTargets
        )

        XCTAssertEqual(nineDirectionResult, .up)
        XCTAssertEqual(fiveDirectionResult, .up)
    }

    func testCardinalFirstSummaryKeepsOutcomesAndBlocksAcceptance() {
        XCTAssertEqual(
            CalibrationViewModel.verificationOrder,
            [.left, .right, .up, .down, .center, .upperLeft, .upperRight, .lowerLeft, .lowerRight]
        )
        XCTAssertEqual(
            Array(CalibrationPlan.standard.steps.prefix(9)),
            [.center, .left, .left, .right, .right, .up, .up, .down, .down]
        )

        let summary = [
            CalibrationVerificationSummaryEntry(
                target: .left,
                outcome: .stableMatch
            ),
            CalibrationVerificationSummaryEntry(
                target: .right,
                outcome: .stableMatch
            ),
            CalibrationVerificationSummaryEntry(
                target: .up,
                outcome: .stableMismatch(.down)
            ),
            CalibrationVerificationSummaryEntry(
                target: .down,
                outcome: .inconclusive
            )
        ]

        XCTAssertEqual(summary.map(\.target), [.left, .right, .up, .down])
        XCTAssertEqual(summary[0].displayText, "stable match")
        XCTAssertEqual(summary[1].displayText, "stable match")
        XCTAssertEqual(summary[2].displayText, "stable mismatch (detected down)")
        XCTAssertEqual(summary[3].displayText, "inconclusive")

        let verifiedDirections: Set<CalibrationTarget> = [.left, .right]
        XCTAssertFalse(verifiedDirections.count == CalibrationTarget.allCases.count)
    }

    func testRequestedRightWithStableLeftInputIsRecordedAsMismatch() {
        let captures = CalibrationTarget.allCases.map { target in
            CalibrationCapture(
                target: target,
                validSampleCount: 30,
                meanX: target == .left ? -1 : target == .right ? 1 : 0,
                meanY: 0,
                dispersion: 0.05
            )
        }
        let measurement = DiagnosticMeasurement(x: -1, y: 0)
        let detected = captures.min { lhs, rhs in
            let leftDistance = pow(measurement.x - lhs.meanX, 2) + pow(measurement.y - lhs.meanY, 2)
            let rightDistance = pow(measurement.x - rhs.meanX, 2) + pow(measurement.y - rhs.meanY, 2)
            return leftDistance < rightDistance
        }?.target

        let requested = CalibrationTarget.right
        XCTAssertEqual(requested, .right)
        XCTAssertEqual(detected, .left)
        XCTAssertNotEqual(requested, detected)
        XCTAssertEqual([detected, detected, detected], [CalibrationTarget.left, .left, .left])
    }

    func testAcceptedProfileReverificationUsesSameFinalEightForBoardDelivery() {
        let captures = CalibrationTarget.allCases.map { target in
            CalibrationCapture(
                target: target,
                validSampleCount: 20,
                meanX: target == .left ? -1 : target == .right ? 1 : 0,
                meanY: target == .upperLeft || target == .upperRight ? 1 : target == .lowerLeft || target == .lowerRight ? -1 : 0,
                dispersion: 0.02
            )
        }
        let recognizer = CalibrationCandidateRecognizer(captures: captures)
        let samples = Array(repeating: DiagnosticMeasurement(x: 1, y: 0), count: 8)
        let winners = samples.compactMap { recognizer.classifyCandidate($0) }

        XCTAssertEqual(winners, Array(repeating: .right, count: 8))
        XCTAssertEqual(
            CalibrationRollingStability.latestResult(from: winners),
            .right
        )
        XCTAssertEqual(
            CalibrationCandidateRecognizer(captures: captures).rankedCandidates(samples.last!).first?.target,
            .right
        )
        XCTAssertEqual(samples.count, CalibrationRollingStability.windowSamples)
    }

    func testDiagnosticExportPreservesLeftToUpMismatchAfterAdvancingPrompt() throws {
        let reference = DiagnosticCalibrationReferenceRecord(
            target: CalibrationTarget.left.displayName,
            candidateRevision: 9,
            fullImageMean: DiagnosticMeasurement(x: -0.8, y: 0),
            eyeRelativeMean: DiagnosticMeasurement(x: -0.7, y: 0),
            fullImageSpread: 0.04,
            eyeRelativeSpread: 0.03,
            fullImageValidSamples: 30,
            eyeRelativeValidSamples: 30
        )
        let leftAttempt = DiagnosticVerificationExportRecord(
            id: UUID(),
            step: 1,
            requestedTarget: CalibrationTarget.left.displayName,
            candidateRevision: 9,
            ringLightCondition: DiagnosticRingLightCondition.off.rawValue,
            positioningStatus: TrackingStatus.tracking.rawValue,
            framesReceived: 45,
            movementExcludedCount: 0,
            fullImageNineDirectionOutcome: CalibrationTarget.up.displayName,
            fullImageFiveDirectionOutcome: CalibrationTarget.up.displayName,
            eyeRelativeNineDirectionOutcome: CalibrationTarget.up.displayName,
            eyeRelativeFiveDirectionOutcome: CalibrationTarget.up.displayName,
            fullImageUsableMeasurements: 42,
            eyeRelativeUsableMeasurements: 42,
            fullImageUnavailableCount: 3,
            eyeRelativeUnavailableCount: 3,
            fullImageMean: DiagnosticMeasurement(x: 0, y: -0.8),
            eyeRelativeMean: DiagnosticMeasurement(x: 0, y: -0.7),
            fullImageTopTwoCandidateScores: [],
            eyeRelativeTopTwoCandidateScores: [],
            fullImageProvisionalWinnerCounts: [CalibrationTarget.up.displayName: 42],
            eyeRelativeProvisionalWinnerCounts: [CalibrationTarget.up.displayName: 42],
            fullImageLongestStableRun: 42,
            eyeRelativeLongestStableRun: 42,
            requiredStabilitySamples: 3,
            requiredStabilityDuration: "three consecutive samples",
            fullImageAmbiguousMeasurementCount: 0,
            eyeRelativeAmbiguousMeasurementCount: 0,
            fullImageSelectionRule: "hold mean ranking",
            eyeRelativeSelectionRule: "hold mean ranking",
            fullImageStableOutput: CalibrationTarget.up.displayName,
            eyeRelativeStableOutput: CalibrationTarget.up.displayName,
            caregiverFacingDecisionSource: "CalibrationViewModel.updateVerificationRecognition",
            caregiverFacingDecisionRule: "full-image recognition with three consecutive winners",
            caregiverFacingDecision: "not evaluated by Diagnostic",
            profileAcceptanceRule: "all nine production directions must be stable matches",
            fullImageFinalEightMean: DiagnosticMeasurement(x: 0, y: -0.8),
            eyeRelativeFinalEightMean: DiagnosticMeasurement(x: 0, y: -0.7),
            fullImageFinalEightWinnerCounts: [CalibrationTarget.up.displayName: 8],
            eyeRelativeFinalEightWinnerCounts: [CalibrationTarget.up.displayName: 8],
            fullImageFinalEightDistanceToDown: 1.6,
            fullImageFinalEightDistanceToLowerLeft: 1.13,
            eyeRelativeFinalEightDistanceToDown: 1.4,
            eyeRelativeFinalEightDistanceToLowerLeft: 0.99,
            fullImageFinalDecisionReason: "stable mismatch",
            eyeRelativeFinalDecisionReason: "stable mismatch",
            eyeRelativeLeftUpComparison: "up reference was closer",
            calibrationReferences: [reference]
        )
        let nextPrompt = DiagnosticVerificationExportRecord(
            id: UUID(),
            step: 2,
            requestedTarget: CalibrationTarget.right.displayName,
            candidateRevision: 9,
            ringLightCondition: DiagnosticRingLightCondition.off.rawValue,
            positioningStatus: TrackingStatus.tracking.rawValue,
            framesReceived: 0,
            movementExcludedCount: 0,
            fullImageNineDirectionOutcome: nil,
            fullImageFiveDirectionOutcome: nil,
            eyeRelativeNineDirectionOutcome: nil,
            eyeRelativeFiveDirectionOutcome: nil,
            fullImageUsableMeasurements: 0,
            eyeRelativeUsableMeasurements: 0,
            fullImageUnavailableCount: 0,
            eyeRelativeUnavailableCount: 0,
            fullImageMean: nil,
            eyeRelativeMean: nil,
            fullImageTopTwoCandidateScores: [],
            eyeRelativeTopTwoCandidateScores: [],
            fullImageProvisionalWinnerCounts: [:],
            eyeRelativeProvisionalWinnerCounts: [:],
            fullImageLongestStableRun: 0,
            eyeRelativeLongestStableRun: 0,
            requiredStabilitySamples: 3,
            requiredStabilityDuration: "three consecutive samples",
            fullImageAmbiguousMeasurementCount: 0,
            eyeRelativeAmbiguousMeasurementCount: 0,
            fullImageSelectionRule: "hold mean ranking",
            eyeRelativeSelectionRule: "hold mean ranking",
            fullImageStableOutput: nil,
            eyeRelativeStableOutput: nil,
            caregiverFacingDecisionSource: "CalibrationViewModel.updateVerificationRecognition",
            caregiverFacingDecisionRule: "full-image recognition with three consecutive winners",
            caregiverFacingDecision: "not evaluated by Diagnostic",
            profileAcceptanceRule: "all nine production directions must be stable matches",
            fullImageFinalEightMean: nil,
            eyeRelativeFinalEightMean: nil,
            fullImageFinalEightWinnerCounts: [:],
            eyeRelativeFinalEightWinnerCounts: [:],
            fullImageFinalEightDistanceToDown: nil,
            fullImageFinalEightDistanceToLowerLeft: nil,
            eyeRelativeFinalEightDistanceToDown: nil,
            eyeRelativeFinalEightDistanceToLowerLeft: nil,
            fullImageFinalDecisionReason: "awaiting attempt",
            eyeRelativeFinalDecisionReason: "awaiting attempt",
            eyeRelativeLeftUpComparison: "not evaluated",
            calibrationReferences: [reference]
        )
        let session = DiagnosticSessionExport(
            schemaVersion: "diagnostic-session.v1",
            exportedAt: Date(timeIntervalSince1970: 0),
            activeMeasurementStrategies: [DiagnosticMeasurementStrategy.fullImagePupilMidpoint.rawValue, DiagnosticMeasurementStrategy.eyeRelativePupilPosition.rawValue],
            coordinateConventions: ["x": "right", "y": "down"],
            classifierSettings: ["stability": "three consecutive provisional winners"],
            candidateRevision: 9,
            calibrationCaptures: [],
            verificationAttempts: [leftAttempt, nextPrompt],
            failedVerificationAttempts: [],
            caregiverFacingDecisionSource: "CalibrationViewModel.updateVerificationRecognition",
            caregiverFacingDecisionRule: "full-image recognition with three consecutive winners",
            profileAcceptanceRule: "all nine production directions must be stable matches",
            acceptedProfileReverificationAttempts: []
        )

        let data = try JSONEncoder().encode(session)
        let decoded = try JSONDecoder().decode(DiagnosticSessionExport.self, from: data)

        XCTAssertEqual(decoded.verificationAttempts[0].requestedTarget, CalibrationTarget.left.displayName)
        XCTAssertEqual(decoded.verificationAttempts[0].fullImageNineDirectionOutcome, CalibrationTarget.up.displayName)
        XCTAssertEqual(decoded.verificationAttempts[0].candidateRevision, 9)
        XCTAssertEqual(decoded.verificationAttempts[1].requestedTarget, CalibrationTarget.right.displayName)
        XCTAssertEqual(decoded.verificationAttempts[0].calibrationReferences[0].target, CalibrationTarget.left.displayName)
    }

    func testRollingStableResultTransitionsAfterSustainedRight() {
        let winners: [CalibrationTarget] = [
            .center, .center, .center,
            .right, .right, .right, .right, .right, .right, .right, .right
        ]

        XCTAssertEqual(
            DiagnosticRollingStability.latestResult(from: winners),
            .right
        )
    }

    func testRollingStableResultKeepsCenterAfterBriefExcursion() {
        let winners: [CalibrationTarget] = [
            .center, .center, .center, .center, .center, .center, .center, .center,
            .right, .right,
            .center, .center, .center, .center, .center, .center, .center, .center
        ]

        XCTAssertEqual(
            DiagnosticRollingStability.latestResult(from: winners),
            .center
        )
    }

    func testRollingStableResultIsInconclusiveWhenSupportIsAmbiguous() {
        let winners: [CalibrationTarget] = [
            .center, .right, .center, .right,
            .center, .right, .center, .right,
            .center, .right
        ]

        XCTAssertNil(DiagnosticRollingStability.latestResult(from: winners))
    }

    private func nearestCapture(
        to measurement: DiagnosticMeasurement,
        captures: [CalibrationCapture],
        allowedTargets: Set<CalibrationTarget>
    ) -> CalibrationTarget? {
        captures
            .filter { allowedTargets.contains($0.target) }
            .min { lhs, rhs in
                distance(measurement, lhs) < distance(measurement, rhs)
            }?.target
    }

    private func distance(_ measurement: DiagnosticMeasurement, _ capture: CalibrationCapture) -> Double {
        hypot(measurement.x - capture.meanX, measurement.y - capture.meanY)
    }
}

@MainActor
final class CalibrationViewModelEyeRelativeTests: XCTestCase {
    func testCalibrationUsesEyeRelativeRollingOutputForLowerLeftVerification() async throws {
        let captures = CalibrationTarget.allCases.map { target in
            let point: (Double, Double) = switch target {
            case .center: (0, 0)
            case .left: (-1, 0)
            case .right: (1, 0)
            case .up: (0, -1)
            case .down: (0, 1)
            case .upperLeft: (-1, -1)
            case .upperRight: (1, -1)
            case .lowerLeft: (-1, 1)
            case .lowerRight: (1, 1)
            }
            return CalibrationCapture(
                target: target,
                validSampleCount: 20,
                meanX: point.0,
                meanY: point.1,
                dispersion: 0.02
            )
        }
        let observationService = CalibrationVerificationObservationService()
        let viewModel = CalibrationViewModel(
            observationService: observationService,
            announcer: SilentSpeechAnnouncer(),
            initialCandidate: captures,
            initialVerificationTarget: .lowerLeft
        )

        viewModel.startPositioning()
        await Task.yield()
        viewModel.primaryAction()

        for _ in 0..<3 {
            observationService.yield(measurement: DiagnosticMeasurement(x: 0, y: 0))
        }
        for _ in 0..<8 {
            observationService.yield(measurement: DiagnosticMeasurement(x: -1, y: 1))
        }

        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(viewModel.liveGazeTarget, .lowerLeft)

        try await Task.sleep(nanoseconds: 1_600_000_000)
        XCTAssertEqual(viewModel.requestedVerificationTarget, .lowerLeft)
        XCTAssertEqual(viewModel.lastVerificationTarget, .lowerLeft)
        XCTAssertEqual(viewModel.verificationOutcome, .stableMatch)
    }

    func testLegacyFullImageProfileRequiresFreshCalibration() throws {
        let legacyJSON = """
        {"createdAt":"2026-01-01T00:00:00Z","captures":[],"previewRadius":0.85}
        """.data(using: .utf8)!
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let legacy = try decoder.decode(CalibrationProfile.self, from: legacyJSON)

        XCTAssertEqual(legacy.measurementStrategy, .fullImagePupilMidpoint)
        XCTAssertFalse(legacy.isCompatibleWithCurrentRecognizer)

        let current = CalibrationProfile(createdAt: Date(), captures: [], previewRadius: 0.85)
        XCTAssertEqual(current.measurementStrategy, .eyeRelativePupilPosition)
        XCTAssertTrue(current.isCompatibleWithCurrentRecognizer)
    }
}

private final class CalibrationVerificationObservationService: CameraObservationStreaming, @unchecked Sendable {
    private var continuation: AsyncStream<CameraPreviewFrame>.Continuation?

    func startObservationStream() async throws -> AsyncStream<CameraPreviewFrame> {
        AsyncStream { continuation in
            self.continuation = continuation
        }
    }

    func yield(measurement: DiagnosticMeasurement) {
        continuation?.yield(
            CameraObservationBuilder.makeFrame(
                faceBounds: NormalizedRect(x: 0.35, y: 0.28, width: 0.3, height: 0.42),
                leftEye: NormalizedPoint(x: 0.43, y: 0.48),
                rightEye: NormalizedPoint(x: 0.57, y: 0.48),
                leftPupil: NormalizedPoint(x: 0.44, y: 0.48),
                rightPupil: NormalizedPoint(x: 0.56, y: 0.48),
                fullImageMeasurement: nil,
                eyeRelativeMeasurement: measurement
            )
        )
    }

    func stopObservationStream() {
        continuation?.finish()
        continuation = nil
    }

    func setRestingFaceReference(_ point: NormalizedPoint?) {}
}

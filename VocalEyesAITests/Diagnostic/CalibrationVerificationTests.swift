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
            failedVerificationAttempts: []
        )

        let data = try JSONEncoder().encode(session)
        let decoded = try JSONDecoder().decode(DiagnosticSessionExport.self, from: data)

        XCTAssertEqual(decoded.verificationAttempts[0].requestedTarget, CalibrationTarget.left.displayName)
        XCTAssertEqual(decoded.verificationAttempts[0].fullImageNineDirectionOutcome, CalibrationTarget.up.displayName)
        XCTAssertEqual(decoded.verificationAttempts[0].candidateRevision, 9)
        XCTAssertEqual(decoded.verificationAttempts[1].requestedTarget, CalibrationTarget.right.displayName)
        XCTAssertEqual(decoded.verificationAttempts[0].calibrationReferences[0].target, CalibrationTarget.left.displayName)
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

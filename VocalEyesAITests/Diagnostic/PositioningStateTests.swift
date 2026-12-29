import XCTest
@testable import VocalEyesAI

final class PositioningStateTests: XCTestCase {
    func testPartialTrackingSequenceClearsOnlyLostMarkersAndRecovers() {
        let face = NormalizedRect(x: 0.35, y: 0.28, width: 0.3, height: 0.42)
        let leftEye = NormalizedPoint(x: 0.43, y: 0.48)
        let rightEye = NormalizedPoint(x: 0.57, y: 0.48)
        let leftPupil = NormalizedPoint(x: 0.44, y: 0.48)
        let rightPupil = NormalizedPoint(x: 0.56, y: 0.48)
        let measurement = DiagnosticMeasurement(x: 0.1, y: 0.2)

        let bothVisible = CameraObservationBuilder.makeFrame(
            faceBounds: face,
            leftEye: leftEye,
            rightEye: rightEye,
            leftPupil: leftPupil,
            rightPupil: rightPupil,
            fullImageMeasurement: measurement,
            eyeRelativeMeasurement: measurement
        )
        XCTAssertEqual(bothVisible.status, .tracking)
        XCTAssertNotNil(bothVisible.leftPupil)
        XCTAssertNotNil(bothVisible.rightPupil)

        let onePupilUnavailable = CameraObservationBuilder.makeFrame(
            faceBounds: face,
            leftEye: leftEye,
            rightEye: rightEye,
            leftPupil: leftPupil,
            rightPupil: nil,
            fullImageMeasurement: nil,
            eyeRelativeMeasurement: nil
        )
        XCTAssertEqual(onePupilUnavailable.status, .eyeLandmarksUnavailable)
        XCTAssertNotNil(onePupilUnavailable.leftEye)
        XCTAssertNotNil(onePupilUnavailable.leftPupil)
        XCTAssertNotNil(onePupilUnavailable.rightEye)
        XCTAssertNil(onePupilUnavailable.rightPupil)

        let noFace = CameraObservationBuilder.makeFrame(
            faceBounds: nil,
            leftEye: nil,
            rightEye: nil,
            leftPupil: nil,
            rightPupil: nil,
            fullImageMeasurement: nil,
            eyeRelativeMeasurement: nil
        )
        XCTAssertEqual(noFace.status, .faceNotDetected)
        XCTAssertNil(noFace.faceBounds)
        XCTAssertNil(noFace.leftPupil)
        XCTAssertNil(noFace.rightPupil)

        let recovered = CameraObservationBuilder.makeFrame(
            faceBounds: face,
            leftEye: leftEye,
            rightEye: rightEye,
            leftPupil: leftPupil,
            rightPupil: rightPupil,
            fullImageMeasurement: measurement,
            eyeRelativeMeasurement: measurement
        )
        XCTAssertEqual(recovered.status, .tracking)
        XCTAssertNotNil(recovered.leftPupil)
        XCTAssertNotNil(recovered.rightPupil)
    }

    func testDetectedFaceOutsideGuideIsDistinctFromNoFace() {
        let outside = CameraObservationBuilder.makeFrame(
            faceBounds: NormalizedRect(x: 0.02, y: 0.2, width: 0.3, height: 0.5),
            leftEye: NormalizedPoint(x: 0.1, y: 0.48),
            rightEye: NormalizedPoint(x: 0.24, y: 0.48),
            leftPupil: NormalizedPoint(x: 0.1, y: 0.48),
            rightPupil: NormalizedPoint(x: 0.24, y: 0.48),
            fullImageMeasurement: DiagnosticMeasurement(x: 0, y: 0),
            eyeRelativeMeasurement: DiagnosticMeasurement(x: 0, y: 0)
        )
        XCTAssertEqual(outside.status, .faceOutsideGuide)
        XCTAssertNotNil(outside.faceBounds)

        let absent = CameraObservationBuilder.makeFrame(
            faceBounds: nil,
            leftEye: nil,
            rightEye: nil,
            leftPupil: nil,
            rightPupil: nil,
            fullImageMeasurement: nil,
            eyeRelativeMeasurement: nil
        )
        XCTAssertEqual(absent.status, .faceNotDetected)
    }

    func testCenteredFaceUsesCenterAndSizeInsteadOfRectangleCorners() {
        for orientation in [CameraLandscapeOrientation.landscapeLeft, .landscapeRight] {
            let centered = CameraObservationBuilder.makeFrame(
                orientation: orientation,
                faceBounds: NormalizedRect(x: 0.35, y: 0.28, width: 0.30, height: 0.42),
                leftEye: NormalizedPoint(x: 0.43, y: 0.48),
                rightEye: NormalizedPoint(x: 0.57, y: 0.48),
                leftPupil: NormalizedPoint(x: 0.44, y: 0.48),
                rightPupil: NormalizedPoint(x: 0.56, y: 0.48),
                fullImageMeasurement: DiagnosticMeasurement(x: 0.1, y: 0.2),
                eyeRelativeMeasurement: DiagnosticMeasurement(x: 0.1, y: 0.2)
            )

            XCTAssertEqual(centered.status, .tracking)
        }
    }

    func testFaceClearlyDisplacedToOneSideIsOutsideGuideInBothOrientations() {
        for orientation in [CameraLandscapeOrientation.landscapeLeft, .landscapeRight] {
            let displaced = CameraObservationBuilder.makeFrame(
                orientation: orientation,
                faceBounds: NormalizedRect(x: 0.05, y: 0.28, width: 0.30, height: 0.42),
                leftEye: NormalizedPoint(x: 0.12, y: 0.48),
                rightEye: NormalizedPoint(x: 0.26, y: 0.48),
                leftPupil: NormalizedPoint(x: 0.13, y: 0.48),
                rightPupil: NormalizedPoint(x: 0.25, y: 0.48),
                fullImageMeasurement: DiagnosticMeasurement(x: 0.1, y: 0.2),
                eyeRelativeMeasurement: DiagnosticMeasurement(x: 0.1, y: 0.2)
            )

            XCTAssertEqual(displaced.status, .faceOutsideGuide)
        }
    }

    func testPromptDoesNotOverrideLiveRecognitionOrCompletedResult() {
        let captures = [
            CalibrationCapture(target: .center, validSampleCount: 1, meanX: 0, meanY: 0, dispersion: 0),
            CalibrationCapture(target: .left, validSampleCount: 1, meanX: -1, meanY: 0, dispersion: 0),
            CalibrationCapture(target: .right, validSampleCount: 1, meanX: 1, meanY: 0, dispersion: 0),
            CalibrationCapture(target: .up, validSampleCount: 1, meanX: 0, meanY: 1, dispersion: 0),
            CalibrationCapture(target: .down, validSampleCount: 1, meanX: 0, meanY: -1, dispersion: 0),
            CalibrationCapture(target: .upperLeft, validSampleCount: 1, meanX: -1, meanY: 1, dispersion: 0),
            CalibrationCapture(target: .upperRight, validSampleCount: 1, meanX: 1, meanY: 1, dispersion: 0),
            CalibrationCapture(target: .lowerLeft, validSampleCount: 1, meanX: -1, meanY: -1, dispersion: 0),
            CalibrationCapture(target: .lowerRight, validSampleCount: 1, meanX: 1, meanY: -1, dispersion: 0)
        ]
        let recognizer = CalibrationCandidateRecognizer(captures: captures)
        let prompt = CalibrationTarget.upperRight
        let samples = [
            DiagnosticMeasurement(x: 1, y: 0),
            DiagnosticMeasurement(x: 1, y: 1),
            DiagnosticMeasurement(x: 1, y: -1)
        ]

        let liveResults = samples.map { recognizer.classify($0) }
        XCTAssertEqual(liveResults, [.right, .upperRight, .lowerRight])

        var completedResult: CalibrationVerificationResult?
        XCTAssertNil(completedResult)
        completedResult = recognizer.evaluate(requested: prompt, measurement: samples[1])
        XCTAssertEqual(completedResult?.detected, .upperRight)
        XCTAssertTrue(completedResult?.matches == true)
    }

    func testCandidateClassifierDistinguishesSmallVerticalDiagonalOffsetsAndAmbiguity() {
        let captures = [
            CalibrationCapture(target: .center, validSampleCount: 1, meanX: 0, meanY: 0, dispersion: 0),
            CalibrationCapture(target: .right, validSampleCount: 1, meanX: 0.80, meanY: 0, dispersion: 0),
            CalibrationCapture(target: .upperRight, validSampleCount: 1, meanX: 0.80, meanY: 0.12, dispersion: 0),
            CalibrationCapture(target: .lowerRight, validSampleCount: 1, meanX: 0.80, meanY: -0.12, dispersion: 0),
            CalibrationCapture(target: .left, validSampleCount: 1, meanX: -0.80, meanY: 0, dispersion: 0),
            CalibrationCapture(target: .up, validSampleCount: 1, meanX: 0, meanY: 0.80, dispersion: 0),
            CalibrationCapture(target: .down, validSampleCount: 1, meanX: 0, meanY: -0.80, dispersion: 0),
            CalibrationCapture(target: .upperLeft, validSampleCount: 1, meanX: -0.80, meanY: 0.12, dispersion: 0),
            CalibrationCapture(target: .lowerLeft, validSampleCount: 1, meanX: -0.80, meanY: -0.12, dispersion: 0)
        ]
        let recognizer = CalibrationCandidateRecognizer(captures: captures)

        XCTAssertEqual(recognizer.classifyCandidate(DiagnosticMeasurement(x: 0.80, y: 0.12)), .upperRight)
        XCTAssertEqual(recognizer.classifyCandidate(DiagnosticMeasurement(x: 0.80, y: -0.12)), .lowerRight)
        XCTAssertNil(recognizer.classifyCandidate(DiagnosticMeasurement(x: 0.80, y: 0.06)))
        XCTAssertEqual(recognizer.rankedCandidates(DiagnosticMeasurement(x: 0.80, y: 0.12)).prefix(2).map { $0.target }, [.upperRight, .right])
    }

    func testHeadMovementIsProvisionalAndDistinct() {
        let moved = CameraObservationBuilder.makeFrame(
            faceBounds: NormalizedRect(x: 0.55, y: 0.28, width: 0.3, height: 0.42),
            leftEye: NormalizedPoint(x: 0.62, y: 0.48),
            rightEye: NormalizedPoint(x: 0.76, y: 0.48),
            leftPupil: NormalizedPoint(x: 0.63, y: 0.48),
            rightPupil: NormalizedPoint(x: 0.75, y: 0.48),
            fullImageMeasurement: DiagnosticMeasurement(x: 0, y: 0),
            eyeRelativeMeasurement: DiagnosticMeasurement(x: 0, y: 0),
            restingFaceCenter: NormalizedPoint(x: 0.5, y: 0.45)
        )
        XCTAssertEqual(moved.status, .excessiveHeadMovement)
        XCTAssertNotNil(moved.leftPupil)
        XCTAssertNotNil(moved.rightPupil)
    }
}

final class CameraCoordinateMapperTests: XCTestCase {
    func testMirroringAndAspectFillRemainDeterministic() {
        let mapper = CameraCoordinateMapper(orientation: .landscapeRight)
        let point = mapper.displayPoint(
            NormalizedPoint(x: 0.25, y: 0.5),
            imageSize: CGSize(width: 640, height: 480),
            containerSize: CGSize(width: 1_000, height: 500)
        )
        XCTAssertEqual(point.x, 750, accuracy: 0.1)
        XCTAssertEqual(point.y, 437.5, accuracy: 0.1)
    }

    func testHorizontalEyePairRemainsHorizontalAfterPreviewMapping() {
        let mapper = CameraCoordinateMapper(orientation: .landscapeRight)
        let left = mapper.displayPoint(
            NormalizedPoint(x: 0.35, y: 0.5),
            imageSize: CGSize(width: 640, height: 480),
            containerSize: CGSize(width: 1_000, height: 500)
        )
        let right = mapper.displayPoint(
            NormalizedPoint(x: 0.65, y: 0.5),
            imageSize: CGSize(width: 640, height: 480),
            containerSize: CGSize(width: 1_000, height: 500)
        )

        XCTAssertGreaterThan(right.x, left.x)
        XCTAssertEqual(right.y, left.y, accuracy: 0.1)
    }

    func testBothLandscapeOrientationsProduceFiniteOverlayCoordinates() {
        for orientation in [CameraLandscapeOrientation.landscapeLeft, .landscapeRight] {
            let mapper = CameraCoordinateMapper(orientation: orientation)
            let point = mapper.displayPoint(
                NormalizedPoint(x: 0.4, y: 0.6),
                imageSize: CGSize(width: 640, height: 480),
                containerSize: CGSize(width: 800, height: 500)
            )
            XCTAssertTrue(point.x.isFinite)
            XCTAssertTrue(point.y.isFinite)
        }
    }

    func testCalibrationInstructionsUseHumanReadableDirectionNames() {
        let expected: [CalibrationTarget: String] = [
            .center: "Look at the center.",
            .left: "Look left.",
            .right: "Look right.",
            .up: "Look up.",
            .down: "Look down.",
            .upperLeft: "Look upper left.",
            .upperRight: "Look upper right.",
            .lowerLeft: "Look lower left.",
            .lowerRight: "Look lower right."
        ]

        for target in CalibrationTarget.allCases {
            XCTAssertEqual(target.instruction, expected[target])
            XCTAssertFalse(target.instruction.contains("(displayName)"))
        }
    }

    func testFaceGuideIsSeventyPercentWideInBothLandscapeOrientations() {
        for orientation in [CameraLandscapeOrientation.landscapeLeft, .landscapeRight] {
            let mapper = CameraCoordinateMapper(orientation: orientation)
            let guide = mapper.displayOval(
                CameraObservationBuilder.defaultFaceGuideOval,
                imageSize: CGSize(width: 640, height: 480),
                containerSize: CGSize(width: 568, height: 320)
            )

            XCTAssertEqual(guide.width / guide.height, 0.70, accuracy: 0.01)
            XCTAssertGreaterThan(guide.height, 0)
        }
    }

}

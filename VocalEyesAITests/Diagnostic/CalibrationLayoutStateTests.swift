import SwiftUI
import XCTest
@testable import VocalEyesAI

@MainActor
final class CalibrationLayoutStateTests: XCTestCase {
    func testConfirmingRestingPositionRevealsGOAndGOStartsCapture() async {
        let observationService = ImmediateObservationService()
        let viewModel = CalibrationViewModel(
            observationService: observationService,
            announcer: SilentSpeechAnnouncer()
        )

        viewModel.startPositioning()
        await Task.yield()
        await Task.yield()

        XCTAssertTrue(viewModel.canConfirmPosition)
        XCTAssertEqual(viewModel.phase, .positioning)

        viewModel.confirmRestingPosition()

        XCTAssertEqual(viewModel.phase, .ready)
        XCTAssertEqual(viewModel.primaryButtonTitle, "GO")
        XCTAssertEqual(viewModel.currentTarget, .center)

        viewModel.primaryAction()

        XCTAssertEqual(viewModel.phase, .countingDown)
    }

    func testSmallLandscapeLayoutKeepsAllTargetsAndActionVisible() {
        let sizes = [
            CGSize(width: 568, height: 320),
            CGSize(width: 667, height: 375)
        ]

        for size in sizes {
            let layout = CalibrationLandscapeLayout.make(
                size: size,
                safeAreaInsets: EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)
            )

            XCTAssertEqual(layout.targetPositions.count, 9)
            XCTAssertEqual(layout.targetPositions[.center]?.x, size.width / 2)
            XCTAssertEqual(layout.targetPositions[.center]?.y, size.height / 2)
            XCTAssertTrue(layout.faceOval.minX >= 0)
            XCTAssertTrue(layout.faceOval.maxX <= size.width)
            XCTAssertTrue(layout.faceOval.minY >= 0)
            XCTAssertTrue(layout.faceOval.maxY <= size.height)
            XCTAssertTrue(layout.actionFrame.minX >= 0)
            XCTAssertTrue(layout.actionFrame.maxX <= size.width)
            XCTAssertTrue(layout.actionFrame.minY >= 0)
            XCTAssertTrue(layout.actionFrame.maxY <= size.height)

            for (target, position) in layout.targetPositions {
                let glyphFrame = CGRect(
                    x: position.x - 12,
                    y: position.y - 12,
                    width: 24,
                    height: 24
                )
                XCTAssertTrue(glyphFrame.minX >= 0, target.rawValue)
                XCTAssertTrue(glyphFrame.maxX <= size.width, target.rawValue)
                XCTAssertTrue(glyphFrame.minY >= 0, target.rawValue)
                XCTAssertTrue(glyphFrame.maxY <= size.height, target.rawValue)
                XCTAssertFalse(glyphFrame.intersects(layout.actionFrame), target.rawValue)
            }

            if let upY = layout.targetPositions[.up]?.y {
                XCTAssertLessThan(upY + 12, layout.faceOval.minY)
            } else {
                XCTFail("Missing up target")
            }
            XCTAssertGreaterThan(
                (layout.targetPositions[.down]?.y ?? 0) - 12,
                layout.faceOval.maxY
            )
        }
    }
}

private final class ImmediateObservationService: CameraObservationStreaming {
    func startObservationStream() async throws -> AsyncStream<CameraPreviewFrame> {
        AsyncStream { continuation in
            continuation.yield(
                CameraObservationBuilder.makeFrame(
                    faceBounds: NormalizedRect(x: 0.35, y: 0.28, width: 0.3, height: 0.42),
                    leftEye: NormalizedPoint(x: 0.43, y: 0.48),
                    rightEye: NormalizedPoint(x: 0.57, y: 0.48),
                    leftPupil: NormalizedPoint(x: 0.44, y: 0.48),
                    rightPupil: NormalizedPoint(x: 0.56, y: 0.48),
                    fullImageMeasurement: DiagnosticMeasurement(x: 0, y: 0),
                    eyeRelativeMeasurement: DiagnosticMeasurement(x: 0, y: 0)
                )
            )
        }
    }

    func stopObservationStream() {}
    func setRestingFaceReference(_ point: NormalizedPoint?) {}
}

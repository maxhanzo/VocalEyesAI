import XCTest
@testable import VocalEyesAI

@MainActor
final class GazeTouchCheckpointATests: XCTestCase {
    func testFeature002TestTargetIsDiscoverable() {
        XCTAssertTrue(true)
    }

    private func profile() -> CalibrationProfile {
        let points: [CalibrationTarget: (Double, Double)] = [
            .center: (0, 0), .left: (-1, 0), .right: (1, 0), .up: (0, -1), .down: (0, 1),
            .upperLeft: (-1, -1), .upperRight: (1, -1), .lowerLeft: (-1, 1), .lowerRight: (1, 1)
        ]
        return CalibrationProfile(
            createdAt: Date(),
            captures: CalibrationTarget.allCases.map { target in
                let point = points[target]!
                return CalibrationCapture(target: target, validSampleCount: 30, meanX: point.0, meanY: point.1, dispersion: 0.01)
            },
            previewRadius: 1
        )
    }

    private func makeCoordinator() -> (HandsFreeInputCoordinator, VocalEyesViewModel) {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let store = UserDefaultsCalibrationProfileStore(defaults: defaults)
        try! store.save(profile())
        let viewModel = VocalEyesViewModel(speaker: SilentSpeechAnnouncer())
        let coordinator = HandsFreeInputCoordinator(viewModel: viewModel, gazeService: MockGazeInputService(), profileStore: store)
        return (coordinator, viewModel)
    }

    private func send(_ coordinator: HandsFreeInputCoordinator, _ target: CalibrationTarget, startingAt sequence: Int) {
        let point = profile().captures.first { $0.target == target }!
        for offset in 0..<CalibrationRollingStability.windowSamples {
            coordinator.receive(HandsFreeInputFixtures.usable(
                measurement: DiagnosticMeasurement(x: point.meanX, y: point.meanY),
                sequence: sequence + offset,
                timestamp: Date(timeIntervalSince1970: TimeInterval(sequence + offset))
            ))
        }
    }

    func testGazeTouchSpellsGA() {
        let (coordinator, viewModel) = makeCoordinator()

        send(coordinator, .up, startingAt: 1)
        XCTAssertEqual(viewModel.selection, .choosingBlock(.upperMiddle))
        coordinator.confirm()
        send(coordinator, .right, startingAt: 9)
        XCTAssertEqual(viewModel.selection, .choosingLetter(.upperMiddle, "G"))
        coordinator.confirm()
        XCTAssertEqual(viewModel.composedText, "G")

        send(coordinator, .upperLeft, startingAt: 17)
        coordinator.confirm()
        send(coordinator, .left, startingAt: 25)
        XCTAssertEqual(viewModel.selection, .choosingLetter(.upperLeft, "A"))
        coordinator.confirm()
        XCTAssertEqual(viewModel.composedText, "GA")
        XCTAssertEqual(viewModel.selection, .choosingBlock(nil))
    }

    func testFreshPostConfirmationUpSelectsFWhileContinuingToLookUp() {
        let (coordinator, viewModel) = makeCoordinator()

        send(coordinator, .up, startingAt: 1)
        coordinator.confirm()
        XCTAssertEqual(viewModel.selection, .choosingLetter(.upperMiddle, nil))

        // Samples from the prior phase cannot select the letter.
        for sequence in 1...8 {
            coordinator.receive(HandsFreeInputFixtures.usable(measurement: DiagnosticMeasurement(x: 0, y: -1), sequence: sequence))
        }
        XCTAssertEqual(viewModel.selection, .choosingLetter(.upperMiddle, nil))

        send(coordinator, .up, startingAt: 9)
        XCTAssertEqual(viewModel.selection, .choosingLetter(.upperMiddle, "F"))
        coordinator.confirm()
        XCTAssertEqual(viewModel.composedText, "F")
    }

    func testCaregiverDiagnosticRetainsLastHoldWithoutChangingProfile() {
        let (coordinator, _) = makeCoordinator()
        coordinator.startDiagnosticHold(label: "G")
        send(coordinator, .right, startingAt: 1)
        coordinator.finishDiagnosticHold()

        XCTAssertEqual(coordinator.diagnosticSnapshot?.label, "G")
        XCTAssertEqual(coordinator.diagnosticSnapshot?.measurementCount, 8)
        XCTAssertEqual(coordinator.diagnosticSnapshot?.rollingResult, .right)
        guard let snapshot = coordinator.diagnosticSnapshot else {
            return XCTFail("Diagnostic snapshot was not retained")
        }
        guard let rightDistance = snapshot.distanceToRight,
              let leftDistance = snapshot.distanceToLeft else {
            return XCTFail("Reference distances were not retained")
        }
        XCTAssertEqual(snapshot.finalEightWinnerCounts.first { $0.target == .right }?.count, 8)
        XCTAssertEqual(rightDistance, 0, accuracy: 0.0001)
        XCTAssertEqual(leftDistance, 2, accuracy: 0.0001)
        XCTAssertEqual(snapshot.displacementFromCenterX, 1, accuracy: 0.0001)
        XCTAssertEqual(snapshot.displacementFromCenterY, 0, accuracy: 0.0001)
    }
}

private struct MockGazeInputService: GazeInputStreaming {
    func startGazeStream() async throws -> AsyncStream<GazeInput> { AsyncStream { _ in } }
    func stopGazeStream() {}
}

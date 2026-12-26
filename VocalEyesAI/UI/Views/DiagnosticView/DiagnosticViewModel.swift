import Foundation
import Observation

struct DiagnosticVerificationReport: Identifiable, Sendable {
    let id = UUID()
    let step: Int
    let expected: CalibrationTarget
    let framesReceived: Int
    let measurementsExcludedForMovement: Int
    let fullImageRecognized: CalibrationTarget?
    let fullImageStableResult: CalibrationTarget?
    let fullImageClassificationCounts: [CalibrationTarget: Int]
    let fullImageUsableMeasurements: Int
    let fullImageUnavailableCount: Int
    let fullImageMean: DiagnosticMeasurement?
    let fullImageNearestDirections: [CalibrationTarget]
    let eyeRelativeRecognized: CalibrationTarget?
    let eyeRelativeStableResult: CalibrationTarget?
    let eyeRelativeClassificationCounts: [CalibrationTarget: Int]
    let eyeRelativeUsableMeasurements: Int
    let eyeRelativeUnavailableCount: Int
    let eyeRelativeMean: DiagnosticMeasurement?
    let eyeRelativeNearestDirections: [CalibrationTarget]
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
    private var streamTask: Task<Void, Never>?
    private var captureTask: Task<Void, Never>?
    private var captureResults: [CalibrationTarget: DiagnosticWindowResult] = [:]
    private let verificationOrder: [CalibrationTarget] = [
        .upperRight, .left, .lowerLeft, .center, .up,
        .lowerRight, .right, .upperLeft, .down
    ]

    private(set) var phase: Phase = .ready
    private(set) var targetIndex = 0
    private(set) var verificationIndex = 0
    private(set) var statusMessage = "Diagnostic is ready."
    private(set) var latestFrame: DiagnosticFrame?
    private(set) var reports: [DiagnosticVerificationReport] = []
    private(set) var mismatchRecords: [String] = []

    init(
        service: any DiagnosticMeasuring,
        announcer: any SpeechAnnouncing
    ) {
        self.service = service
        self.announcer = announcer
    }

    var target: CalibrationTarget {
        CalibrationTarget.allCases[targetIndex]
    }

    var prompt: CalibrationTarget {
        verificationOrder[verificationIndex]
    }

    var progressText: String {
        if phase == .readyForVerification || phase == .verifying || phase == .complete {
            return "Verification \(min(verificationIndex + 1, verificationOrder.count)) of \(verificationOrder.count)"
        }
        return "Capture \(targetIndex + 1) of \(CalibrationTarget.allCases.count)"
    }

    var canCapture: Bool { phase == .ready }
    var canVerify: Bool { phase == .readyForVerification }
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

    func start() {
        guard streamTask == nil else { return }

        streamTask = Task { [weak self] in
            guard let self else { return }

            do {
                let stream = try await service.startStream()
                for await frame in stream {
                    guard !Task.isCancelled else { break }
                    latestFrame = frame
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
                captureResults[target] = result

                if captureResults.count == CalibrationTarget.allCases.count {
                    phase = .readyForVerification
                    verificationIndex = 0
                    statusMessage = "All labeled captures collected. Start fresh verification."
                } else {
                    targetIndex += 1
                    phase = .ready
                    statusMessage = "Capture saved. \(CalibrationTarget.allCases[targetIndex].instruction)"
                    announcer.announce(CalibrationTarget.allCases[targetIndex].instruction)
                }
            } catch {
                phase = .ready
                statusMessage = error.localizedDescription
                service.stop()
            }
        }
    }

    func beginVerification() {
        guard canVerify else { return }
        reports = []
        mismatchRecords = []
        verificationIndex = 0
        phase = .verifying
        runVerificationStep()
    }

    private func runVerificationStep() {
        let expected = prompt
        statusMessage = "Requested \(expected.rawValue). Recognition is live and independent."

        captureTask = Task { [weak self] in
            guard let self else { return }

            do {
                try await service.beginWindow(target: expected)
                await announcer.announceAndWait(expected.instruction)
                try await Task.sleep(nanoseconds: 1_500_000_000)
                let result = try await service.finishWindow()
                let report = makeReport(result: result, expected: expected)
                reports.append(report)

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

                if verificationIndex == verificationOrder.count - 1 {
                    phase = .complete
                    statusMessage = "Fresh verification complete. Review accuracy and prompt mismatches separately."
                } else {
                    verificationIndex += 1
                    statusMessage = "Verification result recorded. Tap Verify Next Prompt."
                    phase = .readyForVerification
                }
            } catch {
                phase = .readyForVerification
                statusMessage = error.localizedDescription
            }
        }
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
            framesReceived: result.framesReceived,
            measurementsExcludedForMovement: result.movementExcludedCount,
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
            )
        )
    }

    private func nearestTarget(
        for samples: [DiagnosticMeasurement],
        strategy: DiagnosticMeasurementStrategy
    ) -> CalibrationTarget? {
        guard !samples.isEmpty else { return nil }
        let sampleMean = DiagnosticMeasurement(
            x: samples.map(\.x).reduce(0, +) / Double(samples.count),
            y: samples.map(\.y).reduce(0, +) / Double(samples.count)
        )

        return captureResults.min { lhs, rhs in
            distance(from: sampleMean, to: mean(of: lhs.value, strategy: strategy))
                < distance(from: sampleMean, to: mean(of: rhs.value, strategy: strategy))
        }?.key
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
        var previous: CalibrationTarget?
        var consecutive = 0
        for sample in samples {
            guard let target = nearestTarget(for: [sample], strategy: strategy) else {
                previous = nil
                consecutive = 0
                continue
            }
            if previous == target {
                consecutive += 1
            } else {
                previous = target
                consecutive = 1
            }
            if consecutive >= 3 {
                return target
            }
        }
        return nil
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

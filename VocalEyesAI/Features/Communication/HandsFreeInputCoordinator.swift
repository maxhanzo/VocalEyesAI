import Foundation
import Combine

struct HandsFreeDiagnosticDirection: Identifiable, Sendable, Equatable {
    let target: CalibrationTarget
    let distance: Double

    var id: CalibrationTarget { target }
}

struct HandsFreeDiagnosticWinnerCount: Identifiable, Sendable, Equatable {
    let target: CalibrationTarget
    let count: Int

    var id: CalibrationTarget { target }
}

struct HandsFreeDiagnosticSample: Identifiable, Sendable, Equatable {
    let sampleSequence: Int
    let x: Double
    let y: Double
    let distanceToCenter: Double?
    let distanceToRight: Double?
    let nearestDirection: CalibrationTarget?
    let provisionalWinner: CalibrationTarget?
    let decisionRule: String

    var id: Int { sampleSequence }
}

struct HandsFreeDiagnosticSnapshot: Sendable, Equatable {
    let label: String
    let measurementCount: Int
    let displacementFromCenterX: Double
    let displacementFromCenterY: Double
    let finalEightWinnerCounts: [HandsFreeDiagnosticWinnerCount]
    let finalEightSamples: [HandsFreeDiagnosticSample]
    let distanceToLeft: Double?
    let distanceToRight: Double?
    let rollingResult: CalibrationTarget?
    let deliveredDirection: EyeMovement?
    let boardPhase: String
    let lockedBlock: String?
    let freezeReason: String
}

@MainActor
final class HandsFreeInputCoordinator: ObservableObject {
    private let viewModel: VocalEyesViewModel
    private let gazeService: any GazeInputStreaming
    private let profileStore: any CalibrationProfileStoring
    private var streamTask: Task<Void, Never>?
    private var winners: [CalibrationTarget] = []
    private var latestSampleSequence = 0
    private var phase = SelectionPhase(token: UUID(), boundarySequence: 0)
    private var diagnosticMeasurements: [DiagnosticMeasurement] = []
    private var diagnosticWinners: [CalibrationTarget] = []
    private var diagnosticSamples: [HandsFreeDiagnosticSample] = []
    private var diagnosticDeliveredDirection: EyeMovement?
    private var diagnosticHoldLabel = "Unlabeled"

    @Published private(set) var isDiagnosticHoldActive = false
    @Published private(set) var diagnosticSnapshot: HandsFreeDiagnosticSnapshot?

    init(
        viewModel: VocalEyesViewModel,
        gazeService: any GazeInputStreaming,
        profileStore: any CalibrationProfileStoring
    ) {
        self.viewModel = viewModel
        self.gazeService = gazeService
        self.profileStore = profileStore
    }

    func start() {
        guard streamTask == nil,
              let profile = profileStore.load(),
              profile.isCompatibleWithCurrentRecognizer else { return }

        streamTask = Task { [weak self] in
            guard let self else { return }
            do {
                let stream = try await gazeService.startGazeStream()
                for await input in stream {
                    guard !Task.isCancelled else { break }
                    self.receive(input)
                }
            } catch {
                // Unavailable camera input is intentionally non-committing.
            }
            self.streamTask = nil
        }
    }

    func stop() {
        streamTask?.cancel()
        streamTask = nil
        gazeService.stopGazeStream()
        resetWindow()
    }

    func receive(_ input: GazeInput) {
        latestSampleSequence = max(latestSampleSequence, input.sampleSequence)
        guard input.sampleSequence >= phase.boundarySequence,
              input.availability == .usable,
              let measurement = input.measurement,
              let profile = profileStore.load(),
              profile.isCompatibleWithCurrentRecognizer else { return }

        let recognizer = CalibrationCandidateRecognizer(captures: profile.captures)
        if isDiagnosticHoldActive {
            diagnosticMeasurements.append(measurement)
            let ranked = recognizer.rankedCandidates(measurement)
            let nearest = ranked.first?.target
            let provisional = recognizer.classifyCandidate(measurement)
            let rule: String
            if provisional == nearest, provisional != nil {
                rule = "nearest calibrated reference"
            } else if provisional == nil, nearest != nil {
                rule = "ambiguous: runner-up gap below 0.05; no provisional winner"
            } else {
                rule = "no usable calibrated candidate"
            }
            diagnosticSamples.append(HandsFreeDiagnosticSample(
                sampleSequence: input.sampleSequence,
                x: measurement.x,
                y: measurement.y,
                distanceToCenter: profile.distance(from: measurement, to: .center),
                distanceToRight: profile.distance(from: measurement, to: .right),
                nearestDirection: nearest,
                provisionalWinner: provisional,
                decisionRule: rule
            ))
        }

        guard let target = recognizer.classifyCandidate(measurement) else {
            return
        }

        winners.append(target)
        winners = Array(winners.suffix(CalibrationRollingStability.windowSamples))
        if isDiagnosticHoldActive {
            diagnosticWinners.append(target)
            diagnosticWinners = Array(diagnosticWinners.suffix(CalibrationRollingStability.windowSamples))
        }
        guard let stable = CalibrationRollingStability.latestResult(from: winners) else { return }
        let delivered = eyeMovement(for: stable)
        viewModel.look(delivered)
        if isDiagnosticHoldActive {
            diagnosticDeliveredDirection = delivered
            if diagnosticSamples.count >= CalibrationRollingStability.windowSamples {
                finishDiagnosticHold(reason: "automatic freeze after stable 6-of-8")
            }
        }
    }

    func confirm() {
        let before = viewModel.selection
        viewModel.confirm()
        guard before != viewModel.selection else { return }
        resetWindow()
    }

    func startDiagnosticHold(label: String) {
        // A labeled comparison starts a fresh production stability window so the
        // frozen eight samples cannot inherit winners from the prior gaze.
        resetWindow()
        diagnosticMeasurements.removeAll()
        diagnosticWinners.removeAll()
        diagnosticSamples.removeAll()
        diagnosticDeliveredDirection = nil
        diagnosticHoldLabel = label
        isDiagnosticHoldActive = true
    }

    func finishDiagnosticHold() {
        finishDiagnosticHold(reason: "caregiver ended hold")
    }

    private func finishDiagnosticHold(reason: String) {
        guard isDiagnosticHoldActive else { return }
        isDiagnosticHoldActive = false
        guard let profile = profileStore.load(),
              profile.isCompatibleWithCurrentRecognizer,
              let mean = diagnosticMeasurements.average else {
            diagnosticSnapshot = nil
            return
        }

        let center = profile.captures
            .filter { $0.target == .center }
            .average
        let centerX = center?.meanX ?? 0
        let centerY = center?.meanY ?? 0
        let finalEight = diagnosticWinners.suffix(CalibrationRollingStability.windowSamples)
        let winnerCounts = CalibrationTarget.allCases.compactMap { target -> HandsFreeDiagnosticWinnerCount? in
            let count = finalEight.filter { $0 == target }.count
            return count == 0 ? nil : HandsFreeDiagnosticWinnerCount(target: target, count: count)
        }
        let selection = viewModel.selection
        diagnosticSnapshot = HandsFreeDiagnosticSnapshot(
            label: diagnosticHoldLabel,
            measurementCount: diagnosticMeasurements.count,
            displacementFromCenterX: mean.x - centerX,
            displacementFromCenterY: mean.y - centerY,
            finalEightWinnerCounts: winnerCounts,
            finalEightSamples: Array(diagnosticSamples.suffix(CalibrationRollingStability.windowSamples)),
            distanceToLeft: profile.distance(from: mean, to: .left),
            distanceToRight: profile.distance(from: mean, to: .right),
            rollingResult: CalibrationRollingStability.latestResult(from: diagnosticWinners),
            deliveredDirection: diagnosticDeliveredDirection,
            boardPhase: boardPhase(for: selection),
            lockedBlock: lockedBlock(for: selection),
            freezeReason: reason
        )
    }

    private func resetWindow() {
        winners.removeAll()
        phase = SelectionPhase(token: UUID(), boundarySequence: latestSampleSequence + 1)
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
}

private extension Array where Element == DiagnosticMeasurement {
    var average: DiagnosticMeasurement? {
        guard !isEmpty else { return nil }
        return DiagnosticMeasurement(
            x: map(\.x).reduce(0, +) / Double(count),
            y: map(\.y).reduce(0, +) / Double(count)
        )
    }
}

private extension Array where Element == CalibrationCapture {
    var average: CalibrationCapture? {
        guard !isEmpty else { return nil }
        return CalibrationCapture(
            target: first!.target,
            validSampleCount: map(\.validSampleCount).reduce(0, +),
            meanX: map(\.meanX).reduce(0, +) / Double(count),
            meanY: map(\.meanY).reduce(0, +) / Double(count),
            dispersion: map(\.dispersion).reduce(0, +) / Double(count)
        )
    }
}

private extension CalibrationProfile {
    func distance(from measurement: DiagnosticMeasurement, to target: CalibrationTarget) -> Double? {
        guard let reference = captures.filter({ $0.target == target }).average else { return nil }
        let dx = measurement.x - reference.meanX
        let dy = measurement.y - reference.meanY
        return (dx * dx + dy * dy).squareRoot()
    }
}

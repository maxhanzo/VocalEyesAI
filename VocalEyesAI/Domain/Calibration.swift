import Foundation

enum CalibrationTarget: String, CaseIterable, Codable, Identifiable, Sendable {
    case center
    case left
    case right
    case up
    case down
    case upperLeft
    case upperRight
    case lowerLeft
    case lowerRight

    var id: String { rawValue }

    static let screenLayout: [CalibrationTarget] = [
        .upperLeft, .up, .upperRight,
        .left, .center, .right,
        .lowerLeft, .down, .lowerRight
    ]

    var displayName: String {
        switch self {
        case .center: "center"
        case .left: "left"
        case .right: "right"
        case .up: "up"
        case .down: "down"
        case .upperLeft: "upper left"
        case .upperRight: "upper right"
        case .lowerLeft: "lower left"
        case .lowerRight: "lower right"
        }
    }

    var instruction: String {
        switch self {
        case .center:
            "Look at the center."
        default:
            "Look " + displayName + "."
        }
    }

    var symbolName: String {
        switch self {
        case .center: "plus"
        case .left: "arrow.left"
        case .right: "arrow.right"
        case .up: "arrow.up"
        case .down: "arrow.down"
        case .upperLeft: "arrow.up.left"
        case .upperRight: "arrow.up.right"
        case .lowerLeft: "arrow.down.left"
        case .lowerRight: "arrow.down.right"
        }
    }
}

struct CalibrationPlan: Sendable {
    let steps: [CalibrationTarget]

    static let standard = CalibrationPlan(steps: [
        .center,
        .left, .left,
        .right, .right,
        .up, .up,
        .down, .down,
        .upperLeft, .upperLeft,
        .upperRight, .upperRight,
        .lowerLeft, .lowerLeft,
        .lowerRight, .lowerRight
    ])

    static let testing = CalibrationPlan(steps: [
        .center,
        .up, .up,
        .down, .down,
        .left, .left,
        .right, .right
    ])
}

struct CalibrationCapture: Codable, Sendable {
    let target: CalibrationTarget
    let validSampleCount: Int
    let meanX: Double
    let meanY: Double
    let dispersion: Double
}

struct CalibrationProfile: Codable, Sendable {
    let createdAt: Date
    let captures: [CalibrationCapture]
    let previewRadius: Double
}

struct CalibrationVerificationResult: Equatable, Sendable {
    let requested: CalibrationTarget
    let detected: CalibrationTarget?

    var matches: Bool { detected == requested }
}

struct CalibrationCandidateScore: Equatable, Sendable {
    let target: CalibrationTarget
    let distance: Double
}

struct CalibrationCandidateRecognizer: Sendable {
    let captures: [CalibrationCapture]

    func rankedCandidates(_ measurement: DiagnosticMeasurement) -> [CalibrationCandidateScore] {
        captures
            .map { capture in
                CalibrationCandidateScore(
                    target: capture.target,
                    distance: sqrt(squaredDistance(measurement, capture))
                )
            }
            .sorted { $0.distance < $1.distance }
    }

    func classify(_ measurement: DiagnosticMeasurement) -> CalibrationTarget? {
        rankedCandidates(measurement).first?.target
    }

    func classifyCandidate(
        _ measurement: DiagnosticMeasurement,
        ambiguityDistance: Double = 0.05
    ) -> CalibrationTarget? {
        let ranked = rankedCandidates(measurement)
        guard let winner = ranked.first else { return nil }
        guard let runnerUp = ranked.dropFirst().first else { return winner.target }
        return runnerUp.distance - winner.distance < ambiguityDistance ? nil : winner.target
    }

    func evaluate(requested: CalibrationTarget, measurement: DiagnosticMeasurement?) -> CalibrationVerificationResult {
        CalibrationVerificationResult(requested: requested, detected: measurement.flatMap(classify))
    }

    private func squaredDistance(_ measurement: DiagnosticMeasurement, _ capture: CalibrationCapture) -> Double {
        let dx = measurement.x - capture.meanX
        let dy = measurement.y - capture.meanY
        return dx * dx + dy * dy
    }
}

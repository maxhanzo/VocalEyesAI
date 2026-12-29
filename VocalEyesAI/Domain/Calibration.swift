import Foundation

enum CalibrationMeasurementStrategy: String, Codable, Sendable {
    case fullImagePupilMidpoint = "Full-image pupil midpoint"
    case eyeRelativePupilPosition = "Eye-relative pupil position"
}

enum CalibrationCoordinateConvention {
    static let eyeRelativeV1 = "eye-relative eye-corner axis; x follows the user-relative horizontal axis and y follows the local Vision vertical axis; preview mirroring is not applied"
    static let legacyFullImage = "legacy full-image pupil midpoint"
}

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
    let measurementStrategy: CalibrationMeasurementStrategy
    let coordinateConvention: String

    init(
        createdAt: Date,
        captures: [CalibrationCapture],
        previewRadius: Double,
        measurementStrategy: CalibrationMeasurementStrategy = .eyeRelativePupilPosition,
        coordinateConvention: String = CalibrationCoordinateConvention.eyeRelativeV1
    ) {
        self.createdAt = createdAt
        self.captures = captures
        self.previewRadius = previewRadius
        self.measurementStrategy = measurementStrategy
        self.coordinateConvention = coordinateConvention
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        captures = try container.decode([CalibrationCapture].self, forKey: .captures)
        previewRadius = try container.decode(Double.self, forKey: .previewRadius)
        measurementStrategy = try container.decodeIfPresent(CalibrationMeasurementStrategy.self, forKey: .measurementStrategy) ?? .fullImagePupilMidpoint
        coordinateConvention = try container.decodeIfPresent(String.self, forKey: .coordinateConvention) ?? CalibrationCoordinateConvention.legacyFullImage
    }

    var isCompatibleWithCurrentRecognizer: Bool {
        measurementStrategy == .eyeRelativePupilPosition && coordinateConvention == CalibrationCoordinateConvention.eyeRelativeV1
    }
}

extension CalibrationProfile {
    private enum CodingKeys: String, CodingKey {
        case createdAt, captures, previewRadius, measurementStrategy, coordinateConvention
    }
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

struct CalibrationRollingStability {
    static let windowSamples = 8
    static let requiredSupport = 6

    static var intervalDescription: String {
        "last 8 usable samples (approximately 180–205 ms at the 39–45 fps observed in the device export)"
    }

    static var supportDescription: String {
        "at least 6 of the last 8 provisional winners (75% support)"
    }

    static func latestResult(
        from provisionalWinners: [CalibrationTarget],
        windowSize: Int = windowSamples,
        requiredSupport: Int = CalibrationRollingStability.requiredSupport
    ) -> CalibrationTarget? {
        guard provisionalWinners.count >= windowSize else { return nil }
        var latest: CalibrationTarget?
        for end in windowSize...provisionalWinners.count {
            let window = provisionalWinners[(end - windowSize)..<end]
            let counts = Dictionary(grouping: window, by: { $0 }).mapValues(\.count)
            guard let winner = counts.max(by: { $0.value < $1.value }),
                  winner.value >= requiredSupport,
                  window.last == winner.key else { continue }
            latest = winner.key
        }
        return latest
    }
}

typealias DiagnosticRollingStability = CalibrationRollingStability

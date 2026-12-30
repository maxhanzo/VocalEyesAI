import Foundation

enum GazeAvailability: Sendable, Equatable {
    case usable
    case unavailable
}

struct GazeInput: Sendable, Equatable {
    let direction: EyeMovement?
    let measurement: DiagnosticMeasurement?
    let availability: GazeAvailability
    let sampleSequence: Int
    let timestamp: Date

    init(
        direction: EyeMovement? = nil,
        measurement: DiagnosticMeasurement?,
        availability: GazeAvailability,
        sampleSequence: Int,
        timestamp: Date
    ) {
        self.direction = direction
        self.measurement = measurement
        self.availability = availability
        self.sampleSequence = sampleSequence
        self.timestamp = timestamp
    }
}

struct SelectionPhase: Sendable, Equatable {
    let token: UUID
    let boundarySequence: Int
}

struct StableGazeCandidate: Sendable, Equatable {
    let target: CalibrationTarget
    let sampleSequence: Int
    let phaseToken: UUID
}

struct ConfirmationRequest: Sendable, Equatable {
    enum Source: String, Sendable, Equatable {
        case touch
        case longBlink
    }

    let source: Source
    let phaseToken: UUID
    let direction: EyeMovement
    let timestamp: Date
}

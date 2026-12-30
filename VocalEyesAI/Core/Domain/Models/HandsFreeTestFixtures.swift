import Foundation

struct ControllableTimestampSource: Sendable {
    var now: Date

    init(now: Date = Date()) { self.now = now }
}

struct HandsFreeInputFixtures: Sendable {
    static func usable(
        measurement: DiagnosticMeasurement,
        sequence: Int,
        timestamp: Date = Date()
    ) -> GazeInput {
        GazeInput(measurement: measurement, availability: .usable, sampleSequence: sequence, timestamp: timestamp)
    }

    static func unavailable(sequence: Int, timestamp: Date = Date()) -> GazeInput {
        GazeInput(measurement: nil, availability: .unavailable, sampleSequence: sequence, timestamp: timestamp)
    }
}

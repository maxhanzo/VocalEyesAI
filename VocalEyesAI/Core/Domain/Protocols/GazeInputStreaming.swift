import Foundation

protocol GazeInputStreaming: Sendable {
    func startGazeStream() async throws -> AsyncStream<GazeInput>
    func stopGazeStream()
}

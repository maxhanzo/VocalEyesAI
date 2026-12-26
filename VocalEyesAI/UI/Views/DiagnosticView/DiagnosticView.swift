import AVFoundation
import SwiftUI

struct DiagnosticView: View {
    let viewModel: DiagnosticViewModel
    let previewProvider: any CameraPreviewProviding
    let onClose: () -> Void

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 8) {
                header
                cameraSection
                targetGrid
                liveResults
                controls
                mismatchList
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .frame(maxWidth: 1_100, maxHeight: geometry.size.height)
            .frame(maxWidth: .infinity)
        }
        .background(.background)
        .task { viewModel.start() }
        .onDisappear { viewModel.stop() }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Diagnostic").font(.title2.bold())
                Text(viewModel.statusMessage).font(.callout).lineLimit(2)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(viewModel.progressText).font(.callout).foregroundStyle(.secondary)
                Text(viewModel.captureSummary).font(.caption).foregroundStyle(.secondary)
                Button("Close Diagnostic", action: onClose).buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: 1_000)
    }

    private var cameraSection: some View {
        ZStack {
            CameraPreviewView(provider: previewProvider)
            if let frame = viewModel.latestFrame {
                CameraTrackingOverlay(frame: frame.observation)
            } else {
                Text("Awaiting camera observations.")
                    .foregroundStyle(.white)
                    .padding(8)
                    .background(.black.opacity(0.6), in: Capsule())
            }
        }
        .frame(maxWidth: 760)
        .frame(height: 180)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var targetGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            ForEach(CalibrationTarget.screenLayout) { target in
                Image(systemName: target.symbolName)
                    .font(.system(size: target == .center ? 28 : 23, weight: .semibold))
                    .foregroundStyle(target == currentTarget ? Color.accentColor : Color.secondary)
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .background(target == currentTarget ? Color.accentColor.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 10))
                    .accessibilityLabel(target.instruction)
            }
        }
        .frame(maxWidth: 620)
    }

    private var currentTarget: CalibrationTarget {
        viewModel.phase == .readyForVerification || viewModel.phase == .verifying || viewModel.phase == .complete
            ? viewModel.prompt : viewModel.target
    }

    private var liveResults: some View {
        VStack(spacing: 6) {
            Text("Requested direction: \(viewModel.requestedDirectionText)")
                .font(.callout.bold())
                .frame(maxWidth: 760, alignment: .leading)
            HStack(spacing: 12) {
                liveCard(
                    title: "Full-image live classification",
                    value: viewModel.fullImageClassificationText,
                    detail: "\(viewModel.fullImageDisplacementText). Nearest two: \(viewModel.fullImageNearestDirectionsText)."
                )
                liveCard(
                    title: "Eye-relative live classification",
                    value: viewModel.eyeRelativeClassificationText,
                    detail: "\(viewModel.eyeRelativeDisplacementText). Nearest two: \(viewModel.eyeRelativeNearestDirectionsText)."
                )
            }
            Text(viewModel.measurementAvailabilityText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 760, alignment: .leading)
            Text(viewModel.firstFailingStageText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 760, alignment: .leading)
        }
        .frame(maxWidth: 760)
    }

    private func liveCard(title: String, value: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption.bold())
            Text(value).font(.callout)
                .foregroundStyle(value == "unavailable" ? .orange : .primary)
            Text(detail).font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10))
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Button("Speak Target") { viewModel.announceCurrentTarget() }.buttonStyle(.bordered)
            if viewModel.phase == .readyForVerification {
                Button(viewModel.reports.isEmpty ? "Start Fresh Verification" : "Verify Next Prompt") {
                    viewModel.reports.isEmpty ? viewModel.beginVerification() : viewModel.verifyNextPrompt()
                }
                .buttonStyle(.borderedProminent)
            } else if viewModel.phase == .ready {
                Button("GO") { viewModel.beginCapture() }.buttonStyle(.borderedProminent)
            } else {
                Text("Camera window active").foregroundStyle(.secondary)
            }
        }
    }

    private func classificationSummary(_ counts: [CalibrationTarget: Int]) -> String {
        guard !counts.isEmpty else { return "none" }
        return counts
            .sorted { $0.key.rawValue < $1.key.rawValue }
            .map { "\($0.key.rawValue) \($0.value)" }
            .joined(separator: ", ")
    }

    private var mismatchList: some View {
        VStack(alignment: .leading, spacing: 3) {
            if !viewModel.mismatchRecords.isEmpty {
                Text("Prompt/input mismatch records").font(.caption.bold())
                ForEach(Array(viewModel.mismatchRecords.enumerated()), id: \.offset) { _, record in
                    Text(record).font(.caption).foregroundStyle(.orange)
                }
            }
            if let report = viewModel.reports.last {
                Text("Attempt aggregate — frames: \(report.framesReceived), movement excluded: \(report.measurementsExcludedForMovement), full-image usable: \(report.fullImageUsableMeasurements), eye-relative usable: \(report.eyeRelativeUsableMeasurements).")
                    .font(.caption)
                Text("Aggregate nearest result — requested \(report.expected.rawValue); full-image: \(report.fullImageRecognized?.rawValue ?? "unavailable"), eye-relative: \(report.eyeRelativeRecognized?.rawValue ?? "unavailable").")
                    .font(.caption)
                Text("Stable result — full-image: \(report.fullImageStableResult?.rawValue ?? "no stable result"), eye-relative: \(report.eyeRelativeStableResult?.rawValue ?? "no stable result").")
                    .font(.caption)
                Text("Usable classifications — full-image: \(classificationSummary(report.fullImageClassificationCounts)); eye-relative: \(classificationSummary(report.eyeRelativeClassificationCounts)).")
                    .font(.caption)
                Text("Full-image mean/displacement: \(format(report.fullImageMean)). Nearest two: \(report.fullImageNearestDirections.map(\.displayName).joined(separator: ", ").ifEmpty("none")). Stable: \(report.fullImageStableResult?.displayName ?? "none").")
                    .font(.caption)
                Text("Eye-relative mean/displacement: \(format(report.eyeRelativeMean)). Nearest two: \(report.eyeRelativeNearestDirections.map(\.displayName).joined(separator: ", ").ifEmpty("none")). Stable: \(report.eyeRelativeStableResult?.displayName ?? "none").")
                    .font(.caption)
                Text("Unavailable measurements — full-image: \(report.fullImageUnavailableCount), eye-relative: \(report.eyeRelativeUnavailableCount).")
                    .font(.caption)
            }
        }
        .frame(maxWidth: 900, alignment: .leading)
    }
}

private func format(_ measurement: DiagnosticMeasurement?) -> String {
    guard let measurement else { return "unavailable" }
    return String(format: "horizontal %+.2f, vertical %+.2f", measurement.x, measurement.y)
}

private extension String {
    func ifEmpty(_ fallback: String) -> String {
        isEmpty ? fallback : self
    }
}

#Preview {
    DiagnosticView(
        viewModel: DiagnosticViewModel(service: PreviewDiagnosticService(), announcer: SilentSpeechAnnouncer()),
        previewProvider: PreviewCameraProvider(),
        onClose: {}
    )
}

private final class PreviewCameraProvider: NSObject, CameraPreviewProviding {
    let previewLayer = AVCaptureVideoPreviewLayer(session: AVCaptureSession())
}

private struct PreviewDiagnosticService: DiagnosticMeasuring {
    func startStream() async throws -> AsyncStream<DiagnosticFrame> { AsyncStream { continuation in continuation.yield(DiagnosticFrame(timestamp: Date(), observation: .awaitingCalibration)) } }
    func stop() {}
    func beginWindow(target: CalibrationTarget) async throws {}
    func finishWindow() async throws -> DiagnosticWindowResult {
        DiagnosticWindowResult(
            target: .center,
            framesReceived: 1,
            movementExcludedCount: 0,
            fullImageSamples: [],
            fullImageUnavailableCount: 1,
            eyeRelativeSamples: [],
            eyeRelativeUnavailableCount: 1
        )
    }
}

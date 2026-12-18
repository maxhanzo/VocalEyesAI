import SwiftUI

struct DiagnosticView: View {
    let viewModel: DiagnosticViewModel
    let onClose: () -> Void

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 8) {
                header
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
        .task {
            viewModel.start()
        }
        .onDisappear {
            viewModel.stop()
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Diagnostic")
                    .font(.title2.bold())
                Text(viewModel.statusMessage)
                    .font(.callout)
                    .lineLimit(2)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(viewModel.progressText)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text(viewModel.captureSummary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Close Diagnostic", action: onClose)
                    .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: 1_000)
    }

    private var targetGrid: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3),
            spacing: 10
        ) {
            ForEach(CalibrationTarget.screenLayout) { target in
                Image(systemName: target.symbolName)
                    .font(.system(size: target == .center ? 28 : 23, weight: .semibold))
                    .foregroundStyle(target == currentTarget ? Color.accentColor : Color.secondary)
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .background(
                        target == currentTarget ? Color.accentColor.opacity(0.14) : .clear,
                        in: RoundedRectangle(cornerRadius: 10)
                    )
                    .accessibilityLabel(target.instruction)
            }
        }
        .frame(maxWidth: 620)
    }

    private var currentTarget: CalibrationTarget {
        viewModel.phase == .readyForVerification || viewModel.phase == .verifying || viewModel.phase == .complete
            ? viewModel.prompt
            : viewModel.target
    }

    private var liveResults: some View {
        HStack(spacing: 12) {
            liveCard(title: "Full-image pupil midpoint", value: viewModel.fullImageLiveText)
            liveCard(title: "Eye-relative pupil position", value: viewModel.eyeRelativeLiveText)
        }
        .frame(maxWidth: 760)
    }

    private func liveCard(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption.bold())
            Text(value)
                .font(.callout.monospacedDigit())
                .foregroundStyle(value == "unavailable" ? .orange : .primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10))
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Button("Speak Target") {
                viewModel.announceCurrentTarget()
            }
            .buttonStyle(.bordered)

            if viewModel.phase == .readyForVerification {
                Button(viewModel.reports.isEmpty ? "Start Fresh Verification" : "Verify Next Prompt") {
                    if viewModel.reports.isEmpty {
                        viewModel.beginVerification()
                    } else {
                        viewModel.verifyNextPrompt()
                    }
                }
                .buttonStyle(.borderedProminent)
            } else if viewModel.phase == .ready || viewModel.phase == .complete {
                Button(viewModel.phase == .complete ? "Restart Diagnostic" : "GO") {
                    if viewModel.phase == .complete {
                        onClose()
                    } else {
                        viewModel.beginCapture()
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.phase == .complete)
            } else {
                Text("Camera window active")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var mismatchList: some View {
        VStack(alignment: .leading, spacing: 3) {
            if !viewModel.mismatchRecords.isEmpty {
                Text("Prompt/input mismatch records")
                    .font(.caption.bold())
                ForEach(Array(viewModel.mismatchRecords.enumerated()), id: \.offset) { _, record in
                    Text(record)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }

            if let report = viewModel.reports.last {
                Text(
                    "Fresh result — requested \(report.expected.rawValue); "
                    + "full-image: \(report.fullImageRecognized?.rawValue ?? "unavailable"), "
                    + "eye-relative: \(report.eyeRelativeRecognized?.rawValue ?? "unavailable")"
                )
                .font(.caption)
            }
        }
        .frame(maxWidth: 900, alignment: .leading)
    }
}

#Preview {
    DiagnosticView(
        viewModel: DiagnosticViewModel(
            service: PreviewDiagnosticService(),
            announcer: SilentSpeechAnnouncer()
        ),
        onClose: {}
    )
}

private struct PreviewDiagnosticService: DiagnosticMeasuring {
    func startStream() async throws -> AsyncStream<DiagnosticFrame> {
        AsyncStream { continuation in
            continuation.yield(
                DiagnosticFrame(
                    timestamp: Date(),
                    fullImage: DiagnosticMeasurement(x: 0, y: 0),
                    eyeRelative: DiagnosticMeasurement(x: 0, y: 0)
                )
            )
        }
    }

    func stop() {}
    func beginWindow(target: CalibrationTarget) async throws {}
    func finishWindow() async throws -> DiagnosticWindowResult {
        DiagnosticWindowResult(
            target: .center,
            fullImageSamples: [DiagnosticMeasurement(x: 0, y: 0)],
            fullImageUnavailableCount: 0,
            eyeRelativeSamples: [DiagnosticMeasurement(x: 0, y: 0)],
            eyeRelativeUnavailableCount: 0
        )
    }
}

import AVFoundation
import SwiftUI
import UIKit

struct DiagnosticView: View {
    let viewModel: DiagnosticViewModel
    let previewProvider: any CameraPreviewProviding
    let onClose: () -> Void
    @State private var showPupilMarkers = true
    #if DEBUG
    @State private var exportItem: DiagnosticShareItem?
    @State private var exportError: String?
    #endif

    var body: some View {
        GeometryReader { geometry in
            let mapper = CameraCoordinateMapper(
                orientation: viewModel.latestFrame?.observation.orientation ?? .landscapeLeft,
                isMirrored: true
            )
            let faceOval = mapper.displayOval(
                CameraObservationBuilder.defaultFaceGuideOval,
                imageSize: CGSize(width: 640, height: 480),
                containerSize: geometry.size
            )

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
                DiagnosticTargetOverlay(viewModel: viewModel, faceOval: faceOval)

                VStack(spacing: 0) {
                    header
                    Spacer(minLength: 8)
                    liveResults
                    Spacer(minLength: 8)
                    controls
                }
                .padding(.top, geometry.safeAreaInsets.top + 8)
                .padding(.bottom, geometry.safeAreaInsets.bottom + 8)
                .padding(.horizontal, 16)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .ignoresSafeArea()
        .background(.black)
        .task { viewModel.start() }
        .onDisappear { viewModel.stop() }
        #if DEBUG
        .sheet(item: $exportItem) { item in
            DiagnosticShareSheet(items: [item.url])
        }
        .alert("Export Failed", isPresented: Binding(
            get: { exportError != nil },
            set: { if !$0 { exportError = nil } }
        )) {
            Button("OK", role: .cancel) { exportError = nil }
        } message: {
            Text(exportError ?? "Unable to export the Diagnostic session.")
        }
        #endif
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Diagnostic")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(.white)
                Text(viewModel.statusMessage)
                    .font(.caption)
                    .foregroundStyle(.white)
                    .lineLimit(2)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(viewModel.progressText).font(.caption).foregroundStyle(.white)
                Text(viewModel.captureSummary).font(.caption2).foregroundStyle(.white.opacity(0.8))
                Button("Close", action: onClose).buttonStyle(.bordered)
            }
        }
        .padding(10)
        .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 14))
        .frame(maxWidth: .infinity)
    }

    #if DEBUG
    private var eyeCropPanel: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Eye crops from current recognition frame").font(.caption.bold())
                Spacer()
                Toggle("Pupil markers", isOn: $showPupilMarkers)
                    .labelsHidden()
                    .accessibilityLabel("Show pupil markers on eye crops")
            }
            HStack(spacing: 10) {
                EyeCropView(title: "Left eye", crop: viewModel.latestAttemptLeftEyeCrop, showMarker: showPupilMarkers)
                EyeCropView(title: "Right eye", crop: viewModel.latestAttemptRightEyeCrop, showMarker: showPupilMarkers)
            }
        }
        .frame(maxWidth: 760)
    }
    #endif

    private var currentTarget: CalibrationTarget {
        viewModel.phase == .readyForVerification || viewModel.phase == .verifying || viewModel.phase == .complete
            ? viewModel.prompt : viewModel.target
    }

    private var liveResults: some View {
        VStack(spacing: 6) {
            Text("Requested: \(viewModel.requestedDirectionText)")
                .font(.callout.bold())
            Text("Hold steadily — rolling live gaze")
                .font(.caption.bold())
            Text("Full image: \(viewModel.fullImageRollingLiveText) · eye-relative: \(viewModel.eyeRelativeRollingLiveText)")
                .font(.caption)
            Text(viewModel.caregiverFacingDecisionText)
                .font(.caption2)
            Text(viewModel.measurementAvailabilityText)
                .font(.caption)
            Text(viewModel.firstFailingStageText).font(.caption)
            if !viewModel.repeatComparisonSummaries.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Repeat comparison — revision remains active")
                        .font(.caption.bold())
                    ForEach(viewModel.repeatComparisonSummaries, id: \.self) { summary in
                        Text(summary).font(.caption2)
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .multilineTextAlignment(.center)
        .padding(8)
        .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
        .frame(maxWidth: 620)
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Button("Speak") { viewModel.announceCurrentTarget() }.buttonStyle(.bordered)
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
            if viewModel.canRunRingLightExperiment {
                Button("Repeat L/C/R") {
                    viewModel.beginRepeatComparison()
                }
                .buttonStyle(.bordered)
                .accessibilityHint("Records fresh left, center, and right holds without recalibration")
                Button("Repeat Down / Lower Left") {
                    viewModel.beginDownLowerLeftComparison()
                }
                .buttonStyle(.bordered)
                .accessibilityHint("Records fresh down and lower-left holds without recalibration")
            }
            #if DEBUG
            Button("Export Diagnostic Session") {
                do {
                    exportItem = DiagnosticShareItem(url: try viewModel.exportSessionFile())
                } catch {
                    exportError = error.localizedDescription
                }
            }
            .buttonStyle(.bordered)
            .disabled(!viewModel.canExportSession)
            #endif
        }
        .padding(10)
        .background(.black.opacity(0.65), in: Capsule())
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private struct DiagnosticTargetOverlay: View {
        let viewModel: DiagnosticViewModel
        let faceOval: CGRect

        var body: some View {
            ZStack {
                ForEach(CalibrationTarget.screenLayout) { target in
                    Image(systemName: target.symbolName)
                        .font(.system(size: target == .center ? 34 : 26, weight: target == currentTarget ? .bold : .regular))
                        .foregroundStyle(target == currentTarget ? Color.yellow : Color.white.opacity(0.8))
                        .shadow(color: .black.opacity(0.8), radius: 2)
                        .position(position(for: target))
                        .accessibilityLabel(target.instruction)
                }
            }
            .allowsHitTesting(false)
        }

        private var currentTarget: CalibrationTarget {
            viewModel.phase == .readyForVerification || viewModel.phase == .verifying || viewModel.phase == .complete
                ? viewModel.prompt : viewModel.target
        }

        private func position(for target: CalibrationTarget) -> CGPoint {
            let horizontal = faceOval.width * 0.33
            let vertical = faceOval.height * 0.34
            return switch target {
            case .upperLeft: CGPoint(x: faceOval.midX - horizontal, y: faceOval.midY - vertical)
            case .up: CGPoint(x: faceOval.midX, y: faceOval.midY - vertical)
            case .upperRight: CGPoint(x: faceOval.midX + horizontal, y: faceOval.midY - vertical)
            case .left: CGPoint(x: faceOval.midX - horizontal, y: faceOval.midY)
            case .center: CGPoint(x: faceOval.midX, y: faceOval.midY)
            case .right: CGPoint(x: faceOval.midX + horizontal, y: faceOval.midY)
            case .lowerLeft: CGPoint(x: faceOval.midX - horizontal, y: faceOval.midY + vertical)
            case .down: CGPoint(x: faceOval.midX, y: faceOval.midY + vertical)
            case .lowerRight: CGPoint(x: faceOval.midX + horizontal, y: faceOval.midY + vertical)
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
            if !viewModel.reports.isEmpty {
                Text("Completed hold comparison").font(.caption.bold())
                ForEach(viewModel.reports) { report in
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Requested \(report.expected.displayName) · positioning: \(report.positioningStatus.rawValue)")
                            .font(.caption.weight(.semibold))
                        Text("Samples: full \(report.fullImageUsableMeasurements) usable, eye-relative \(report.eyeRelativeUsableMeasurements) usable / \(report.framesReceived) received · movement excluded: \(report.measurementsExcludedForMovement)")
                            .font(.caption2)
                        Text("Full-image — 9 directions: \(report.fullImageNineDirectionResult?.displayName ?? "inconclusive") · 5 directions: \(report.fullImageFiveDirectionResult?.displayName ?? "inconclusive")")
                            .font(.caption2)
                        Text("Eye-relative — 9 directions: \(report.eyeRelativeNineDirectionResult?.displayName ?? "inconclusive") · 5 directions: \(report.eyeRelativeFiveDirectionResult?.displayName ?? "inconclusive")")
                            .font(.caption2)
                        Text("Inconclusive reason — full-image: \(report.fullImageInconclusiveReason); eye-relative: \(report.eyeRelativeInconclusiveReason)")
                            .font(.caption2)
                    }
                    .padding(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
                }
            }
            if let report = viewModel.reports.last {
                Text("\(report.ringLightCondition.rawValue) — requested \(report.expected.displayName). Attempt aggregate — frames: \(report.framesReceived), movement excluded: \(report.measurementsExcludedForMovement), full-image usable: \(report.fullImageUsableMeasurements), eye-relative usable: \(report.eyeRelativeUsableMeasurements).")
                    .font(.caption)
                Text("Aggregate nearest result — requested \(report.expected.rawValue); full-image: \(report.fullImageRecognized?.rawValue ?? "unavailable"), eye-relative: \(report.eyeRelativeRecognized?.rawValue ?? "unavailable").")
                    .font(.caption)
                Text("Stable result — full-image: \(report.fullImageStableResult?.rawValue ?? "no stable result"), eye-relative: \(report.eyeRelativeStableResult?.rawValue ?? "no stable result").")
                    .font(.caption)
                Text("Full-image candidates: \(report.fullImageCandidateScores). Provisional winner: \(report.fullImageRecognized?.displayName ?? "none")")
                    .font(.caption)
                Text("Stability explanation — full-image: \(report.fullImageStabilityExplanation)")
                    .font(.caption)
                Text("Eye-relative candidates: \(report.eyeRelativeCandidateScores). Provisional winner: \(report.eyeRelativeRecognized?.displayName ?? "none")")
                    .font(.caption)
                Text("Stability explanation — eye-relative: \(report.eyeRelativeStabilityExplanation)")
                    .font(.caption)
                Text("Usable classifications — full-image: \(classificationSummary(report.fullImageClassificationCounts)); eye-relative: \(classificationSummary(report.eyeRelativeClassificationCounts)).")
                    .font(.caption)
                Text("Full-image mean/displacement: \(format(report.fullImageMean)). Nearest two: \(report.fullImageNearestDirections.map(\.displayName).joined(separator: ", ").ifEmpty("none")). Stable: \(report.fullImageStableResult?.displayName ?? "none").")
                    .font(.caption)
                Text("Eye-relative mean/displacement: \(format(report.eyeRelativeMean)). Nearest two: \(report.eyeRelativeNearestDirections.map(\.displayName).joined(separator: ", ").ifEmpty("none")). Stable: \(report.eyeRelativeStableResult?.displayName ?? "none").")
                    .font(.caption)
                Text("Unavailable measurements — full-image: \(report.fullImageUnavailableCount), eye-relative: \(report.eyeRelativeUnavailableCount).")
                    .font(.caption)
                Text("Eye-relative left/up reference comparison: \(report.eyeRelativeLeftUpComparison)")
                    .font(.caption)
            }
        }
        .frame(maxWidth: 900, alignment: .leading)
    }
}

#if DEBUG
private struct DiagnosticShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

private struct DiagnosticShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
#endif

#if DEBUG
private struct EyeCropView: View {
    let title: String
    let crop: DiagnosticEyeCrop?
    let showMarker: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption.bold())
            if let crop, let image = UIImage(data: crop.imageData) {
                GeometryReader { geometry in
                    let imageSize = CGSize(width: crop.width, height: crop.height)
                    let scale = min(geometry.size.width / imageSize.width, geometry.size.height / imageSize.height)
                    let renderedSize = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
                    let origin = CGPoint(
                        x: (geometry.size.width - renderedSize.width) / 2,
                        y: (geometry.size.height - renderedSize.height) / 2
                    )
                    ZStack {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                        if showMarker, let pupilX = crop.pupilX, let pupilY = crop.pupilY {
                            Circle()
                                .fill(.green)
                                .overlay(Circle().stroke(.white, lineWidth: 1))
                                .frame(width: 10, height: 10)
                                .position(
                                    x: origin.x + pupilX * renderedSize.width,
                                    y: origin.y + (1 - pupilY) * renderedSize.height
                                )
                        }
                    }
                }
                .frame(height: 96)
                Text("native \(crop.width) × \(crop.height) px — \(crop.pupilAvailable ? "highlight available" : "ambiguous")")
                    .font(.caption2)
                    .foregroundStyle(crop.pupilAvailable ? Color.secondary : Color.orange)
            } else {
                Text("unavailable")
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .frame(height: 96, alignment: .center)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(6)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
    }
}
#endif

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
    func startStream() async throws -> AsyncStream<DiagnosticFrame> { AsyncStream { continuation in continuation.yield(DiagnosticFrame(timestamp: Date(), observation: .awaitingCalibration, leftEyeCrop: nil, rightEyeCrop: nil)) } }
    func stop() {}
    func beginWindow(target: CalibrationTarget) async throws {}
    func finishWindow() async throws -> DiagnosticWindowResult {
        DiagnosticWindowResult(
            target: .center,
            framesReceived: 1,
            positioningStatus: .awaitingCalibration,
            movementExcludedCount: 0,
            fullImageSamples: [],
            fullImageUnavailableCount: 1,
            eyeRelativeSamples: [],
            eyeRelativeUnavailableCount: 1,
            leftEyeCrop: nil,
            rightEyeCrop: nil
        )
    }
}

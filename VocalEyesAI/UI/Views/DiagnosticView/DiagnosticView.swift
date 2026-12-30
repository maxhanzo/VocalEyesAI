import AVFoundation
import SwiftUI
import UIKit

struct DiagnosticView: View {
    let viewModel: DiagnosticViewModel
    let previewProvider: any CameraPreviewProviding
    let onClose: () -> Void
    let handsFreeDiagnostic: HandsFreeInputCoordinator?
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
            if !viewModel.captureDiagnosticSummaries.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Capture diagnostics")
                        .font(.caption.bold())
                    ForEach(viewModel.captureDiagnosticSummaries, id: \.self) { summary in
                        Text(summary).font(.caption2)
                    }
                }
            }
            if viewModel.canReverifyAcceptedProfile || !viewModel.acceptedProfileReports.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Accepted profile re-verification")
                        .font(.caption.bold())
                    Text("Calibration verification and the board use the same eye-relative samples and rolling 6-of-8 recognizer. The requested target is not supplied to either recognizer.")
                        .font(.caption2)
                    ForEach(viewModel.acceptedProfileReports) { hold in
                        Text(acceptedHoldHeader(hold))
                            .font(.caption2.weight(.semibold))
                        Text(acceptedHoldResult(hold))
                            .font(.caption2)
                        Text(hold.finalDecisionReason)
                            .font(.caption2)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(hold.perSample) { sample in
                                    Text(acceptedSampleLine(sample))
                                        .font(.system(size: 9, design: .monospaced))
                                }
                            }
                        }
                    }
                }
                .padding(6)
                .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
            }
            if let rightHold = viewModel.acceptedProfileReports.last(where: {
                $0.requestedTarget == CalibrationTarget.right.displayName
            }), let printedG = handsFreeDiagnostic?.diagnosticSnapshot, printedG.label == "G" {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Accepted-profile comparison: calibration right arrow vs printed G")
                        .font(.caption.bold())
                    Text("Both use the same accepted eye-relative profile and the same final eight-sample 6-of-8 window.")
                        .font(.caption2)
                    Text("Calibration arrow — rolling \(rightHold.rollingResult ?? "inconclusive"), delivered \(rightHold.deliveredDirection ?? "none")")
                        .font(.caption2)
                    Text("Printed G — rolling \(printedG.rollingResult?.displayName ?? "inconclusive"), delivered \(printedG.deliveredDirection.map { String(describing: $0) } ?? "none"), phase \(printedG.boardPhase), locked \(printedG.lockedBlock ?? "none")")
                        .font(.caption2)
                    Text("Final-eight votes — arrow \(winnerCountsText(rightHold.finalEightWinnerCounts)); G \(winnerCountsText(printedG.finalEightWinnerCounts))")
                        .font(.caption2)
                    ForEach(Array(zip(rightHold.perSample, printedG.finalEightSamples)), id: \.0.id) { pair in
                        let calibrationSample = pair.0
                        let boardSample = pair.1
                        Text("#\(calibrationSample.sampleIndex + 1) arrow C/R \(formatDistance(calibrationSample.distanceToCenter))/\(formatDistance(calibrationSample.distanceToRight)) · \(calibrationSample.provisionalWinner ?? "none") | G C/R \(formatDistance(boardSample.distanceToCenter))/\(formatDistance(boardSample.distanceToRight)) · \(boardSample.provisionalWinner?.displayName ?? "none")")
                            .font(.system(size: 9, design: .monospaced))
                    }
                }
                .padding(6)
                .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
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
                Button(viewModel.isReverifyingAcceptedProfile || !viewModel.reports.isEmpty ? "Verify Next Prompt" : "Start Fresh Verification") {
                    if viewModel.isReverifyingAcceptedProfile || !viewModel.reports.isEmpty {
                        viewModel.verifyNextPrompt()
                    } else {
                        viewModel.beginVerification()
                    }
                }
                .buttonStyle(.borderedProminent)
            } else if viewModel.phase == .verifying && viewModel.isReverifyingAcceptedProfile {
                Button("Freeze current hold") {
                    viewModel.finishAcceptedProfileHold()
                }
                .buttonStyle(.borderedProminent)
            } else if viewModel.phase == .ready {
                if viewModel.canRetryCapture {
                    Button("Retry flagged capture") { viewModel.retryFlaggedCapture() }
                        .buttonStyle(.borderedProminent)
                } else {
                    Button("GO") { viewModel.beginCapture() }.buttonStyle(.borderedProminent)
                }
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
            if viewModel.canReverifyAcceptedProfile && viewModel.phase != .verifying {
                Button("Re-verify accepted profile") {
                    viewModel.beginAcceptedProfileReverification()
                }
                .buttonStyle(.bordered)
                .accessibilityHint("Runs all nine calibration directions against the accepted profile without changing it")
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

    private func acceptedHoldHeader(_ hold: DiagnosticAcceptedProfileHoldRecord) -> String {
        let lockedText = hold.lockedBlock.map { ", locked \($0)" } ?? ""
        return "#\(hold.step) requested \(hold.requestedTarget) · \(hold.boardPhase)\(lockedText) · \(hold.usableMeasurements)/\(hold.framesReceived) usable"
    }

    private func acceptedHoldResult(_ hold: DiagnosticAcceptedProfileHoldRecord) -> String {
        let nearest = hold.nearestCalibratedDirection ?? "unavailable"
        let rolling = hold.rollingResult ?? "no stable direction"
        let delivered = hold.deliveredDirection ?? "none"
        return "Nearest: \(nearest) · rolling: \(rolling) · delivered to look(_:): \(delivered)"
    }

    private func acceptedSampleLine(_ sample: DiagnosticAcceptedProfileSampleRecord) -> String {
        let nearest = sample.nearestDirection ?? "none"
        let winner = sample.provisionalWinner ?? "none"
        let distance = sample.nearestDistance.map { String(format: "%.3f", $0) } ?? "—"
        return "#\(sample.sampleIndex + 1) \(nearest)/\(winner) nearest \(distance), C/R \(formatDistance(sample.distanceToCenter))/\(formatDistance(sample.distanceToRight)) · \(sample.decisionRule)"
    }

    private func formatDistance(_ value: Double?) -> String {
        value.map { String(format: "%.3f", $0) } ?? "—"
    }

    private func winnerCountsText(_ counts: [String: Int]) -> String {
        counts.sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: ", ")
            .ifEmpty("none")
    }

    private func winnerCountsText(_ counts: [HandsFreeDiagnosticWinnerCount]) -> String {
        counts.sorted { $0.target.displayName < $1.target.displayName }
            .map { "\($0.target.displayName)=\($0.count)" }
            .joined(separator: ", ")
            .ifEmpty("none")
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
        viewModel: DiagnosticViewModel(
            service: PreviewDiagnosticService(),
            announcer: SilentSpeechAnnouncer(),
            profileStore: UserDefaultsCalibrationProfileStore(),
            boardViewModel: VocalEyesViewModel()
        ),
        previewProvider: PreviewCameraProvider(),
        onClose: {},
        handsFreeDiagnostic: nil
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

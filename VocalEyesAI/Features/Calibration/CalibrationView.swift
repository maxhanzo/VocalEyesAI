import AVFoundation
import SwiftUI
import UIKit

struct CalibrationView: View {
    let viewModel: CalibrationViewModel
    let cameraPreviewProvider: any CameraPreviewProviding
    let onCalibrationFinished: () -> Void
    let onOpenDiagnostic: () -> Void

    var body: some View {
        GeometryReader { geometry in
            let mapper = CameraCoordinateMapper(
                orientation: viewModel.latestFrame.orientation,
                isMirrored: true
            )
            let guideOval = mapper.displayOval(
                CameraObservationBuilder.defaultFaceGuideOval,
                imageSize: CGSize(width: 640, height: 480),
                containerSize: geometry.size
            )
            let layout = CalibrationLandscapeLayout.make(
                size: geometry.size,
                safeAreaInsets: geometry.safeAreaInsets,
                faceOval: guideOval
            )

            ZStack {
                CameraPreviewView(provider: cameraPreviewProvider)

                CalibrationCameraOverlay(
                    frame: viewModel.latestFrame,
                    faceOval: layout.faceOval
                )

                CalibrationHeaderOverlay(safeTop: layout.safeTop)

                CalibrationTargetOverlay(
                    viewModel: viewModel,
                    positions: layout.targetPositions
                )

                CalibrationInstructionOverlay(
                    viewModel: viewModel,
                    safeTop: layout.safeTop
                )

                CalibrationActionDock(
                    viewModel: viewModel,
                    frame: layout.actionFrame,
                    onCalibrationFinished: onCalibrationFinished
                )
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .ignoresSafeArea()
        .background(.black)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button("Open Diagnostic", action: onOpenDiagnostic)
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .accessibilityLabel("Calibration tools")
                }
            }
        }
        .task { viewModel.startPositioning() }
        .onDisappear { viewModel.stopPreviewTracking() }
    }
}

struct CalibrationLandscapeLayout {
    let faceOval: CGRect
    let targetPositions: [CalibrationTarget: CGPoint]
    let actionFrame: CGRect
    let safeTop: CGFloat

    static func make(
        size: CGSize,
        safeAreaInsets: EdgeInsets,
        faceOval: CGRect? = nil
    ) -> CalibrationLandscapeLayout {
        let safeTop = max(safeAreaInsets.top, 16)
        let safeBottom = max(safeAreaInsets.bottom, 16)
        let actionHeight: CGFloat = 58
        let actionWidth = min(190, max(160, size.width * 0.25))
        let actionFrame = CGRect(
            x: max(safeAreaInsets.leading + 16, 16),
            y: size.height - safeBottom - actionHeight,
            width: actionWidth,
            height: actionHeight
        )

        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let fallbackOvalHeight = min(size.height * 0.70, max(120, size.height - safeTop - safeBottom - actionHeight - 96))
        let fallbackOvalWidth = fallbackOvalHeight * 0.70
        let faceOval = faceOval ?? CGRect(
            x: center.x - fallbackOvalWidth / 2,
            y: center.y - fallbackOvalHeight / 2,
            width: fallbackOvalWidth,
            height: fallbackOvalHeight
        )

        let sideGap = min(54, max(40, (size.width - faceOval.width) / 2 - 28))
        let upperTargetY = max(safeTop + 12, faceOval.minY - 28)
        let lowerTargetY = min(
            size.height - safeBottom - 12,
            max(faceOval.maxY + 28, actionFrame.minY - 22)
        )
        let leftTargetX = faceOval.minX - sideGap
        let rightTargetX = faceOval.maxX + sideGap

        let targetPositions: [CalibrationTarget: CGPoint] = [
            .upperLeft: CGPoint(x: leftTargetX, y: upperTargetY),
            .up: CGPoint(x: center.x, y: upperTargetY),
            .upperRight: CGPoint(x: rightTargetX, y: upperTargetY),
            .left: CGPoint(x: leftTargetX, y: center.y),
            .center: center,
            .right: CGPoint(x: rightTargetX, y: center.y),
            .lowerLeft: CGPoint(x: leftTargetX, y: lowerTargetY),
            .down: CGPoint(x: center.x, y: lowerTargetY),
            .lowerRight: CGPoint(x: rightTargetX, y: lowerTargetY)
        ]

        return CalibrationLandscapeLayout(
            faceOval: faceOval,
            targetPositions: targetPositions,
            actionFrame: actionFrame,
            safeTop: safeTop
        )
    }
}

private struct CalibrationCameraOverlay: View {
    let frame: CameraPreviewFrame
    let faceOval: CGRect

    var body: some View {
        GeometryReader { geometry in
            let mapper = CameraCoordinateMapper(
                orientation: frame.orientation,
                isMirrored: true
            )
            let imageSize = CGSize(width: 640, height: 480)

            ZStack(alignment: .topLeading) {
                Ellipse()
                    .stroke(.white.opacity(0.9), lineWidth: 2)
                    .frame(width: faceOval.width, height: faceOval.height)
                    .position(faceOval.center)

                pupilMarker(
                    frame.leftPupil,
                    mapper: mapper,
                    imageSize: imageSize,
                    containerSize: geometry.size
                )
                pupilMarker(
                    frame.rightPupil,
                    mapper: mapper,
                    imageSize: imageSize,
                    containerSize: geometry.size
                )

                CalibrationTrackingBadge(status: frame.status)
                    .padding(.leading, 20)
                    .padding(.top, max(16, geometry.safeAreaInsets.top + 12))
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func pupilMarker(
        _ point: NormalizedPoint?,
        mapper: CameraCoordinateMapper,
        imageSize: CGSize,
        containerSize: CGSize
    ) -> some View {
        if let point {
            Circle()
                .fill(.green)
                .overlay(Circle().stroke(.white.opacity(0.95), lineWidth: 1))
                .frame(width: 8, height: 8)
                .position(
                    mapper.displayPoint(
                        point,
                        imageSize: imageSize,
                        containerSize: containerSize
                    )
                )
        }
    }
}

private struct CalibrationHeaderOverlay: View {
    let safeTop: CGFloat

    var body: some View {
        Text("Calibration")
            .font(.system(size: 24, weight: .semibold))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.7), radius: 3)
            .frame(maxWidth: .infinity)
            .padding(.top, safeTop + 10)
            .frame(maxHeight: .infinity, alignment: .top)
            .allowsHitTesting(false)
    }
}

private struct CalibrationTrackingBadge: View {
    let status: TrackingStatus

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(status == .tracking ? .green : .yellow)
                .frame(width: 8, height: 8)

            Text(statusText)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.black.opacity(0.58), in: Capsule())
        .shadow(color: .black.opacity(0.25), radius: 4)
    }

    private var statusText: String {
        switch status {
        case .awaitingCalibration: "Awaiting calibration"
        case .positioning: "Positioning"
        case .tracking: "Tracking"
        case .faceNotDetected: "No face"
        case .faceOutsideGuide: "Face outside oval"
        case .eyeLandmarksUnavailable: "Eyes unavailable"
        case .excessiveHeadMovement: "Head movement"
        }
    }
}

private struct CalibrationTargetOverlay: View {
    let viewModel: CalibrationViewModel
    let positions: [CalibrationTarget: CGPoint]

    var body: some View {
        ZStack {
            ForEach(CalibrationTarget.screenLayout) { target in
                if let position = positions[target] {
                    targetIndicator(target)
                        .position(position)
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func targetIndicator(_ target: CalibrationTarget) -> some View {
        let requested = viewModel.requestedVerificationTarget ?? viewModel.currentTarget
        let isRequested = target == requested
        let isCenter = target == .center

        return Image(systemName: target.symbolName)
            .font(
                .system(
                    size: isCenter ? 34 : (isRequested ? 28 : 23),
                    weight: isRequested ? .bold : .regular
                )
            )
            .foregroundStyle(isRequested ? .yellow : .white.opacity(0.58))
            .shadow(color: .black.opacity(0.55), radius: 3)
            .accessibilityLabel(
                isRequested
                    ? "Requested target, " + target.instruction
                    : target.instruction
            )
    }
}

private struct CalibrationInstructionOverlay: View {
    let viewModel: CalibrationViewModel
    let safeTop: CGFloat

    var body: some View {
        VStack(spacing: 3) {
            Text(promptText)
                .font(.callout.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .shadow(color: .black.opacity(0.7), radius: 3)

            if isVerificationPhase {
                Text("Live gaze: " + liveGazeText)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .shadow(color: .black.opacity(0.7), radius: 3)

                if let lastVerification = viewModel.lastVerificationTarget {
                    Text("Last verification: " + lastVerification.displayName)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white.opacity(0.82))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .shadow(color: .black.opacity(0.7), radius: 3)
                }

                Text("Attempt: " + viewModel.verificationOutcomeText)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.82))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .shadow(color: .black.opacity(0.7), radius: 3)

                if viewModel.showsCardinalVerificationSummary {
                    VStack(spacing: 1) {
                        Text("Cardinal summary")
                            .font(.caption2.weight(.semibold))
                        ForEach(viewModel.cardinalVerificationSummary) { entry in
                            Text("\(entry.target.displayName): \(entry.displayText)")
                                .font(.caption2)
                        }
                    }
                    .foregroundStyle(.white.opacity(0.88))
                    .shadow(color: .black.opacity(0.7), radius: 3)
                }
            } else if !viewModel.statusMessage.isEmpty {
                Text(viewModel.statusMessage)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .shadow(color: .black.opacity(0.7), radius: 3)
            }
        }
        .frame(maxWidth: 520)
        .padding(.horizontal, 16)
        .padding(.top, safeTop + 58)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(false)
    }

    private var isVerificationPhase: Bool {
        switch viewModel.phase {
        case .verificationReady, .verifying, .verificationComplete:
            true
        default:
            false
        }
    }

    private var promptText: String {
        switch viewModel.phase {
        case .positioning:
            "Position the person in the oval"
        case .ready, .countingDown, .capturing, .waitingForNext:
            viewModel.currentTarget.instruction
        case .verificationReady, .verifying, .verificationComplete:
            viewModel.requestedVerificationTarget?.instruction ?? "Look at the requested target"
        case .accepted:
            "Calibration accepted"
        }
    }

    private var liveGazeText: String {
        viewModel.liveGazeTarget?.displayName ?? "no stable direction"
    }
}

private struct CalibrationActionDock: View {
    let viewModel: CalibrationViewModel
    let frame: CGRect
    let onCalibrationFinished: () -> Void

    var body: some View {
        VStack(spacing: 3) {
            action
                .frame(minWidth: frame.width, minHeight: 52)

            if let reason = viewModel.primaryActionDisabledReason {
                Text(reason)
                    .font(.caption2)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .frame(width: frame.width, height: 24)
                    .shadow(color: .black.opacity(0.8), radius: 3)
            }
        }
        .frame(width: frame.width, height: frame.height)
        .position(frame.center)
    }

    @ViewBuilder
    private var action: some View {
        switch viewModel.phase {
        case .positioning:
            Button("Confirm Resting Position") {
                viewModel.confirmRestingPosition()
            }
            .font(.caption.weight(.semibold))
            .buttonStyle(.borderedProminent)
            .disabled(!viewModel.canConfirmPosition)
        case .ready:
            Button("GO") {
                viewModel.primaryAction()
            }
            .font(.headline)
            .buttonStyle(.borderedProminent)
        case .countingDown, .capturing:
            if let countdownValue = viewModel.countdownValue {
                Text(String(countdownValue))
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.8), radius: 4)
            } else {
                Text("Preparing capture…")
                    .font(.callout.bold())
                    .foregroundStyle(.white)
            }
        case .waitingForNext:
            HStack(spacing: 8) {
                Button("Retry") {
                    viewModel.repeatCurrentStep()
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.bordered)

                Button("Next") {
                    viewModel.primaryAction()
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.borderedProminent)
            }
        case .verificationReady:
            HStack(spacing: 8) {
                Button(viewModel.verificationOutcome == nil ? "Verify" : "Retry") {
                    viewModel.primaryAction()
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.borderedProminent)

                Button("Next") {
                    viewModel.advanceVerification()
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.bordered)
                .disabled(!viewModel.canAdvanceVerification)
            }
        case .verifying:
            Text("Verifying live direction…")
                .font(.callout.bold())
                .foregroundStyle(.white)
        case .verificationComplete:
            Button("Accept Calibration") {
                viewModel.primaryAction()
            }
            .font(.caption.weight(.semibold))
            .buttonStyle(.borderedProminent)
        case .accepted:
            Button("Enter Communication") {
                onCalibrationFinished()
            }
            .font(.caption.weight(.semibold))
            .buttonStyle(.borderedProminent)
        }
    }
}

private extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
}

#Preview {
    CalibrationView(
        viewModel: CalibrationViewModel(),
        cameraPreviewProvider: MockCameraPreviewProvider(),
        onCalibrationFinished: {},
        onOpenDiagnostic: {}
    )
}

private final class MockCameraPreviewProvider: NSObject, CameraPreviewProviding {
    let previewLayer = AVCaptureVideoPreviewLayer(session: AVCaptureSession())
}

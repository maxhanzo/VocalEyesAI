import AVFoundation
import SwiftUI
import UIKit

protocol CameraPreviewProviding: AnyObject {
    var previewLayer: AVCaptureVideoPreviewLayer { get }
}

struct CameraPreviewView: UIViewRepresentable {
    let provider: any CameraPreviewProviding

    func makeUIView(context: Context) -> PreviewContainerView {
        PreviewContainerView(provider: provider)
    }

    func updateUIView(_ uiView: PreviewContainerView, context: Context) {
        uiView.update(provider: provider)
    }
}

final class PreviewContainerView: UIView {
    private var previewLayer: AVCaptureVideoPreviewLayer

    init(provider: any CameraPreviewProviding) {
        previewLayer = provider.previewLayer
        super.init(frame: .zero)
        backgroundColor = .black
        layer.addSublayer(previewLayer)
    }

    required init?(coder: NSCoder) {
        nil
    }

    func update(provider: any CameraPreviewProviding) {
        if previewLayer !== provider.previewLayer {
            previewLayer.removeFromSuperlayer()
            previewLayer = provider.previewLayer
            layer.addSublayer(previewLayer)
        }
        previewLayer.frame = bounds
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        previewLayer.frame = bounds
    }
}

struct CameraTrackingOverlay: View {
    let frame: CameraPreviewFrame

    var body: some View {
        GeometryReader { geometry in
            let mapper = CameraCoordinateMapper(
                orientation: frame.orientation,
                isMirrored: true
            )
            let imageSize = CGSize(width: 640, height: 480)
            let guideOval = mapper.displayOval(
                CameraObservationBuilder.defaultFaceGuideOval,
                imageSize: imageSize,
                containerSize: geometry.size
            )
            ZStack(alignment: .topLeading) {
                Ellipse()
                    .stroke(.yellow.opacity(0.85), lineWidth: 2)
                    .frame(width: guideOval.width, height: guideOval.height)
                    .position(guideOval.center)

                if let faceBounds = frame.faceBounds {
                    let detectedFace = mapper.displayRect(
                        faceBounds,
                        imageSize: imageSize,
                        containerSize: geometry.size
                    )
                    Rectangle()
                        .stroke(frame.status == .faceOutsideGuide ? .red : .green, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        .frame(width: detectedFace.width, height: detectedFace.height)
                        .position(detectedFace.center)
                }

                marker(frame.leftEye, color: .white, mapper: mapper, imageSize: imageSize, size: geometry.size)
                marker(frame.rightEye, color: .white, mapper: mapper, imageSize: imageSize, size: geometry.size)
                marker(frame.leftPupil, color: .green, mapper: mapper, imageSize: imageSize, size: geometry.size)
                marker(frame.rightPupil, color: .green, mapper: mapper, imageSize: imageSize, size: geometry.size)

                Text(statusText)
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .padding(6)
                    .background(.black.opacity(0.65), in: Capsule())
                    .padding(8)
            }
        }
        .allowsHitTesting(false)
    }

    private var statusText: String {
        switch frame.status {
        case .awaitingCalibration: "Awaiting calibration"
        case .positioning: "Positioning"
        case .tracking: "Tracking"
        case .faceNotDetected: "No face detected"
        case .faceOutsideGuide: "Face outside guide"
        case .eyeLandmarksUnavailable: "Eye landmarks unavailable"
        case .excessiveHeadMovement: "Head movement excessive"
        }
    }

    @ViewBuilder
    private func marker(
        _ point: NormalizedPoint?,
        color: Color,
        mapper: CameraCoordinateMapper,
        imageSize: CGSize,
        size: CGSize
    ) -> some View {
        if let point {
            Circle()
                .fill(color)
                .frame(width: 10, height: 10)
                .position(mapper.displayPoint(point, imageSize: imageSize, containerSize: size))
        }
    }
}

private extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
}

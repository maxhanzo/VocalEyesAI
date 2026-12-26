import Foundation

struct CameraObservationBuilder: Sendable {
    static let defaultFaceGuideOval = NormalizedOval(
        x: 0.3635,
        y: 0.24,
        width: 0.273,
        height: 0.52
    )
    static let defaultFaceGuide = NormalizedRect(
        x: defaultFaceGuideOval.x,
        y: defaultFaceGuideOval.y,
        width: defaultFaceGuideOval.width,
        height: defaultFaceGuideOval.height
    )
    static let provisionalHeadMovementTolerance = 0.12

    static func makeFrame(
        timestamp: Date = Date(),
        orientation: CameraLandscapeOrientation = .landscapeRight,
        faceBounds: NormalizedRect?,
        leftEye: NormalizedPoint?,
        rightEye: NormalizedPoint?,
        leftPupil: NormalizedPoint?,
        rightPupil: NormalizedPoint?,
        fullImageMeasurement: DiagnosticMeasurement?,
        eyeRelativeMeasurement: DiagnosticMeasurement?,
        restingFaceCenter: NormalizedPoint? = nil,
        faceGuide: NormalizedOval = defaultFaceGuideOval,
        movementTolerance: Double = provisionalHeadMovementTolerance
    ) -> CameraPreviewFrame {
        guard let faceBounds else {
            return frame(
                timestamp: timestamp,
                status: .faceNotDetected,
                orientation: orientation,
                faceBounds: nil,
                leftEye: nil,
                rightEye: nil,
                leftPupil: nil,
                rightPupil: nil,
                fullImageMeasurement: nil,
                eyeRelativeMeasurement: nil
            )
        }

        let positioning = faceGuide.positioningResult(for: faceBounds)
        let movement = restingFaceCenter.map {
            hypot(faceBounds.center.x - $0.x, faceBounds.center.y - $0.y)
        } ?? 0
        let hasEyeLandmarks = leftEye != nil || rightEye != nil
        let status: TrackingStatus

        if !positioning.isUsable {
            status = .faceOutsideGuide
        } else if !hasEyeLandmarks {
            status = .eyeLandmarksUnavailable
        } else if movement > movementTolerance {
            status = .excessiveHeadMovement
        } else if fullImageMeasurement == nil && eyeRelativeMeasurement == nil {
            status = .eyeLandmarksUnavailable
        } else {
            status = .tracking
        }

        return frame(
            timestamp: timestamp,
            status: status,
            orientation: orientation,
            faceBounds: faceBounds,
            leftEye: leftEye,
            rightEye: rightEye,
            leftPupil: leftPupil,
            rightPupil: rightPupil,
            fullImageMeasurement: fullImageMeasurement,
            eyeRelativeMeasurement: eyeRelativeMeasurement
        )
    }

    private static func frame(
        timestamp: Date,
        status: TrackingStatus,
        orientation: CameraLandscapeOrientation,
        faceBounds: NormalizedRect?,
        leftEye: NormalizedPoint?,
        rightEye: NormalizedPoint?,
        leftPupil: NormalizedPoint?,
        rightPupil: NormalizedPoint?,
        fullImageMeasurement: DiagnosticMeasurement?,
        eyeRelativeMeasurement: DiagnosticMeasurement?
    ) -> CameraPreviewFrame {
        CameraPreviewFrame(
            timestamp: timestamp,
            status: status,
            orientation: orientation,
            faceBounds: faceBounds,
            leftEye: leftEye,
            rightEye: rightEye,
            leftPupil: leftPupil,
            rightPupil: rightPupil,
            fullImageMeasurement: fullImageMeasurement,
            eyeRelativeMeasurement: eyeRelativeMeasurement
        )
    }
}

private extension NormalizedOval {
    struct PositioningResult: Equatable {
        let isCentered: Bool
        let hasUsableSize: Bool

        var isUsable: Bool { isCentered && hasUsableSize }
    }

    func positioningResult(for face: NormalizedRect) -> PositioningResult {
        let dx = (face.center.x - center.x) / (width / 2)
        let dy = (face.center.y - center.y) / (height / 2)
        let isCentered = dx * dx + dy * dy <= 1
        let minimumHeight = height * 0.35
        let maximumHeight = height * 1.25
        let hasUsableSize = face.height >= minimumHeight && face.height <= maximumHeight
        return PositioningResult(isCentered: isCentered, hasUsableSize: hasUsableSize)
    }

    func positioningMessage(for face: NormalizedRect) -> String {
        let result = positioningResult(for: face)
        if !result.hasUsableSize {
            return face.height < height * 0.35
                ? "Face is too small. Move the phone closer."
                : "Face is too large. Move the phone farther away."
        }
        if !result.isCentered {
            return "Center the face in the oval."
        }
        return "Face is ready."
    }
}

extension CameraObservationBuilder {
    static func positioningMessage(for faceBounds: NormalizedRect?, faceGuide: NormalizedOval = defaultFaceGuideOval) -> String {
        guard let faceBounds else { return "No face detected." }
        return faceGuide.positioningMessage(for: faceBounds)
    }
}

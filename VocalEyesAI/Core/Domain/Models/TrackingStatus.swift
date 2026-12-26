import Foundation

enum TrackingStatus: String, Equatable, Sendable {
    case awaitingCalibration
    case positioning
    case tracking
    case faceNotDetected
    case faceOutsideGuide
    case eyeLandmarksUnavailable
    case excessiveHeadMovement
}

struct NormalizedPoint: Equatable, Sendable {
    let x: Double
    let y: Double
}

struct NormalizedRect: Equatable, Sendable {
    let x: Double
    let y: Double
    let width: Double
    let height: Double

    var center: NormalizedPoint {
        NormalizedPoint(x: x + width / 2, y: y + height / 2)
    }
}

struct NormalizedOval: Equatable, Sendable {
    let x: Double
    let y: Double
    let width: Double
    let height: Double

    var center: NormalizedPoint {
        NormalizedPoint(x: x + width / 2, y: y + height / 2)
    }
}

enum CameraLandscapeOrientation: String, Equatable, Sendable {
    case landscapeLeft
    case landscapeRight
}

struct CameraPreviewFrame: Equatable, Sendable {
    let timestamp: Date
    let status: TrackingStatus
    let orientation: CameraLandscapeOrientation
    let faceBounds: NormalizedRect?
    let leftEye: NormalizedPoint?
    let rightEye: NormalizedPoint?
    let leftPupil: NormalizedPoint?
    let rightPupil: NormalizedPoint?
    let fullImageMeasurement: DiagnosticMeasurement?
    let eyeRelativeMeasurement: DiagnosticMeasurement?

    static let awaitingCalibration = CameraPreviewFrame(
        timestamp: Date(),
        status: .awaitingCalibration,
        orientation: .landscapeRight,
        faceBounds: nil,
        leftEye: nil,
        rightEye: nil,
        leftPupil: nil,
        rightPupil: nil,
        fullImageMeasurement: nil,
        eyeRelativeMeasurement: nil
    )
}

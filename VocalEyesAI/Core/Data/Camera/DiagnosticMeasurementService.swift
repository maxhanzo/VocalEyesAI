import AVFoundation
import CoreImage
import CoreMedia
import Foundation
import UIKit
import Vision

enum DiagnosticMeasurementStrategy: String, CaseIterable, Sendable {
    case fullImagePupilMidpoint = "Full-image pupil midpoint"
    case eyeRelativePupilPosition = "Eye-relative pupil position"
}

struct DiagnosticMeasurement: Sendable, Equatable, Codable {
    let x: Double
    let y: Double
}

struct DiagnosticEyeCrop: Sendable {
    let imageData: Data
    let width: Int
    let height: Int
    let pupilX: Double?
    let pupilY: Double?

    var pupilAvailable: Bool { pupilX != nil && pupilY != nil }
}

struct DiagnosticFrame: Sendable {
    let timestamp: Date
    let observation: CameraPreviewFrame
    let leftEyeCrop: DiagnosticEyeCrop?
    let rightEyeCrop: DiagnosticEyeCrop?

    var fullImage: DiagnosticMeasurement? { observation.fullImageMeasurement }
    var eyeRelative: DiagnosticMeasurement? { observation.eyeRelativeMeasurement }
}

struct DiagnosticWindowResult: Sendable {
    let target: CalibrationTarget
    let framesReceived: Int
    let positioningStatus: TrackingStatus
    let movementExcludedCount: Int
    let fullImageSamples: [DiagnosticMeasurement]
    let fullImageUnavailableCount: Int
    let eyeRelativeSamples: [DiagnosticMeasurement]
    let eyeRelativeUnavailableCount: Int
    let leftEyeCrop: DiagnosticEyeCrop?
    let rightEyeCrop: DiagnosticEyeCrop?
}

protocol DiagnosticMeasuring: Sendable {
    func startStream() async throws -> AsyncStream<DiagnosticFrame>
    func stop()
    func beginWindow(target: CalibrationTarget) async throws
    func finishWindow() async throws -> DiagnosticWindowResult
}

final class DiagnosticMeasurementService: NSObject, DiagnosticMeasuring, CameraPreviewProviding, @unchecked Sendable {
    private let captureQueue = DispatchQueue(label: "com.uedasoft.vocaleyes.diagnostic-camera", qos: .userInitiated)
    private let session = AVCaptureSession()
    private let videoOutput = AVCaptureVideoDataOutput()
    private(set) var previewLayer: AVCaptureVideoPreviewLayer
    private var isConfigured = false
    private var streamContinuation: AsyncStream<DiagnosticFrame>.Continuation?
    private var activeWindow: ActiveWindow?
    private let imageContext = CIContext()

    override init() {
        previewLayer = AVCaptureVideoPreviewLayer(session: session)
        super.init()
        previewLayer.videoGravity = .resizeAspectFill
    }

    func startStream() async throws -> AsyncStream<DiagnosticFrame> {
        try await requestCameraAccess()
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<AsyncStream<DiagnosticFrame>, Error>) in
            captureQueue.async {
                do {
                    try self.configureIfNeeded()
                    guard self.streamContinuation == nil else { throw DiagnosticCameraError.alreadyRunning }
                    let stream = AsyncStream<DiagnosticFrame> { streamContinuation in
                        self.streamContinuation = streamContinuation
                        streamContinuation.onTermination = { @Sendable [weak self] _ in self?.stop() }
                    }
                    self.updatePreviewConnection()
                    if !self.session.isRunning { self.session.startRunning() }
                    continuation.resume(returning: stream)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func stop() {
        captureQueue.async {
            self.activeWindow = nil
            self.streamContinuation?.finish()
            self.streamContinuation = nil
            self.session.stopRunning()
        }
    }

    func beginWindow(target: CalibrationTarget) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            captureQueue.async {
                guard self.streamContinuation != nil else {
                    continuation.resume(throwing: DiagnosticCameraError.notRunning)
                    return
                }
                guard self.activeWindow == nil else {
                    continuation.resume(throwing: DiagnosticCameraError.alreadyCollecting)
                    return
                }
                self.activeWindow = ActiveWindow(target: target)
                continuation.resume()
            }
        }
    }

    func finishWindow() async throws -> DiagnosticWindowResult {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<DiagnosticWindowResult, Error>) in
            captureQueue.async {
                guard let window = self.activeWindow else {
                    continuation.resume(throwing: DiagnosticCameraError.notCollecting)
                    return
                }
                self.activeWindow = nil
                continuation.resume(returning: DiagnosticWindowResult(
                    target: window.target,
                    framesReceived: window.framesReceived,
                    positioningStatus: window.positioningStatus,
                    movementExcludedCount: window.movementExcludedCount,
                    fullImageSamples: window.fullImageSamples,
                    fullImageUnavailableCount: window.fullImageUnavailableCount,
                    eyeRelativeSamples: window.eyeRelativeSamples,
                    eyeRelativeUnavailableCount: window.eyeRelativeUnavailableCount,
                    leftEyeCrop: window.leftEyeCrop,
                    rightEyeCrop: window.rightEyeCrop
                ))
            }
        }
    }

    private func requestCameraAccess() async throws {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return
        case .notDetermined:
            let granted = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
                AVCaptureDevice.requestAccess(for: .video) { continuation.resume(returning: $0) }
            }
            guard granted else { throw DiagnosticCameraError.permissionDenied }
        case .denied, .restricted: throw DiagnosticCameraError.permissionDenied
        @unknown default: throw DiagnosticCameraError.permissionDenied
        }
    }

    private func configureIfNeeded() throws {
        guard !isConfigured else { return }
        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) else {
            throw DiagnosticCameraError.cameraUnavailable
        }
        let input = try AVCaptureDeviceInput(device: camera)
        guard session.canAddInput(input), session.canAddOutput(videoOutput) else {
            throw DiagnosticCameraError.configurationFailed
        }
        session.beginConfiguration()
        session.sessionPreset = .vga640x480
        session.addInput(input)
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(self, queue: captureQueue)
        session.addOutput(videoOutput)
        session.commitConfiguration()
        isConfigured = true
    }

    private func updatePreviewConnection() {
        let videoOrientation: AVCaptureVideoOrientation = UIDevice.current.orientation == .landscapeLeft
            ? .landscapeRight
            : .landscapeLeft

        if let connection = previewLayer.connection {
            connection.videoOrientation = videoOrientation
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = true
            }
        }

        if let connection = videoOutput.connection(with: .video) {
            connection.videoOrientation = videoOrientation
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = false
            }
        }
    }

    private func processFrame(_ sampleBuffer: CMSampleBuffer) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let imageSize = CGSize(width: CVPixelBufferGetWidth(pixelBuffer), height: CVPixelBufferGetHeight(pixelBuffer))
        let request = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        let observation: VNFaceObservation?
        do {
            try handler.perform([request])
            observation = request.results?.first
        } catch {
            observation = nil
        }

        let landmarks = observation?.landmarks
        let leftEye = landmarks?.leftEye.flatMap { averagePoint(from: $0, imageSize: imageSize) }
        let rightEye = landmarks?.rightEye.flatMap { averagePoint(from: $0, imageSize: imageSize) }
        let leftPupil = landmarks?.leftPupil.flatMap { averagePoint(from: $0, imageSize: imageSize) }
        let rightPupil = landmarks?.rightPupil.flatMap { averagePoint(from: $0, imageSize: imageSize) }
        let fullImage = measurement(leftPupil, rightPupil)
        let eyeRelative = relativeMeasurement(
            leftPupil: landmarks?.leftPupil,
            rightPupil: landmarks?.rightPupil,
            leftEye: landmarks?.leftEye,
            rightEye: landmarks?.rightEye,
            imageSize: imageSize
        )
        let faceBounds = observation.map {
            NormalizedRect(x: $0.boundingBox.minX, y: $0.boundingBox.minY, width: $0.boundingBox.width, height: $0.boundingBox.height)
        }
        let frame = CameraObservationBuilder.makeFrame(
            orientation: UIDevice.current.orientation == .landscapeLeft ? .landscapeLeft : .landscapeRight,
            faceBounds: faceBounds,
            leftEye: leftEye,
            rightEye: rightEye,
            leftPupil: leftPupil,
            rightPupil: rightPupil,
            fullImageMeasurement: fullImage,
            eyeRelativeMeasurement: eyeRelative
        )
        let leftEyeCrop = landmarks?.leftEye.flatMap {
            makeEyeCrop(region: $0, pupil: landmarks?.leftPupil, pixelBuffer: pixelBuffer, imageSize: imageSize)
        }
        let rightEyeCrop = landmarks?.rightEye.flatMap {
            makeEyeCrop(region: $0, pupil: landmarks?.rightPupil, pixelBuffer: pixelBuffer, imageSize: imageSize)
        }
        let diagnosticFrame = DiagnosticFrame(
            timestamp: frame.timestamp,
            observation: frame,
            leftEyeCrop: leftEyeCrop,
            rightEyeCrop: rightEyeCrop
        )
        if let window = activeWindow {
            window.framesReceived += 1
            window.positioningStatus = frame.status
            if diagnosticFrame.fullImage != nil || diagnosticFrame.eyeRelative != nil {
                window.leftEyeCrop = diagnosticFrame.leftEyeCrop
                window.rightEyeCrop = diagnosticFrame.rightEyeCrop
            }
            if frame.status == .excessiveHeadMovement {
                if diagnosticFrame.fullImage != nil { window.movementExcludedCount += 1 }
                if diagnosticFrame.eyeRelative != nil { window.movementExcludedCount += 1 }
            } else {
                if let value = diagnosticFrame.fullImage {
                    window.fullImageSamples.append(value)
                } else {
                    window.fullImageUnavailableCount += 1
                }
                if let value = diagnosticFrame.eyeRelative {
                    window.eyeRelativeSamples.append(value)
                } else {
                    window.eyeRelativeUnavailableCount += 1
                }
            }
        }
        streamContinuation?.yield(diagnosticFrame)
    }

    private func measurement(_ left: NormalizedPoint?, _ right: NormalizedPoint?) -> DiagnosticMeasurement? {
        guard let left, let right else { return nil }
        return DiagnosticMeasurement(
            x: ((left.x * 2 - 1) + (right.x * 2 - 1)) / 2,
            y: ((1 - left.y * 2) + (1 - right.y * 2)) / 2
        )
    }

    private func relativeMeasurement(
        leftPupil: VNFaceLandmarkRegion2D?,
        rightPupil: VNFaceLandmarkRegion2D?,
        leftEye: VNFaceLandmarkRegion2D?,
        rightEye: VNFaceLandmarkRegion2D?,
        imageSize: CGSize
    ) -> DiagnosticMeasurement? {
        guard let leftPupil, let rightPupil, let leftEye, let rightEye,
              let leftPoint = averagePoint(from: leftPupil, imageSize: imageSize),
              let rightPoint = averagePoint(from: rightPupil, imageSize: imageSize),
              let left = relativePoint(leftPoint, eye: leftEye, imageSize: imageSize),
              let right = relativePoint(rightPoint, eye: rightEye, imageSize: imageSize) else { return nil }
        return DiagnosticMeasurement(x: (left.x + right.x) / 2, y: (left.y + right.y) / 2)
    }

    private func makeEyeCrop(
        region: VNFaceLandmarkRegion2D,
        pupil: VNFaceLandmarkRegion2D?,
        pixelBuffer: CVPixelBuffer,
        imageSize: CGSize
    ) -> DiagnosticEyeCrop? {
        let points = region.pointsInImage(imageSize: imageSize)
        guard !points.isEmpty,
              let minX = points.map { $0.x }.min(),
              let maxX = points.map { $0.x }.max(),
              let minY = points.map { $0.y }.min(),
              let maxY = points.map { $0.y }.max(),
              maxX > minX, maxY > minY else { return nil }

        let paddingX = (maxX - minX) * 0.35
        let paddingY = (maxY - minY) * 0.65
        let crop = CGRect(
            x: max(0, minX - paddingX),
            y: max(0, minY - paddingY),
            width: min(imageSize.width, maxX + paddingX) - max(0, minX - paddingX),
            height: min(imageSize.height, maxY + paddingY) - max(0, minY - paddingY)
        ).integral
        guard crop.width > 1, crop.height > 1 else { return nil }

        let image = CIImage(cvPixelBuffer: pixelBuffer).cropped(to: crop)
        guard let cgImage = imageContext.createCGImage(image, from: image.extent),
              let data = UIImage(cgImage: cgImage).pngData() else { return nil }

        let pupilPoint = pupil.flatMap { averagePoint(from: $0, imageSize: imageSize) }
        let pointInCrop: (Double, Double)? = pupilPoint.map { point in
            let x = (point.x * imageSize.width - crop.minX) / crop.width
            let y = (point.y * imageSize.height - crop.minY) / crop.height
            return (x, y)
        }
        return DiagnosticEyeCrop(
            imageData: data,
            width: Int(crop.width),
            height: Int(crop.height),
            pupilX: pointInCrop?.0,
            pupilY: pointInCrop?.1
        )
    }

    private func relativePoint(
        _ point: NormalizedPoint,
        eye: VNFaceLandmarkRegion2D,
        imageSize: CGSize
    ) -> NormalizedPoint? {
        let corners = eye.pointsInImage(imageSize: imageSize)
        guard let imageLeft = corners.min(by: { $0.x < $1.x }),
              let imageRight = corners.max(by: { $0.x < $1.x }) else {
            return nil
        }

        let axisX = (imageRight.x - imageLeft.x) / imageSize.width
        let axisY = (imageRight.y - imageLeft.y) / imageSize.height
        let eyeWidth = hypot(axisX, axisY)
        guard eyeWidth > 0 else { return nil }

        let unitX = axisX / eyeWidth
        let unitY = axisY / eyeWidth
        let centerX = (imageLeft.x + imageRight.x) / 2 / imageSize.width
        let centerY = (imageLeft.y + imageRight.y) / 2 / imageSize.height
        let deltaX = point.x - centerX
        let deltaY = point.y - centerY
        let horizontal = deltaX * unitX + deltaY * unitY
        let vertical = -deltaX * unitY + deltaY * unitX

        return NormalizedPoint(
            x: horizontal / eyeWidth * 2,
            y: vertical / eyeWidth * 2
        )
    }

    private func averagePoint(from region: VNFaceLandmarkRegion2D, imageSize: CGSize) -> NormalizedPoint? {
        guard region.pointCount > 0 else { return nil }
        let points = region.pointsInImage(imageSize: imageSize)
        guard !points.isEmpty else { return nil }
        let sum = points.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
        return NormalizedPoint(x: Double(sum.x / CGFloat(points.count) / imageSize.width), y: Double(sum.y / CGFloat(points.count) / imageSize.height))
    }
}

extension DiagnosticMeasurementService: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        processFrame(sampleBuffer)
    }
}

private final class ActiveWindow {
    let target: CalibrationTarget
    var framesReceived = 0
    var positioningStatus: TrackingStatus = .awaitingCalibration
    var movementExcludedCount = 0
    var fullImageSamples: [DiagnosticMeasurement] = []
    var fullImageUnavailableCount = 0
    var eyeRelativeSamples: [DiagnosticMeasurement] = []
    var eyeRelativeUnavailableCount = 0
    var leftEyeCrop: DiagnosticEyeCrop?
    var rightEyeCrop: DiagnosticEyeCrop?
    init(target: CalibrationTarget) { self.target = target }
}

enum DiagnosticCameraError: LocalizedError {
    case permissionDenied
    case cameraUnavailable
    case configurationFailed
    case alreadyRunning
    case notRunning
    case alreadyCollecting
    case notCollecting

    var errorDescription: String? {
        switch self {
        case .permissionDenied: "Camera permission is required for Diagnostic."
        case .cameraUnavailable: "The front camera is unavailable."
        case .configurationFailed: "The diagnostic camera could not be configured."
        case .alreadyRunning: "Diagnostic camera is already running."
        case .notRunning: "Start the diagnostic camera before collecting."
        case .alreadyCollecting: "A diagnostic window is already collecting."
        case .notCollecting: "No diagnostic window is collecting."
        }
    }
}

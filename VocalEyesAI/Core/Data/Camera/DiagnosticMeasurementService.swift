import AVFoundation
import CoreMedia
import Foundation
import Vision

enum DiagnosticMeasurementStrategy: String, CaseIterable, Sendable {
    case fullImagePupilMidpoint = "Full-image pupil midpoint"
    case eyeRelativePupilPosition = "Eye-relative pupil position"
}

struct DiagnosticMeasurement: Sendable {
    let x: Double
    let y: Double
}

struct DiagnosticFrame: Sendable {
    let timestamp: Date
    let fullImage: DiagnosticMeasurement?
    let eyeRelative: DiagnosticMeasurement?
}

struct DiagnosticWindowResult: Sendable {
    let target: CalibrationTarget
    let fullImageSamples: [DiagnosticMeasurement]
    let fullImageUnavailableCount: Int
    let eyeRelativeSamples: [DiagnosticMeasurement]
    let eyeRelativeUnavailableCount: Int
}

protocol DiagnosticMeasuring: Sendable {
    func startStream() async throws -> AsyncStream<DiagnosticFrame>
    func stop()
    func beginWindow(target: CalibrationTarget) async throws
    func finishWindow() async throws -> DiagnosticWindowResult
}

final class DiagnosticMeasurementService: NSObject, DiagnosticMeasuring, @unchecked Sendable {
    private let captureQueue = DispatchQueue(label: "com.uedasoft.vocaleyes.diagnostic-camera", qos: .userInitiated)
    private let session = AVCaptureSession()
    private let videoOutput = AVCaptureVideoDataOutput()
    private var isConfigured = false
    private var streamContinuation: AsyncStream<DiagnosticFrame>.Continuation?
    private var activeWindow: ActiveWindow?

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
                    self.session.startRunning()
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
                    fullImageSamples: window.fullImageSamples,
                    fullImageUnavailableCount: window.fullImageUnavailableCount,
                    eyeRelativeSamples: window.eyeRelativeSamples,
                    eyeRelativeUnavailableCount: window.eyeRelativeUnavailableCount
                ))
            }
        }
    }

    private func requestCameraAccess() async throws {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            return
        case .notDetermined:
            let granted = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
                AVCaptureDevice.requestAccess(for: .video) { continuation.resume(returning: $0) }
            }
            guard granted else { throw DiagnosticCameraError.permissionDenied }
        case .denied, .restricted:
            throw DiagnosticCameraError.permissionDenied
        @unknown default:
            throw DiagnosticCameraError.permissionDenied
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

    private func processFrame(_ sampleBuffer: CMSampleBuffer) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let imageSize = CGSize(width: CVPixelBufferGetWidth(pixelBuffer), height: CVPixelBufferGetHeight(pixelBuffer))
        let request = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .upMirrored, options: [:])
        let frame: DiagnosticFrame
        do {
            try handler.perform([request])
            frame = makeFrame(request.results?.first, imageSize: imageSize)
        } catch {
            frame = DiagnosticFrame(timestamp: Date(), fullImage: nil, eyeRelative: nil)
        }

        guard let window = activeWindow else {
            streamContinuation?.yield(frame)
            return
        }
        if let value = frame.fullImage {
            window.fullImageSamples.append(value)
        } else {
            window.fullImageUnavailableCount += 1
        }
        if let value = frame.eyeRelative {
            window.eyeRelativeSamples.append(value)
        } else {
            window.eyeRelativeUnavailableCount += 1
        }
        streamContinuation?.yield(frame)
    }

    private func makeFrame(_ observation: VNFaceObservation?, imageSize: CGSize) -> DiagnosticFrame {
        guard let landmarks = observation?.landmarks,
              let leftPupil = landmarks.leftPupil,
              let rightPupil = landmarks.rightPupil,
              let leftPoint = averagePoint(from: leftPupil, imageSize: imageSize),
              let rightPoint = averagePoint(from: rightPupil, imageSize: imageSize) else {
            return DiagnosticFrame(timestamp: Date(), fullImage: nil, eyeRelative: nil)
        }

        let leftX = (leftPoint.x / imageSize.width) * 2 - 1
        let rightX = (rightPoint.x / imageSize.width) * 2 - 1
        let leftY = 1 - (leftPoint.y / imageSize.height) * 2
        let rightY = 1 - (rightPoint.y / imageSize.height) * 2
        let fullImage = DiagnosticMeasurement(x: (leftX + rightX) / 2, y: (leftY + rightY) / 2)
        let eyeRelative = relativeMeasurement(
            leftPupil: leftPupil, rightPupil: rightPupil,
            leftEye: landmarks.leftEye, rightEye: landmarks.rightEye,
            imageSize: imageSize
        )
        return DiagnosticFrame(timestamp: Date(), fullImage: fullImage, eyeRelative: eyeRelative)
    }

    private func relativeMeasurement(
        leftPupil: VNFaceLandmarkRegion2D,
        rightPupil: VNFaceLandmarkRegion2D,
        leftEye: VNFaceLandmarkRegion2D?,
        rightEye: VNFaceLandmarkRegion2D?,
        imageSize: CGSize
    ) -> DiagnosticMeasurement? {
        guard let leftEye, let rightEye,
              let left = relativePupil(pupil: leftPupil, eye: leftEye, imageSize: imageSize),
              let right = relativePupil(pupil: rightPupil, eye: rightEye, imageSize: imageSize) else { return nil }
        return DiagnosticMeasurement(x: (left.x + right.x) / 2, y: (left.y + right.y) / 2)
    }

    private func relativePupil(
        pupil: VNFaceLandmarkRegion2D,
        eye: VNFaceLandmarkRegion2D,
        imageSize: CGSize
    ) -> DiagnosticMeasurement? {
        guard let pupilPoint = averagePoint(from: pupil, imageSize: imageSize), eye.pointCount > 0 else { return nil }
        let points = eye.pointsInImage(imageSize: imageSize)
        guard let minX = points.map(\.x).min(), let maxX = points.map(\.x).max(),
              let minY = points.map(\.y).min(), let maxY = points.map(\.y).max(),
              maxX > minX, maxY > minY else { return nil }
        return DiagnosticMeasurement(
            x: ((pupilPoint.x - minX) / (maxX - minX)) * 2 - 1,
            y: 1 - ((pupilPoint.y - minY) / (maxY - minY)) * 2
        )
    }

    private func averagePoint(from region: VNFaceLandmarkRegion2D, imageSize: CGSize) -> CGPoint? {
        guard region.pointCount > 0 else { return nil }
        let points = region.pointsInImage(imageSize: imageSize)
        guard !points.isEmpty else { return nil }
        let sum = points.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
        return CGPoint(x: sum.x / CGFloat(points.count), y: sum.y / CGFloat(points.count))
    }
}

extension DiagnosticMeasurementService: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        processFrame(sampleBuffer)
    }
}

private final class ActiveWindow {
    let target: CalibrationTarget
    var fullImageSamples: [DiagnosticMeasurement] = []
    var fullImageUnavailableCount = 0
    var eyeRelativeSamples: [DiagnosticMeasurement] = []
    var eyeRelativeUnavailableCount = 0

    init(target: CalibrationTarget) {
        self.target = target
    }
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

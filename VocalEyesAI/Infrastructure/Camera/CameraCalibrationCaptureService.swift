import AVFoundation
import CoreMedia
import Foundation
import ImageIO
import UIKit
import Vision

enum CameraCaptureError: Error {
    case permissionDenied
    case cameraUnavailable
    case configurationFailed
    case captureAlreadyRunning
    case noValidSamples
    case observationStreamNotRunning
}

final class CameraCalibrationCaptureService: NSObject, CalibrationCapturing, CameraObservationStreaming, GazeInputStreaming, CameraPreviewProviding, @unchecked Sendable {
    private let captureQueue = DispatchQueue(
        label: "com.uedasoft.vocaleyes.camera-capture",
        qos: .userInitiated
    )

    private let session = AVCaptureSession()
    private let videoOutput = AVCaptureVideoDataOutput()
    private(set) var previewLayer: AVCaptureVideoPreviewLayer
    private var isConfigured = false
    private var activeCapture: ActiveCapture?
    private var observationContinuation: AsyncStream<CameraPreviewFrame>.Continuation?
    private var restingFaceCenter: NormalizedPoint?

    override init() {
        previewLayer = AVCaptureVideoPreviewLayer(session: session)
        super.init()
        previewLayer.videoGravity = .resizeAspectFill
    }

    func startObservationStream() async throws -> AsyncStream<CameraPreviewFrame> {
        try await requestCameraAccess()

        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<AsyncStream<CameraPreviewFrame>, Error>) in
            captureQueue.async {
                do {
                    try self.configureIfNeeded()
                    guard self.observationContinuation == nil else {
                        throw CameraCaptureError.captureAlreadyRunning
                    }

                    let stream = AsyncStream<CameraPreviewFrame> { streamContinuation in
                        self.observationContinuation = streamContinuation
                        streamContinuation.onTermination = { @Sendable [weak self] _ in
                            self?.stopObservationStream()
                        }
                    }

                    self.updatePreviewConnection()
                    if !self.session.isRunning {
                        self.session.startRunning()
                    }
                    continuation.resume(returning: stream)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func stopObservationStream() {
        captureQueue.async {
            self.activeCapture = nil
            self.observationContinuation?.finish()
            self.observationContinuation = nil
            self.session.stopRunning()
        }
    }

    func setRestingFaceReference(_ point: NormalizedPoint?) {
        captureQueue.async {
            self.restingFaceCenter = point
        }
    }

    func startGazeStream() async throws -> AsyncStream<GazeInput> {
        let observations = try await startObservationStream()
        return AsyncStream { continuation in
            let task = Task {
                var sequence = 0
                for await frame in observations {
                    sequence += 1
                    let measurement = frame.status == .tracking ? frame.eyeRelativeMeasurement : nil
                    continuation.yield(GazeInput(
                        measurement: measurement,
                        availability: measurement == nil ? .unavailable : .usable,
                        sampleSequence: sequence,
                        timestamp: frame.timestamp
                    ))
                }
                continuation.finish()
            }
            continuation.onTermination = { @Sendable [weak self] _ in
                task.cancel()
                self?.stopGazeStream()
            }
        }
    }

    func stopGazeStream() {
        stopObservationStream()
    }

    func startCapture(
        target: CalibrationTarget
    ) async throws -> any CalibrationCaptureSession {
        try await requestCameraAccess()

        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<any CalibrationCaptureSession, Error>) in
            captureQueue.async {
                do {
                    try self.configureIfNeeded()
                    guard self.activeCapture == nil else {
                        throw CameraCaptureError.captureAlreadyRunning
                    }
                    self.activeCapture = ActiveCapture(target: target)
                    self.updatePreviewConnection()
                    if !self.session.isRunning {
                        self.session.startRunning()
                    }
                    continuation.resume(
                        returning: CameraCalibrationCaptureSession(
                            service: self,
                            target: target
                        )
                    )
                } catch {
                    continuation.resume(throwing: error)
                }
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
            guard granted else { throw CameraCaptureError.permissionDenied }
        case .denied, .restricted:
            throw CameraCaptureError.permissionDenied
        @unknown default:
            throw CameraCaptureError.permissionDenied
        }
    }

    private func configureIfNeeded() throws {
        guard !isConfigured else { return }

        guard let camera = AVCaptureDevice.default(
            .builtInWideAngleCamera,
            for: .video,
            position: .front
        ) else {
            throw CameraCaptureError.cameraUnavailable
        }

        let input = try AVCaptureDeviceInput(device: camera)
        guard session.canAddInput(input), session.canAddOutput(videoOutput) else {
            throw CameraCaptureError.configurationFailed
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

    private var currentOrientation: CameraLandscapeOrientation {
        UIDevice.current.orientation == .landscapeLeft
            ? .landscapeLeft
            : .landscapeRight
    }

    fileprivate func finishCapture(target: CalibrationTarget) async throws -> CalibrationCapture {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<CalibrationCapture, Error>) in
            captureQueue.async {
                guard let activeCapture = self.activeCapture,
                      activeCapture.target == target else {
                    continuation.resume(throwing: CameraCaptureError.captureAlreadyRunning)
                    return
                }

                self.activeCapture = nil
                guard !activeCapture.samples.isEmpty else {
                    continuation.resume(throwing: CameraCaptureError.noValidSamples)
                    return
                }

                let meanX = activeCapture.samples.map(\.x).reduce(0, +)
                    / Double(activeCapture.samples.count)
                let meanY = activeCapture.samples.map(\.y).reduce(0, +)
                    / Double(activeCapture.samples.count)
                let dispersion = activeCapture.samples.reduce(0) { partial, sample in
                    partial + hypot(sample.x - meanX, sample.y - meanY)
                } / Double(activeCapture.samples.count)

                continuation.resume(returning: CalibrationCapture(
                    target: target,
                    validSampleCount: activeCapture.samples.count,
                    meanX: meanX,
                    meanY: meanY,
                    dispersion: dispersion
                ))
            }
        }
    }

    private func processFrame(_ sampleBuffer: CMSampleBuffer) {
        guard activeCapture != nil || observationContinuation != nil,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            return
        }

        let imageSize = CGSize(
            width: CVPixelBufferGetWidth(pixelBuffer),
            height: CVPixelBufferGetHeight(pixelBuffer)
        )
        let request = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(
            cvPixelBuffer: pixelBuffer,
            orientation: .up,
            options: [:]
        )

        do {
            try handler.perform([request])
        } catch {
            let frame = CameraObservationBuilder.makeFrame(
                orientation: currentOrientation,
                faceBounds: nil,
                leftEye: nil,
                rightEye: nil,
                leftPupil: nil,
                rightPupil: nil,
                fullImageMeasurement: nil,
                eyeRelativeMeasurement: nil,
                restingFaceCenter: restingFaceCenter
            )
            publish(frame)
            return
        }

        let observation = request.results?.first
        let landmarks = observation?.landmarks
        let faceBounds = observation.map {
            NormalizedRect(
                x: $0.boundingBox.minX,
                y: $0.boundingBox.minY,
                width: $0.boundingBox.width,
                height: $0.boundingBox.height
            )
        }
        let leftEye = landmarks?.leftEye.flatMap {
            normalizedAveragePoint(from: $0, imageSize: imageSize)
        }
        let rightEye = landmarks?.rightEye.flatMap {
            normalizedAveragePoint(from: $0, imageSize: imageSize)
        }
        let leftPupil = landmarks?.leftPupil.flatMap {
            normalizedAveragePoint(from: $0, imageSize: imageSize)
        }
        let rightPupil = landmarks?.rightPupil.flatMap {
            normalizedAveragePoint(from: $0, imageSize: imageSize)
        }
        let fullImage = measurement(
            leftPupil: leftPupil,
            rightPupil: rightPupil
        )
        let eyeRelative = relativeMeasurement(
            leftPupil: landmarks?.leftPupil,
            rightPupil: landmarks?.rightPupil,
            leftEye: landmarks?.leftEye,
            rightEye: landmarks?.rightEye,
            imageSize: imageSize
        )

        let frame = CameraObservationBuilder.makeFrame(
            orientation: currentOrientation,
            faceBounds: faceBounds,
            leftEye: leftEye,
            rightEye: rightEye,
            leftPupil: leftPupil,
            rightPupil: rightPupil,
            fullImageMeasurement: fullImage,
            eyeRelativeMeasurement: eyeRelative,
            restingFaceCenter: restingFaceCenter
        )
        publish(frame)
    }

    private func publish(_ frame: CameraPreviewFrame) {
        if frame.status == .tracking, let measurement = frame.eyeRelativeMeasurement {
            activeCapture?.samples.append(
                CGPoint(x: measurement.x, y: measurement.y)
            )
        }
        observationContinuation?.yield(frame)
    }

    private func normalizedAveragePoint(
        from region: VNFaceLandmarkRegion2D,
        imageSize: CGSize
    ) -> NormalizedPoint? {
        guard region.pointCount > 0 else { return nil }
        let points = region.pointsInImage(imageSize: imageSize)
        guard !points.isEmpty else { return nil }
        let sum = points.reduce(CGPoint.zero) {
            CGPoint(x: $0.x + $1.x, y: $0.y + $1.y)
        }
        let average = CGPoint(
            x: sum.x / CGFloat(points.count),
            y: sum.y / CGFloat(points.count)
        )
        return NormalizedPoint(
            x: average.x / imageSize.width,
            y: average.y / imageSize.height
        )
    }

    private func measurement(
        leftPupil: NormalizedPoint?,
        rightPupil: NormalizedPoint?
    ) -> DiagnosticMeasurement? {
        guard let leftPupil, let rightPupil else { return nil }
        return DiagnosticMeasurement(
            x: ((leftPupil.x * 2 - 1) + (rightPupil.x * 2 - 1)) / 2,
            y: ((1 - leftPupil.y * 2) + (1 - rightPupil.y * 2)) / 2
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
              let leftPoint = normalizedAveragePoint(from: leftPupil, imageSize: imageSize),
              let rightPoint = normalizedAveragePoint(from: rightPupil, imageSize: imageSize),
              let left = relativePoint(leftPoint, eye: leftEye, imageSize: imageSize),
              let right = relativePoint(rightPoint, eye: rightEye, imageSize: imageSize) else {
            return nil
        }
        return DiagnosticMeasurement(
            x: (left.x + right.x) / 2,
            y: (left.y + right.y) / 2
        )
    }

    private func normalizedBounds(
        of region: VNFaceLandmarkRegion2D,
        imageSize: CGSize
    ) -> NormalizedRect? {
        let points = region.pointsInImage(imageSize: imageSize)
        guard !points.isEmpty else { return nil }
        let xs = points.map { $0.x / imageSize.width }
        let ys = points.map { $0.y / imageSize.height }
        guard let minX = xs.min(), let maxX = xs.max(),
              let minY = ys.min(), let maxY = ys.max(),
              maxX > minX, maxY > minY else { return nil }
        return NormalizedRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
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
}

extension CameraCalibrationCaptureService: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        processFrame(sampleBuffer)
    }
}

private final class ActiveCapture {
    let target: CalibrationTarget
    var samples: [CGPoint] = []

    init(target: CalibrationTarget) {
        self.target = target
    }
}

private final class CameraCalibrationCaptureSession: CalibrationCaptureSession, @unchecked Sendable {
    private weak var service: CameraCalibrationCaptureService?
    private let target: CalibrationTarget

    init(service: CameraCalibrationCaptureService, target: CalibrationTarget) {
        self.service = service
        self.target = target
    }

    func finish() async throws -> CalibrationCapture {
        guard let service else { throw CameraCaptureError.configurationFailed }
        return try await service.finishCapture(target: target)
    }
}

import Foundation
import Observation

@MainActor
@Observable
final class AppCoordinator {
    enum Route: Equatable {
        case calibration
        case diagnostic
        case communication
    }

    private let profileStore: any CalibrationProfileStoring
    private let eyeTrackingService: CameraCalibrationCaptureService
    private let diagnosticService: DiagnosticMeasurementService

    private(set) var route: Route
    let calibrationViewModel: CalibrationViewModel
    let diagnosticViewModel: DiagnosticViewModel
    let vocalEyesViewModel: VocalEyesViewModel

    init(
        profileStore: any CalibrationProfileStoring = UserDefaultsCalibrationProfileStore()
    ) {
        self.profileStore = profileStore
        self.eyeTrackingService = CameraCalibrationCaptureService()
        self.diagnosticService = DiagnosticMeasurementService()
        self.route = profileStore.load() == nil ? .calibration : .communication
        self.calibrationViewModel = CalibrationViewModel(
            captureService: eyeTrackingService,
            previewService: eyeTrackingService,
            profileStore: profileStore,
            announcer: OfflineSpeechAnnouncer()
        )
        self.diagnosticViewModel = DiagnosticViewModel(
            service: diagnosticService,
            announcer: OfflineSpeechAnnouncer()
        )
        self.vocalEyesViewModel = VocalEyesViewModel()
    }

    func enterCommunication() {
        calibrationViewModel.stopPreviewTracking()

        guard profileStore.load() != nil else {
            return
        }

        route = .communication
    }

    func showCalibration() {
        diagnosticViewModel.stop()
        route = .calibration
    }

    func showDiagnostic() {
        diagnosticViewModel.stop()
        route = .diagnostic
    }

    func closeDiagnostic() {
        diagnosticViewModel.stop()
        route = .calibration
    }

    func resetCalibration() {
        profileStore.remove()
        calibrationViewModel.reset()
        route = .calibration
    }
}

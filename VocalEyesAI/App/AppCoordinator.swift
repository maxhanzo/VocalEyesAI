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
    let eyeTrackingService: CameraCalibrationCaptureService
    let diagnosticService: DiagnosticMeasurementService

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
        self.route = profileStore.load()?.isCompatibleWithCurrentRecognizer == true ? .communication : .calibration
        self.calibrationViewModel = CalibrationViewModel(
            plan: .standard,
            captureService: eyeTrackingService,
            observationService: eyeTrackingService,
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

        guard calibrationViewModel.profileWasSaved(), profileStore.load()?.isCompatibleWithCurrentRecognizer == true else {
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
        calibrationViewModel.reset()
        route = .calibration
    }
}

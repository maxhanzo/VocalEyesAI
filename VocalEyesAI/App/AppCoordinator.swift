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
    private var routeBeforeDiagnostic: Route = .calibration
    let calibrationViewModel: CalibrationViewModel
    let diagnosticViewModel: DiagnosticViewModel
    let vocalEyesViewModel: VocalEyesViewModel
    let handsFreeInputCoordinator: HandsFreeInputCoordinator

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
        self.vocalEyesViewModel = VocalEyesViewModel()
        self.diagnosticViewModel = DiagnosticViewModel(
            service: diagnosticService,
            announcer: OfflineSpeechAnnouncer(),
            profileStore: profileStore,
            boardViewModel: vocalEyesViewModel
        )
        self.handsFreeInputCoordinator = HandsFreeInputCoordinator(
            viewModel: vocalEyesViewModel,
            gazeService: eyeTrackingService,
            profileStore: profileStore
        )
    }

    func enterCommunication() {
        calibrationViewModel.stopPreviewTracking()

        guard calibrationViewModel.profileWasSaved(), profileStore.load()?.isCompatibleWithCurrentRecognizer == true else {
            return
        }

        route = .communication
        handsFreeInputCoordinator.start()
    }

    func showCalibration() {
        handsFreeInputCoordinator.stop()
        diagnosticViewModel.stop()
        route = .calibration
    }

    func showDiagnostic() {
        routeBeforeDiagnostic = route
        handsFreeInputCoordinator.stop()
        diagnosticViewModel.stop()
        route = .diagnostic
    }

    func closeDiagnostic() {
        diagnosticViewModel.stop()
        route = routeBeforeDiagnostic
        if route == .communication {
            handsFreeInputCoordinator.start()
        }
    }

    func resetCalibration() {
        handsFreeInputCoordinator.stop()
        calibrationViewModel.reset()
        route = .calibration
    }
}

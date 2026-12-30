import SwiftUI

struct ContentView: View {
    @State private var coordinator = AppCoordinator()

    var body: some View {
        Group {
            switch coordinator.route {
            case .calibration:
                NavigationStack {
                    CalibrationView(
                        viewModel: coordinator.calibrationViewModel,
                        cameraPreviewProvider: coordinator.eyeTrackingService,
                        onCalibrationFinished: coordinator.enterCommunication,
                        onOpenDiagnostic: coordinator.showDiagnostic
                    )
                }

            case .diagnostic:
                DiagnosticView(
                    viewModel: coordinator.diagnosticViewModel,
                    previewProvider: coordinator.diagnosticService,
                    onClose: coordinator.closeDiagnostic,
                    handsFreeDiagnostic: coordinator.handsFreeInputCoordinator
                )

            case .communication:
                VocalEyesView(
                    viewModel: coordinator.vocalEyesViewModel,
                    onOpenCalibration: coordinator.resetCalibration,
                    onOpenDiagnostic: coordinator.showDiagnostic,
                    onConfirm: coordinator.handsFreeInputCoordinator.confirm,
                    onStartGaze: coordinator.handsFreeInputCoordinator.start,
                    onStopGaze: coordinator.handsFreeInputCoordinator.stop,
                    handsFreeDiagnostic: coordinator.handsFreeInputCoordinator
                )
            }
        }
    }
}

#Preview {
    ContentView()
}

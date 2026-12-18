import SwiftUI

struct ContentView: View {
    @State private var coordinator = AppCoordinator()

    var body: some View {
        Group {
            switch coordinator.route {
            case .calibration:
                CalibrationView(
                    viewModel: coordinator.calibrationViewModel,
                    onCalibrationFinished: coordinator.enterCommunication,
                    onOpenDiagnostic: coordinator.showDiagnostic
                )

            case .diagnostic:
                DiagnosticView(
                    viewModel: coordinator.diagnosticViewModel,
                    onClose: coordinator.closeDiagnostic
                )

            case .communication:
                VocalEyesView(
                    viewModel: coordinator.vocalEyesViewModel,
                    onOpenCalibration: coordinator.resetCalibration
                )
            }
        }
    }
}

#Preview {
    ContentView()
}

import SwiftUI

struct VocalEyesView: View {
    @ObservedObject var viewModel: VocalEyesViewModel
    let onOpenCalibration: () -> Void

    var body: some View {
        VStack(spacing: 4) {
            Button(action: onOpenCalibration) {
                Label("Calibrate", systemImage: "scope")
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            .controlSize(.small)
            .frame(maxWidth: .infinity, alignment: .trailing)

            HStack(alignment: .top, spacing: 6) {
                JoystickView(selection: viewModel.selection, look: viewModel.look, confirm: viewModel.confirm)
                LetterGridView(selection: viewModel.selection)
            }

            ComposerBar(text: viewModel.composedText, onBackspace: viewModel.backspace,
                        onSpeak: viewModel.speak, onSpace: viewModel.space)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Color.white.ignoresSafeArea())
    }
}

#Preview(traits: .landscapeLeft) {
    VocalEyesView(viewModel: VocalEyesViewModel(), onOpenCalibration: {})
}

import SwiftUI

struct JoystickView: View {
    let selection: VocalEyesViewModel.Selection
    let look: (EyeMovement) -> Void
    let confirm: () -> Void

    var body: some View {
        VStack(spacing: 4) {
            Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow {
                    arrow("↖", "Upper left", .upperLeft)
                    arrow("↑", "Up", .up)
                    arrow("↗", "Upper right", .upperRight)
                }
                GridRow {
                    arrow("←", "Left", .left)
                    Button(action: confirm) { Text("●").frame(width: 28, height: 32) }
                        .accessibilityLabel("Confirm selection")
                    arrow("→", "Right", .right)
                }
                GridRow {
                    arrow("↙", "Lower left", .lowerLeft)
                    arrow("↓", "Down", .down)
                    arrow("↘", "Lower right", .lowerRight)
                }
            }
            if case .choosingLetter = selection {
                Button(action: confirm) { Image(systemName: "checkmark") }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .disabled(selection.letter == nil)
                    .accessibilityLabel("Confirm letter")
            }
        }
    }

    private func arrow(_ glyph: String, _ label: String, _ direction: EyeMovement) -> some View {
        Button { look(direction) } label: {
            Text(glyph).font(.system(size: 20)).frame(width: 28, height: 32)
        }
        .accessibilityLabel(Text(label))
    }
}

import SwiftUI

struct ComposerBar: View {
    let text: String
    let onBackspace: () -> Void
    let onSpeak: () -> Void
    let onSpace: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button("␣", action: onSpace)
                .tint(.gray)
                .accessibilityLabel("Insert space")
            Text(text.isEmpty ? " " : text)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.black)
                .lineLimit(2)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
            Button(action: onBackspace) { Image(systemName: "delete.left") }
                .tint(.red)
                .accessibilityLabel("Backspace")
                .disabled(text.isEmpty)
            Button(action: onSpeak) { Image(systemName: "speaker.wave.2.fill") }
                .tint(.blue)
                .accessibilityLabel("Speak composed text")
                .disabled(text.isEmpty)
        }
        .buttonStyle(.borderedProminent)
    }
}

import SwiftUI

struct LetterGridView: View {
    let selection: VocalEyesViewModel.Selection

    var body: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow {
                block(.upperLeft, color: .pink)
                block(.upperMiddle, color: .blue)
                block(.upperRight, color: .red)
            }
            GridRow {
                block(.lowerLeft, color: .blue)
                block(.lowerMiddle, color: .yellow)
                block(.lowerRight, color: .purple)
            }
        }
        .background(.green)
    }

    private func block(_ position: BeckerBoard.BlockPosition, color: Color) -> some View {
        GeometryReader { geometry in
            let size = geometry.size
            let letters = position.letters
            ZStack {
                Color.white
                if selection.block == position {
                    RoundedRectangle(cornerRadius: 16).fill(.orange.opacity(0.25))
                }
                ForEach(EyeMovement.allCases, id: \.self) { direction in
                    if let letter = letters[direction] {
                        let point = location(for: direction)
                        let height = size.height / 3
                        Text(String(letter))
                            .font(.system(size: min(42, height * 0.85), weight: .bold))
                            .foregroundStyle(letter == "Y" || letter == "Z" ? Color.pink : color)
                            .frame(width: min(50, size.width / 3), height: height)
                            .overlay {
                                if selection.letter == letter {
                                    RoundedRectangle(cornerRadius: 8)
                                        .strokeBorder(.black, lineWidth: 4)
                                }
                            }
                            .position(x: size.width * point.x, y: size.height * point.y)
                    }
                }
            }
        }
    }

    private func location(for direction: EyeMovement) -> CGPoint {
        switch direction {
        case .up: CGPoint(x: 0.5, y: 1.0 / 6)
        case .left: CGPoint(x: 0.2, y: 0.5)
        case .right: CGPoint(x: 0.8, y: 0.5)
        case .lowerLeft: CGPoint(x: 0.2, y: 5.0 / 6)
        case .lowerRight: CGPoint(x: 0.8, y: 5.0 / 6)
        default: CGPoint(x: 0.5, y: 5.0 / 6)
        }
    }
}

enum BeckerBoard {
    enum BlockPosition: CaseIterable, Identifiable {
        case upperLeft, upperMiddle, upperRight
        case lowerLeft, lowerMiddle, lowerRight

        var id: Self { self }

        init?(direction: EyeMovement) {
            switch direction {
            case .upperLeft: self = .upperLeft
            case .up, .upperMiddle: self = .upperMiddle
            case .upperRight: self = .upperRight
            case .lowerLeft: self = .lowerLeft
            case .down, .lowerMiddle: self = .lowerMiddle
            case .lowerRight: self = .lowerRight
            default: return nil
            }
        }

        // Patient-side chart. Both rendering and selection read these positions.
        var letters: [EyeMovement: Character] {
            switch self {
            case .upperLeft: [.up: "B", .left: "A", .right: "C", .down: "D"]
            case .upperMiddle: [.up: "F", .left: "E", .right: "G", .down: "H"]
            case .upperRight: [.up: "J", .left: "I", .right: "K", .down: "L"]
            case .lowerLeft: [.up: "N", .left: "M", .right: "O", .down: "P"]
            case .lowerMiddle: [.up: "R", .left: "Q", .right: "S", .down: "T"]
            case .lowerRight: [.up: "V", .left: "U", .right: "W", .lowerLeft: "Y", .down: "X", .lowerRight: "Z"]
            }
        }
    }
}

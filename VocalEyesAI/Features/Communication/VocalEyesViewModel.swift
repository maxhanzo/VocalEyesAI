import Combine
import Foundation

@MainActor
final class VocalEyesViewModel: ObservableObject {
    enum Selection: Equatable {
        case choosingBlock(BeckerBoard.BlockPosition?)
        case choosingLetter(BeckerBoard.BlockPosition, Character?)

        var block: BeckerBoard.BlockPosition? {
            switch self {
            case .choosingBlock(let candidate): candidate
            case .choosingLetter(let confirmed, _): confirmed
            }
        }

        var letter: Character? {
            if case .choosingLetter(_, let candidate) = self { return candidate }
            return nil
        }
    }

    @Published private(set) var selection: Selection = .choosingBlock(nil)
    @Published private(set) var composedText = "" {
        didSet { pendingSpeech?.cancel() }
    }

    private let speaker: OfflineSpeechAnnouncer
    private var pendingSpeech: Task<Void, Never>?

    convenience init() {
        self.init(speaker: OfflineSpeechAnnouncer())
    }

    init(speaker: OfflineSpeechAnnouncer) {
        self.speaker = speaker
    }

    func look(_ direction: EyeMovement) {
        switch selection {
        case .choosingBlock:
            if let block = BeckerBoard.BlockPosition(direction: direction) {
                selection = .choosingBlock(block)
            }
        case .choosingLetter(let block, _):
            if let letter = block.letters[direction] {
                selection = .choosingLetter(block, letter)
            }
        }
    }

    func confirm() {
        switch selection {
        case .choosingBlock(let block?):
            selection = .choosingLetter(block, nil)
        case .choosingLetter(_, let letter?):
            composedText.append(letter)
            selection = .choosingBlock(nil)
        default:
            break
        }
    }

    func space() { composedText.append(" ") }

    func backspace() {
        guard !composedText.isEmpty else { return }
        composedText.removeLast()
    }

    func speak() {
        guard !composedText.isEmpty else { return }
        pendingSpeech?.cancel()
        let text = composedText
        pendingSpeech = Task { [weak self, speaker] in
            guard !Task.isCancelled, await speaker.speakToCompletion(text) else { return }
            do {
                try await Task.sleep(for: .seconds(2))
                self?.composedText = ""
            } catch { return }
        }
    }
}

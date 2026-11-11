import Foundation

enum WristGesture: String, CaseIterable, Identifiable {
    case left, right, up, down, twist

    var id: Self { self }

    var label: String {
        switch self {
        case .left: return "Flick left"
        case .right: return "Flick right"
        case .up: return "Flick up"
        case .down: return "Flick down"
        case .twist: return "Wrist twist"
        }
    }

    var symbol: String {
        switch self {
        case .left: return "arrow.left"
        case .right: return "arrow.right"
        case .up: return "arrow.up"
        case .down: return "arrow.down"
        case .twist: return "arrow.clockwise"
        }
    }

    var emoji: String {
        switch self {
        case .left: return "😂"
        case .right: return "❤️"
        case .up: return "👍"
        case .down: return "😢"
        case .twist: return "🎉"
        }
    }

    var emojiName: String {
        switch self {
        case .left: return "Face with tears of joy"
        case .right: return "Red heart"
        case .up: return "Thumbs up"
        case .down: return "Crying face"
        case .twist: return "Party popper"
        }
    }
}

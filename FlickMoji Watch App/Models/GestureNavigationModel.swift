import Foundation
import Observation

enum NavigationGesture: String {
    case up, down, twist, back

    var label: String {
        switch self {
        case .up: return "Flick up"
        case .down: return "Flick down"
        case .twist: return "Twist"
        case .back: return "Held tilt"
        }
    }
}

struct EmojiCategory {
    let name: String
    let symbol: String
    let emojis: [EmojiChoice]

    static let all: [EmojiCategory] = [
        EmojiCategory(name: "Faces & emotions", symbol: "😀", emojis: [
            EmojiChoice(symbol: "😀", name: "Happy"), EmojiChoice(symbol: "😂", name: "Laughing"),
            EmojiChoice(symbol: "🥰", name: "Loved"), EmojiChoice(symbol: "😢", name: "Sad"),
            EmojiChoice(symbol: "😮", name: "Surprised"), EmojiChoice(symbol: "😎", name: "Cool")
        ]),
        EmojiCategory(name: "People", symbol: "👋", emojis: [
            EmojiChoice(symbol: "👋", name: "Wave"), EmojiChoice(symbol: "👍", name: "Thumbs up"),
            EmojiChoice(symbol: "👏", name: "Applause"), EmojiChoice(symbol: "🙏", name: "Thanks"),
            EmojiChoice(symbol: "💪", name: "Strength"), EmojiChoice(symbol: "🤝", name: "Handshake")
        ]),
        EmojiCategory(name: "Food", symbol: "🍕", emojis: [
            EmojiChoice(symbol: "🍕", name: "Pizza"), EmojiChoice(symbol: "🍔", name: "Burger"),
            EmojiChoice(symbol: "☕️", name: "Coffee"), EmojiChoice(symbol: "🎂", name: "Cake"),
            EmojiChoice(symbol: "🍎", name: "Apple"), EmojiChoice(symbol: "🍜", name: "Noodles")
        ]),
        EmojiCategory(name: "Activities", symbol: "🎉", emojis: [
            EmojiChoice(symbol: "🎉", name: "Celebration"), EmojiChoice(symbol: "⚽️", name: "Football"),
            EmojiChoice(symbol: "🏃", name: "Running"), EmojiChoice(symbol: "🎮", name: "Gaming"),
            EmojiChoice(symbol: "🎵", name: "Music"), EmojiChoice(symbol: "🏆", name: "Trophy")
        ]),
        EmojiCategory(name: "Travel", symbol: "✈️", emojis: [
            EmojiChoice(symbol: "✈️", name: "Plane"), EmojiChoice(symbol: "🚗", name: "Car"),
            EmojiChoice(symbol: "🏠", name: "Home"), EmojiChoice(symbol: "🏖️", name: "Beach"),
            EmojiChoice(symbol: "🚆", name: "Train"), EmojiChoice(symbol: "🌍", name: "World")
        ]),
        EmojiCategory(name: "Symbols", symbol: "❤️", emojis: [
            EmojiChoice(symbol: "❤️", name: "Heart"), EmojiChoice(symbol: "✅", name: "Yes"),
            EmojiChoice(symbol: "❌", name: "No"), EmojiChoice(symbol: "💯", name: "Hundred"),
            EmojiChoice(symbol: "🔥", name: "Fire"), EmojiChoice(symbol: "⭐️", name: "Star")
        ])
    ]
}

@MainActor
@Observable
final class GestureNavigationModel {
    enum Stage {
        case messages, categories, emojis, confirmation, completed
    }

    private(set) var stage: Stage = .messages
    private(set) var scenarioIndex = 0
    private(set) var categoryIndex = 0
    private(set) var emojiIndex = 0
    private(set) var feedbackCount = 0
    private(set) var confirmationCount = 0
    private(set) var notice: String?

    var scenario: MessageScenario { MessageScenario.examples[scenarioIndex] }
    var categories: [EmojiCategory] {
        [EmojiCategory(name: "Suggested replies", symbol: "💬", emojis: scenario.suggestions)] + EmojiCategory.all
    }
    var category: EmojiCategory { categories[categoryIndex] }
    var isAllEmojisOption: Bool {
        categoryIndex == 0 && emojiIndex == category.emojis.count
    }
    var browseCount: Int { category.emojis.count + (categoryIndex == 0 ? 1 : 0) }
    var emoji: EmojiChoice {
        isAllEmojisOption ? EmojiChoice(symbol: "▦", name: "All emojis") : category.emojis[emojiIndex]
    }
    var title: String {
        switch stage {
        case .messages: return "Messages"
        case .categories: return "Categories"
        case .emojis: return category.name
        case .confirmation: return "Confirm reaction"
        case .completed: return "Confirmed"
        }
    }
    var hint: String {
        switch stage {
        case .messages: return "↑ previous · ↓ next example\nTwist for suggestions"
        case .categories: return "↑ previous · ↓ next\nTwist to open\nHold tilt for messages"
        case .emojis: return "↑ previous · ↓ next\nTwist to select\nHold tilt for all categories"
        case .confirmation: return "Twist again to confirm\n↓ to browse · Hold tilt to cancel"
        case .completed: return "↓ next message · Twist to browse\nHold tilt for categories"
        }
    }

    func openSuggestions(for index: Int) {
        scenarioIndex = max(0, min(index, MessageScenario.examples.count - 1))
        categoryIndex = 0
        emojiIndex = 0
        stage = .emojis
        notice = nil
    }

    func receive(_ gesture: NavigationGesture) {
        notice = nil
        switch (stage, gesture) {
        case (.messages, .up), (.messages, .down):
            changeScenario(by: gesture == .up ? -1 : 1)
        case (.messages, .twist):
            categoryIndex = 0
            emojiIndex = 0
            stage = .emojis
        case (.messages, .back): return
        case (.categories, .up), (.categories, .down):
            categoryIndex = wrapped(categoryIndex + (gesture == .up ? -1 : 1), count: categories.count)
            emojiIndex = 0
        case (.categories, .twist): stage = .emojis
        case (.categories, .back): stage = .messages
        case (.emojis, .up), (.emojis, .down):
            emojiIndex = wrapped(emojiIndex + (gesture == .up ? -1 : 1), count: browseCount)
        case (.emojis, .twist):
            if isAllEmojisOption {
                categoryIndex = 1
                emojiIndex = 0
                stage = .categories
            } else {
                stage = .confirmation
            }
        case (.emojis, .back): stage = .categories
        case (.confirmation, .twist):
            stage = .completed
            confirmationCount += 1
        case (.confirmation, .down), (.confirmation, .back):
            stage = .emojis
            notice = "Selection cancelled"
        case (.completed, .twist): stage = .emojis
        case (.completed, .down):
            changeScenario(by: 1)
            stage = .messages
        case (.completed, .back): stage = .categories
        default: return
        }
        feedbackCount += 1
    }

    private func changeScenario(by offset: Int) {
        scenarioIndex = wrapped(scenarioIndex + offset, count: MessageScenario.examples.count)
        categoryIndex = 0
        emojiIndex = 0
    }

    private func wrapped(_ index: Int, count: Int) -> Int {
        (index + count) % count
    }
}

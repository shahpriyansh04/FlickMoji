import Foundation

struct EmojiChoice {
    let symbol: String
    let name: String
}

/// Scripted presentation scenarios, not predictions from a trained model.
struct MessageScenario {
    let title: String
    let message: String
    let suggestions: [EmojiChoice]

    static let examples: [MessageScenario] = [
        MessageScenario(title: "Celebration", message: "Congratulations on your new job!", suggestions: [
            EmojiChoice(symbol: "🎉", name: "Celebration"),
            EmojiChoice(symbol: "👏", name: "Applause"),
            EmojiChoice(symbol: "🥳", name: "Party face"),
            EmojiChoice(symbol: "❤️", name: "Heart")
        ]),
        MessageScenario(title: "Lunch plans", message: "Want to grab pizza for lunch?", suggestions: [
            EmojiChoice(symbol: "🍕", name: "Pizza"),
            EmojiChoice(symbol: "😋", name: "Yum"),
            EmojiChoice(symbol: "👍", name: "Thumbs up"),
            EmojiChoice(symbol: "🍔", name: "Burger")
        ]),
        MessageScenario(title: "Affection", message: "I miss you. Can't wait to see you!", suggestions: [
            EmojiChoice(symbol: "❤️", name: "Heart"),
            EmojiChoice(symbol: "🥰", name: "Loved"),
            EmojiChoice(symbol: "🤗", name: "Hug"),
            EmojiChoice(symbol: "😘", name: "Kiss")
        ])
    ]
}

struct NotificationResponseRecord: Codable, Identifiable {
    let id: String
    let sender: String
    let message: String
    let response: String
    let isReaction: Bool
    let date: Date
}

struct CompanionRequest: Codable, Identifiable {
    let id: String
    let sender: String
    let message: String
    let scenarioIndex: Int
    let delay: TimeInterval
    let createdAt: Date
}

struct CompanionReceipt: Codable {
    let id: String
    let scheduled: Bool
    let detail: String
}

struct CompanionEnvelope: Codable {
    var request: CompanionRequest?
    var receipt: CompanionReceipt?
    var response: NotificationResponseRecord?
}

struct PhoneMessageRecord: Codable, Identifiable {
    let request: CompanionRequest
    var status: String
    var detail: String?
    var response: String?
    var id: String { request.id }
}

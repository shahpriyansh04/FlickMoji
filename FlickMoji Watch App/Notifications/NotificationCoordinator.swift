import Foundation
import Observation
import UserNotifications

struct NotificationMessage: Identifiable {
    let id: String
    let sender: String
    let body: String
    let scenarioIndex: Int
}

/// Installed at app launch so notification actions also work on a cold start.
@MainActor
@Observable
final class NotificationCoordinator: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationCoordinator()
    var activeReaction: NotificationMessage?
    private(set) var responses: [NotificationResponseRecord] = []
    private static let responsesKey = "flickmoji.notificationResponses.v1"

    private override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: Self.responsesKey),
           let saved = try? JSONDecoder().decode([NotificationResponseRecord].self, from: data) {
            responses = saved
        }
    }

    func configure() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let reply = UNTextInputNotificationAction(
            identifier: ReactionNotifications.replyAction,
            title: "Reply",
            options: [],
            textInputButtonTitle: "Send",
            textInputPlaceholder: "Your reply"
        )
        let react = UNNotificationAction(
            identifier: ReactionNotifications.reactAction,
            title: "React",
            options: [.foreground]
        )
        center.setNotificationCategories([
            UNNotificationCategory(identifier: ReactionNotifications.category,
                                   actions: [reply, react], intentIdentifiers: [])
        ])
    }

    func save(_ response: String, for message: NotificationMessage, isReaction: Bool) {
        let response = response.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !response.isEmpty else { return }
        let record = NotificationResponseRecord(id: message.id, sender: message.sender,
                                                message: message.body, response: response,
                                                isReaction: isReaction, date: Date())
        responses.removeAll { $0.id == message.id }
        responses.insert(record, at: 0)
        responses = Array(responses.prefix(20))
        if let data = try? JSONEncoder().encode(responses) {
            UserDefaults.standard.set(data, forKey: Self.responsesKey)
        }
        if isReaction { UserDefaults.standard.set(response, forKey: "lastNotificationReaction") }
        CompanionConnectivity.shared.sendResponse(record)
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [message.id])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let content = response.notification.request.content
        guard content.categoryIdentifier == ReactionNotifications.category else { return }
        let identifier = response.notification.request.identifier
        let sender = content.title
        let body = content.body
        let index = content.userInfo["scenarioIndex"] as? Int ?? 0
        let action = response.actionIdentifier
        let reply = (response as? UNTextInputNotificationResponse)?.userText
        await MainActor.run {
            let message = NotificationMessage(id: identifier, sender: sender, body: body,
                                              scenarioIndex: max(0, min(index, MessageScenario.examples.count - 1)))
            if action == ReactionNotifications.reactAction {
                self.activeReaction = message
            } else if action == ReactionNotifications.replyAction, let reply {
                self.save(reply, for: message, isReaction: false)
            }
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}

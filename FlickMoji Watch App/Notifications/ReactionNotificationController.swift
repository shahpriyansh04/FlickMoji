import SwiftUI
import UserNotifications

/// watchOS renders the registered Reply and React actions beneath this content.
final class ReactionNotificationController: WKUserNotificationHostingController<ReactionNotificationView> {
    private var request: UNNotificationRequest?

    override var body: ReactionNotificationView {
        ReactionNotificationView(request: request)
    }

    override func didReceive(_ notification: UNNotification) {
        request = notification.request
    }
}

struct ReactionNotificationView: View {
    let request: UNNotificationRequest?

    @ViewBuilder
    var body: some View {
        if let request {
            notificationContent(sender: request.content.title, message: request.content.body)
                .id(request.identifier)
        }
    }

    private func notificationContent(sender: String, message: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(String(sender.prefix(1)).uppercased())
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(FlickMojiStyle.ink)
                    .frame(width: 30, height: 30)
                    .background(FlickMojiStyle.accent, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(sender)
                        .font(.system(.headline, design: .rounded))
                }
            }
            Text(message)
                .font(.system(.body, design: .rounded))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 6)
    }
}

/// Foreground destination of the native React notification action.
struct NotificationReactionView: View {
    let message: NotificationMessage
    var onClose: (() -> Void)? = nil
    @State private var savedEmoji: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 6) {
                if let savedEmoji {
                    ScrollView {
                        VStack(spacing: 10) {
                            Text(savedEmoji)
                                .font(.system(size: 56))
                                .frame(height: 76)
                                .frame(maxWidth: .infinity)
                                .background {
                                    Circle()
                                        .fill(FlickMojiStyle.accent.opacity(0.12))
                                        .frame(width: 80, height: 80)
                                }
                            Text("Reaction sent")
                                .font(.system(.headline, design: .rounded, weight: .semibold))
                            Button("Done", action: close)
                                .buttonStyle(.borderedProminent)
                                .tint(FlickMojiStyle.accent)
                                .foregroundStyle(FlickMojiStyle.ink)
                        }
                        .padding(.vertical, 8)
                    }
                } else {
                    LiveGestureView(notificationScenarioIndex: message.scenarioIndex,
                                    notificationMessage: message.body) { emoji in
                        NotificationCoordinator.shared.save(emoji, for: message, isReaction: true)
                        savedEmoji = emoji
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(FlickMojiStyle.background.ignoresSafeArea())
            .navigationTitle(savedEmoji == nil ? message.sender : "Confirmed")
            .toolbar {
                if savedEmoji == nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel", action: close)
                    }
                }
            }
        }
        .sensoryFeedback(.success, trigger: savedEmoji)
    }

    private func close() {
        if let onClose { onClose() } else { dismiss() }
    }
}

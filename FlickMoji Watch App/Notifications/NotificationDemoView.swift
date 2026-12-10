import SwiftUI
import UserNotifications

/// Local notifications stay on the watch; no server or WhatsApp connection is used.
enum ReactionNotifications {
    nonisolated static let category = "FLICKMOJI_REACTION"
    nonisolated static let requestPrefix = "flickmoji-demo-message."
    nonisolated static let replyAction = "FLICKMOJI_REPLY"
    nonisolated static let reactAction = "FLICKMOJI_REACT"

    static func schedule(scenarioIndex: Int) async throws -> Bool {
        let center = UNUserNotificationCenter.current()
        let allowed = try await center.requestAuthorization(options: [.alert, .sound])
        guard allowed else { return false }
        NotificationCoordinator.shared.configure()
        let index = max(0, min(scenarioIndex, MessageScenario.examples.count - 1))
        let content = UNMutableNotificationContent()
        content.title = "Alex"
        content.body = MessageScenario.examples[index].message
        content.sound = .default
        content.categoryIdentifier = category
        content.userInfo = ["scenarioIndex": index]
        let request = UNNotificationRequest(
            identifier: requestPrefix + UUID().uuidString,
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false)
        )
        try await center.add(request)
        return true
    }
}

struct NotificationDemoView: View {
    @State private var scenarioIndex = 0
    @State private var status = ""
    @State private var isScheduling = false
    @State private var notifications = NotificationCoordinator.shared

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Picker("Choose a moment", selection: $scenarioIndex) {
                    ForEach(MessageScenario.examples.indices, id: \.self) { index in
                        Text(MessageScenario.examples[index].title).tag(index)
                    }
                }
                .pickerStyle(.navigationLink)
                VStack(spacing: 8) {
                    Text(MessageScenario.examples[scenarioIndex].suggestions[0].symbol)
                        .font(.system(size: 32))
                    Text(MessageScenario.examples[scenarioIndex].message)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .multilineTextAlignment(.center)
                }
                .padding(14)
                .frame(maxWidth: .infinity)
                .background(FlickMojiStyle.surface, in: RoundedRectangle(cornerRadius: 20))
                .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(FlickMojiStyle.border) }
                Button(action: scheduleNotification) {
                    Label(isScheduling ? "Scheduling…" : "Notify in 10 seconds", systemImage: "paperplane.fill")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .frame(maxWidth: .infinity, minHeight: 26)
                }
                .buttonStyle(.borderedProminent)
                .tint(FlickMojiStyle.accent)
                .foregroundStyle(FlickMojiStyle.ink)
                .disabled(isScheduling)
                if !status.isEmpty {
                    Text(status)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                Button(action: enableNotifications) {
                    Label("Enable notifications", systemImage: "bell.badge")
                        .font(.system(size: 11))
                }
                Button("Cancel scheduled messages", action: cancelScheduled)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                if let last = notifications.responses.first {
                    VStack(spacing: 6) {
                        Text("LATEST RESPONSE")
                            .font(.system(size: 8, weight: .bold, design: .rounded))
                            .tracking(1)
                            .foregroundStyle(FlickMojiStyle.accent)
                        Text(last.response)
                            .font(last.isReaction ? .largeTitle : .headline)
                        Text(last.message)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(FlickMojiStyle.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 18))
                }
            }
            .padding(.horizontal, 5)
            .padding(.bottom, 12)
        }
        .navigationTitle("Notifications")
        .background(FlickMojiStyle.background.ignoresSafeArea())
        .tint(FlickMojiStyle.accent)
    }

    private func enableNotifications() {
        Task {
            do {
                let allowed = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
                status = allowed ? "Notifications enabled." : "Enable FlickMoji notifications in watch Settings."
            } catch {
                status = error.localizedDescription
            }
        }
    }

    private func scheduleNotification() {
        isScheduling = true
        Task {
            defer { isScheduling = false }
            do {
                let allowed = try await ReactionNotifications.schedule(scenarioIndex: scenarioIndex)
                status = allowed
                    ? "Scheduled for 10 seconds."
                    : "Enable FlickMoji notifications in Settings."
            } catch {
                status = "Could not schedule: \(error.localizedDescription)"
            }
        }
    }

    private func cancelScheduled() {
        Task {
            let center = UNUserNotificationCenter.current()
            let requests = await center.pendingNotificationRequests()
            let ids = requests.map(\.identifier).filter {
                $0.hasPrefix(ReactionNotifications.requestPrefix) || $0 == "flickmoji-demo-message"
            }
            center.removePendingNotificationRequests(withIdentifiers: ids)
            status = "Cancelled."
        }
    }
}

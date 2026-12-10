import Foundation
import Observation
import WatchConnectivity
#if os(watchOS)
import WatchKit
import UserNotifications
#endif

@MainActor
@Observable
final class CompanionConnectivity: NSObject, WCSessionDelegate {
    static let shared = CompanionConnectivity()
    private(set) var connectionStatus = "Connecting to paired device…"
    private(set) var canSend = false
    private(set) var messages: [PhoneMessageRecord] = []
    private(set) var responses: [NotificationResponseRecord] = []
    @ObservationIgnored private var started = false
    @ObservationIgnored private var pendingPayloads: [Data] = UserDefaults.standard.array(forKey: "companion.outbox") as? [Data] ?? []
    @ObservationIgnored private var processingIDs: Set<String> = []
    @ObservationIgnored private var receivedReceipts: [String: CompanionReceipt] = [:]
    #if os(watchOS)
    @ObservationIgnored private var backgroundTasks: Set<WKWatchConnectivityRefreshBackgroundTask> = []
    @ObservationIgnored private var pendingObservation: NSKeyValueObservation?
    #endif

    private override init() {
        super.init()
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: "companion.messages"),
           let saved = try? JSONDecoder().decode([PhoneMessageRecord].self, from: data) { messages = saved }
        if let data = defaults.data(forKey: "companion.responses"),
           let saved = try? JSONDecoder().decode([NotificationResponseRecord].self, from: data) { responses = saved }
        if let data = defaults.data(forKey: "companion.receipts"),
           let saved = try? JSONDecoder().decode([String: CompanionReceipt].self, from: data) { receivedReceipts = saved }
    }

    func start() {
        guard WCSession.isSupported() else {
            connectionStatus = "Watch Connectivity is unavailable on this device."
            return
        }
        guard !started else { refreshStatus(); flushOutbox(); return }
        started = true
        let session = WCSession.default
        session.delegate = self
        #if os(watchOS)
        pendingObservation = session.observe(\.hasContentPending, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.completeBackgroundTasksIfReady() }
        }
        #endif
        session.activate()
    }

    func refreshStatus() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        canSend = session.activationState == .activated
        #if os(iOS)
        canSend = canSend && session.isPaired && session.isWatchAppInstalled
        if !session.isPaired { connectionStatus = "Pair an Apple Watch with this iPhone." }
        else if !session.isWatchAppInstalled { connectionStatus = "Install and open FlickMoji on your watch." }
        else if session.activationState != .activated { connectionStatus = "Connecting…" }
        else { connectionStatus = session.isReachable ? "Watch reachable · direct delivery available" : "Watch paired · messages will queue until watchOS delivers them" }
        #else
        connectionStatus = session.activationState == .activated ? "Phone connection ready" : "Connecting to phone…"
        #endif
    }

    func sendScenario(_ index: Int, delay: TimeInterval) {
        refreshStatus()
        guard canSend, MessageScenario.examples.indices.contains(index) else { return }
        let request = CompanionRequest(id: "flickmoji-phone." + UUID().uuidString,
                                       sender: "Alex", message: MessageScenario.examples[index].message,
                                       scenarioIndex: index, delay: delay, createdAt: Date())
        messages.insert(PhoneMessageRecord(request: request, status: "Queued for watch"), at: 0)
        messages = Array(messages.prefix(20))
        persist()
        transmit(CompanionEnvelope(request: request))
    }

    func sendResponse(_ response: NotificationResponseRecord) {
        start()
        transmit(CompanionEnvelope(response: response))
    }

    private func transmit(_ envelope: CompanionEnvelope) {
        guard WCSession.isSupported(), let data = try? JSONEncoder().encode(envelope) else { return }
        guard WCSession.default.activationState == .activated else {
            pendingPayloads.append(data)
            UserDefaults.standard.set(pendingPayloads, forKey: "companion.outbox")
            return
        }
        sendPayload(data)
    }

    private func flushOutbox() {
        guard WCSession.default.activationState == .activated else { return }
        for data in pendingPayloads { sendPayload(data) }
        pendingPayloads.removeAll()
        UserDefaults.standard.removeObject(forKey: "companion.outbox")
    }

    private func sendPayload(_ data: Data) {
        let payload: [String: Any] = ["flickmojiPayload": data]
        // Queue once for eventual delivery. A direct copy speeds up a reachable
        // session; stable message IDs prevent duplicate notifications/responses.
        WCSession.default.transferUserInfo(payload)
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(payload, replyHandler: nil, errorHandler: { _ in
                // The queued transfer remains pending if immediate delivery fails.
            })
        }
    }

    private func receive(_ data: Data) async {
        guard let envelope = try? JSONDecoder().decode(CompanionEnvelope.self, from: data) else { return }
        #if os(watchOS)
        if let request = envelope.request {
            await receiveRequest(request)
        }
        #else
        if let receipt = envelope.receipt,
           let index = messages.firstIndex(where: { $0.id == receipt.id }), messages[index].response == nil {
            messages[index].status = receipt.scheduled ? "Scheduled on watch" : "Watch could not notify"
            messages[index].detail = receipt.detail
        }
        if let response = envelope.response {
            if let existing = responses.first(where: { $0.id == response.id }), existing.date >= response.date { return }
            responses.removeAll { $0.id == response.id }
            responses.insert(response, at: 0)
            responses = Array(responses.sorted { $0.date > $1.date }.prefix(20))
            if let index = messages.firstIndex(where: { $0.id == response.id }) {
                messages[index].status = response.isReaction ? "Reaction received" : "Reply received"
                messages[index].response = response.response
                messages[index].detail = nil
            }
        }
        persist()
        #endif
    }

    #if os(watchOS)
    private func receiveRequest(_ request: CompanionRequest) async {
        if let receipt = receivedReceipts[request.id] {
            transmit(CompanionEnvelope(receipt: receipt))
            return
        }
        guard processingIDs.insert(request.id).inserted else { return }
        defer {
            processingIDs.remove(request.id)
            completeBackgroundTasksIfReady()
        }
        let receipt: CompanionReceipt
        do {
            guard Date().timeIntervalSince(request.createdAt) < 900 else {
                throw CompanionError.expired
            }
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
                throw CompanionError.permission
            }
            NotificationCoordinator.shared.configure()
            let content = UNMutableNotificationContent()
            content.title = request.sender
            content.body = request.message
            content.categoryIdentifier = ReactionNotifications.category
            content.sound = .default
            content.userInfo = ["scenarioIndex": max(0, min(request.scenarioIndex, MessageScenario.examples.count - 1))]
            let notification = UNNotificationRequest(identifier: request.id, content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, min(request.delay, 30)), repeats: false))
            try await UNUserNotificationCenter.current().add(notification)
            receipt = CompanionReceipt(id: request.id, scheduled: true, detail: "Notification scheduled. Raise your wrist to view it.")
        } catch {
            receipt = CompanionReceipt(id: request.id, scheduled: false, detail: error.localizedDescription)
        }
        receivedReceipts[request.id] = receipt
        // Bound deduplication history while keeping the newest request IDs.
        if receivedReceipts.count > 200 {
            receivedReceipts = [request.id: receipt]
        }
        if let data = try? JSONEncoder().encode(receivedReceipts) {
            UserDefaults.standard.set(data, forKey: "companion.receipts")
        }
        transmit(CompanionEnvelope(receipt: receipt))
    }

    func handleBackgroundTask(_ task: WKWatchConnectivityRefreshBackgroundTask) {
        backgroundTasks.insert(task)
        start()
        // Let already-dispatched receive callbacks start before checking completion.
        Task { @MainActor in
            await Task.yield()
            completeBackgroundTasksIfReady()
        }
    }

    private func completeBackgroundTasksIfReady() {
        guard WCSession.default.activationState == .activated,
              !WCSession.default.hasContentPending, processingIDs.isEmpty else { return }
        for task in backgroundTasks { task.setTaskCompletedWithSnapshot(false) }
        backgroundTasks.removeAll()
    }
    #endif

    private func persist() {
        if let data = try? JSONEncoder().encode(messages) { UserDefaults.standard.set(data, forKey: "companion.messages") }
        if let data = try? JSONEncoder().encode(responses) { UserDefaults.standard.set(data, forKey: "companion.responses") }
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let errorMessage = error?.localizedDescription
        Task { @MainActor in
            self.refreshStatus()
            self.flushOutbox()
            if let errorMessage { self.connectionStatus = errorMessage; self.canSend = false }
            #if os(watchOS)
            self.completeBackgroundTasksIfReady()
            #endif
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in self.refreshStatus() }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let data = userInfo["flickmojiPayload"] as? Data else { return }
        Task { @MainActor in await self.receive(data) }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let data = message["flickmojiPayload"] as? Data else { return }
        Task { @MainActor in await self.receive(data) }
    }

    nonisolated func session(_ session: WCSession, didFinish userInfoTransfer: WCSessionUserInfoTransfer, error: Error?) {
        guard let detail = error?.localizedDescription,
              let data = userInfoTransfer.userInfo["flickmojiPayload"] as? Data else { return }
        Task { @MainActor in
            #if os(iOS)
            if let envelope = try? JSONDecoder().decode(CompanionEnvelope.self, from: data),
               let request = envelope.request,
               let index = self.messages.firstIndex(where: { $0.id == request.id }),
               self.messages[index].status == "Queued for watch" {
                self.messages[index].status = "Transfer failed — send again"
                self.messages[index].detail = detail
                self.persist()
            }
            #else
            // Keep unsent acknowledgements/replies for the next app activation.
            self.pendingPayloads.append(data)
            UserDefaults.standard.set(self.pendingPayloads, forKey: "companion.outbox")
            #endif
        }
    }

    #if os(iOS)
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {
        Task { @MainActor in self.refreshStatus() }
    }

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in self.refreshStatus() }
    }
    #endif
}

#if os(watchOS)
private enum CompanionError: LocalizedError {
    case expired, permission
    var errorDescription: String? {
        switch self {
        case .expired: return "Message expired while queued. Send a new example from the phone."
        case .permission: return "Enable notifications in FlickMoji → Notification Demo on your watch, then send again."
        }
    }
}

final class CompanionWatchAppDelegate: NSObject, WKApplicationDelegate {
    func applicationDidFinishLaunching() {
        CompanionConnectivity.shared.start()
    }

    func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {
        for task in backgroundTasks {
            if let connectivityTask = task as? WKWatchConnectivityRefreshBackgroundTask {
                CompanionConnectivity.shared.handleBackgroundTask(connectivityTask)
            } else {
                task.setTaskCompletedWithSnapshot(false)
            }
        }
    }
}
#endif

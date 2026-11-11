import Foundation
import Observation

@MainActor
@Observable
final class EmojiSelectionModel {
    private(set) var selection: WristGesture?
    private(set) var confirmationCount = 0
    private(set) var message: String?
    private var receivedEventIDs: Set<UUID> = []

    /// Re-delivery and repeated selection do not emit another confirmation.
    @discardableResult
    func receive(_ event: GestureInputEvent) -> Bool {
        guard receivedEventIDs.insert(event.id).inserted else {
            message = "Duplicate input ignored."
            return false
        }
        guard event.gesture != selection else {
            message = "Already selected. Choose another gesture or reset."
            return false
        }
        selection = event.gesture
        confirmationCount += 1
        message = nil
        return true
    }

    func reset() {
        selection = nil
        message = nil
        // Keep event IDs for this session so stale events cannot select again.
    }
}

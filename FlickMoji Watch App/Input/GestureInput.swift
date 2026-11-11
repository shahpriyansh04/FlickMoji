import Foundation

/// Selection consumes events independently of buttons or motion hardware.
struct GestureInputEvent {
    let id: UUID
    let gesture: WristGesture

    init(id: UUID = UUID(), gesture: WristGesture) {
        self.id = id
        self.gesture = gesture
    }
}

protocol GestureInput {
    func event(for gesture: WristGesture) -> GestureInputEvent
}

/// Each deliberate button activation represents a simulated wrist gesture.
struct SimulatedGestureInput: GestureInput {
    /// Screen coordinates only: positive Y points down. No motion thresholds.
    func gesture(horizontal: Double, vertical: Double) -> WristGesture? {
        guard horizontal.isFinite, vertical.isFinite,
              abs(horizontal) != abs(vertical) else { return nil }
        if abs(horizontal) > abs(vertical) {
            return horizontal < 0 ? .left : .right
        }
        return vertical < 0 ? .up : .down
    }

    func event(for gesture: WristGesture) -> GestureInputEvent {
        GestureInputEvent(gesture: gesture)
    }
}

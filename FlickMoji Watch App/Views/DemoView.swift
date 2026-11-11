import Foundation
import SwiftUI

struct DemoView: View {
    @State private var model = EmojiSelectionModel()
    @State private var showsSwipeSimulator = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let input: any GestureInput = SimulatedGestureInput()

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Label("SIMULATED", systemImage: "hand.tap")
                    .font(.caption2.bold())
                    .foregroundStyle(.cyan)
                    .accessibilityLabel("Simulated input. Motion detection is not active.")
                selectionCard
                Button("Swipe simulator", systemImage: "hand.draw") {
                    showsSwipeSimulator = true
                }
                .tint(.cyan)
                .accessibilityHint("Open a pad for mouse or trackpad flick simulation")
                Text("Tap a gesture to simulate it.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                ForEach(WristGesture.allCases) { gesture in
                    Button {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                            model.receive(input.event(for: gesture))
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: gesture.symbol)
                                .frame(width: 20)
                                .foregroundStyle(.cyan)
                            Text(gesture.label)
                                .font(.body)
                            Spacer(minLength: 0)
                            Text(gesture.emoji)
                        }
                        .frame(minHeight: 36)
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Simulate \(gesture.label), select \(gesture.emojiName)")
                    .accessibilityAddTraits(model.selection == gesture ? .isSelected : [])
                    .accessibilityIdentifier("gesture.\(gesture.rawValue)")
                }
                if let message = model.message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                Button("Reset", systemImage: "arrow.counterclockwise") {
                    model.reset()
                }
                .disabled(model.selection == nil)
                .accessibilityHint("Clear the selected emoji and start again")
                .accessibilityIdentifier("selection.reset")
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 12)
        }
        .navigationTitle("Demo Mode")
        .sensoryFeedback(.success, trigger: model.confirmationCount)
        .sheet(isPresented: $showsSwipeSimulator) {
            GestureSimulatorView(model: model)
        }
    }

    private var selectionCard: some View {
        VStack(spacing: 6) {
            Text(model.selection?.emoji ?? "✦")
                .font(.system(size: 62))
                .minimumScaleFactor(0.6)
                .accessibilityLabel(model.selection?.emojiName ?? "No emoji selected")
            Text(model.selection?.label ?? "Ready to try?")
                .font(.headline)
                .multilineTextAlignment(.center)
            Label(model.selection == nil ? "Choose a gesture below" : "Selected", systemImage: model.selection == nil ? "hand.tap" : "checkmark.circle.fill")
                .font(.footnote)
                .foregroundStyle(model.selection == nil ? Color.secondary : Color.green)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(.cyan.opacity(0.1), in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(.cyan.opacity(0.3), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("selection.card")
    }
}

/// A separate surface keeps directional swipes from scrolling the demo list.
private struct GestureSimulatorView: View {
    let model: EmojiSelectionModel
    @Environment(\.dismiss) private var dismiss
    @GestureState private var isDragging = false
    @State private var translation: CGSize = .zero
    @State private var status = "Drag, then release"
    private let input = SimulatedGestureInput()

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                Text("SIMULATED INPUT")
                    .font(.caption2.bold())
                    .foregroundStyle(.cyan)
                Text(model.selection?.emoji ?? "✦")
                    .font(.system(size: 44))
                    .accessibilityLabel(model.selection?.emojiName ?? "No emoji selected")
                Text(model.selection?.label ?? "Swipe to select")
                    .font(.headline)
                    .multilineTextAlignment(.center)

                ZStack {
                    RoundedRectangle(cornerRadius: 18)
                        .fill(.cyan.opacity(0.15))
                    VStack(spacing: 6) {
                        Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                            .font(.title2)
                        Text(isDragging ? "Release to select" : "Swipe here")
                            .font(.footnote.bold())
                    }
                    .allowsHitTesting(false)
                }
                .frame(height: 100)
                .contentShape(Rectangle())
                .highPriorityGesture(
                    // A screen drag slop, in points; not a physical wrist threshold.
                    DragGesture(minimumDistance: 10)
                        .updating($isDragging) { _, active, _ in active = true }
                        .onChanged { value in translation = value.translation }
                        .onEnded { value in
                            translation = value.translation
                            guard let gesture = input.gesture(
                                horizontal: Double(translation.width),
                                vertical: Double(translation.height)
                            ) else {
                                status = "Ambiguous swipe. Try one direction."
                                return
                            }
                            let accepted = model.receive(input.event(for: gesture))
                            status = accepted ? "Selected: \(gesture.label)" : (model.message ?? "Input ignored")
                        }
                )
                .accessibilityLabel("Simulated flick pad")
                .accessibilityHint("Drag in one direction and release. Gesture buttons are also available in Demo Mode.")

                Text(String(format: "X: %+.0f pt   Y: %+.0f pt", Double(translation.width), Double(translation.height)))
                    .font(.caption2.monospacedDigit())
                Text(status)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                Button("Simulate twist", systemImage: "arrow.clockwise") {
                    translation = .zero
                    let accepted = model.receive(input.event(for: .twist))
                    status = accepted ? "Selected: Wrist twist" : (model.message ?? "Input ignored")
                }
                Button("Reset", systemImage: "arrow.counterclockwise") {
                    model.reset()
                    translation = .zero
                    status = "Drag, then release"
                }
                Text("Screen points only. No accelerometer or gyroscope data. Twist uses a button.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Done") { dismiss() }
            }
            .padding(.horizontal, 4)
        }
        .scrollDisabled(isDragging)
        .sensoryFeedback(.success, trigger: model.confirmationCount)
    }
}

#Preview {
    NavigationStack {
        DemoView()
    }
}

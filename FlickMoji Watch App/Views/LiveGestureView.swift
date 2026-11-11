import SwiftUI

struct LiveGestureView: View {
    @State private var model = GestureNavigationModel()
    @State private var input = MotionGestureInput()
    @State private var practiceStep = 0
    @State private var practiceMessage = ""
    @State private var practiceFeedback = 0
    @Environment(\.scenePhase) private var scenePhase

    private let practiceGestures: [NavigationGesture] = [
        .up, .up, .down, .down, .twist, .twist, // Two labeled examples per gesture.
        .up, .down, .twist, .back, .twist // Verify recognition before opening the picker.
    ]
    private var isPracticing: Bool { practiceStep < practiceGestures.count }

    var body: some View {
        VStack(spacing: 5) {
            Text(isPracticing ? "GESTURE CHECK" : model.title)
                .font(.caption2.bold())
                .foregroundStyle(.cyan)
                .lineLimit(2)
                .multilineTextAlignment(.center)
            if isPracticing {
                practiceContent
            } else if model.stage == .messages {
                messageContent
            } else {
                pickerContent
            }
            Text(input.status)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
            if input.tiltProgress > 0 {
                ProgressView(value: input.tiltProgress)
                    .tint(.orange)
                    .accessibilityLabel("Hold tilt progress")
            }
        }
        .padding(.horizontal, 5)
        .navigationBarBackButtonHidden()
        .sensoryFeedback(.selection, trigger: model.feedbackCount)
        .sensoryFeedback(.success, trigger: model.confirmationCount)
        .sensoryFeedback(.selection, trigger: practiceFeedback)
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            updateTrainingTarget()
            await input.run { gesture in
                receive(gesture)
            }
        }
    }

    private var practiceContent: some View {
        VStack(spacing: 5) {
            Text(practiceSymbol)
                .font(.system(size: 34))
                .accessibilityHidden(true)
            Text(practiceTitle)
                .font(.headline)
                .multilineTextAlignment(.center)
            Text(practiceInstruction)
                .font(.caption2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(input.lastIssue ?? (practiceMessage.isEmpty ? "Step \(practiceStep + 1) of \(practiceGestures.count)" : practiceMessage))
                .font(.caption2)
                .foregroundStyle(.cyan)
                .multilineTextAlignment(.center)
                .lineLimit(2)
            Text("Detected: \(input.lastDetected) · Mixed: \(input.rejectionCount)")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Text("\(input.diagnostic) · \(input.recognitionMilliseconds) ms")
                .font(.system(size: 9).monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private var messageContent: some View {
        VStack(spacing: 6) {
            Text("\(model.scenarioIndex + 1) / \(MessageScenario.examples.count) · \(model.scenario.title)")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text("“\(model.scenario.message)”")
                .font(.headline)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.8)
                .lineLimit(4)
            Text("Predefined demo suggestions")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            Text(model.hint)
                .font(.caption2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var pickerContent: some View {
        VStack(spacing: 5) {
            Text(model.stage == .categories ? model.category.symbol : model.emoji.symbol)
                .font(.system(size: 48))
                .accessibilityLabel(model.stage == .categories ? model.category.name : model.emoji.name)
            Text(model.stage == .categories ? model.category.name : model.emoji.name)
                .font(.headline)
                .multilineTextAlignment(.center)
                .lineLimit(2)
            if model.stage == .categories || model.stage == .emojis {
                Text(model.stage == .categories
                     ? "\(model.categoryIndex + 1) / \(model.categories.count) categories"
                     : "\(model.emojiIndex + 1) / \(model.category.emojis.count) emojis")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if model.stage == .emojis || model.stage == .confirmation || model.stage == .completed {
                Text("“\(model.scenario.message)”")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            Text(model.notice ?? model.hint)
                .font(.caption2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var expectedGesture: NavigationGesture {
        practiceGestures[min(practiceStep, practiceGestures.count - 1)]
    }

    private var practiceSymbol: String {
        switch expectedGesture {
        case .up: return "↑"
        case .down: return "↓"
        case .twist: return "↻"
        case .back: return "◩"
        }
    }

    private var practiceTitle: String {
        if practiceStep == practiceGestures.count - 1 { return "Twist to start" }
        return "\(practiceStep < 6 ? "Teach" : "Check"): \(expectedGesture.label)"
    }

    private var practiceInstruction: String {
        switch expectedGesture {
        case .up: return "Bend up comfortably, then return flat. No hard snap needed."
        case .down: return "Bend down comfortably, then return flat. Keep your forearm steady."
        case .twist: return "Keep your wrist straight. Briskly roll your forearm either way, then return flat."
        case .back: return "Slowly tilt about 40°. Hold for one second, then return flat."
        }
    }

    private func updateTrainingTarget() {
        input.train(isPracticing && (practiceStep < 6 || expectedGesture == .back) ? expectedGesture : nil)
    }

    private func receive(_ gesture: NavigationGesture) {
        if isPracticing {
            guard gesture == expectedGesture else {
                practiceMessage = "Detected \(gesture.label). Return flat and retry."
                return
            }
            practiceStep += 1
            practiceFeedback += 1
            practiceMessage = practiceStep < 6 ? "Example saved — return flat" : "Good — return flat briefly"
            updateTrainingTarget()
        } else if model.stage == .messages, gesture == .back {
            practiceStep = 0
            practiceMessage = ""
            input.recalibrate()
            updateTrainingTarget()
        } else {
            model.receive(gesture)
        }
    }

}

#Preview {
    NavigationStack {
        LiveGestureView()
    }
}

import SwiftUI

struct LiveGestureView: View {
    @State private var model = GestureNavigationModel()
    @State private var input = MotionGestureInput()
    @State private var practiceStep = 0
    @State private var practiceMessage = ""
    @State private var practiceFeedback = 0
    @State private var hasStarted = false
    private let recalibrateOnOpen: Bool
    private let notificationScenarioIndex: Int?
    private let notificationMessage: String?
    private let onConfirmed: ((String) -> Void)?

    init(recalibrateOnOpen: Bool = false, notificationScenarioIndex: Int? = nil, notificationMessage: String? = nil,
         onConfirmed: ((String) -> Void)? = nil) {
        self.recalibrateOnOpen = recalibrateOnOpen
        self.notificationScenarioIndex = notificationScenarioIndex
        self.notificationMessage = notificationMessage
        self.onConfirmed = onConfirmed
        let model = GestureNavigationModel()
        if let notificationScenarioIndex { model.openSuggestions(for: notificationScenarioIndex) }
        _model = State(initialValue: model)
    }
    @Environment(\.scenePhase) private var scenePhase

    private let practiceGestures: [NavigationGesture] = [
        .up, .up, .down, .down, .twist, .twist, // Two labeled examples per gesture.
        .up, .down, .twist, .back, .twist // Verify recognition before opening the picker.
    ]
    private var isPracticing: Bool { practiceStep < practiceGestures.count }

    private var shouldRunMotion: Bool {
        if notificationScenarioIndex != nil, model.stage == .completed { return false }
        // A sheet does not necessarily make its underlying scene inactive.
        // Only the visible notification picker should consume motion.
        if notificationScenarioIndex == nil, NotificationCoordinator.shared.activeReaction != nil { return false }
        return scenePhase == .active
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            screenContent(compact: false)
            screenContent(compact: true)
        }
        .padding(.horizontal, 5)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(FlickMojiStyle.background.ignoresSafeArea())
        .tint(FlickMojiStyle.accent)
        .navigationBarBackButtonHidden(notificationScenarioIndex != nil)
        .sensoryFeedback(.selection, trigger: model.feedbackCount)
        .sensoryFeedback(.success, trigger: model.confirmationCount)
        .sensoryFeedback(.selection, trigger: practiceFeedback)
        .task(id: shouldRunMotion) {
            guard shouldRunMotion else { return }
            if !hasStarted {
                if recalibrateOnOpen {
                    input.recalibrate()
                } else {
                    input.restoreSavedCalibration()
                }
                practiceStep = input.hasCalibration ? practiceGestures.count : 0
                hasStarted = true
            }
            updateTrainingTarget()
            await input.run { gesture in
                receive(gesture)
            }
        }
    }

    private func screenContent(compact: Bool) -> some View {
        VStack(spacing: compact ? 3 : 6) {
            HStack(spacing: 5) {
                Circle()
                    .fill(isPracticing ? FlickMojiStyle.lavender : (input.isReady ? FlickMojiStyle.accent : .orange))
                    .accessibilityLabel(input.isReady ? "Ready" : "Waiting for motion")
                    .frame(width: 4, height: 4)
                Text(isPracticing ? "GESTURE CHECK" : model.title.uppercased())
                    .font(.system(size: compact ? 9 : 10, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(FlickMojiStyle.accent)
            if isPracticing {
                practiceContent(compact: compact)
            } else if model.stage == .messages {
                messageContent(compact: compact)
            } else {
                pickerContent(compact: compact)
            }
            if let status = input.pickerStatus {
                Text(status)
                    .font(.system(size: compact ? 9 : 10))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            if input.tiltProgress > 0 {
                ProgressView(value: input.tiltProgress)
                    .tint(FlickMojiStyle.lavender)
                    .accessibilityLabel("Hold tilt progress")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func practiceContent(compact: Bool) -> some View {
        VStack(spacing: 5) {
            Text(practiceSymbol)
                .font(.system(size: compact ? 25 : 32, weight: .medium, design: .rounded))
                .foregroundStyle(FlickMojiStyle.lavender)
                .accessibilityHidden(true)
            Text(practiceTitle)
                .font(.system(size: compact ? 13 : 15, weight: .semibold, design: .rounded))
                .multilineTextAlignment(.center)
            Text(practiceInstruction)
                .font(.system(size: compact ? 10 : 11))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(input.lastIssue ?? (practiceMessage.isEmpty ? "Step \(practiceStep + 1) of \(practiceGestures.count)" : practiceMessage))
                .font(.caption2)
                .foregroundStyle(FlickMojiStyle.accent)
                .multilineTextAlignment(.center)
                .lineLimit(2)

        }
    }

    private func messageContent(compact: Bool) -> some View {
        VStack(spacing: 6) {
            Text("\(model.scenarioIndex + 1) / \(MessageScenario.examples.count) · \(model.scenario.title)")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text("“\(notificationMessage ?? model.scenario.message)”")
                .font(.system(size: compact ? 14 : 16, weight: .semibold, design: .rounded))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.8)
                .lineLimit(4)
                .padding(compact ? 8 : 12)
                .frame(maxWidth: .infinity)
                .background(FlickMojiStyle.surface, in: RoundedRectangle(cornerRadius: 18))
                .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(FlickMojiStyle.border) }

        }
    }

    private func pickerContent(compact: Bool) -> some View {
        VStack(spacing: 5) {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [FlickMojiStyle.accent.opacity(0.15), .clear],
                                         center: .center, startRadius: 5, endRadius: compact ? 30 : 42))
                    .accessibilityHidden(true)
                if model.stage == .emojis, model.isAllEmojisOption {
                    Image(systemName: "square.grid.2x2")
                        .font(.system(size: compact ? 30 : 40, weight: .light))
                        .foregroundStyle(FlickMojiStyle.accent)
                        .accessibilityLabel("All emojis")
                } else {
                    Text(model.stage == .categories ? model.category.symbol : model.emoji.symbol)
                        .font(.system(size: compact ? 40 : 54))
                        .accessibilityLabel(model.stage == .categories ? model.category.name : model.emoji.name)
                }
            }
            .frame(height: compact ? 48 : 68)
            Text(model.stage == .categories ? model.category.name : model.emoji.name)
                .font(.system(size: compact ? 13 : 16, weight: .semibold, design: .rounded))
                .multilineTextAlignment(.center)
                .lineLimit(2)
            if model.stage == .categories || model.stage == .emojis {
                Text(model.stage == .categories
                     ? "\(model.categoryIndex + 1) / \(model.categories.count)"
                     : "\(model.emojiIndex + 1) / \(model.browseCount)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if model.stage == .confirmation {
                Text("Twist to confirm")
                    .font(.system(size: compact ? 10 : 11, weight: .medium))
                    .foregroundStyle(FlickMojiStyle.accent)
            } else if let notice = model.notice {
                Text(notice)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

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
        case .up: return "Bend up, then return flat."
        case .down: return "Bend down, then return flat."
        case .twist: return "Roll your forearm, then return flat."
        case .back: return "Tilt 40° and hold for one second."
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
            // Save once all actual gesture checks pass; the final twist just
            // enters the picker and is not required for persistence.
            if practiceStep >= practiceGestures.count - 1 {
                input.saveCalibration()
                practiceMessage = "Calibration saved on this watch"
            }
            updateTrainingTarget()
        } else {
            model.receive(gesture)
            if notificationScenarioIndex != nil, model.stage == .messages {
                // Returning from categories keeps this message and calibration.
                model.openSuggestions(for: notificationScenarioIndex ?? 0)
            } else if model.stage == .completed {
                onConfirmed?(model.emoji.symbol)
            }
        }
    }

}

#Preview {
    NavigationStack {
        LiveGestureView()
    }
}

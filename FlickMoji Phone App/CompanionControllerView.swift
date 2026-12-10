import SwiftUI

struct CompanionControllerView: View {
    @State private var connection = CompanionConnectivity.shared
    @State private var delay = 3.0
    @State private var showsAllActivity = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    brandHeader
                    connectionCard
                    scenarioSection
                    if let response = connection.responses.first {
                        latestResponse(response)
                    }
                    if !connection.messages.isEmpty {
                        activitySection
                    }

                }
                .padding(.horizontal, 24)
                .padding(.top, 14)
            }
            .background(FlickMojiStyle.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .tint(FlickMojiStyle.accent)
            .preferredColorScheme(.dark)
            .sensoryFeedback(.selection, trigger: connection.messages.count)
            .onChange(of: scenePhase, initial: true) { _, phase in
                if phase == .active { connection.start() }
            }
        }
    }

    private var brandHeader: some View {
        HStack(spacing: 10) {
            Image("AppMark")
                .resizable()
                .frame(width: 42, height: 42)
                .clipShape(RoundedRectangle(cornerRadius: 13))
                .accessibilityHidden(true)
            Text("FlickMoji")
                .font(.system(.title3, design: .rounded, weight: .bold))
            Spacer()
        }
    }


    private var connectionCard: some View {
        HStack(spacing: 14) {
            Image(systemName: "applewatch.radiowaves.left.and.right")
                .font(.system(size: 24))
                .foregroundStyle(FlickMojiStyle.accent)
                .frame(width: 46, height: 48)
                .background(FlickMojiStyle.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 15))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(connection.canSend ? FlickMojiStyle.accent : .orange)
                        .frame(width: 6, height: 6)
                    Text(connection.canSend ? "Apple Watch paired" : "Connecting")
                        .font(.subheadline.bold())
                }
                if !connection.canSend {
                    Text(connection.connectionStatus)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(FlickMojiStyle.surface, in: RoundedRectangle(cornerRadius: 22))
        .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(FlickMojiStyle.border) }
    }

    private var scenarioSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeading("Messages")
            ForEach(MessageScenario.examples.indices, id: \.self) { index in
                scenarioCard(index)
            }
            HStack {
                Label("Notification delay", systemImage: "timer")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Picker("Delay after the watch receives your message", selection: $delay) {
                    Text("1s").tag(1.0)
                    Text("3s").tag(3.0)
                    Text("10s").tag(10.0)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 155)
            }
            .padding(.top, 2)

        }
    }

    private func scenarioCard(_ index: Int) -> some View {
        let scenario = MessageScenario.examples[index]
        let color = FlickMojiStyle.scenarioColor(index)
        return Button {
            connection.sendScenario(index, delay: delay)
        } label: {
            HStack(alignment: .center, spacing: 14) {
                Text(scenario.suggestions[0].symbol)
                    .font(.system(size: 32))
                    .frame(width: 58, height: 64)
                    .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 18))
                VStack(alignment: .leading, spacing: 6) {
                    Text(scenario.title.uppercased())
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(1.4)
                        .foregroundStyle(color)
                    Text(scenario.message)
                        .font(.system(.subheadline, design: .rounded, weight: .medium))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 30, height: 30)
                    .background(color.opacity(0.1), in: Circle())
            }
            .padding(16)
            .background(FlickMojiStyle.surface, in: RoundedRectangle(cornerRadius: 24))
            .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(color.opacity(0.17)) }
            .opacity(connection.canSend ? 1 : 0.5)
        }
        .buttonStyle(.plain)
        .disabled(!connection.canSend)
        .accessibilityHint("Send this demo message to your paired watch")
    }

    private func latestResponse(_ response: NotificationResponseRecord) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeading("Latest response")
            HStack(alignment: .top, spacing: 16) {
                if response.isReaction {
                    Text(response.response)
                        .font(.system(size: 48))
                } else {
                    Image(systemName: "text.bubble.fill")
                        .font(.title)
                        .foregroundStyle(FlickMojiStyle.accent)
                }
                VStack(alignment: .leading, spacing: 7) {
                    Text(response.isReaction ? "Reaction received" : response.response)
                        .font(.headline)
                    Text(response.message)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(response.date, style: .time)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(FlickMojiStyle.accent)
                }
                Spacer(minLength: 0)
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(FlickMojiStyle.accent)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(FlickMojiStyle.accent.opacity(0.07), in: RoundedRectangle(cornerRadius: 24))
            .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(FlickMojiStyle.accent.opacity(0.18)) }
            if connection.responses.count > 1 {
                DisclosureGroup("Earlier responses") {
                    ForEach(Array(connection.responses.dropFirst())) { earlier in
                        HStack(alignment: .top, spacing: 12) {
                            Text(earlier.response)
                                .font(earlier.isReaction ? .title2 : .subheadline)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(earlier.message)
                                    .font(.caption)
                                Text(earlier.date, style: .time)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 8)
                    }
                }
                .font(.caption)
            }
        }
    }

    private var activitySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Activity")
                    .font(.system(.title3, design: .rounded, weight: .bold))
                Spacer()
                if connection.messages.count > 3 {
                    Button(showsAllActivity ? "Show less" : "See all") {
                        showsAllActivity.toggle()
                    }
                    .font(.caption.bold())
                }
            }
            VStack(spacing: 0) {
                ForEach(Array(connection.messages.prefix(showsAllActivity ? 20 : 3).enumerated()), id: \.element.id) { index, item in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: item.response == nil ? "paperplane" : "checkmark.circle.fill")
                            .foregroundStyle(item.response == nil ? FlickMojiStyle.lavender : FlickMojiStyle.accent)
                            .frame(width: 20)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(item.request.message)
                                .font(.subheadline)
                            Text(item.status)
                                .font(.caption)
                                .foregroundStyle(item.response == nil ? Color.secondary : FlickMojiStyle.accent)
                            if let detail = item.detail, item.status.contains("failed") || item.status.contains("could not") {
                                Text(detail)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 0)
                        if let response = item.response {
                            Text(response)
                                .font(.title3)
                                .lineLimit(2)
                        }
                    }
                    .padding(16)
                    if index < min(connection.messages.count, showsAllActivity ? 20 : 3) - 1 {
                        Divider().padding(.leading, 48)
                    }
                }
            }
            .background(FlickMojiStyle.surface, in: RoundedRectangle(cornerRadius: 22))
        }
    }

    private func sectionHeading(_ title: String) -> some View {
        Text(title)
            .font(.system(.title3, design: .rounded, weight: .bold))
    }
}

#Preview {
    CompanionControllerView()
}

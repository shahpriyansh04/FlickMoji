import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    VStack(spacing: 6) {
                        Image("AppMark")
                            .resizable()
                            .frame(width: 48, height: 48)
                            .clipShape(Circle())
                            .accessibilityHidden(true)
                        Text("FlickMoji")
                            .font(.system(.title3, design: .rounded, weight: .bold))

                    }
                    .padding(.vertical, 6)
                    NavigationLink {
                        LiveGestureView()
                    } label: {
                        Label("Gesture Picker", systemImage: "waveform.path")
                            .font(.system(.body, design: .rounded, weight: .semibold))
                            .frame(maxWidth: .infinity, minHeight: 30)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(FlickMojiStyle.accent)
                    .foregroundStyle(FlickMojiStyle.ink)
                    .accessibilityHint("Select emojis with physical wrist flicks")
                    VStack(spacing: 6) {
                        NavigationLink {
                            NotificationDemoView()
                        } label: {
                            menuRow("Notification Demo", symbol: "bell.badge", color: FlickMojiStyle.lavender)
                        }
                        NavigationLink {
                            LiveGestureView(recalibrateOnOpen: true)
                        } label: {
                            menuRow("Recalibrate gestures", symbol: "hand.wave", color: FlickMojiStyle.accent)
                        }
                    }
                    .buttonStyle(.plain)

                }
                .padding(.horizontal, 5)
                .padding(.bottom, 12)
            }
            .background(FlickMojiStyle.background.ignoresSafeArea())
        }
        .tint(FlickMojiStyle.accent)
    }

    private func menuRow(_ title: String, symbol: String, color: Color) -> some View {
        HStack(spacing: 9) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(color)
                .frame(width: 28, height: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(FlickMojiStyle.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(FlickMojiStyle.border) }
    }
}

#Preview {
    ContentView()
}

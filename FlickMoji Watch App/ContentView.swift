import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Image(systemName: "hand.wave.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(.cyan)
                        .accessibilityHidden(true)
                    Text("FlickMoji")
                        .font(.title2.bold())
                    Text("Flick to browse.\nTwist to choose.")
                        .font(.headline)
                        .multilineTextAlignment(.center)
                    Text("😂  ❤️  👍  😢  🎉")
                        .accessibilityLabel("Joy, love, approval, sadness, celebration")
                    NavigationLink {
                        LiveGestureView()
                    } label: {
                        Label("Gesture Picker", systemImage: "waveform.path")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.cyan)
                    .accessibilityHint("Select emojis with physical wrist flicks")
                    NavigationLink {
                        DemoView()
                    } label: {
                        Label("Demo Mode", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.cyan)
                    .accessibilityHint("Open simulated gesture controls")
                    Text("Gesture-only emoji browsing.\nStart with a guided motion check.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 12)
            }
        }
    }
}

#Preview {
    ContentView()
}

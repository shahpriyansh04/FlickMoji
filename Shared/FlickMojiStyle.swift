import SwiftUI

/// Shared visual language for the companion and watch interfaces.
enum FlickMojiStyle {
    static let accent = Color(red: 0.30, green: 0.91, blue: 0.81)
    static let lavender = Color(red: 0.72, green: 0.66, blue: 1.0)
    static let ink = Color(red: 0.035, green: 0.055, blue: 0.09)
    static let surface = Color(red: 0.075, green: 0.105, blue: 0.15)
    static let border = Color.white.opacity(0.08)

    static var background: LinearGradient {
        LinearGradient(colors: [Color(red: 0.055, green: 0.10, blue: 0.15), ink],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static func scenarioColor(_ index: Int) -> Color {
        switch index % 3 {
        case 0: return lavender
        case 1: return Color(red: 1.0, green: 0.74, blue: 0.43)
        default: return Color(red: 1.0, green: 0.57, blue: 0.69)
        }
    }
}

import SwiftUI

@main
struct FlickMojiPhoneApp: App {
    init() {
        CompanionConnectivity.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            CompanionControllerView()
        }
    }
}

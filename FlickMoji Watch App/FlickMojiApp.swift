//
//  FlickMojiApp.swift
//  FlickMoji Watch App
//
//  Created by Priyansh Shah on 04/11/26.
//

import SwiftUI

@main
struct FlickMoji_Watch_AppApp: App {
    @WKApplicationDelegateAdaptor(CompanionWatchAppDelegate.self) private var appDelegate
    @State private var notifications = NotificationCoordinator.shared

    init() {
        NotificationCoordinator.shared.configure()
        CompanionConnectivity.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let message = notifications.activeReaction {
                    NotificationReactionView(message: message, onClose: {
                        notifications.activeReaction = nil
                    })
                    .id(message.id)
                } else {
                    ContentView()
                }
            }
        }
        WKNotificationScene(controller: ReactionNotificationController.self, category: ReactionNotifications.category)
    }
}

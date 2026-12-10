# iPhone companion setup

The SwiftUI iPhone controller embeds the watch app. The watch can also schedule notifications independently. If you change the bundle IDs for signing, set the watch target’s WKCompanionAppBundleIdentifier to the iPhone bundle ID and use that ID as the prefix for the watch bundle ID.

## Install on the paired devices

1. Open FlickMoji.xcodeproj in Xcode. Select the shared **FlickMoji Phone** scheme and your physical iPhone, then run. Confirm that both targets use your development team under Signing & Capabilities if Xcode requests it.
2. Install/open the updated FlickMoji watch app. If it has not installed automatically, use the iPhone Watch app or select **FlickMoji Watch App** and your paired watch in Xcode and run it separately.
3. On the watch, open **Notification Demo → Enable notifications**. If permission was previously denied, enable FlickMoji in watch notification settings.
4. Complete **Gesture Picker** calibration once if no calibration is saved. Gesture profiles remain on the watch and are reused; **Recalibrate gestures** remains available from the home screen.
5. On the phone, open FlickMoji and wait for the connection status to confirm the watch app is installed. Tap Celebration, Lunch plans, or Affection. The delay picker controls the notification delay after the watch receives the message, not after the phone button is pressed.
6. On the watch, open the notification and choose **React**. Hold face-up briefly, flick up/down, twist to select, then twist again to confirm. The result is saved against that specific message and syncs to the phone. **Reply** uses system text entry and also syncs back.

## Delivery behavior

- `WatchConnectivity` is the paired-device transport. No server, APNs credentials, external account, or App Group is required.
- Each message is queued using `transferUserInfo`. When reachable, an immediate `sendMessage` copy accelerates delivery. Stable IDs and watch-side receipts suppress duplicate notifications.
- Background delivery is opportunistic; keeping the devices nearby does not guarantee an immediate background delivery. Phone states distinguish queued requests from acknowledged watch scheduling and received responses. A scheduling acknowledgement does not prove that a notification banner was displayed.
- Requests expire after 15 minutes so old queued presentation examples do not unexpectedly alert much later. Send a new example after enabling permission or after a failed/expired request.
- The watch handles connectivity background tasks and completes them after pending data and notification scheduling finish. Outgoing responses created during session activation are saved in a local outbox until activation completes.
- Replies and reactions are local demo data shared only between the two apps. Scenario suggestions are hardcoded. The phone keeps up to 20 messages and responses; the watch retains bounded receipt history.
- Use actual paired devices. Apple's `transferUserInfo` is not supported in the Simulator: https://developer.apple.com/documentation/watchconnectivity/wcsession/transferuserinfo(_:)

## Check the connection

Send a message from the phone, open **React** on the watch, and confirm an emoji. The phone should show the emoji alongside the original message. Send a second message and choose **Reply** to check text entry and response delivery.

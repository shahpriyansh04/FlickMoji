# FlickMoji

FlickMoji is an Apple Watch and iPhone project that explores whether you can choose and confirm an emoji using only the wrist wearing the watch. We built a SwiftUI picker that recognizes wrist flicks and forearm twists, and an iPhone companion that sends messages and displays the watch’s replies.

`Swift` `SwiftUI` `Core Motion` `Watch Connectivity` `User Notifications` `UserDefaults` `watchOS` `iOS`

For example, tap **Lunch plans** on the iPhone to send “Want to grab pizza for lunch?” Open **React** on the watch and 🍕 is the first suggestion. Twist once to select it, return your wrist to its starting position, then twist again to confirm. The iPhone shows the reaction alongside the original message.

## Run it on paired devices

Use a Mac with Xcode and SDKs that support the project’s deployment targets, an iPhone running iOS 26.6 or later, and a paired Apple Watch running watchOS 26.0 or later. Live wrist input requires a physical watch. The project uses Apple frameworks and has no third-party package dependencies.

1. Open `FlickMoji.xcodeproj` and select your development team under **Signing & Capabilities** for both targets. If you change the bundle identifiers, use the iPhone bundle ID as the prefix for the watch bundle ID and as the watch target’s `WKCompanionAppBundleIdentifier`.
2. Run the **FlickMoji Phone** scheme on the iPhone. It embeds the watch app. If the watch app is missing, select **FlickMoji Watch App**, choose the paired watch, and run it.
3. On the watch, open **Notification Demo → Enable notifications**. Then open **Gesture Picker**, hold the watch face up and still, and follow the calibration prompts.
4. On the iPhone, choose a notification delay and tap a message. The delay starts when the watch schedules the notification. Expand it and choose **React** for the gesture picker or **Reply** for system text entry.

To try the watch on its own, **Gesture Picker** lets you browse messages and practice a selection locally. **Notification Demo → Notify in 10 seconds** schedules a real local notification so you can also try the notification actions directly from the watch.

## Using the picker

- **Flick up or down** to move to the previous or next message, category, or emoji. The list wraps at either end.
- **Twist your forearm** to open the highlighted item. For an emoji, the first twist selects it and a second twist confirms it. Each new quick gesture starts after a brief return to the resting pose.
- **Tilt and hold** to go back. From the emoji list this opens the categories. From the confirmation screen it cancels the selection. A down flick also cancels at confirmation.

We defined three repeatable message scenarios, **Celebration**, **Lunch plans**, and **Affection**, with four hand-picked suggestions each. Choosing **All emojis** opens six broader categories. The suggestions are fixed per message. The part that adapts to the wearer is the gesture recognizer.

## How the watch recognizes a gesture

1. **Establish a starting pose.** While the picker is active, Core Motion supplies rotation rate, gravity, and user acceleration at a requested 100 Hz. A brief still period establishes the direction of gravity at rest. The watch reacquires this reference when the motion session resumes.
2. **Learn the wearer’s movements.** The wearer performs two examples each of flick up, flick down, and twist. For each gesture the watch learns a three-dimensional direction, angular displacement, and peak rotation rate. It asks for another attempt if two commands look too similar. A guided check then verifies the movements and held tilt before saving the profiles on the watch.
3. **Identify the outward stroke.** Once rotation reaches 0.5 radians per second, the detector starts collecting samples. It integrates rotation over time and retains the greatest outward displacement. A pause or sustained reversal ends the capture after at least 200 ms, with a 600 ms maximum. This keeps a strong upward return from reversing the apparent direction of a down flick.
4. **Choose a command or ask for a retry.** The detector compares the captured direction with each learned direction using cosine similarity. The best match must clear a minimum score, beat the next candidate by a margin, and meet the wearer’s displacement and speed thresholds. Either direction of forearm roll can count as a twist. Flicks also require at least 50 ms of sustained movement along the matched direction.
5. **Recognize back separately.** A steady tilt of about 34 degrees from the resting pose for 0.9 seconds triggers back. A return toward neutral resets it. The picker gives haptic feedback as the selection changes and when a reaction is confirmed.

Calibration persists across app launches in watch-local preferences. Raw motion samples exist only during recognition. **Recalibrate gestures** starts a fresh training session and replaces the saved profiles when the new checks succeed. [Recognition parameters and research background](docs/GESTURE_RECOGNITION.md)

## How a reply reaches the iPhone

The iPhone creates a request with a unique message ID, scenario, timestamp, and delay. Both apps share the same Swift message types and encode them as JSON. Watch Connectivity queues the payload with `transferUserInfo`. When the watch is reachable, the phone also sends an immediate copy with `sendMessage`. The watch checks the ID before scheduling so the two deliveries produce a single notification.

The watch checks notification permission and rejects requests more than 15 minutes old. It sends a scheduling receipt back to the phone. **Scheduled on watch** means watchOS accepted the request. The phone records **Reaction received** or **Reply received** separately when a response arrives.

**React** opens the picker for that specific message. **Reply** accepts text through watchOS. Both paths save a timestamped response, dismiss the delivered notification, and use the original ID to update the corresponding phone activity entry. The apps keep recent history in `UserDefaults`, with up to 20 responses per device and 20 outgoing messages on the phone. A local outbox holds payloads generated before the connectivity session activates. The exchange runs between the paired FlickMoji apps and requires no messaging account or backend. [Companion setup and delivery details](docs/COMPANION_SETUP.md)

## Tech stack and why

| Technology | What it does here | Why it fits |
|---|---|---|
| **SwiftUI** | Watch and iPhone screens | One interface framework for both devices, so colours, message types and connectivity code are shared |
| **Core Motion** | Rotation, gravity and acceleration | Apple already combines the raw sensors, so gravity is separated from the wearer's movement |
| **Watch Connectivity** | Messages between watch and phone | Works directly between paired devices, without an account or a server |
| **User Notifications** | Opens the picker from a message | A reaction starts where the message arrives |
| **UserDefaults** | Gesture profiles and recent replies | The data is small and stays on the device, so a database would add nothing |
| **No third-party packages** | | Everything needed is in Apple's frameworks, and the project opens in Xcode without setup |

### Decisions worth explaining

- **Learned directions instead of a trained model.** Two examples per gesture are too few to train a network, but enough to learn a direction, distance and speed. The result can also be read and adjusted.
- **Personal calibration.** People flick with different strength and wear the watch differently, so fixed thresholds would suit only some of them.
- **Reject when unsure.** A wrong emoji sent to a friend is worse than repeating a flick. A close call is ignored.
- **Twist twice to send.** The first twist selects and the second confirms, so one stray movement can't send a reaction.
- **Two delivery paths.** The immediate message is fast but needs the watch in reach. The queued copy arrives later if it isn't. A shared ID prevents a second notification.

## Where to find the code

- **Phone interface** — connection status, message and delay selection, recent activity, and received replies. [CompanionControllerView.swift](FlickMoji%20Phone%20App/CompanionControllerView.swift)
- **Watch interface** — the home screen opens the picker, calibration, or local notifications. The live picker owns the training prompts, motion session, and haptic feedback. [ContentView.swift](FlickMoji%20Watch%20App/ContentView.swift) · [LiveGestureView.swift](FlickMoji%20Watch%20App/Views/LiveGestureView.swift)
- **Motion and navigation** — the detector turns sensor samples into four commands. A separate state machine interprets each command according to the current screen and owns the emoji categories. [MotionGestureInput.swift](FlickMoji%20Watch%20App/Input/MotionGestureInput.swift) · [GestureNavigationModel.swift](FlickMoji%20Watch%20App/Models/GestureNavigationModel.swift)
- **Notifications** — watch-side scheduling, expanded notification content, action handling, and response storage. [Notifications directory](FlickMoji%20Watch%20App/Notifications)
- **Shared data and transport** — edit the messages and suggested emojis in `DemoMessage.swift`. Session activation, queued delivery, duplicate handling, and response matching live in `CompanionConnectivity.swift`. [DemoMessage.swift](Shared/DemoMessage.swift) · [CompanionConnectivity.swift](Shared/CompanionConnectivity.swift)
- **Appearance** — the two targets share a color palette and app mark. The Swift drawing script produces the icon artwork. [FlickMojiStyle.swift](Shared/FlickMojiStyle.swift) · [Icon renderer](scripts/render_app_icon.swift)

For a walkthrough of the project, see the [presentation](presentation/FlickMoji_Presentation.pptx) and [speaker notes](presentation/FlickMoji_Presentation_Script.pdf).

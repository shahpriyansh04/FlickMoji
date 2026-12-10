# Gesture recognition

The picker learns two examples each of up, down, and twist, then asks the user to verify all three plus held tilt. No touch input is needed within the picker. The home screen’s Recalibrate gestures entry starts explicit retraining; tilt-and-hold only navigates back.

## Research basis

- Cinaz, Vogt, Arnrich, and Tröster, *Implementation and evaluation of wearable reaction time tests*, Pervasive and Mobile Computing 8 (2012), 813–821, DOI 10.1016/j.pmcj.2012.06.006. The authors report a **0.5 rad/s** forearm-rotation onset threshold with **128 Hz** inertial sampling. This measures onset in their wearable reaction-time setup, not classification accuracy on Apple Watch. FlickMoji adopts 0.5 rad/s only as its candidate onset gate. [Paper](https://www.researchgate.net/publication/235834377_Implementation_and_evaluation_of_wearable_reaction_time_tests)
- Kerber, Schardt, and Löchtefeld, *WristRotate — A Personalized Motion Gesture Delimiter for Wrist-Worn Devices*, MUM 2015. Their personalized DTW classifier and segmentation study found that some slow gesture executions did not reach the energy gate. This motivates learning from comfortable user examples rather than requiring the original strong, fixed-axis gesture first. FlickMoji uses a simpler direction/projection classifier, not their DTW algorithm, and inherits none of their reported accuracy. [Author-hosted paper](https://www.frederickerber.de/publications/wristrotate2015.pdf)

## Implementation parameters

Except for the candidate onset gate above, these are engineering choices, not published validated thresholds:

- Request 100 Hz device-motion callbacks; actual delivery depends on hardware and OS. Process every delivered sample; refresh diagnostics at 10 Hz.
- Learn a three-dimensional signed angular-displacement direction from each prompted gesture. Up and down are trained independently. Either roll direction matches twist. Reject calibration examples that overlap another command or disagree strongly with the previous example.
- Training and recognition share an outward-stroke capture: wait at least 200 ms, then finish after 60 ms of quiet or 40 ms of sustained reversal; cap capture at 600 ms. This avoids learning or recognizing the initial wrist bend of a twist as a down flick. Keep the maximum displacement reached so the return does not erase the outgoing direction. Training requires 0.07 rad displacement; twist also needs a peak rate of 0.8 rad/s.
- Recognition requires cosine similarity of at least 0.83 and a lead of 0.16 over the runner-up after capture completes. Ambiguous movements are rejected rather than triggering an early selection.
- Calibration storage is now v2: previous short-prefix profiles are not reused. Complete calibration once after this change. On-watch verification is still required.
- Each gesture's displacement threshold is 75% of the mean training-example amplitude, bounded by a minimum of 0.065 rad for flicks or 0.11 rad for twist, and a maximum of 0.30 rad. Rate thresholds use 60% of the mean training peak, capped at 1.6 rad/s and floored at 0.65 for flicks or 0.95 for twist. This lets a weaker down movement work without weakening up to the same level.
- Re-arm after at least 350 ms since the previous event and 140 ms of quiet within 0.28 rad of the calibrated starting pose (rotation below 0.4 rad/s and acceleration below 0.16 g), replacing the previous 700 ms cooldown and 250 ms quiet requirement. This more deliberate neutral reset reduces duplicate actions from the rebound. These values were increased after on-watch feedback that the previous settings were too sensitive; their effect on accuracy still requires on-watch verification.
- Preserve the working back/cancel action: tilt more than 0.6 rad (about 34 degrees), hold for 900 ms at a rotation rate below 0.65 rad/s. Emit once until the wrist returns near neutral. Back remains available after a rejected quick-motion candidate.
- Preserve learned profiles across scene pauses in the same view, reacquiring the neutral pose on resume. After the complete guided verification succeeds, profiles are saved in versioned local preferences and restored across app launches and notification scenes. Only gesture profiles are saved; the neutral pose is reacquired for each motion session. Explicit recalibration starts with fresh in-memory profiles but keeps the previous saved profiles until the new full check succeeds. Leaving retraining unfinished does not delete them. Profiles are saved immediately after all gesture checks pass, before the final twist-to-start prompt.

## On-watch verification

Build and run manually. Complete the two training examples per gesture at a comfortable strength; the following check steps use the actual classifier, not the training labels. Make up/down movements distinct from a forearm roll. If calibration says motions overlap, keep the forearm steady when bending up/down and keep the wrist straight when rolling.

Check repeated up/down navigation, twist selection and confirmation, a single event per movement, and held-tilt cancellation, including after a rejected movement. Background/resume should reacquire neutral without repeating training. Verify normal incidental movements do not select or confirm an emoji.

The displayed milliseconds measure sensor timestamp time from candidate onset to recognition. They do not include sensor fusion, rendering, or haptic latency and are not an end-to-end performance measurement. On-watch accuracy and timing remain unverified until manually evaluated; neither the study results nor syntax checks establish reliability for this implementation.

## Scripted context examples

After calibration, up/down selects one of three sample messages: a new-job congratulations, a pizza invitation, or an affectionate message. Twist opens that message's four predefined suggested replies. Up/down browses, twist selects, and another twist confirms locally; no message is transmitted. Down on the confirmation result advances to the next sample message without retraining.

Held tilt from emoji browsing opens the category chooser, which includes Suggested replies plus all six original categories. Held tilt from the category chooser returns to messages. Suggestions are fixed per scenario; no language model, classifier, or real-message integration is used. The message screen labels them as predefined demo suggestions. Motion thresholds are unchanged by this feature.

## Notification reactions

The home screen links to Notification Demo. Choose a sample message and schedule it, then return to the watch face. Expanded notifications offer native Reply and React actions, registered at app launch. Reply opens the system text-entry interface and saves the response locally. React opens the app directly to NotificationReactionView for that notification's unique message ID, body, sender, and scenario; there is no manual navigation to the picker.

React embeds LiveGestureView, including its calibration, suggestions, full category browser, and confirmation flow. Completed calibration is restored from preferences; otherwise the guided check appears. Hold face-up briefly to acquire neutral, flick up/down to browse, twist to select, and twist again to confirm. Confirmation persists the emoji with its original message, shows a success screen, removes that delivered notification, and provides Done. Cancel exits without saving. Motion follows the active app scene and stops when the picker is removed or the reaction completes. Recognition thresholds are unchanged.

The demo screen displays the latest saved response. Replies/reactions survive app relaunch and are stored for at most 20 messages. Each scheduled message has a unique ID to avoid mixing responses between examples. All responses remain local; there is no WhatsApp, messaging-server, or remote delivery integration.

Manual checks: complete calibration once; schedule each scenario; open React from the expanded notification with the app backgrounded and after terminating it; check the matching suggestions, flick browsing, twist selection/confirmation, cancellation, and the saved response. Also try Reply text entry, returning to the app, and scheduling a message while the app is already foregrounded. Hardware notification delivery, cold-launch routing, and text-entry behavior remain unverified until run on the watch.

Calibration reuse: reopening the picker or React restores the current saved profiles before starting motion, including when the view was created before another scene completed training. A brief face-up neutral-pose acquisition is still required when motion starts; this is not gesture retraining. App deletion or a fresh installation can remove local preferences.

The optional iPhone companion can now trigger these same notifications and receive saved replies/reactions through Watch Connectivity. Gesture thresholds and on-watch calibration remain unchanged. See COMPANION_SETUP.md for paired-device installation and delivery behavior.

Suggested replies now include an All emojis navigation item after the four context suggestions. Flick to it and twist to open the original category browser. It cannot be confirmed or saved as a reaction; only actual emoji selections reach confirmation. Held tilt still opens categories directly.

## Presentation refinements

React is routed directly to the gesture screen at the app root, rather than showing the home screen underneath a modal sheet. Done/Cancel clears that route. This removes the extra sheet transition; watchOS cold-launch time is still outside app control. Reply keeps the native text-entry action, with Send as the submit label. Emoji confirmation reads Reaction sent, and the existing paired-device response transport remains unchanged.

Down recognition now retains the outward displacement when a stronger return stroke would otherwise overwrite it. Down alone uses a 0.80 cosine match, 0.12 runner-up margin, 60% learned amplitude, and 50% learned peak-rate thresholds (absolute floors remain 0.065 rad and 0.55 rad/s). Other gesture match thresholds are unchanged. Flicks additionally require 50 ms of continuous rotation supporting the matched direction, rejecting isolated spikes; twist is exempt from this additional flick gate. These are engineering adjustments based on device feedback, not new study-validated constants. Existing saved profiles remain usable. Verify down recognition and false activations on hardware.

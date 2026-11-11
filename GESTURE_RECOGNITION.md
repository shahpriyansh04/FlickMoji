# Gesture recognition

The picker learns two examples each of up, down, and twist, then asks the user to verify all three plus held tilt. No touch input is needed within the picker. Tilt-and-hold on the sample-message screen restarts calibration.

## Research basis

- Cinaz, Vogt, Arnrich, and Tröster, *Implementation and evaluation of wearable reaction time tests*, Pervasive and Mobile Computing 8 (2012), 813–821, DOI 10.1016/j.pmcj.2012.06.006. The authors report a **0.5 rad/s** forearm-rotation onset threshold with **128 Hz** inertial sampling. This measures onset in their wearable reaction-time setup, not classification accuracy on Apple Watch. FlickMoji adopts 0.5 rad/s only as its candidate onset gate. [Paper](https://www.researchgate.net/publication/235834377_Implementation_and_evaluation_of_wearable_reaction_time_tests)
- Kerber, Schardt, and Löchtefeld, *WristRotate — A Personalized Motion Gesture Delimiter for Wrist-Worn Devices*, MUM 2015. Their personalized DTW classifier and segmentation study found that some slow gesture executions did not reach the energy gate. This motivates learning from comfortable user examples rather than requiring the original strong, fixed-axis gesture first. FlickMoji uses a simpler direction/projection classifier, not their DTW algorithm, and inherits none of their reported accuracy. [Author-hosted paper](https://www.frederickerber.de/publications/wristrotate2015.pdf)

## Implementation parameters

Except for the candidate onset gate above, these are engineering choices, not published validated thresholds:

- Request 100 Hz device-motion callbacks; actual delivery depends on hardware and OS. Process every delivered sample; refresh diagnostics at 10 Hz.
- Learn a three-dimensional signed angular-displacement direction from each prompted gesture. Up and down are trained independently. Either roll direction matches twist. Reject calibration examples that overlap another command or disagree strongly with the previous example.
- Training: at least 160 ms and 0.07 rad displacement; twist also needs a peak rate of 0.8 rad/s. Keep the maximum displacement reached, so a return to neutral does not erase the outgoing direction.
- Recognition: evaluate after 100 ms, rather than always waiting 180 ms. Require cosine similarity of at least 0.83 and a lead of 0.16 over the runner-up. Reject unrecognized candidates at 450 ms.
- Each gesture's displacement threshold is 75% of the mean training-example amplitude, bounded by a minimum of 0.065 rad for flicks or 0.11 rad for twist, and a maximum of 0.30 rad. Rate thresholds use 60% of the mean training peak, capped at 1.6 rad/s and floored at 0.65 for flicks or 0.95 for twist. This lets a weaker down movement work without weakening up to the same level.
- Re-arm after at least 350 ms since the previous event and 140 ms of quiet within 0.28 rad of the calibrated starting pose (rotation below 0.4 rad/s and acceleration below 0.16 g), replacing the previous 700 ms cooldown and 250 ms quiet requirement. This more deliberate neutral reset reduces duplicate actions from the rebound. These values were increased after on-watch feedback that the previous settings were too sensitive; their effect on accuracy still requires on-watch verification.
- Preserve the working back/cancel action: tilt more than 0.6 rad (about 34 degrees), hold for 900 ms at a rotation rate below 0.65 rad/s. Emit once until the wrist returns near neutral. Back remains available after a rejected quick-motion candidate.
- Preserve learned profiles across scene pauses in the same view, reacquiring the neutral pose on resume. Profiles are not saved across app launches or view recreation.

## On-watch verification

Build and run manually. Complete the two training examples per gesture at a comfortable strength; the following check steps use the actual classifier, not the training labels. Make up/down movements distinct from a forearm roll. If calibration says motions overlap, keep the forearm steady when bending up/down and keep the wrist straight when rolling.

Check repeated up/down navigation, twist selection and confirmation, a single event per movement, and held-tilt cancellation, including after a rejected movement. Background/resume should reacquire neutral without repeating training. Verify normal incidental movements do not select or confirm an emoji.

The displayed milliseconds measure sensor timestamp time from candidate onset to recognition. They do not include sensor fusion, rendering, or haptic latency and are not an end-to-end performance measurement. On-watch accuracy and timing remain unverified until manually evaluated; neither the study results nor syntax checks establish reliability for this implementation.

## Scripted context examples

After calibration, up/down selects one of three sample messages: a new-job congratulations, a pizza invitation, or an affectionate message. Twist opens that message's four predefined suggested replies. Up/down browses, twist selects, and another twist confirms locally; no message is transmitted. Down on the confirmation result advances to the next sample message without retraining.

Held tilt from emoji browsing opens the category chooser, which includes Suggested replies plus all six original categories. Held tilt from the category chooser returns to messages. Suggestions are fixed per scenario; no language model, classifier, or real-message integration is used. The message screen labels them as predefined demo suggestions. Motion thresholds are unchanged by this feature.

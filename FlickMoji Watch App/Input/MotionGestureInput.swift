import CoreMotion
import Foundation
import Observation
import simd

/// Foreground-only sensor delivery. Calibration and browsing share one stream.
@MainActor
@Observable
final class MotionGestureInput {
    private(set) var status = "Hold your watch face up and still"
    private(set) var isRunning = false
    private(set) var hasNeutralPose = false
    private(set) var isReady = false
    private(set) var lastDetected = "None yet"
    private(set) var diagnostic = "Waiting for sensors"
    private(set) var tiltProgress = 0.0
    private(set) var rejectionCount = 0
    private(set) var recognitionMilliseconds = 0
    private(set) var lastIssue: String?
    private let manager = CMMotionManager()
    @ObservationIgnored private var detector = NavigationGestureDetector()
    @ObservationIgnored private var lastArrival = 0.0
    @ObservationIgnored private var lastDisplayTime = -Double.infinity

    var hasCalibration: Bool { detector.hasCalibration }

    var pickerStatus: String? {
        if status.contains("unavailable") || status.contains("interrupted") || status.contains("No motion") {
            return status
        }
        if !isRunning { return "Paused" }
        if !hasNeutralPose { return "Hold still" }
        if status == "Return flat briefly" { return "Return to start" }
        if lastIssue != nil { return "Try again" }
        return nil
    }

    func saveCalibration() {
        detector.saveCalibration()
    }

    func restoreSavedCalibration() {
        // A view can be created before calibration finishes in another scene.
        detector = NavigationGestureDetector()
    }

    func recalibrate() {
        // Preserve the saved profile if the user leaves retraining unfinished.
        detector = NavigationGestureDetector(loadSavedCalibration: false)
        hasNeutralPose = false
        isReady = false
        tiltProgress = 0
        lastDetected = "None yet"
        rejectionCount = 0
        lastIssue = nil
        status = "Hold your watch face up and still"
    }

    /// During training, the prompt labels the actual movement, rather than
    /// requiring it to pass the old fixed-axis classifier before learning it.
    func train(_ gesture: NavigationGesture?) {
        detector.trainingTarget = gesture
    }

    func run(receive: @escaping @MainActor (NavigationGesture) -> Void) async {
        // A rapid scene transition may start a task before the cancelled one
        // has stopped its stream. Wait for cleanup instead of dropping the restart.
        while isRunning {
            do { try await Task.sleep(for: .milliseconds(20)) } catch { return }
        }
        guard !Task.isCancelled else { return }
        guard manager.isDeviceMotionAvailable else {
            status = "Motion unavailable. Live input requires a physical watch."
            return
        }
        isRunning = true
        lastArrival = ProcessInfo.processInfo.systemUptime
        lastDisplayTime = -.infinity
        detector.resetPose()
        hasNeutralPose = false
        isReady = false
        // Callback delivery avoids losing short peaks between polling reads.
        manager.deviceMotionUpdateInterval = 1.0 / 100.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, error in
            // Core Motion delivers this handler on the explicitly supplied main queue.
            MainActor.assumeIsolated {
                guard let self else { return }
                if error != nil {
                    self.status = "Motion interrupted. Reopen the picker to retry."
                    return
                }
                guard let motion else { return }
                self.lastArrival = ProcessInfo.processInfo.systemUptime
                let gesture = self.detector.process(motion)
                if self.isReady != self.detector.isReady { self.isReady = self.detector.isReady }
                if self.status != self.detector.status { self.status = self.detector.status }
                if self.hasNeutralPose != self.detector.hasNeutralPose {
                    self.hasNeutralPose = self.detector.hasNeutralPose
                }
                // Keep view rendering out of the high-frequency sensor path.
                if motion.timestamp - self.lastDisplayTime >= 0.1 || gesture != nil {
                    self.lastDisplayTime = motion.timestamp
                    self.tiltProgress = self.detector.tiltProgress
                    self.diagnostic = self.detector.diagnostic
                    self.rejectionCount = self.detector.rejectionCount
                    self.lastIssue = self.detector.lastIssue
                }
                if let gesture {
                    self.lastDetected = gesture.label
                    self.recognitionMilliseconds = self.detector.recognitionMilliseconds
                    receive(gesture)
                }
            }
        }
        defer {
            manager.stopDeviceMotionUpdates()
            isRunning = false
            isReady = false
        }
        while !Task.isCancelled {
            if ProcessInfo.processInfo.systemUptime - lastArrival > 5 {
                status = "No motion data. Check Motion & Fitness access and reopen the picker."
                return
            }
            do {
                try await Task.sleep(for: .milliseconds(100))
            } catch {
                break
            }
        }
        status = "Paused — return flat when you resume"
    }
}

/// Study-informed onset gate; personalized directions and separate amplitudes.
/// See docs/GESTURE_RECOGNITION.md for sources and implementation-only parameters.
private struct NavigationGestureDetector {
    var trainingTarget: NavigationGesture?
    private(set) var status = "Hold face up and still"
    private(set) var diagnostic = "Waiting for sensors"
    private(set) var tiltProgress = 0.0
    private(set) var rejectionCount = 0
    private(set) var recognitionMilliseconds = 0
    private(set) var lastIssue: String?
    var hasNeutralPose: Bool { neutral != nil }
    var isReady: Bool { armed && window == nil }
    private var profiles: [NavigationGesture: GestureProfile]

    init(loadSavedCalibration: Bool = true) {
        profiles = loadSavedCalibration ? GestureCalibrationStore.load() : [:]
    }
    var hasCalibration: Bool {
        [NavigationGesture.up, .down, .twist].allSatisfy { profiles[$0] != nil }
    }

    func saveCalibration() {
        guard hasCalibration else { return }
        GestureCalibrationStore.save(profiles)
    }
    private var neutral: SIMD3<Double>?
    private var quietSince: TimeInterval?
    private var tiltSince: TimeInterval?
    private var previousTime: TimeInterval?
    private var lastEventTime = -Double.infinity
    private var armed = false
    private var didEmitBack = false
    private var window: MovementWindow?
    private let onsetRate = 0.5

    mutating func process(_ motion: CMDeviceMotion) -> NavigationGesture? {
        let time = motion.timestamp
        let dt = min(max(time - (previousTime ?? time), 0), 0.04)
        previousTime = time
        let a = motion.userAcceleration
        let r = motion.rotationRate
        let acceleration = simd_length(SIMD3(a.x, a.y, a.z))
        let rotation = SIMD3(r.x, r.y, r.z)
        let speed = simd_length(rotation)
        let g = motion.gravity
        let gravity = simd_normalize(SIMD3(g.x, g.y, g.z))
        diagnostic = String(format: "Rate %.2f rad/s", speed)

        guard let neutral else {
            // Training uses a consistent face-up pose. Once trained, accept
            // the user's still viewing pose when opening a notification too.
            let isViewingPose = hasCalibration ? g.z < 0.35 : g.z < -0.65
            if acceleration < 0.15, speed < 0.4, isViewingPose {
                if quietSince == nil { quietSince = time }
                if time - (quietSince ?? time) >= 0.45 {
                    self.neutral = gravity
                    quietSince = nil
                }
            } else {
                quietSince = nil
            }
            status = "Hold face up and still briefly"
            return nil
        }

        let angle = acos(min(1, max(-1, simd_dot(neutral, gravity))))
        if angle < 0.35 { didEmitBack = false }
        // Preserve the working held-tilt gesture. Training it suppresses quick
        // recognition, so a slow roll cannot accidentally advance that step.
        if angle > 0.6, speed < 0.65, acceleration < 0.18 {
            if tiltSince == nil { tiltSince = time }
            tiltProgress = min(1, (time - (tiltSince ?? time)) / 0.9)
            if tiltProgress >= 1, !didEmitBack, time - lastEventTime >= 0.22 {
                didEmitBack = true
                lastIssue = nil
                consume(at: time)
                return .back
            }
        } else {
            tiltSince = nil
            tiltProgress = 0
        }

        if var movement = window {
            movement.add(rotation, dt: dt)
            window = movement
            let elapsed = time - movement.start
            if trainingTarget == .back {
                window = nil
                return nil
            }
            // A twist can begin with a small wrist bend. Do not classify that
            // prefix as a flick, or learn it as the entire twist example.
            guard movement.isComplete(at: time) else {
                status = "Reading movement"
                return nil
            }
            if let target = trainingTarget {
                guard movement.peakAngle >= 0.07,
                      movement.peakRate >= (target == .twist ? 0.8 : onsetRate) else {
                    reject(at: time, message: "Too small — return flat and retry")
                    return nil
                }
                guard learn(movement, as: target) else {
                    reject(at: time, message: target == .twist
                        ? "Roll your forearm with your wrist straight, then return flat."
                        : "Keep your forearm steady and bend only your wrist, then return flat.")
                    return nil
                }
                lastIssue = nil
                recognitionMilliseconds = Int(elapsed * 1_000)
                consume(at: time)
                return target
            }
            if let match = recognize(movement) {
                lastIssue = nil
                recognitionMilliseconds = Int(elapsed * 1_000)
                consume(at: time)
                return match
            }
            reject(at: time, message: "Too small or mixed — return flat and retry")
            return nil
        }

        if !armed {
            // Require a deliberate neutral reset without the old 700 ms lockout.
            if angle < 0.28, acceleration < 0.16, speed < 0.4 {
                if quietSince == nil { quietSince = time }
                if time - (quietSince ?? time) >= 0.14, time - lastEventTime >= 0.35 {
                    armed = true
                    tiltSince = nil
                    tiltProgress = 0
                }
            } else {
                quietSince = nil
            }
            status = armed ? "Ready" : "Return flat briefly"
            return nil
        }
        status = tiltProgress > 0 ? "Keep holding tilt to go back" : "Ready"
        if speed >= onsetRate, trainingTarget != .back {
            var movement = MovementWindow(start: time)
            movement.add(rotation, dt: dt)
            window = movement
        }
        return nil
    }

    mutating func resetPose() {
        // Keep learned gesture profiles through display sleep/background pauses.
        neutral = nil
        quietSince = nil
        tiltSince = nil
        previousTime = nil
        window = nil
        armed = false
        didEmitBack = false
        tiltProgress = 0
    }

    private mutating func learn(_ movement: MovementWindow, as target: NavigationGesture) -> Bool {
        let direction = simd_normalize(movement.peakDisplacement)
        // Never silently train the same physical movement for two commands.
        for (other, profile) in profiles where other != target {
            let similarity = simd_dot(direction, profile.direction)
            let overlap = target == .twist || other == .twist ? abs(similarity) : similarity
            if overlap > 0.85 { return false }
        }
        if var profile = profiles[target] {
            let similarity = simd_dot(direction, profile.direction)
            if (target == .twist ? abs(similarity) : similarity) < 0.7 { return false }
            let aligned = similarity < 0 && target == .twist ? -direction : direction
            profile.direction = simd_normalize(profile.direction + aligned)
            // Each command gets its own threshold; down need not match up's strength.
            profile.angle = (profile.angle + movement.peakAngle) / 2
            profile.peakRate = (profile.peakRate + movement.peakRate) / 2
            profiles[target] = profile
        } else {
            profiles[target] = GestureProfile(direction: direction, angle: movement.peakAngle, peakRate: movement.peakRate)
        }
        status = "Learned \(target.label) — return flat"
        return true
    }

    private func recognize(_ movement: MovementWindow) -> NavigationGesture? {
        guard movement.peakAngle >= 0.04 else { return nil }
        let direction = simd_normalize(movement.peakDisplacement)
        let scores = profiles.map { gesture, profile -> (NavigationGesture, Double) in
            let dot = simd_dot(direction, profile.direction)
            return (gesture, gesture == .twist ? abs(dot) : dot)
        }.sorted { $0.1 > $1.1 }
        guard let best = scores.first,
              let profile = profiles[best.0] else { return nil }
        let isDown = best.0 == .down
        guard best.1 >= (isDown ? 0.80 : 0.83),
              scores.count < 2 || best.1 - scores[1].1 >= (isDown ? 0.12 : 0.16) else { return nil }
        // A down stroke has less comfortable travel than the trained up stroke.
        // Relax only its relative amplitude, not the global onset/noise gate.
        let minimumAngle = max(best.0 == .twist ? 0.11 : 0.065,
                               min(0.30, profile.angle * (isDown ? 0.60 : 0.75)))
        let minimumRate = max(best.0 == .twist ? 0.95 : (isDown ? 0.55 : 0.65),
                              min(1.6, profile.peakRate * (isDown ? 0.50 : 0.60)))
        guard movement.peakAngle >= minimumAngle, movement.peakRate >= minimumRate else { return nil }
        // A brief spike is not a flick: require sustained movement along the
        // selected direction. Twist keeps its existing recognition thresholds.
        if best.0 != .twist {
            guard movement.supportDuration(along: profile.direction, minimumRate: minimumRate) >= 0.05 else { return nil }
        }
        return best.0
    }

    private mutating func reject(at time: TimeInterval, message: String) {
        rejectionCount += 1
        lastIssue = message
        consume(at: time)
        status = message
    }

    private mutating func consume(at time: TimeInterval) {
        armed = false
        quietSince = nil
        window = nil
        lastEventTime = time
    }
}

private struct GestureProfile {
    var direction: SIMD3<Double>
    var angle: Double
    var peakRate: Double
}

private struct MovementWindow {
    let start: TimeInterval
    var displacement = SIMD3<Double>(repeating: 0)
    var peakDisplacement = SIMD3<Double>(repeating: 0)
    var peakAngle = 0.0
    var peakRate = 0.0
    private var samples: [(rotation: SIMD3<Double>, duration: TimeInterval)] = []
    private var quietDuration = 0.0
    private var returnDuration = 0.0

    init(start: TimeInterval) {
        self.start = start
    }

    func isComplete(at time: TimeInterval) -> Bool {
        let elapsed = time - start
        return elapsed >= 0.60 || (elapsed >= 0.20 &&
            (quietDuration >= 0.06 || returnDuration >= 0.04))
    }

    func supportDuration(along direction: SIMD3<Double>, minimumRate: Double) -> TimeInterval {
        // Use a continuous run, not several unrelated jitters added together.
        var longest = 0.0
        var current = 0.0
        for sample in samples {
            let projectedRate = simd_dot(sample.rotation, direction)
            if projectedRate >= minimumRate * 0.75 {
                current += sample.duration
                longest = max(longest, current)
            } else {
                current = 0
            }
        }
        return longest
    }

    mutating func add(_ rotation: SIMD3<Double>, dt: TimeInterval) {
        samples.append((rotation, dt))
        let speed = simd_length(rotation)
        quietDuration = speed < 0.4 ? quietDuration + dt : 0
        // Sustained reversal ends the outward stroke before its rebound can
        // cancel the displacement. Sideways rotation continues the capture.
        let returning = peakAngle >= 0.07 &&
            simd_dot(rotation, peakDisplacement) < -0.4 * speed * peakAngle
        returnDuration = returning ? returnDuration + dt : 0
        displacement += rotation * dt
        let angle = simd_length(displacement)
        // Keep the first outward excursion rather than the return/rebound sign.
        if angle > peakAngle, !returning {
            // A strong return stroke must not overwrite a weaker down stroke
            // and reverse its label into an up flick.
            peakAngle = angle
            peakDisplacement = displacement
        }
        peakRate = max(peakRate, simd_length(rotation))
    }
}


/// Versioned persistence lets notification scenes and recreated app views use
/// only a fully trained and verified calibration. Neutral pose is never saved.
private enum GestureCalibrationStore {
    private static let key = "flickmoji.gestureCalibration.v2"

    private struct Entry: Codable {
        let gesture: String
        let x: Double
        let y: Double
        let z: Double
        let angle: Double
        let peakRate: Double
    }

    static func save(_ profiles: [NavigationGesture: GestureProfile]) {
        let entries = profiles.map { gesture, profile in
            Entry(gesture: gesture.rawValue, x: profile.direction.x,
                  y: profile.direction.y, z: profile.direction.z,
                  angle: profile.angle, peakRate: profile.peakRate)
        }
        guard let data = try? JSONEncoder().encode(entries) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    static func load() -> [NavigationGesture: GestureProfile] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let entries = try? JSONDecoder().decode([Entry].self, from: data),
              entries.count == 3 else { return [:] }
        var profiles: [NavigationGesture: GestureProfile] = [:]
        for entry in entries {
            guard let gesture = NavigationGesture(rawValue: entry.gesture), gesture != .back,
                  entry.x.isFinite, entry.y.isFinite, entry.z.isFinite,
                  entry.angle.isFinite, entry.angle > 0,
                  entry.peakRate.isFinite, entry.peakRate > 0 else { return [:] }
            let direction = SIMD3(entry.x, entry.y, entry.z)
            guard simd_length(direction) > 0.9, simd_length(direction) < 1.1,
                  profiles[gesture] == nil else { return [:] }
            profiles[gesture] = GestureProfile(direction: simd_normalize(direction),
                                               angle: entry.angle, peakRate: entry.peakRate)
        }
        return profiles
    }

}

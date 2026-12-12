import CoreHaptics
import UIKit

/// A move on Today that has a feel of its own.
enum MoveKind: Equatable {
    /// Flick up, the menu's Next, or the VoiceOver action.
    case next
    /// Pull down and drop in, the menu's Put away, or the VoiceOver action.
    case putAway
}

/// Which haptic a move plays (SPEC 7c story 4): Next is one soft tap, Put away and drop in are the full rattle, and the
/// last post of the day settles the lid with one firm knock. Pure, so a test can say which each move gets.
enum MoveHaptic: Equatable {
    case softTap
    case fullRattle
    case knock

    /// The soft tap's strength.
    static let softTapIntensity: Float = 0.4

    static func forMove(_ move: MoveKind, lastOfDay: Bool) -> MoveHaptic {
        if lastOfDay { return .knock }
        switch move {
        case .next: return .softTap
        case .putAway: return .fullRattle
        }
    }
}

/// How a move moves (SPEC 7c story 4). With Reduce Motion, Next and Put away cross-fade in 0.2 s: no throw, nudge, lift or
/// twitch. Pure, so a test can check the Reduce Motion path.
struct MoveMotion: Equatable {
    var throwsCard: Bool
    var fadeSeconds: Double
    var nudges: Bool
    var liftsLid: Bool
    var twitchesLid: Bool

    static func plan(reduceMotion: Bool) -> MoveMotion {
        reduceMotion
            ? MoveMotion(throwsCard: false, fadeSeconds: 0.2, nudges: false, liftsLid: false, twitchesLid: false)
            : MoveMotion(throwsCard: true, fadeSeconds: 0.3, nudges: true, liftsLid: true, twitchesLid: true)
    }
}

/// The feel of a shoebox that has been bumped: a quick run of small knocks that die away,
/// over a low rumble, like things shifting inside.
@MainActor
enum BoxRattle {
    private static var engine: CHHapticEngine?

    /// Plays the haptic a move gets.
    static func play(_ haptic: MoveHaptic) {
        switch haptic {
        case .softTap: softTap()
        case .fullRattle: play(strong: true)
        case .knock: knock()
        }
    }

    /// `strong` for a post dropping into the box, softer for one flicked away.
    static func play(strong: Bool) {
        let scale: Float = strong ? 1.0 : 0.65
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            fallback(scale)
            return
        }
        do {
            try start()

            // Knocks: close together at first, then spreading out and fading.
            let knocks: [(t: Double, i: Float, s: Float)] = [
                (0.00, 1.00, 0.90), (0.05, 0.80, 0.70), (0.11, 0.90, 0.85),
                (0.18, 0.60, 0.55), (0.26, 0.55, 0.60), (0.35, 0.35, 0.45), (0.46, 0.20, 0.35),
            ]
            var events = knocks.map { k in
                CHHapticEvent(eventType: .hapticTransient,
                              parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: k.i * scale),
                                           CHHapticEventParameter(parameterID: .hapticSharpness, value: k.s)],
                              relativeTime: k.t)
            }
            // The rustle underneath.
            events.append(CHHapticEvent(eventType: .hapticContinuous,
                                        parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.35 * scale),
                                                     CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.12)],
                                        relativeTime: 0, duration: 0.45))
            let fade = CHHapticParameterCurve(
                parameterID: .hapticIntensityControl,
                controlPoints: [.init(relativeTime: 0, value: 1), .init(relativeTime: 0.45, value: 0)],
                relativeTime: 0)
            let pattern = try CHHapticPattern(events: events, parameterCurves: [fade])
            let player = try engine?.makePlayer(with: pattern)
            try player?.start(atTime: CHHapticTimeImmediate)
        } catch {
            fallback(scale)
        }
    }

    /// One soft tap, for Next.
    private static func softTap() {
        single(intensity: MoveHaptic.softTapIntensity, sharpness: 0.3) {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: CGFloat(MoveHaptic.softTapIntensity))
        }
    }

    /// One firm knock, for the last post of the day.
    private static func knock() {
        single(intensity: 1.0, sharpness: 0.85) {
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 1.0)
        }
    }

    /// One transient, with a plain impact where the phone has no haptic engine.
    private static func single(intensity: Float, sharpness: Float, fallback: () -> Void) {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            fallback()
            return
        }
        do {
            try start()
            let event = CHHapticEvent(eventType: .hapticTransient,
                                      parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                                                   CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)],
                                      relativeTime: 0)
            let player = try engine?.makePlayer(with: CHHapticPattern(events: [event], parameters: []))
            try player?.start(atTime: CHHapticTimeImmediate)
        } catch {
            fallback()
        }
    }

    private static func start() throws {
        if engine == nil {
            let e = try CHHapticEngine()
            e.isAutoShutdownEnabled = true
            e.resetHandler = { [weak e] in try? e?.start() }
            engine = e
        }
        try engine?.start()
    }

    private static func fallback(_ scale: Float) {
        let gen = UIImpactFeedbackGenerator(style: .rigid)
        for (i, t) in [0.0, 0.05, 0.11, 0.18, 0.27, 0.37].enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + t) {
                gen.impactOccurred(intensity: CGFloat(max(0.2, (1 - Float(i) * 0.15) * scale)))
            }
        }
    }
}

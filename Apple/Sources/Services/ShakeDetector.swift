import Foundation

#if os(iOS)
import CoreMotion
import simd

// Akcelerometr podaje przyspieszenie w g, łącznie z grawitacją.
struct ShakePattern {
    private let threshold: Double
    private var gravity: SIMD3<Double>?
    private var peak: (direction: SIMD3<Double>, time: TimeInterval, strong: Bool)?
    private var lastTrigger: TimeInterval?
    private var lastMotion: TimeInterval?

    init(sensitivity: Int) {
        switch sensitivity {
        case 0: threshold = 3.2
        case 2: threshold = 2.1
        default: threshold = 2.65
        }
    }

    mutating func detect(_ sample: SIMD3<Double>, at time: TimeInterval) -> Bool {
        let magnitude = simd_length(sample)
        // Kierunek spoczynkowy aktualizujemy przy spokojnym ruchu.
        if abs(magnitude - 1) < 0.25 {
            gravity = gravity.map { $0 + (sample - $0) * 0.15 } ?? sample
        }
        guard let gravity else { return false }
        let motion = sample - gravity
        let strength = simd_length(motion)
        guard strength >= (threshold - 1) * 0.55 else { return false }
        defer { lastMotion = time }
        if let lastTrigger {
            // Jeden dłuższy gest nie może wstrzymać i od razu wznowić rozmowy.
            guard time - lastTrigger >= 1, time - (lastMotion ?? lastTrigger) >= 0.4 else { return false }
            self.lastTrigger = nil
        }
        let direction = motion / strength
        let strong = magnitude >= threshold
        if let peak, time - peak.time <= 0.45 {
            guard time - peak.time >= 0.06 else {
                if strong && !peak.strong { self.peak = (direction, time, true) }
                return false
            }
            // Wystarczy jeden mocniejszy ruch, ale musi nastąpić zmiana kierunku.
            if (strong || peak.strong) && simd_dot(peak.direction, direction) <= -0.4 {
                self.peak = nil
                lastTrigger = time
                return true
            }
            if peak.strong { return false }
        }
        peak = (direction, time, strong)
        return false
    }
}

@MainActor
final class ShakeDetector {
    private let motionManager = CMMotionManager()
    private var pattern: ShakePattern?

    func start(sensitivity: Int, action: @escaping @MainActor () -> Void) {
        stop()
        guard motionManager.isAccelerometerAvailable else { return }
        pattern = ShakePattern(sensitivity: sensitivity)
        motionManager.accelerometerUpdateInterval = 0.04
        motionManager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self, let data else { return }
            let a = data.acceleration
            if pattern?.detect(SIMD3(a.x, a.y, a.z), at: data.timestamp) == true { action() }
        }
    }

    func stop() {
        motionManager.stopAccelerometerUpdates()
        pattern = nil
    }
}
#endif

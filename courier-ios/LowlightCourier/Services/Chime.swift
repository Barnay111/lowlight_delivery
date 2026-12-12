import AVFoundation
import UIKit

/// The new-offer alert: a soft two-note chime synthesized in code (sine tones with a gentle
/// attack and a long decay), played at a volume the venue picks. Replaces the iOS system
/// alert sound, which is harsh and cannot be turned down.
@MainActor
final class Chime {
    static let shared = Chime()

    enum Level: String, CaseIterable, Identifiable {
        case off, quiet, medium, loud
        var id: String { rawValue }

        var title: String {
            switch self {
            case .off: return "Выкл"
            case .quiet: return "Тихо"
            case .medium: return "Средне"
            case .loud: return "Громко"
            }
        }

        /// Relative to the device volume, so even "loud" stays well below a full-scale beep.
        var gain: Float {
            switch self {
            case .off: return 0
            case .quiet: return 0.15
            case .medium: return 0.3
            case .loud: return 0.5
            }
        }
    }

    static let levelKey = "alertLevel"

    var level: Level {
        Level(rawValue: UserDefaults.standard.string(forKey: Self.levelKey) ?? "") ?? .medium
    }

    private var player: AVAudioPlayer?

    private init() {
        // .playback: a courier must hear new offers even with the silent switch on;
        // mixWithOthers: don't stop the courier's music or navigation voice.
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
        player = try? AVAudioPlayer(data: Self.makeChime())
        player?.prepareToPlay()
    }

    func play() {
        let level = level
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        guard level != .off, let player else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        player.volume = level.gain
        player.currentTime = 0
        player.play()
    }

    /// A soft two-note motif (E5 then A5) played twice, each note a sine plus a quiet octave
    /// with a slow bell-like decay; ~3.6 s in all, as 16-bit mono WAV.
    private static func makeChime() -> Data {
        let rate = 44_100.0
        let length = Int(rate * 3.6)
        var samples = [Double](repeating: 0, count: length)

        func note(_ frequency: Double, start: Double, duration: Double) {
            let first = Int(start * rate)
            let count = Int(duration * rate)
            for i in 0..<count where first + i < length {
                let t = Double(i) / rate
                let attack = min(1, t / 0.02)        // 20 ms fade-in: no click
                let decay = exp(-t * 2.2)            // slow bell-like tail
                let release = min(1, (duration - t) / 0.2) // 200 ms fade-out: no click at the cut
                let tone = sin(2 * .pi * frequency * t) + 0.25 * sin(4 * .pi * frequency * t)
                samples[first + i] += tone * attack * decay * release
            }
        }
        note(659.25, start: 0.00, duration: 1.6)
        note(880.00, start: 0.35, duration: 1.8)
        note(659.25, start: 1.40, duration: 1.6)
        note(880.00, start: 1.75, duration: 1.85)

        let peak = samples.map(abs).max() ?? 1
        let pcm = samples.map { Int16(($0 / peak) * 0.8 * Double(Int16.max)) }

        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let byteCount = UInt32(pcm.count * 2)
        data.append(contentsOf: "RIFF".utf8); append(UInt32(36) + byteCount)
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8); append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
        append(UInt32(rate)); append(UInt32(rate) * 2); append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: "data".utf8); append(byteCount)
        pcm.forEach { append($0) }
        return data
    }
}

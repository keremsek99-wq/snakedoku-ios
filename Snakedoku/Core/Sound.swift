import AVFoundation

/// Small synthesized sound set: soft stitch ticks, plucked notes for buttons and
/// patch tunes, a low thud for a tangle. No audio files, no third-party code.
final class Sound {
    static let shared = Sound()

    enum Voice: String {
        case pluck, tick, thud
    }

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayer = 0
    private var buffers: [String: AVAudioPCMBuffer] = [:]
    private let format: AVAudioFormat?
    private let sampleRate: Double = 44_100

    var enabled: Bool {
        UserDefaults.standard.object(forKey: AppSettings.soundKey) as? Bool ?? true
    }

    private init() {
        format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)
        guard let format else { return }
        for _ in 0..<6 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
        engine.mainMixerNode.outputVolume = 0.9
    }

    // MARK: - Game sounds

    /// A soft tick per stitch; pitch climbs as the line fills the board.
    func stitch(progress: Double) {
        let midi = 84 + Int((max(0, min(1, progress)) * 12).rounded())
        play(midi: midi, voice: .tick, volume: 0.22)
    }

    func button(note: Int) {
        play(midi: note, voice: .pluck, volume: 0.55)
    }

    func blocked() {
        play(midi: 52, voice: .tick, volume: 0.3)
    }

    func tangle() {
        play(midi: 40, voice: .thud, volume: 0.7)
    }

    /// Plays notes at the given delays (seconds from now).
    func sequence(_ notes: [(midi: Int, delay: Double)]) {
        for note in notes {
            DispatchQueue.main.asyncAfter(deadline: .now() + note.delay) { [weak self] in
                self?.play(midi: note.midi, voice: .pluck, volume: 0.55)
            }
        }
    }

    // MARK: - Engine

    func play(midi: Int, voice: Voice, volume: Float) {
        guard enabled, !players.isEmpty, start(), let pcm = self.buffer(midi: midi, voice: voice) else { return }
        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        player.volume = volume
        player.scheduleBuffer(pcm, at: nil, options: [], completionHandler: nil)
        if !player.isPlaying { player.play() }
    }

    private func start() -> Bool {
        if engine.isRunning { return true }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            try engine.start()
            for player in players { player.play() }
            return true
        } catch {
            return false
        }
    }

    private func buffer(midi: Int, voice: Voice) -> AVAudioPCMBuffer? {
        let key = "\(voice.rawValue)-\(midi)"
        if let hit = buffers[key] { return hit }
        guard let format = self.format else { return nil }
        let frequency = 440 * pow(2, Double(midi - 69) / 12)
        let duration: Double
        switch voice {
        case .pluck: duration = 1.1
        case .tick: duration = 0.06
        case .thud: duration = 0.35
        }
        let frames = AVAudioFrameCount(duration * sampleRate)
        guard let made = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let channel = made.floatChannelData?[0] else { return nil }
        made.frameLength = frames
        for i in 0..<Int(frames) {
            let t = Double(i) / sampleRate
            let attack = min(1, t / 0.004)
            var sample: Double
            switch voice {
            case .pluck:
                // A few harmonics with faster decay up high: a soft, woody pluck.
                let env = attack * exp(-t * 3.2)
                sample = sin(2 * .pi * frequency * t)
                    + 0.45 * sin(4 * .pi * frequency * t) * exp(-t * 4)
                    + 0.2 * sin(6 * .pi * frequency * t) * exp(-t * 7)
                sample *= env * 0.42
            case .tick:
                let env = attack * exp(-t * 70)
                sample = sin(2 * .pi * frequency * t) * env * 0.5
            case .thud:
                let bend = frequency * (1 - 0.35 * min(1, t / duration))
                let env = attack * exp(-t * 9)
                sample = (sin(2 * .pi * bend * t) + 0.3 * sin(4 * .pi * bend * t)) * env * 0.6
            }
            // Fade the tail so buffers never click.
            let tail = min(1, (duration - t) / 0.01)
            channel[i] = Float(sample * tail)
        }
        buffers[key] = made
        return made
    }
}

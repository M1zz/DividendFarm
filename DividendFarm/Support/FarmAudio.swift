import AVFoundation

/// Calm background music and small sound effects, synthesized in code (no audio assets),
/// in the same spirit as the string pixel-art sprites.
///
/// Uses the `.ambient` session category: it mixes with the user's own music and
/// respects the silent switch. Call from the main thread only.
final class FarmAudio {
    static let shared = FarmAudio()

    enum Effect: CaseIterable {
        case egg      // dividend received
        case hatch    // reinvested
        case coin     // new holding / sample farm
    }

    private static let sampleRate = 44_100.0
    private static let musicVolume: Float = 0.32
    private static let sfxVolume: Float = 0.55

    private let engine = AVAudioEngine()
    private let musicNode = AVAudioPlayerNode()
    private let sfxNodes = (0..<3).map { _ in AVAudioPlayerNode() }
    private var nextSfx = 0
    private let format = AVAudioFormat(standardFormatWithSampleRate: FarmAudio.sampleRate, channels: 2)!

    private var musicBuffer: AVAudioPCMBuffer?
    private var effectBuffers: [Effect: AVAudioPCMBuffer] = [:]
    private let sessionQueue = DispatchQueue(label: "DividendFarm.audioSession", qos: .userInitiated)
    private var started = false
    private var sessionReady = false
    private var musicScheduled = false
    private var observers: [NSObjectProtocol] = []

    private init() {}

    // MARK: Settings

    var musicEnabled: Bool {
        #if DEBUG
        // Development builds stay quiet; launch with `-music` to hear the soundtrack.
        guard ProcessInfo.processInfo.arguments.contains("-music") else { return false }
        #endif
        return UserDefaults.standard.object(forKey: AppKeys.musicOn) as? Bool ?? true
    }

    var effectsEnabled: Bool {
        UserDefaults.standard.object(forKey: AppKeys.effectsOn) as? Bool ?? true
    }

    // MARK: Lifecycle

    /// Sets up the engine once and starts rendering the music loop in the background.
    func start() {
        guard !started else { resume(); return }
        started = true

        // Session calls round-trip to the audio server and can block, so keep them off the main thread.
        // The engine waits for `sessionReady` so it never starts under the default (non-mixing) category.
        sessionQueue.async { [weak self] in
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.ambient, mode: .default)
            try? session.setActive(true)
            DispatchQueue.main.async {
                self?.sessionReady = true
                self?.resume()
            }
        }

        engine.attach(musicNode)
        engine.connect(musicNode, to: engine.mainMixerNode, format: format)
        musicNode.volume = Self.musicVolume
        for node in sfxNodes {
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            node.volume = Self.sfxVolume
        }

        for effect in Effect.allCases {
            effectBuffers[effect] = makeBuffer(Synth.render(effect, sampleRate: Self.sampleRate))
        }

        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification,
                                            object: nil, queue: .main) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            if raw == AVAudioSession.InterruptionType.ended.rawValue { self?.resume() }
        })
        observers.append(center.addObserver(forName: .AVAudioEngineConfigurationChange,
                                            object: engine, queue: .main) { [weak self] _ in
            self?.musicScheduled = false
            self?.resume()
        })

        let rate = Self.sampleRate
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let samples = Synth.renderMusic(sampleRate: rate)
            DispatchQueue.main.async {
                guard let self else { return }
                self.musicBuffer = self.makeBuffer(samples)
                self.updateMusic()
            }
        }
    }

    /// Called when the app comes back to the foreground or an interruption ends.
    func resume() {
        guard started, sessionReady else { return }
        if !engine.isRunning {
            musicScheduled = false
            do { try engine.start() } catch { return }
        }
        updateMusic()
    }

    /// Called when the app leaves the foreground.
    func pause() {
        guard started else { return }
        musicNode.pause()
        engine.pause()
    }

    /// Plays or pauses the loop to match the setting.
    func updateMusic() {
        guard started, engine.isRunning, let buffer = musicBuffer else { return }
        if musicEnabled {
            if !musicScheduled {
                musicNode.stop()
                musicNode.scheduleBuffer(buffer, at: nil, options: .loops)
                musicScheduled = true
            }
            if !musicNode.isPlaying { musicNode.play() }
        } else {
            musicNode.pause()
        }
    }

    func play(_ effect: Effect) {
        guard effectsEnabled, started, let buffer = effectBuffers[effect] else { return }
        if !engine.isRunning { resume() }
        guard engine.isRunning else { return }
        let node = sfxNodes[nextSfx]
        nextSfx = (nextSfx + 1) % sfxNodes.count
        node.stop()
        node.scheduleBuffer(buffer, at: nil)
        node.play()
    }

    private func makeBuffer(_ samples: Synth.Stereo) -> AVAudioPCMBuffer? {
        let count = samples.left.count
        guard count > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let channels = buffer.floatChannelData else { return nil }
        buffer.frameLength = AVAudioFrameCount(count)
        samples.left.withUnsafeBufferPointer { channels[0].update(from: $0.baseAddress!, count: count) }
        samples.right.withUnsafeBufferPointer { channels[1].update(from: $0.baseAddress!, count: count) }
        return buffer
    }
}

// MARK: - Synthesis

/// Tiny additive synth. Pure functions so the music can render off the main thread.
enum Synth {
    struct Stereo {
        var left: [Float]
        var right: [Float]
    }

    private struct Voice {
        var harmonics: [(multiple: Double, amp: Double)]
        var attack: Double
        /// Exponential decay time constant. `nil` = sustain until release.
        var decay: Double?
        var release: Double
    }

    private static let pluck = Voice(harmonics: [(1, 1), (2, 0.28), (3, 0.06)],
                                     attack: 0.006, decay: 0.55, release: 0.6)
    private static let pad = Voice(harmonics: [(1, 1), (2, 0.12)],
                                   attack: 1.4, decay: nil, release: 1.6)
    private static let bass = Voice(harmonics: [(1, 1), (2, 0.18)],
                                    attack: 0.04, decay: 1.6, release: 0.3)
    private static let chime = Voice(harmonics: [(1, 1), (2.76, 0.18), (5.4, 0.05)],
                                     attack: 0.004, decay: 0.22, release: 0.05)

    private static func hz(_ midi: Double) -> Double { 440 * pow(2, (midi - 69) / 12) }

    /// Mixes one note into `out`. Indices wrap around so tails continue into the loop start.
    private static func add(_ voice: Voice, midi: Double, start: Double, length: Double,
                            amp: Double, pan: Double, detune: Double = 1,
                            into out: inout Stereo, sampleRate: Double, wrap: Bool) {
        let total = out.left.count
        let freq = hz(midi) * detune
        let tail = voice.decay.map { min($0 * 5, 4) } ?? voice.release
        let n = Int((length + tail) * sampleRate)
        let first = Int(start * sampleRate)
        let gl = Float(sqrt((1 - pan) / 2) * amp)
        let gr = Float(sqrt((1 + pan) / 2) * amp)
        let norm = voice.harmonics.reduce(0) { $0 + $1.amp }
        let step = 2 * Double.pi * freq / sampleRate

        for i in 0..<n {
            let t = Double(i) / sampleRate
            var env = min(1, t / voice.attack)
            if let d = voice.decay { env *= exp(-t / d) }
            if t > length { env *= max(0, 1 - (t - length) / voice.release) }
            if env < 0.0001 && t > voice.attack { break }

            var s = 0.0
            for h in voice.harmonics { s += h.amp * sin(step * h.multiple * Double(i)) }
            let v = Float(s / norm * env)

            var j = first + i
            if j >= total {
                guard wrap else { break }
                j %= total
            }
            out.left[j] += v * gl
            out.right[j] += v * gr
        }
    }

    private static func normalize(_ out: inout Stereo, peak target: Float) {
        let peak = max(out.left.map(abs).max() ?? 0, out.right.map(abs).max() ?? 0)
        guard peak > 0 else { return }
        let k = target / peak
        for i in out.left.indices {
            out.left[i] *= k
            out.right[i] *= k
        }
    }

    /// An 8-bar seamless loop at a slow tempo: soft pad chords, a low bass note,
    /// and a sparse music-box melody on the major pentatonic with a gentle echo.
    static func renderMusic(sampleRate: Double) -> Stereo {
        let beat = 60.0 / 64.0
        let bar = beat * 4
        let bars: [(bass: Double, chord: [Double], melody: [(beat: Double, midi: Double)])] = [
            (48, [60, 64, 67, 71], [(0, 76), (1, 79), (2.5, 81), (3, 79)]),            // Cmaj7
            (45, [57, 60, 64, 67], [(0, 76), (2, 72), (3, 74)]),                        // Am7
            (41, [53, 57, 60, 64], [(0, 72), (1, 76), (1.5, 79), (3, 76)]),             // Fmaj7
            (43, [55, 59, 62, 64], [(0, 74), (2, 79), (3, 74)]),                        // G6
            (48, [60, 64, 67, 71], [(0, 76), (1, 79), (2, 84), (3.5, 83)]),            // Cmaj7
            (40, [52, 55, 59, 62], [(0, 79), (2, 76), (3, 74)]),                        // Em7
            (41, [53, 57, 60, 64], [(0, 72), (1, 77), (2, 81), (3, 79)]),               // Fmaj7
            (43, [55, 60, 62, 67], [(0, 79), (2, 74)]),                                 // Gsus4
        ]
        let total = Int(Double(bars.count) * bar * sampleRate)
        var out = Stereo(left: .init(repeating: 0, count: total), right: .init(repeating: 0, count: total))

        for (index, b) in bars.enumerated() {
            let t0 = Double(index) * bar
            for (k, note) in b.chord.enumerated() {
                let pan = Double(k) / Double(b.chord.count - 1) * 0.8 - 0.4
                add(pad, midi: note, start: t0, length: bar, amp: 0.05, pan: -pan, detune: 0.9985,
                    into: &out, sampleRate: sampleRate, wrap: true)
                add(pad, midi: note, start: t0, length: bar, amp: 0.05, pan: pan, detune: 1.0015,
                    into: &out, sampleRate: sampleRate, wrap: true)
            }
            add(bass, midi: b.bass, start: t0, length: bar, amp: 0.16, pan: 0,
                into: &out, sampleRate: sampleRate, wrap: true)
            for (k, m) in b.melody.enumerated() {
                let pan = k.isMultiple(of: 2) ? 0.25 : -0.25
                let start = t0 + m.beat * beat
                add(pluck, midi: m.midi, start: start, length: beat, amp: 0.12, pan: pan,
                    into: &out, sampleRate: sampleRate, wrap: true)
                add(pluck, midi: m.midi, start: start + beat * 0.75, length: beat, amp: 0.035, pan: -pan * 2,
                    into: &out, sampleRate: sampleRate, wrap: true)
            }
        }
        normalize(&out, peak: 0.7)
        return out
    }

    static func render(_ effect: FarmAudio.Effect, sampleRate: Double) -> Stereo {
        let notes: [(time: Double, midi: Double, amp: Double)]
        let voice: Voice
        switch effect {
        case .egg:
            voice = chime
            notes = [(0, 88, 0.8), (0.09, 91, 0.7)]
        case .hatch:
            voice = pluck
            notes = [(0, 72, 0.6), (0.08, 76, 0.6), (0.16, 79, 0.6), (0.24, 84, 0.7),
                     (0.36, 88, 0.45), (0.36, 91, 0.3)]
        case .coin:
            voice = chime
            notes = [(0, 83, 0.7), (0.07, 88, 0.8)]
        }
        let length = (notes.map(\.time).max() ?? 0) + 1.2
        let count = Int(length * sampleRate)
        var out = Stereo(left: .init(repeating: 0, count: count), right: .init(repeating: 0, count: count))
        for (k, n) in notes.enumerated() {
            let pan = notes.count > 1 ? Double(k) / Double(notes.count - 1) * 0.4 - 0.2 : 0
            add(voice, midi: n.midi, start: n.time, length: 0.1, amp: n.amp, pan: pan,
                into: &out, sampleRate: sampleRate, wrap: false)
        }
        normalize(&out, peak: 0.8)
        return out
    }
}

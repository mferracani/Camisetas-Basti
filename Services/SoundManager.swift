import AVFoundation
import Combine
import Foundation

@MainActor
final class SoundManager {
    static let shared = SoundManager()
    
    private var players: [String: AVAudioPlayer] = [:]
    private let volume: Float = 0.7
    
    enum Sound: String, CaseIterable {
        case tap = "tap"
        case success = "success"
        case celebrate = "celebrate"
        case errorSoft = "error-soft"
    }
    
    private init() {
        configureSession()
        preloadAll()
    }
    
    private func configureSession() {
        #if os(iOS)
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("⚠️ Audio session error: \(error)")
        }
        #endif
    }
    
    private func preloadAll() {
        for sound in Sound.allCases {
            load(sound)
        }
    }
    
    private func load(_ sound: Sound) {
        guard let url = Bundle.main.url(forResource: sound.rawValue, withExtension: "m4a") else {
            return
        }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.volume = volume
            player.prepareToPlay()
            players[sound.rawValue] = player
        } catch {
            print("⚠️ Sound load error: \(sound.rawValue)")
        }
    }
    
    func play(_ sound: Sound) {
        guard let player = players[sound.rawValue] else { return }
        player.currentTime = 0
        player.play()
    }
    
    func playTap() { play(.tap) }
    func playSuccess() { play(.success) }
    func playCelebrate() { play(.celebrate) }
    func playError() { play(.errorSoft) }
}

/// One playback session per match. PCM is shared, AVAudioPlayer state is not.
@MainActor
final class MatchSoundscape: ObservableObject {
    enum Cue: CaseIterable, Sendable { case whistle, kick, goal, cheer, save }

    var lastSample: Double? = 0
    private var playing = false
    private var crowd: AVAudioPlayer?
    private var effects: [Cue: AVAudioPlayer] = [:]
    private var pending: Cue?

    // Keep synthesis away from display updates, including the first kickoff.
    // Only the six small PCM buffers live across matches.
    private static let bank = Task.detached(priority: .userInitiated) {
        let effects = Dictionary(uniqueKeysWithValues: Cue.allCases.map { ($0, wav($0)) })
        return (ambience: wav(nil), effects: effects)
    }

    init() {
        Task { [weak self] in
            let sounds = await MatchSoundscape.bank.value
            guard let self else { return }
            self.crowd = try? AVAudioPlayer(data: sounds.ambience)
            self.crowd?.numberOfLoops = -1
            self.effects = sounds.effects.compactMapValues { try? AVAudioPlayer(data: $0) }
            if self.playing { self.start() }
        }
    }

    func setPlaying(_ value: Bool) {
        guard value != playing else { return }
        playing = value
        if value {
            if crowd != nil { start() }
        } else {
            pending = nil
            crowd?.pause()
            for player in effects.values where player.isPlaying { player.stop() }
        }
    }

    private func start() {
        // Reuse the app's ambient session, respecting Silent Mode and other music.
        _ = SoundManager.shared
        crowd?.volume = 0
        crowd?.play()
        crowd?.setVolume(1, fadeDuration: 0.18)
        if let cue = pending {
            pending = nil
            play(cue)
        }
    }

    func play(_ cue: Cue) {
        guard playing else { return }
        guard let player = effects[cue] else {
            if effects.isEmpty { pending = cue }
            return
        }
        player.currentTime = 0
        player.play()
    }

    nonisolated static func wav(_ cue: Cue?) -> Data {
        StadiumAudio.render(cue)
    }
}

/// Offline synthesis at 24 kHz. Each render starts from the same seed so a
/// recorded replay can use the exact samples heard on the pitch.
private struct StadiumAudio {
    private static let rate = 24_000
    private let dt = 1.0 / Double(rate)
    private var samples: [Double]
    private var seed: UInt64 = 0x9371_A537_84B3_2DAF

    private init(seconds: Double) {
        samples = .init(repeating: 0, count: Int(seconds * Double(Self.rate)))
    }

    static func render(_ cue: MatchSoundscape.Cue?) -> Data {
        var mix: StadiumAudio
        let peak: Double
        switch cue {
        case nil:
            mix = StadiumAudio(seconds: 9.96)
            mix.crowd(energy: 0.5)
            for (time, note) in [(0.24, 173.0), (1.42, 156.0), (2.64, 171.0), (3.19, 155.0)] {
                mix.chant(time, duration: 0.83, from: note, to: note * 0.975, gain: 0.59)
            }
            mix.chant(5.18, duration: 1.8, from: 165, to: 196, gain: 0.43)
            mix.chant(7.25, duration: 1.4, from: 196, to: 147, gain: 0.30)
            for beat in 0..<16 {
                let time = 0.21 + Double(beat) * 0.60
                if [0, 3, 4, 8, 11, 12].contains(beat) { mix.drum(time, gain: 0.78) }
                if [2, 6, 10, 14].contains(beat) { mix.applause(time, count: 22, spread: 0.12) }
            }
            mix.stands()
            mix.loop(overlap: 0.36)
            peak = 0.125
        case .kick:
            mix = StadiumAudio(seconds: 0.34)
            mix.impact(0, leather: true)
            mix.stands()
            peak = 0.56
        case .save:
            mix = StadiumAudio(seconds: 1.55)
            mix.crowd(energy: 0.8)
            mix.chant(0.10, duration: 1.08, from: 213, to: 145, gain: 1.42)
            mix.impact(0, leather: false, gain: 2.1)
            mix.impact(0.056, leather: false, gain: 0.45)
            mix.applause(0.20, count: 60, spread: 0.74)
            mix.stands()
            peak = 0.46
        case .whistle:
            mix = StadiumAudio(seconds: 0.92)
            mix.whistle(0, duration: 0.17, gain: 0.87)
            mix.whistle(0.245, duration: 0.41, gain: 1)
            mix.stands()
            peak = 0.21
        case .goal:
            mix = StadiumAudio(seconds: 4.20)
            mix.crowd(energy: 1.8)
            mix.chant(0.00, duration: 2.46, from: 229, to: 261, gain: 1.24)
            mix.chant(0.12, duration: 3.33, from: 211, to: 182, gain: 1.05)
            mix.chant(0.23, duration: 1.94, from: 348, to: 360, gain: 0.63)
            mix.chant(1.12, duration: 1.6, from: 289, to: 270, gain: 0.58)
            mix.chant(1.52, duration: 2.04, from: 190, to: 225, gain: 0.48)
            mix.applause(0.17, count: 460, spread: 3.0)
            mix.whistle(0.83, duration: 0.28, gain: 0.30)
            mix.whistle(1.26, duration: 0.48, gain: 0.22)
            mix.whistle(2.04, duration: 0.29, gain: 0.09)
            mix.stands()
            peak = 0.56
        case .cheer:
            mix = StadiumAudio(seconds: 2.70)
            mix.crowd(energy: 1.0)
            for (time, note) in [(0.025, 179.0), (0.36, 179.0), (1.04, 205.0), (1.38, 205.0), (1.72, 231.0)] {
                mix.chant(time, duration: note > 220 ? 0.84 : 0.34, from: note * 0.91, to: note, gain: 1.72)
                mix.drum(time, gain: 2.85)
                mix.applause(time, count: 42, spread: 0.095)
            }
            mix.stands()
            peak = 0.43
        }
        return mix.pcm(peak: peak, looping: cue == nil)
    }

    private mutating func noise() -> Double {
        seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double(seed >> 32) / 2_147_483_648 - 1
    }

    /// Resonant bands model the vowels and breath of a distant crowd.
    private struct Band {
        let a: Double, b: Double, gain: Double
        var previous = 0.0, older = 0.0

        init(_ hz: Double, width: Double) {
            let radius = exp(-Double.pi * width / Double(StadiumAudio.rate))
            let angle = 2 * Double.pi * hz / Double(StadiumAudio.rate)
            a = 2 * radius * cos(angle)
            b = radius * radius
            gain = sin(angle) * sqrt(1 - b)
        }

        mutating func filter(_ input: Double) -> Double {
            let value = a * previous - b * older + gain * input
            older = previous
            previous = value
            return value
        }
    }

    private mutating func crowd(energy: Double) {
        var hum = Band(205, width: 105)
        var low = Band(420, width: 180)
        var shout = Band(712, width: 210)
        var vowel = Band(1_120, width: 330)
        var air = Band(2_850, width: 1_440)
        let duration = Double(samples.count) * dt
        for i in samples.indices {
            let t = Double(i) * dt
            let wave = 0.81 + 0.12 * sin(4.1 * t) + 0.07 * sin(7.82 * t)
            let swell = energy < 0.6 ? wave : (1 - exp(-t * 15)) * min(1, 1.8 * (1 - t / duration))
            let body = hum.filter(noise()) + low.filter(noise()) * 0.74
            let voices = shout.filter(noise()) + vowel.filter(noise()) * 0.65 + air.filter(noise()) * 0.46
            samples[i] += swell * (body + energy * voices)
        }
    }

    /// A small group of synthetic voices. Each glottal pulse excites three
    /// vocal resonances; staggered entrances keep a chant from sounding like
    /// a single pitched oscillator. Long shouts spread out in pitch.
    private mutating func chant(_ start: Double, duration: Double, from: Double, to: Double, gain: Double) {
        let spread = duration > 1 ? 0.20 : 0.079
        for _ in 0..<12 {
            let first = Int((start + (noise() + 1) * 0.049) / dt)
            let shift = 1 + spread * noise()
            let formant = 1.08 + 0.19 * noise()
            let length = duration * (0.9 + 0.10 * noise())
            let tremolo = 24 + 8 * noise()
            var chest = Band(603 * formant, width: 146)
            var mouth = Band(1_022 * formant, width: 173)
            var edge = Band(2_545 * formant, width: 260)
            var phase = 0.0
            for i in first..<min(samples.count, first + Int(length / dt)) {
                let t = Double(i - first) * dt
                let progress = t / length
                let ramp = min(1, progress * 6.4)
                let envelope = min(1, t / 0.066, (1 - progress) * 2.4)
                let pitch = (from + (to - from) * ramp) * shift + 6 * sin(t * tremolo)
                phase += pitch * dt
                if phase >= 1 { phase -= 1 }
                let pulse = phase < 0.46 ? 1 - phase / 0.46 : (phase < 0.69 ? -1 : 0)
                let source = pulse + 0.14 * noise()
                let voice = chest.filter(source) + 0.66 * mouth.filter(source) + 0.19 * edge.filter(source)
                samples[i] += voice * envelope * gain * 0.34
            }
        }
    }

    private mutating func applause(_ start: Double, count: Int, spread: Double) {
        for _ in 0..<count {
            let first = Int((start + (noise() + 1) * 0.5 * spread) / dt)
            let gain = 0.52 + 0.26 * noise()
            var hand = Band(1_430 + 660 * noise(), width: 1_100)
            for i in first..<min(samples.count, first + 1_440) {
                let t = Double(i - first) * dt
                let crack = noise()
                samples[i] += gain * (hand.filter(crack) + 0.24 * crack) * exp(-93 * t)
            }
        }
    }

    private mutating func drum(_ start: Double, gain: Double) {
        let first = Int(start / dt)
        var skin = Band(145, width: 80)
        for i in first..<min(samples.count, first + 10_800) {
            let t = Double(i - first) * dt
            let phase = 2 * Double.pi * (79 * t + 1.5 * (1 - exp(-38 * t)))
            samples[i] += gain * exp(-10 * t) * (sin(phase) + 0.48 * skin.filter(noise()))
        }
    }

    private mutating func impact(_ start: Double, leather: Bool, gain: Double = 1) {
        let first = Int(start / dt)
        var shell = Band(leather ? 410 : 690, width: 210)
        var snap = Band(leather ? 1_750 : 2_230, width: 1_300)
        for i in first..<min(samples.count, first + 5_760) {
            let t = Double(i - first) * dt
            let phase = 2 * Double.pi * ((leather ? 103 : 161) * t + 1.45 * (1 - exp(-97 * t)))
            let thud = (sin(phase) + 0.42 * sin(phase * 1.82)) * exp(-31 * t)
            let body = shell.filter(noise()) * exp(-48 * t)
            let attack = snap.filter(noise()) * exp(-115 * t)
            samples[i] += gain * (thud * (leather ? 1.3 : 0.90) + body + attack * (leather ? 1.2 : 3.8))
        }
    }

    private mutating func whistle(_ start: Double, duration: Double, gain: Double) {
        let first = Int(start / dt)
        var phase = 0.0
        var breath = Band(2_590, width: 1_200)
        for i in first..<min(samples.count, first + Int(duration / dt)) {
            let t = Double(i - first) * dt
            let gate = min(1, t / 0.016, (duration - t) / 0.038)
            let pitch = 2_335 + 165 * gate + 31 * sin(138 * t) + 10 * noise()
            phase += 2 * Double.pi * pitch * dt
            let tone = sin(phase) + 0.58 * sin(phase * 1.066) + 0.18 * sin(phase * 2)
            samples[i] += gain * gate * ((0.78 + 0.22 * sin(208 * t)) * tone + 0.25 * breath.filter(noise()))
        }
    }

    /// Several short, damped reflections give all sounds the same acoustic space.
    private mutating func stands() {
        for delay in [887, 1_471, 2_129] {
            var reflection = 0.0
            for i in delay..<samples.count {
                reflection += 0.64 * (samples[i - delay] - reflection)
                samples[i] += reflection * 0.21
            }
        }
    }

    private mutating func loop(overlap: Double) {
        let count = Int(overlap / dt)
        let end = samples.count - count
        for i in 0..<count {
            let phase = Double(i) / Double(count) * .pi * 0.5
            samples[i] = samples[i] * sin(phase) + samples[end + i] * cos(phase)
        }
        samples.removeLast(count)
    }

    private func pcm(peak: Double, looping: Bool) -> Data {
        let maximum = samples.reduce(0.001) { max($0, abs($1)) }
        let scale = peak * Double(Int16.max) / maximum
        var mono = [Int16]()
        mono.reserveCapacity(samples.count)
        for i in samples.indices {
            let fade = looping ? 1 : min(1, Double(i) / 48, Double(samples.count - i - 1) / 1_200)
            mono.append(Int16(samples[i] * scale * fade).littleEndian)
        }
        let size = UInt32(mono.count * 2)
        var data = Data(capacity: 44 + Int(size))
        func write<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        data.append(contentsOf: "RIFF".utf8)
        write(size + 36)
        data.append(contentsOf: "WAVEfmt ".utf8)
        write(UInt32(16))
        write(UInt16(1))
        write(UInt16(1))
        write(UInt32(Self.rate))
        write(UInt32(Self.rate * 2))
        write(UInt16(2))
        write(UInt16(16))
        data.append(contentsOf: "data".utf8)
        write(size)
        mono.withUnsafeBytes { data.append(contentsOf: $0) }
        return data
    }
}

extension MatchSoundscape {
    /// The presentation clock is authoritative. Never catch up skipped effects
    /// after seeking, resuming the app, or returning from a replay.
    func advance(to now: Double, duration: Double, beats: [MatchBeat], supportedSide: MatchSide?) {
        defer { lastSample = now }
        guard let lastSample, now > lastSample, now - lastSample < 0.20, duration > 0 else { return }
        let lo = lastSample / duration
        let hi = now / duration
        for b in beats where b.endProgress >= lo && b.startProgress <= hi {
            func crossed(_ fraction: Double) -> Bool {
                let at = b.startProgress + (b.endProgress - b.startProgress) * fraction
                return lo < at && hi >= at
            }
            if let contact = MatchPresentation.releaseTime(b, duration: duration), crossed(contact) { play(.kick) }
            switch b.action {
            case .kickoff, .foul, .finalWhistle:
                if crossed(0.04) { play(.whistle) }
            case let .shot(shooter, outcome):
                if crossed(MatchPresentation.shotImpactProgress) {
                    if outcome == .goal { play(.goal) }
                    if outcome == .saved { play(.save) }
                }
                if outcome == .goal && shooter.side == supportedSide && crossed(0.97) { play(.cheer) }
            default: break
            }
        }
    }
}

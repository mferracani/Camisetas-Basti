import Combine
import Foundation

/// Each physical button keeps its identity through changes of possession.
enum LiveKey: String, CaseIterable {
    case shoot, through, pass, sprint, tackle
}

@MainActor
final class LiveFrames: ObservableObject {
    @Published var tick = 0
}

/// Only the pitch and the radar subscribe to display ticks. Score and button
/// state are invalidated on a change of minute, phase, possession or input.
@MainActor
final class LiveSession: ObservableObject {
    private struct HUD: Equatable {
        let phase: LivePhase
        let attacking, canTackle: Bool
        let side: MatchSide
        let minute, kicks, eventID: Int
        let animating, notice: Bool
    }

    private let clock = MatchPlaybackClock()
    private let audio = MatchSoundscape()
    private var stamp: HUD?
    private var lastEvent = 0
    private var lastSequence = 0
    private var started = false
    private var chargeTime = 0.0
    let frames = LiveFrames()
    private(set) var game: LiveMatch
    private(set) var held = Set<LiveKey>()
    private(set) var charge: LiveKey?
    @Published private(set) var paused = false
    private(set) var sound = true

    init(game: LiveMatch) {
        self.game = game
        lastSequence = game.sequence
        clock.onAdvance = { [weak self] seconds in self?.advance(seconds) }
    }

    var power: Double { min(1, chargeTime / 0.86) }
    var canPlay: Bool { !paused && game.inPlay }
    var showNotice: Bool {
        game.phase == .playing && game.playTime - game.lastEventTime < 0.78 &&
            [.save, .post, .block].contains(game.event)
    }

    func start() {
        guard !started else { return }
        started = true
        if !paused {
            audio.setPlaying(sound)
            clock.start(reducedMotion: false)
        }
    }

    func stop() {
        started = false
        clock.stop()
        audio.setPlaying(false)
        clear()
    }

    func pause() {
        guard !paused && game.phase != .final else { return }
        clock.pause()
        paused = true
        clear()
        audio.setPlaying(false)
        objectWillChange.send()
    }

    func substitute(_ team: Team, side: MatchSide, role: Int, reserve: Int) -> Bool {
        guard paused, let roster = MatchRoster.squads[team.id],
              game.substitute(roster, side: side, role: role, reserve: reserve) else { return false }
        clear()
        frames.tick += 1
        objectWillChange.send()
        return true
    }

    func resume() {
        guard paused else { return }
        paused = false
        if started {
            audio.setPlaying(sound)
            clock.start(reducedMotion: false)
        }
        objectWillChange.send()
    }

    func toggleSound() {
        sound.toggle()
        audio.setPlaying(started && !paused && sound)
        objectWillChange.send()
    }

    private func clear() {
        game.clearControls()
        held.removeAll()
        charge = nil
        chargeTime = 0
        lastSequence = game.sequence
    }

    func advance(_ dt: Double) {
        guard !paused && game.phase != .final else { return }
        // A human restart and an unchosen penalty can wait indefinitely.
        // Keep the display link responsive without redrawing a static field.
        if game.phase == .penalties && game.penalties.pending == nil { return }
        if case .ready = game.phase, game.restartSide == game.human,
           game.input.stick == .zero, charge == nil { return }
        if charge != nil { chargeTime += dt }
        game.advance(dt)
        refresh()
    }

    private func refresh() {
        if game.sequence != lastSequence {
            // Holding pressure through a recovery is never a through pass.
            // Sprint and direction stay continuous only during live play.
            if game.phase == .playing {
                held.formIntersection([.sprint])
                game.input.press = false
            } else { held.removeAll() }
            charge = nil
            chargeTime = 0
            lastSequence = game.sequence
        }
        if game.eventID != lastEvent {
            lastEvent = game.eventID
            if sound && started {
                switch game.event {
                case .stoppage: break
                case .kick, .turnover, .post, .block: audio.play(.kick)
                case .save: audio.play(.save)
                case .goal: audio.play(.goal)
                }
            }
        }
        let next = HUD(phase: game.phase, attacking: game.attacking, canTackle: game.challenger != nil, side: game.human, minute: game.minute,
                       kicks: game.penalties.kicks.count, eventID: lastEvent,
                       animating: game.penalties.pending != nil, notice: showNotice)
        if stamp != next {
            stamp = next
            objectWillChange.send()
        }
        frames.tick &+= 1
        if game.phase == .final {
            clock.stop()
            audio.setPlaying(false)
        }
    }

    func moveStick(_ stick: FieldVector) {
        guard canPlay else { return }
        if !game.easy {
            if stick.length >= 0.94 { down(.sprint) }
            else { release(.sprint) }
        }
        steer(stick)
    }

    func steer(_ stick: FieldVector) {
        guard canPlay else { return }
        game.input.stick = stick.limited(1)
        if case .ready = game.phase { frames.tick &+= 1 }
    }

    func choose(_ slot: Int) {
        guard canPlay else { return }
        game.chooseDefender(slot)
        frames.tick &+= 1
    }

    func down(_ key: LiveKey) {
        guard canPlay, held.insert(key).inserted else { return }
        switch key {
        case .sprint: game.input.sprint = true
        case .pass: game.perform(game.attacking ? .pass : .change)
        case .tackle:
            game.perform(.tackle)
            held.remove(.tackle) // The contextual surface leaves the hierarchy immediately.
        case .through where !game.attacking: game.input.press = true
        case .shoot where !game.attacking: game.perform(.tackle)
        case .shoot where game.easy || game.phase == .ready(.penalty) || game.phase == .ready(.freeKick): game.perform(.shoot)
        case .shoot, .through:
            if charge == nil {
                charge = key
                chargeTime = 0
            }
        }
        refresh()
        objectWillChange.send()
    }

    func release(_ key: LiveKey, cancelled: Bool = false) {
        guard held.remove(key) != nil else { return }
        if key == .sprint { game.input.sprint = false }
        if key == .through { game.input.press = false }
        if charge == key {
            if canPlay, !cancelled, game.attacking {
                game.perform(key == .shoot ? .shoot : .through, power: power)
            }
            charge = nil
            chargeTime = 0
        }
        refresh()
        objectWillChange.send()
    }

    func activate(_ key: LiveKey) {
        if held.contains(key) { release(key); return }
        down(key)
        if key != .sprint && !(key == .through && !game.attacking) { release(key) }
    }

    func penalty(_ zone: LivePenalties.Zone) {
        guard !paused else { return }
        game.penalty(zone)
        refresh()
    }
}

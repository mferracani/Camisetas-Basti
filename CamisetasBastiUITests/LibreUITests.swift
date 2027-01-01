import XCTest

@MainActor
final class LibreUITests: XCTestCase {
    private func start(duration: Double = 99, seed: UInt64? = nil, reduced: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting"]
        if reduced { app.launchArguments.append("--match-reduce-motion") }
        if let seed { app.launchEnvironment["LIBRE_QA_SEED"] = String(seed) }
        if duration != 99 {
            app.launchEnvironment["LIBRE_QA_DURATION"] = "\(duration)"
        } else {
            app.launchArguments.append("--motion-diagnostics")
        }
        app.launch()
        let prompt = app.buttons["splash.enter"]
        XCTAssertTrue(prompt.waitForExistence(timeout: 10))
        capture("01 Bienvenida")
        prompt.tap()
        XCTAssertTrue(app.buttons["home.friendly"].waitForExistence(timeout: 6))
        return app
    }

    private func capture(_ name: String) {
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.lifetime = .keepAlways
        image.name = name
        add(image)
    }

    private func press(_ app: XCUIApplication, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[id]
        XCTAssertTrue(button.waitForExistence(timeout: 6), "Falta \(id)", file: file, line: line)
        XCTAssertTrue(button.isEnabled, file: file, line: line)
        button.tap()
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func testQuickMatchMoveShootPauseAndLeave() {
        let app = start()
        capture("02 Inicio")
        press(app, "home.friendly")
        XCTAssertTrue(app.buttons["lineup.play"].waitForExistence(timeout: 5))
        capture("03 Previa")
        press(app, "lineup.play")
        let score = element(app, "live.score")
        XCTAssertTrue(score.waitForExistence(timeout: 8))
        capture("04 Saque inicial")
        let ids = ["live.stick", "live.pass", "live.shoot", "live.pause"]
        XCTAssertFalse(app.buttons["live.through"].exists)
        XCTAssertFalse(app.buttons["live.sprint"].exists)
        XCTAssertGreaterThanOrEqual(app.buttons["live.shoot"].frame.width, 120)
        XCTAssertGreaterThanOrEqual(app.buttons["live.pass"].frame.width, 96)
        XCTAssertFalse(app.buttons["live.shoot"].frame.intersects(app.buttons["live.pass"].frame))
        let controls = ids.map { app.buttons[$0] }
        for control in controls {
            XCTAssertTrue(control.exists, "\(control)")
            XCTAssertGreaterThanOrEqual(min(control.frame.height, control.frame.width), 56)
        }
        XCTAssertTrue(element(app, "live.radar").exists)
        let stick = app.buttons["live.stick"].coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
        stick.press(forDuration: 0.09, thenDragTo: stick.withOffset(.init(dx: 78, dy: 38)),
                    withVelocity: .fast, thenHoldForDuration: 0.92)
        capture("05 Avance")
        XCTAssertNotEqual(score.value as? String, "Minuto 1")
        app.buttons["live.shoot"].press(forDuration: 0.44)
        capture("06 Jugada")
        press(app, "live.pause")
        capture("07 Pausa")
        press(app, "live.sound")
        press(app, "live.resume")
        press(app, "live.pause")
        press(app, "live.exit")
        press(app, "live.discard")
        XCTAssertTrue(app.buttons["lineup.play"].waitForExistence(timeout: 5))
    }
}

extension LibreUITests {
    func testWorldCupVisitorPlaysAndStoresOnlyTheFinishedScore() {
        let app = start(duration: 1.2)
        press(app, "home.tournament")
        let fixture = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "MEX", "RSA")).firstMatch
        XCTAssertTrue(fixture.waitForExistence(timeout: 6))
        capture("10 Mundial")
        fixture.tap()
        XCTAssertTrue(app.buttons["lineup.play"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["lineup.edit.home"].exists)
        press(app, "lineup.away")
        XCTAssertTrue(app.buttons["lineup.away"].isSelected)
        capture("11 Elegir visitante")
        press(app, "lineup.play")
        press(app, "live.pause")
        press(app, "live.exit")
        press(app, "live.discard")
        XCTAssertTrue(fixture.waitForExistence(timeout: 5))
        XCTAssertTrue(fixture.isEnabled)
        XCTAssertTrue(fixture.label.contains("VS"))
        fixture.tap()
        press(app, "lineup.away")
        press(app, "lineup.play")
        press(app, "live.pass")
        let score = element(app, "live.finalScore")
        XCTAssertTrue(score.waitForExistence(timeout: 8))
        let goals = score.label.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init)
        XCTAssertEqual(goals.count, 2)
        capture("12 Final visitante")
        press(app, "live.finish")
        XCTAssertTrue(fixture.waitForExistence(timeout: 5))
        XCTAssertFalse(fixture.isEnabled)
        XCTAssertEqual(fixture.label.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init), goals)
        capture("13 Resultado en el grupo")
        press(app, "tournament.simulateAll")
        XCTAssertTrue(app.buttons["worldCup.champion.close"].waitForExistence(timeout: 12))
        capture("13b Campeón del Mundial")
        press(app, "worldCup.champion.close")
        XCTAssertTrue(fixture.waitForExistence(timeout: 6))
        XCTAssertFalse(fixture.isEnabled)
        XCTAssertEqual(fixture.label.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init), goals)
        XCTAssertEqual(element(app, "wc.progress").label, "104 DE 104 PARTIDOS")
        capture("13c Grupos completos")
        press(app, "wc.knockout")
        for number in 73...104 {
            let card = app.buttons["wc.knockout.wc26_m\(number)"]
            XCTAssertTrue(card.exists, "Falta el cruce \(number)")
            XCTAssertFalse(card.isEnabled, "El cruce \(number) ya debería estar resuelto")
        }
        capture("13d Llaves del Mundial")
    }
}

extension LibreUITests {
    private func startArgentina(_ app: XCUIApplication) {
        press(app, "home.tournament")
        press(app, "tournament.competition")
        press(app, "ARGENTINA")
    }

    func testCupPlaysShootoutWithBothRolesAndAdvances() {
        let app = start(duration: 0.7)
        startArgentina(app)
        let game = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'cup.play.' AND enabled == true")).firstMatch
        XCTAssertTrue(game.waitForExistence(timeout: 8))
        let fixtureID = game.identifier
        capture("14 Copa de clubes")
        game.tap()
        press(app, "lineup.play")
        press(app, "live.pass")
        let finish = app.buttons["live.finish"]
        var shots = 0
        while !finish.exists && shots < 30 {
            let key = "live.penalty.\(shots % 3 - 1)"
            let button = app.buttons[key]
            if !button.waitForExistence(timeout: 5) { break }
            if shots == 0 {
                XCTAssertTrue(app.staticTexts["PATEÁ"].exists)
                capture("15 Patear")
            } else if shots == 1 {
                XCTAssertTrue(app.staticTexts["ATAJÁ"].exists)
                capture("16 Atajar")
            }
            button.tap()
            shots += 1
        }
        XCTAssertGreaterThanOrEqual(shots, 6)
        XCTAssertTrue(finish.waitForExistence(timeout: 6))
        let score = element(app, "live.finalPenalties")
        XCTAssertTrue(score.exists)
        let penalties = score.label.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init)
        XCTAssertEqual(penalties.count, 2)
        XCTAssertNotEqual(penalties.first, penalties.last)
        XCTAssertEqual(element(app, "live.finalScore").label, "0 – 0")
        capture("17 Resultado por penales")
        finish.tap()
        let finishedGame = app.buttons[fixtureID]
        XCTAssertTrue(finishedGame.waitForExistence(timeout: 6))
        XCTAssertFalse(finishedGame.isEnabled)
        XCTAssertTrue(finishedGame.label.contains("PEN"))
        capture("18 Copa resuelta")
    }

    func testLeagueGameReturnsToSameDayAsDraw() {
        let app = start(duration: 0.75)
        startArgentina(app)
        press(app, "tournament.league")
        let fixture = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'league.play.'")).firstMatch
        XCTAssertTrue(fixture.waitForExistence(timeout: 6))
        let played = fixture.identifier
        capture("20 Liga")
        fixture.tap()
        press(app, "lineup.play")
        press(app, "live.pass")
        XCTAssertTrue(app.buttons["live.finish"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["EMPATE"].exists)
        app.buttons["live.finish"].tap()
        XCTAssertTrue(app.buttons["tournament.league"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons[played].exists)
        let result = element(app, played.replacingOccurrences(of: "league.play.", with: "league.score."))
        XCTAssertTrue(result.waitForExistence(timeout: 4))
        XCTAssertTrue(result.label.contains("0,"))
        capture("21 Resultado de liga")
    }
}

extension LibreUITests {
    func testFriendlyPickerAndBackgroundPause() {
        let app = start()
        press(app, "home.friendly")
        press(app, "lineup.edit.away")
        press(app, "picker.arg")
        capture("22 Selector")
        press(app, "picker.team.boca")
        XCTAssertTrue(app.buttons["lineup.away"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["lineup.away"].label.contains("BOCA"))
        press(app, "lineup.edit.home")
        press(app, "picker.arg")
        XCTAssertFalse(app.buttons["picker.team.boca"].isEnabled)
        press(app, "picker.team.river")
        press(app, "lineup.away")
        capture("23 Clásico")
        press(app, "lineup.play")
        press(app, "live.pass")
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(app.buttons["live.resume"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["live.stick"].exists)
        press(app, "live.resume")
        XCTAssertTrue(app.buttons["live.stick"].waitForExistence(timeout: 4))
    }

    /// Full length, using the same clock and 99-second duration as Release.
    func testFullFriendlyAndRematch() {
        let app = start()
        press(app, "home.friendly")
        press(app, "lineup.normal")
        press(app, "lineup.play")
        let stick = app.buttons["live.stick"]
        let done = app.buttons["live.finish"]
        XCTAssertTrue(stick.waitForExistence(timeout: 6))
        // Controls disappear at the whistle. Resolve their physical positions
        // at kickoff so a gesture in flight can finish after the HUD changes.
        let screen = app.frame
        func point(_ id: String, x: CGFloat = 0.5, y: CGFloat = 0.5) -> XCUICoordinate {
            let button = app.buttons[id]
            XCTAssertTrue(button.isHittable)
            let frame = button.frame
            return app.coordinate(withNormalizedOffset: .zero).withOffset(.init(
                dx: frame.minX - screen.minX + frame.width * x,
                dy: frame.minY - screen.minY + frame.height * y))
        }
        let origin = point("live.stick", x: 0.43, y: 0.54)
        let right = point("live.shoot")
        let pass = point("live.pass")
        let through = point("live.through")
        let tackle = app.buttons.matching(NSPredicate(format: "identifier == %@ AND label == %@", "live.shoot", "QUITE")).firstMatch
        let start = Date()
        var defended = false
        var attacks = 0
        var turn = 0
        while !done.exists && Date().timeIntervalSince(start) < 175 {
            guard stick.waitForExistence(timeout: 1), app.buttons["live.shoot"].exists else { continue }
            if tackle.exists {
                if !defended {
                    capture("24 Sin pelota")
                    defended = true
                }
                if turn.isMultiple(of: 2) {
                    pass.tap()
                    if app.buttons["live.through"].exists { through.press(forDuration: 1.16) }
                } else {
                    right.tap()
                }
            } else {
                if attacks == 0 { capture("25 En juego") }
                if attacks.isMultiple(of: 4) {
                    origin.press(forDuration: 0.08, thenDragTo: origin.withOffset(.init(dx: 76, dy: attacks.isMultiple(of: 8) ? -41 : 39)),
                                 withVelocity: .fast, thenHoldForDuration: 2.30)
                } else if attacks % 4 == 1 {
                    right.press(forDuration: 0.58)
                } else if attacks % 4 == 2 {
                    through.press(forDuration: 0.48)
                } else {
                    pass.tap()
                }
                attacks += 1
            }
            turn += 1
        }
        XCTAssertTrue(done.waitForExistence(timeout: 6))
        XCTAssertGreaterThanOrEqual(Date().timeIntervalSince(start), 98)
        XCTAssertTrue(defended)
        XCTAssertGreaterThan(attacks, 0)
        capture("26 Final del amistoso")
        press(app, "live.replay")
        let score = element(app, "live.score")
        XCTAssertTrue(score.waitForExistence(timeout: 6))
        XCTAssertEqual(score.value as? String, "Minuto 1")
        XCTAssertEqual(score.label.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init), [0,0])
        XCTAssertTrue(stick.exists)
    }
}

extension LibreUITests {
    private func waitForTeam(_ team: String, in app: XCUIApplication, timeout: Double = 6) {
        let score = element(app, "live.score")
        let condition = NSPredicate(format: "value ENDSWITH[c] %@", team)
        let ready = XCTNSPredicateExpectation(predicate: condition, object: score)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: timeout), .completed, String(describing: score.value))
    }

    func testEasyScoresForBothTeamsWithSingleTaps() {
        let app = start(seed: 1)
        press(app, "home.friendly")
        XCTAssertTrue(app.buttons["lineup.easy"].isSelected)
        press(app, "lineup.both")
        XCTAssertTrue(app.buttons["lineup.both"].isSelected)
        capture("30 Ambos equipos")
        press(app, "lineup.play")
        waitForTeam("ARG", in: app)
        let start = Date()
        for (dx, side, expected) in [(80.0, "FRA", [1,0]), (-80.0, "ARG", [1,1])] {
            let origin = app.buttons["live.stick"].coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
            origin.press(forDuration: 0.08, thenDragTo: origin.withOffset(.init(dx: dx, dy: 0)),
                         withVelocity: .fast, thenHoldForDuration: 3.4)
            capture(dx > 0 ? "31 Avance ARG" : "34 Avance FRA")
            app.buttons["live.shoot"].tap()
            XCTAssertTrue(app.staticTexts["¡GOL!"].waitForExistence(timeout: 4))
            capture(dx > 0 ? "32 Gol ARG" : "35 Gol FRA")
            waitForTeam(side, in: app)
            XCTAssertTrue(app.buttons["live.shoot"].exists)
            let score = element(app, "live.score").label
            XCTAssertEqual(score.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init), expected)
            capture(dx > 0 ? "33 Saque FRA" : "36 Saque ARG")
        }
        XCTAssertLessThan(Date().timeIntervalSince(start), 60)
    }

    func testEasyDiagonalWithFixedVisitorAndReducedMotion() {
        let app = start(seed: 1, reduced: true)
        press(app, "home.friendly")
        press(app, "lineup.both")
        press(app, "lineup.away")
        XCTAssertFalse(app.buttons["lineup.both"].isSelected)
        XCTAssertTrue(app.buttons["lineup.away"].isSelected)
        press(app, "lineup.play")
        let origin = app.buttons["live.stick"].coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
        origin.press(forDuration: 0.08, thenDragTo: origin.withOffset(.init(dx: -80, dy: 28)),
                     withVelocity: .fast, thenHoldForDuration: 3.4)
        capture("40 Diagonal visitante")
        app.buttons["live.shoot"].tap()
        XCTAssertTrue(app.staticTexts["¡GOL!"].waitForExistence(timeout: 4))
        let score = element(app, "live.score").label
        XCTAssertEqual(score.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init), [0,1])
        let defend = app.buttons.matching(NSPredicate(format: "identifier == 'live.shoot' AND label == 'QUITE'")).firstMatch
        XCTAssertTrue(defend.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["live.pass"].label, "CAMBIAR")
        capture("41 Defiende visitante")
    }

    func testBothTeamsFollowRealSavesAndKeepTheBallAcrossPause() {
        let app = start(seed: 1)
        press(app, "home.friendly")
        press(app, "lineup.both")
        press(app, "lineup.play")
        waitForTeam("ARG", in: app)
        press(app, "live.shoot")
        let inFlight = element(app, "live.score").value as? String
        XCTAssertTrue(inFlight?.uppercased().hasSuffix("ARG") == true)
        capture("37 Pelota en vuelo")
        waitForTeam("FRA", in: app)
        capture("38 Ataja FRA")
        press(app, "live.pause")
        press(app, "live.resume")
        XCTAssertEqual(app.buttons["live.shoot"].label, "TIRO")
        press(app, "live.shoot")
        waitForTeam("ARG", in: app, timeout: 10)
        capture("39 Recupera ARG")
        XCTAssertEqual(app.buttons["live.shoot"].label, "TIRO")
    }

    func testEasyBothContextualTackle() {
        let app = start(seed: 1)
        press(app, "home.friendly")
        press(app, "lineup.both")
        press(app, "lineup.play")
        waitForTeam("ARG", in: app)
        let shield = app.buttons["live.tackle"]
        XCTAssertFalse(shield.exists)
        let stick = app.buttons["live.stick"].coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
        stick.press(forDuration: 0.08, thenDragTo: stick.withOffset(.init(dx: 80, dy: 0)),
                    withVelocity: .fast, thenHoldForDuration: 4.95)
        XCTAssertTrue(shield.waitForExistence(timeout: 2))
        XCTAssertEqual(shield.label, "QUITE")
        capture("40 Quite")
        shield.tap()
        capture("41 Contacto")
        XCTAssertTrue(app.buttons["live.shoot"].waitForExistence(timeout: 4))
        capture("42 Reanudación")
        if !app.buttons["live.pass"].exists {
            press(app, "live.shoot")
            XCTAssertTrue(app.staticTexts["¡GOL!"].waitForExistence(timeout: 3))
        } else {
            waitForTeam("FRA", in: app)
        }
    }

    func testBenchBothSidesAndCancel() {
        let app = start(seed: 1)
        press(app, "home.friendly")
        press(app, "lineup.both")
        press(app, "lineup.play")
        waitForTeam("ARG", in: app)
        capture("50 Marcador")
        press(app, "live.bench")
        XCTAssertTrue(app.buttons["bench.home"].isSelected)
        press(app, "bench.out.9")
        XCTAssertFalse(app.buttons["bench.in.11"].isEnabled)
        press(app, "bench.in.14")
        XCTAssertTrue(app.buttons["bench.in.14"].isSelected)
        XCTAssertTrue(app.buttons["bench.confirm"].isEnabled)
        capture("51 Banco")
        press(app, "bench.confirm")
        XCTAssertTrue(element(app, "live.swap").waitForExistence(timeout: 1))
        capture("52 Cambio")
        press(app, "live.bench")
        XCTAssertTrue(app.buttons["bench.out.9"].label.contains("LAUTARO"))
        XCTAssertFalse(app.buttons["bench.in.14"].exists)
        press(app, "bench.away")
        press(app, "bench.out.8")
        press(app, "bench.in.13")
        XCTAssertTrue(app.buttons["bench.in.13"].isSelected)
        XCTAssertTrue(app.buttons["bench.confirm"].isEnabled)
        capture("53 Visita")
        press(app, "bench.confirm")
        waitForTeam("ARG", in: app)
        press(app, "live.bench")
        press(app, "bench.away")
        XCTAssertFalse(app.buttons["bench.in.13"].exists)
        press(app, "bench.close")
        press(app, "live.pass")
        XCTAssertTrue(app.buttons["live.stick"].exists)
    }

    func testEasyCardAndFreeKickFromFriendly() {
        let app = start(seed: 63)
        press(app, "home.friendly")
        press(app, "lineup.both")
        press(app, "lineup.play")
        waitForTeam("ARG", in: app)
        let stick = app.buttons["live.stick"].coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
        stick.press(forDuration: 0.08, thenDragTo: stick.withOffset(.init(dx: 80, dy: 0)),
                    withVelocity: .fast, thenHoldForDuration: 1.9)
        let shield = app.buttons["live.tackle"]
        XCTAssertTrue(shield.exists)
        shield.tap()
        let card = element(app, "live.card")
        XCTAssertTrue(card.waitForExistence(timeout: 2))
        XCTAssertTrue(card.label.contains("Amarilla"))
        capture("43 Amarilla")
        XCTAssertTrue(app.buttons["live.shoot"].waitForExistence(timeout: 4))
        XCTAssertFalse(card.exists)
        XCTAssertTrue(app.buttons["live.pass"].exists)
        capture("44 Libre")
        app.buttons["live.shoot"].tap()
    }
}

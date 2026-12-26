import XCTest

@MainActor
final class CamisetasBastiUITests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        app = XCUIApplication()
        app.launchArguments = ["--uitesting"]
        app.launch()
    }

    private func enter() {
        let prompt = app.buttons["splash.enter"]
        XCTAssertTrue(prompt.waitForExistence(timeout: 8))
        prompt.tap()
        XCTAssertTrue(app.buttons["home.friendly"].waitForExistence(timeout: 6))
    }

    private func picture(_ title: String) {
        let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        capture.name = title
        capture.lifetime = .keepAlways
        add(capture)
    }

    private func openArgentinaAlbum() {
        app.buttons["home.album"].tap()
        XCTAssertTrue(app.staticTexts["ÁLBUM"].waitForExistence(timeout: 6))
        let argentina = app.buttons["album.arg"]
        XCTAssertTrue(argentina.isHittable)
        argentina.tap()
        XCTAssertTrue(argentina.wait(for: \.isSelected, toEqual: true, timeout: 5))
    }

    func testCriticalFlowSplashToPaint() {
        enter()
        app.buttons["home.paint"].tap()
        let country = app.buttons["country.arg"]
        XCTAssertTrue(country.waitForExistence(timeout: 5))
        picture("30 Países")
        country.tap()
        let team = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "team.")).firstMatch
        XCTAssertTrue(team.waitForExistence(timeout: 6))
        let teamID = String(team.identifier.dropFirst(5))
        picture("31 Equipos")
        team.tap()
        XCTAssertTrue(app.buttons["kit.home"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["kit.away"].exists)
        picture("32 Camisetas")
        app.buttons["kit.home"].tap()
        let canvas = app.descendants(matching: .any).matching(identifier: "paint.canvas").firstMatch
        XCTAssertTrue(canvas.waitForExistence(timeout: 6))
        let progress = app.staticTexts["paint.progress"]
        let next = app.buttons["paint.continue"]
        for (index, x) in [0.50, 0.41, 0.59, 0.32, 0.68, 0.23, 0.77, 0.14, 0.86].enumerated() {
            if next.exists || !canvas.exists || (progress.exists && progress.label == "100%") { break }
            let start = canvas.coordinate(withNormalizedOffset: .init(dx: x, dy: 0.05))
            let end = canvas.coordinate(withNormalizedOffset: .init(dx: x, dy: 0.94))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0)
            if index == 1 { picture("33 Pintura") }
        }
        XCTAssertTrue(next.waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["¡GENIAL!"].exists)
        picture("34 Descubrimiento")
        next.tap()
        XCTAssertTrue(app.buttons["kit.home"].waitForExistence(timeout: 5))
        for (back, destination) in [("kit.back", "team.\(teamID)"), ("teams.back", "country.arg"), ("countries.back", "home.album")] {
            XCTAssertTrue(app.buttons[back].isHittable)
            app.buttons[back].tap()
            XCTAssertTrue(app.buttons[destination].waitForExistence(timeout: 5))
        }
        openArgentinaAlbum()
        let card = app.buttons["album.\(teamID).home"]
        XCTAssertTrue(card.waitForExistence(timeout: 6))
        XCTAssertEqual(card.value as? String, "Completada")
        XCTAssertTrue(app.buttons["album.river.home"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["album.racing.away"].exists)
        picture("35 Álbum")
    }

    func testBackButtonNavigation() {
        enter()
        app.buttons["home.paint"].tap()
        XCTAssertTrue(app.buttons["country.arg"].waitForExistence(timeout: 5))
        app.buttons["countries.back"].tap()
        XCTAssertTrue(app.buttons["home.paint"].waitForExistence(timeout: 5))
    }

    func testAlbumScreenLoads() {
        enter()
        openArgentinaAlbum()
        XCTAssertTrue(app.buttons["album.boca.home"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["album.river.away"].exists)
    }

    // MARK: - Tournament match playback

    @MainActor
    func testArgentinaTournamentShowsAllThirtyLPFTeams() {
        XCUIDevice.shared.orientation = .landscapeLeft

        let splashPrompt = app.buttons["splash.enter"]
        XCTAssertTrue(splashPrompt.waitForExistence(timeout: 10))
        splashPrompt.tap()

        let tournamentButton = app.buttons["home.tournament"]
        XCTAssertTrue(tournamentButton.waitForExistence(timeout: 10))
        tournamentButton.tap()

        let manual = app.buttons["tournament.manual"]
        XCTAssertTrue(manual.waitForExistence(timeout: 6))
        manual.tap()
        XCTAssertTrue(manual.isSelected)
        XCTAssertTrue(app.buttons["wc.manual.wc26_gA_m1.home"].waitForExistence(timeout: 6))
        let leaguePicker = app.buttons.matching(
            NSPredicate(format: "label CONTAINS %@", "MUNDIAL 2026")
        ).firstMatch
        XCTAssertTrue(leaguePicker.waitForExistence(timeout: 10))
        leaguePicker.tap()

        let argentinaOption = app.buttons["ARGENTINA"]
        XCTAssertTrue(argentinaOption.waitForExistence(timeout: 5))
        argentinaOption.tap()

        XCTAssertTrue(app.staticTexts["RONDA DE 32"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(manual.isSelected)
        picture("Copa argentina en modo manual")
        let expectedIds = [
            "aldosivi", "argentinos", "atletico_tucuman", "banfield", "barracas_central",
            "belgrano", "boca", "central_cordoba", "defensa_justicia", "riestra",
            "estudiantes_rc", "estu", "gimnasia_lp", "gimnasia_mendoza", "hura",
            "inde", "independiente_rivadavia", "instituto", "lanus", "newells",
            "platense", "racing", "river", "rosa", "sanlo", "sarmiento",
            "talleres", "tigre", "union", "velez"
        ]
        for teamId in expectedIds {
            XCTAssertTrue(app.buttons["tournament.team.\(teamId)"].exists, "Missing \(teamId) from Argentina bracket")
        }

        // Two clubs with byes already appear in the next round. Pick the
        // first complete pairing and check that its winner is shown twice.
        let entrants = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'tournament.team.'"))
        let visible = entrants.allElementsBoundByIndex.prefix(8)
        let pick = visible.first { chip in
            chip.isHittable && app.buttons.matching(identifier: chip.identifier).count == 1
        }
        guard let pick else { return XCTFail("Falta un cruce manual visible") }
        let picked = pick.identifier
        pick.tap()
        XCTAssertEqual(app.buttons.matching(identifier: picked).count, 2)
        picture("Pase manual a octavos")
    }

    @MainActor
    func testWorldCupMatchPlaysToCompletionAndSavesGroupScore() throws {
        XCUIDevice.shared.orientation = .landscapeLeft

        let splashPrompt = app.buttons["splash.enter"]
        XCTAssertTrue(splashPrompt.waitForExistence(timeout: 10))
        splashPrompt.tap()

        let tournamentButton = app.buttons["home.tournament"]
        XCTAssertTrue(tournamentButton.waitForExistence(timeout: 10))
        tournamentButton.tap()

        let worldCupPicker = app.buttons.matching(
            NSPredicate(format: "label CONTAINS %@", "MUNDIAL 2026")
        ).firstMatch
        XCTAssertTrue(worldCupPicker.waitForExistence(timeout: 10))
        let simulatedMode = app.buttons["tournament.matches"]
        XCTAssertTrue(simulatedMode.waitForExistence(timeout: 5))
        simulatedMode.tap()

        // The two team names identify one group fixture before and after scoring.
        let fixtureQuery = app.buttons.matching(
            NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "MEX", "RSA")
        )
        let fixture = fixtureQuery.firstMatch
        XCTAssertTrue(fixture.waitForExistence(timeout: 10))
        XCTAssertEqual(fixtureQuery.count, 1)
        XCTAssertTrue(fixture.isEnabled)
        XCTAssertTrue(fixture.label.contains("VS"))
        fixture.tap()
        XCTAssertTrue(app.buttons["lineup.simulate"].waitForExistence(timeout: 5))
        app.buttons["lineup.simulate"].tap()
        let startedAt = Date()

        let scoreboard = app.descendants(matching: .any).matching(identifier: "match.scoreboard").firstMatch
        let event = app.descendants(matching: .any).matching(identifier: "match.event").firstMatch
        let close = app.buttons["match.close"]
        XCTAssertTrue(scoreboard.waitForExistence(timeout: 10))
        XCTAssertTrue(event.waitForExistence(timeout: 5))
        XCTAssertFalse(close.exists)

        // Wait on live match state, keeping the real playback speed and duration.
        let secondHalf = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label MATCHES %@", "^Minuto (4[5-9]|[5-8][0-9])\\..*"),
            object: event
        )
        XCTAssertEqual(XCTWaiter.wait(for: [secondHalf], timeout: 75), .completed)
        XCTAssertFalse(close.exists)
        let playingScreenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        playingScreenshot.name = "MEX-RSA partido en juego"
        playingScreenshot.lifetime = .keepAlways
        add(playingScreenshot)

        let remainingTimeout = max(1, 130 - Date().timeIntervalSince(startedAt))
        XCTAssertTrue(close.waitForExistence(timeout: remainingTimeout))
        let finalGoals = scoreboard.label.components(separatedBy: CharacterSet.decimalDigits.inverted)
            .compactMap(Int.init)
        XCTAssertEqual(finalGoals.count, 2, "Expected both final scores in \(scoreboard.label)")
        let finishedScreenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        finishedScreenshot.name = "MEX-RSA resultado final"
        finishedScreenshot.lifetime = .keepAlways
        add(finishedScreenshot)
        close.tap()

        XCTAssertTrue(fixture.waitForExistence(timeout: 10))
        XCTAssertFalse(fixture.isEnabled, "A finished group fixture must not be playable again")
        XCTAssertFalse(fixture.label.contains("VS"))
        let savedGoals = fixture.label.components(separatedBy: CharacterSet.decimalDigits.inverted)
            .compactMap(Int.init)
        XCTAssertEqual(savedGoals, finalGoals, "The group fixture must keep the displayed final score")
        XCTAssertFalse(close.exists)
    }

    @MainActor
    func testTacticalPlaysHaveDistinctAccessibleCommentary() {
        app.terminate()
        XCUIDevice.shared.orientation = .landscapeLeft
        for (moment, expected) in [("one-two", "PARED"), ("through-ball", "ESPACIO"),
                                   ("switch-play", "CAMBIA DE FRENTE"), ("counterattack", "CONTRAATAQUE")] {
            app.launchArguments = ["--match-preview", "--match-preview-still"]
            app.launchEnvironment = ["MATCH_PREVIEW_MOMENT": moment]
            app.launch()
            let event = app.descendants(matching: .any).matching(identifier: "match.event").firstMatch
            XCTAssertTrue(event.waitForExistence(timeout: 10))
            XCTAssertTrue(event.label.contains(expected), event.label)
            let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            capture.name = moment
            capture.lifetime = .keepAlways
            add(capture)
            app.terminate()
        }
    }

    @MainActor
    func testMatchPlaybackAdvancesAndResumesWithoutBackgroundCatchUp() {
        app.terminate()
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launchArguments = ["--match-preview"]
        app.launchEnvironment = ["MATCH_PREVIEW_PROGRESS": "0.15"]
        app.launch()
        let event = app.descendants(matching: .any).matching(identifier: "match.event").firstMatch
        XCTAssertTrue(event.waitForExistence(timeout: 10))
        let initial = event.label
        let advances = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", initial), object: event)
        XCTAssertEqual(XCTWaiter.wait(for: [advances], timeout: 5), .completed)
        func minute(_ label: String) -> Int {
            label.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init).first ?? -1
        }
        let before = minute(event.label)
        XCUIDevice.shared.press(.home)
        // This is elapsed background time, not accelerated game time.
        let background = expectation(description: "Background interval")
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { background.fulfill() }
        wait(for: [background], timeout: 7)
        app.activate()
        XCTAssertTrue(event.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(minute(event.label) - before, 3, "Background time must not advance the match")
        let resumed = event.label
        let continues = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", resumed), object: event)
        XCTAssertEqual(XCTWaiter.wait(for: [continues], timeout: 5), .completed)
    }

    @MainActor
    func testSetPiecesShowPreparationShotAndOutcomeWithoutEarlyGoals() {
        app.terminate()
        XCUIDevice.shared.orientation = .landscapeLeft
        for kind in ["free-kick", "penalty"] {
            var normalScores: [String] = []
            for reduced in [false, true] {
                for (index, moment) in [kind, "\(kind)-shot", "\(kind)-result"].enumerated() {
                    app.launchArguments = ["--match-preview", "--match-preview-still"]
                        + (reduced ? ["--match-reduce-motion"] : [])
                    app.launchEnvironment = ["MATCH_PREVIEW_MOMENT": moment]
                    app.launch()
                    let event = app.descendants(matching: .any).matching(identifier: "match.event").firstMatch
                    let score = app.descendants(matching: .any).matching(identifier: "match.scoreboard").firstMatch
                    XCTAssertTrue(event.waitForExistence(timeout: 10))
                    XCTAssertTrue(score.exists)
                    if index == 0 {
                        XCTAssertTrue(event.label.contains(kind == "penalty" ? "PENAL" : "BARRERA"), event.label)
                    } else if index == 1 {
                        XCTAssertTrue(event.label.contains("PATEA"), event.label)
                        XCTAssertEqual(score.label, normalScores[0], "No goal before the ball arrives")
                    } else {
                        XCTAssertTrue(["GOOOL", "ATAJAD", "AFUERA", "BLOQUEA"].contains(where: event.label.contains), event.label)
                    }
                    if reduced {
                        XCTAssertEqual(score.label, normalScores[index], "Reduced Motion must preserve score")
                    } else {
                        normalScores.append(score.label)
                    }
                    let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                    capture.name = "\(moment)-\(reduced ? "reduced" : "normal")"
                    capture.lifetime = .keepAlways
                    add(capture)
                    app.terminate()
                }
            }
        }
    }

    @MainActor
    func testShootoutShowsGoalOnlyAtImpactAndCanClose() {
        app.terminate()
        XCUIDevice.shared.orientation = .landscapeLeft
        for moment in ["shootout-before-goal", "shootout-goal", "shootout-finished"] {
            app.launchArguments = ["--match-preview", "--match-preview-still"]
            app.launchEnvironment = ["MATCH_PREVIEW_MOMENT": moment]
            app.launch()
            let event = app.descendants(matching: .any).matching(identifier: "match.event").firstMatch
            XCTAssertTrue(event.waitForExistence(timeout: 10))
            if moment == "shootout-before-goal" {
                XCTAssertTrue(event.label.contains("VIAJA LA PELOTA"), event.label)
                XCTAssertFalse(event.label.contains("GOOOL"))
            } else if moment == "shootout-goal" {
                XCTAssertTrue(event.label.contains("GOOOL"), event.label)
            } else {
                XCTAssertTrue(event.label.contains("FINAL POR PENALES"), event.label)
                XCTAssertTrue(app.buttons["match.close"].exists)
                app.buttons["match.close"].tap()
                XCTAssertTrue(app.buttons["home.tournament"].waitForExistence(timeout: 10))
                XCTAssertTrue(app.buttons["home.friendly"].isHittable)
                XCTAssertFalse(app.buttons["match.close"].exists)
            }
            let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            capture.name = moment
            capture.lifetime = .keepAlways
            add(capture)
            app.terminate()
        }
    }

    @MainActor
    func testGoalPresentationAndReducedMotionKeepTheSameScore() {
        app.terminate()
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launchArguments = ["--match-preview", "--match-preview-still"]
        app.launchEnvironment = ["MATCH_PREVIEW_MOMENT": "before-goal"]
        app.launch()
        let scoreboard = app.descendants(matching: .any).matching(identifier: "match.scoreboard").firstMatch
        let event = app.descendants(matching: .any).matching(identifier: "match.event").firstMatch
        XCTAssertTrue(scoreboard.waitForExistence(timeout: 10))
        XCTAssertTrue(event.waitForExistence(timeout: 5))
        XCTAssertFalse(event.label.contains("GOOOL"))
        let beforeScore = scoreboard.label

        app.terminate()
        app.launchEnvironment = ["MATCH_PREVIEW_MOMENT": "goal"]
        app.launch()
        XCTAssertTrue(event.waitForExistence(timeout: 10))
        XCTAssertTrue(event.label.contains("GOOOL"))
        XCTAssertNotEqual(scoreboard.label, beforeScore)
        let goalScore = scoreboard.label
        let regular = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        regular.name = "Gol y festejo - iPad horizontal"
        regular.lifetime = .keepAlways
        add(regular)

        app.terminate()
        app.launchArguments.append("--match-reduce-motion")
        app.launch()
        XCTAssertTrue(event.waitForExistence(timeout: 10))
        XCTAssertTrue(event.label.contains("GOOOL"))
        XCTAssertEqual(scoreboard.label, goalScore)
        XCTAssertFalse(app.buttons["match.close"].exists)
        let reduced = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        reduced.name = "Gol con Reduce Motion - iPad horizontal"
        reduced.lifetime = .keepAlways
        add(reduced)
    }

    // MARK: - Accessibility
    
    func testHomeButtonsHaveMinimumSize() {
        enter()
        for id in ["friendly", "tournament", "paint", "album", "games"] {
            let button = app.buttons["home.\(id)"]
            XCTAssertTrue(button.exists)
            XCTAssertGreaterThanOrEqual(button.frame.width, 56)
            XCTAssertGreaterThanOrEqual(button.frame.height, 56)
        }
        XCTAssertGreaterThanOrEqual(app.buttons["home.friendly"].frame.width, 200)
        XCTAssertGreaterThanOrEqual(app.buttons["home.friendly"].frame.height, 68)
    }
}

extension CamisetasBastiUITests {
    @MainActor
    func testReplayFromPauseKeepsOfficialTimeAndRestoresPause() {
        app.terminate()
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launchArguments = ["--match-preview"]
        app.launchEnvironment = ["MATCH_PREVIEW_PROGRESS": "0.35"]
        app.launch()
        let event = app.descendants(matching: .any).matching(identifier: "match.event").firstMatch
        let pause = app.buttons["match.pause"]
        let replay = app.buttons["match.replay"]
        XCTAssertTrue(pause.waitForExistence(timeout: 10))
        pause.tap()
        XCTAssertTrue(event.label.contains("En pausa."), event.label)
        let paused = event.label
        let official = String(paused.prefix { $0 != "." })
        replay.tap()
        XCTAssertTrue(event.label.contains("Repetición."), event.label)
        XCTAssertTrue(event.label.hasPrefix(official + "."))
        replay.tap()
        XCTAssertEqual(event.label, paused)
        replay.tap()
        let restored = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", paused), object: event)
        XCTAssertEqual(XCTWaiter.wait(for: [restored], timeout: 12), .completed)
        pause.tap()
        XCTAssertFalse(event.label.contains("En pausa."))
    }
}

extension CamisetasBastiUITests {
    func testBenchSwapsPlayerAndKeepsPreviousPause() {
        app.terminate()
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launchArguments = ["--match-preview"]
        app.launch()
        let pause = app.buttons["match.pause"]
        XCTAssertTrue(pause.waitForExistence(timeout: 10))
        pause.tap()
        let bench = app.buttons["match.bench"]
        bench.tap()
        let player = app.buttons["bench.out.9"]
        XCTAssertTrue(player.waitForExistence(timeout: 3))
        XCTAssertTrue(player.label.contains("MESSI"))
        player.tap()
        app.buttons["bench.in.14"].tap()
        app.buttons["bench.confirm"].tap()
        XCTAssertTrue(bench.waitForExistence(timeout: 3))
        bench.tap()
        XCTAssertTrue(player.waitForExistence(timeout: 3))
        XCTAssertTrue(player.label.contains("LAUTARO"))
        XCTAssertFalse(app.buttons["bench.in.14"].exists)
        app.buttons["bench.close"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "match.event").firstMatch.label.contains("En pausa."))
    }
}

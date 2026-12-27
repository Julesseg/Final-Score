import XCTest

// Acceptance-level UI behaviours. The scoring logic itself lives in Core, where
// `swift test` covers it fast; these tests prove the screens are wired to it.
@MainActor
final class FinalScoreUITests: XCTestCase {
    private lazy var app = XCUIApplication()

    func testSettingsAdjustPlayersAndRulesDuringRounds() {
        launch()
        startMatch("Skyjo", players: ["Ada", "Grace"])
        attachScreenshot(named: "After Skyjo")
        press("7", "next", "3", "next")
        tap("matchSettingsButton", "Remove Ada")
        XCTAssertFalse(app.buttons["saveGameButton"].isEnabled)
        attachScreenshot(named: "Lineup needs a second player")
        addNewMatchPlayer("Linus")
        tap("directionPicker", "Highest Total", "saveGameButton")
        XCTAssertTrue(app.staticTexts["teamName.1"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["teamName.0"].label, "Grace")
        XCTAssertEqual(app.staticTexts["teamName.1"].label, "Linus")
        XCTAssertEqual(app.buttons["score.1.1"].value as? String, "Did not play")
        XCTAssertEqual(total(0), "3")
        tap("leaderboardButton")
        XCTAssertEqual(element("leaderboardRow.0").label, "Rank 1, Grace, 3 points")
        XCTAssertTrue(app.staticTexts["Left the Match"].exists)
        attachScreenshot(named: "Standings after Ada left")
        tap("closeLeaderboardButton", "score.1.1")
        press("5", "next")
        XCTAssertEqual(app.buttons["score.1.1"].value as? String, "5")
        XCTAssertEqual(total(1), "5")
        attachScreenshot(named: "Late arrival’s score in Round 1")
        tap("matchSettingsButton", "Add Player", "Ada", "saveGameButton")
        XCTAssertEqual(total(2), "7")
        app.terminate()
        app.launch()
        tap("matchRow")
        XCTAssertEqual(app.buttons["score.1.1"].value as? String, "5")
        XCTAssertEqual(total(2), "7")
        XCTAssertEqual(app.staticTexts["teamName.2"].label, "Ada")
    }

    func testSettingsKeepDepartedTallyHistory() {
        launch()
        startMatch("Points", players: ["Ada", "Grace"])
        attachScreenshot(named: "After Points")
        tap("plus.0", "matchSettingsButton", "Remove Ada", "cancelGameButton")
        XCTAssertEqual(total(0), "1")
        tap("matchSettingsButton")
        addNewMatchPlayer("Linus")
        tap("Remove Ada")
        attachScreenshot(named: "Edit tally settings")
        tap("saveGameButton")
        XCTAssertEqual(app.staticTexts["teamName.0"].label, "Grace")
        XCTAssertEqual(total(1), "0")
        let history = element("history")
        scrollToReveal(history)
        history.tap()
        XCTAssertEqual(app.buttons["history.0"].label, "Ada")
        XCTAssertEqual(app.buttons["history.0"].value as? String, "+1")
        attachScreenshot(named: "Departed player in tally history")
    }

    func testSettingsSubstituteAPartnerWithoutChangingTheTeamScore() {
        launch()
        startMatch("Belote", players: ["Ada", "Grace", "Linus", "Marie"])
        press("8")
        tap("matchSettingsButton", "Remove Ada")
        addNewMatchPlayer("Sam", using: "Add Player to Team 1")
        attachScreenshot(named: "Substitute on a partnership")
        tap("saveGameButton")
        XCTAssertEqual(app.staticTexts["teamName.0"].label, "Sam & Linus")
        XCTAssertEqual(total(0), "8")
        press("2")
        XCTAssertEqual(total(0), "82")
    }

    private func addNewMatchPlayer(_ name: String, using button: String = "Add Player") {
        tap(button)
        let field = app.textFields["Name"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(name)
        attachScreenshot(named: "Choose or add a player")
        tap("Add")
    }

    func testDraggingANameInsertsTheColumnAndPreservesScoresDealersAndEntry() {
        launch()
        startMatch("Skyjo", players: ["Ada", "Grace", "Linus"])
        press("1", "0", "next", "2", "0", "next", "3", "0", "next", "4")
        attachScreenshot(named: "Columns before insertion")

        let firstName = app.staticTexts["teamName.0"]
        let lastName = app.staticTexts["teamName.2"]
        firstName.press(forDuration: 1, thenDragTo: lastName, withVelocity: .slow, thenHoldForDuration: 0.5)
        let inserted = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Grace'"), object: firstName)
        XCTAssertEqual(XCTWaiter.wait(for: [inserted], timeout: 5), .completed)
        XCTAssertEqual(app.staticTexts["teamName.1"].label, "Linus")
        XCTAssertEqual(lastName.label, "Ada")
        XCTAssertEqual(app.buttons["score.1.0"].value as? String, "20")
        XCTAssertEqual(app.buttons["score.1.1"].value as? String, "30")
        XCTAssertEqual(app.buttons["score.1.2"].value as? String, "10")
        XCTAssertEqual(total(0), "20")
        XCTAssertEqual(total(2), "14")
        XCTAssertEqual(app.staticTexts["keypadTitle"].label, "Ada · Round 2")
        XCTAssertEqual(app.staticTexts["keypadDisplay"].label, "4")
        press("2")
        XCTAssertEqual(app.buttons["score.2.2"].value as? String, "42")
        attachScreenshot(named: "Inserted column keeps the selected score")

        hideKeypad()
        XCTAssertEqual(dealer(inRound: 1), "Ada")
        XCTAssertEqual(dealer(inRound: 2), "Grace")
        let adaScore = app.buttons["score.1.2"]
        XCTAssertGreaterThanOrEqual(app.buttons["dealer.1"].frame.midX, adaScore.frame.minX)
        XCTAssertLessThanOrEqual(app.buttons["dealer.1"].frame.midX, adaScore.frame.maxX)
        app.buttons["newRoundButton"].tap()
        hideKeypad()
        XCTAssertEqual(dealer(inRound: 3), "Linus", "The next dealer follows the seating when the Round is created")
        attachScreenshot(named: "New round uses the reordered seating")

        app.terminate()
        app.launch()
        let savedMatch = app.buttons.matching(identifier: "matchRow").firstMatch
        XCTAssertTrue(savedMatch.waitForExistence(timeout: 5))
        savedMatch.tap()
        XCTAssertTrue(app.staticTexts["teamName.0"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["teamName.0"].label, "Grace")
        XCTAssertEqual(app.staticTexts["teamName.2"].label, "Ada")
        hideKeypad()
        XCTAssertEqual(total(2), "52")
        XCTAssertEqual(dealer(inRound: 1), "Ada")
        XCTAssertEqual(dealer(inRound: 3), "Linus")
    }

    func testDraggingAtBothEdgesReachesHiddenColumns() {
        launch()
        startMatch("Skyjo", players: ["Ada", "Grace", "Linus", "Marie", "Alan", "Edsger", "Katherine", "Margaret"])
        press("7")
        hideKeypad()
        if app.frame.width >= 600 {
            app.terminate()
            app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
            app.launch()
            let savedMatch = app.buttons.matching(identifier: "matchRow").firstMatch
            XCTAssertTrue(savedMatch.waitForExistence(timeout: 5))
            savedMatch.tap()
            hideKeypad()
        }
        let viewport = element("scorepadViewport")
        viewport.swipeRight()
        let first = app.staticTexts["teamName.0"]
        let last = app.staticTexts["teamName.7"]
        XCTAssertGreaterThan(last.frame.maxX, viewport.frame.maxX, "The destination starts off screen")
        attachScreenshot(named: "Before dragging to hidden columns")

        let origin = app.coordinate(withNormalizedOffset: .zero)
        let rightEdge = origin.withOffset(CGVector(dx: viewport.frame.maxX - app.frame.minX - 8, dy: first.frame.midY - app.frame.minY))
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 1, thenDragTo: rightEdge, withVelocity: .slow, thenHoldForDuration: 4)
        let insertedLast = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Ada'"), object: last)
        XCTAssertEqual(XCTWaiter.wait(for: [insertedLast], timeout: 5), .completed)
        XCTAssertTrue(last.isHittable, "Holding at the edge reveals the off-screen destination")
        XCTAssertEqual(app.staticTexts["teamName.6"].label, "Margaret")
        XCTAssertEqual(app.buttons["score.1.7"].value as? String, "7")
        XCTAssertEqual(dealer(inRound: 1), "Ada")
        attachScreenshot(named: "Right edge scroll inserts Ada after the hidden names")

        let leftEdge = origin.withOffset(CGVector(dx: viewport.frame.minX - app.frame.minX + 8, dy: last.frame.midY - app.frame.minY))
        last.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 1, thenDragTo: leftEdge, withVelocity: .slow, thenHoldForDuration: 4)
        let insertedFirst = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Ada'"), object: first)
        XCTAssertEqual(XCTWaiter.wait(for: [insertedFirst], timeout: 5), .completed)
        XCTAssertTrue(first.isHittable)
        XCTAssertEqual(app.staticTexts["teamName.1"].label, "Grace")
        XCTAssertEqual(app.buttons["score.1.0"].value as? String, "7")
        XCTAssertEqual(dealer(inRound: 1), "Ada")
        attachScreenshot(named: "Left edge scroll restores Ada to the first column")
    }

    func testQuickInputsAndLeaderboardPreserveRoundEntry() {
        launch()
        makeQuickInputGame()
        pickPlayers(["Ada", "Grace", "Linus"])
        tapStart()
        XCTAssertEqual(app.buttons["key.plusOne"].label, "Add 5")
        XCTAssertEqual(app.buttons["key.minusOne"].label, "Subtract 5")
        attachScreenshot(named: "Points step on the numeric keypad")

        if UIDevice.current.userInterfaceIdiom == .pad {
            assertSimultaneousKeypads(stacked: false, lastQuickScore: 12)
        } else {
            assertPhoneAdvancePlacement(quickValues: false)
            app.buttons["key.mode"].tap()
            assertPhoneAdvancePlacement(quickValues: true)
            XCTAssertFalse(app.buttons["key.1"].exists)
            XCTAssertEqual(app.buttons["quickScore.3"].frame.minY, app.buttons["quickScore.0"].frame.minY, accuracy: 1)
            XCTAssertGreaterThanOrEqual(app.buttons["quickScore.0"].frame.width, 44)
            XCTAssertGreaterThanOrEqual(app.buttons["quickScore.0"].frame.height, 44)
        }
        app.buttons["quickScore.0"].tap()
        press("plusOne", "minusOne")
        XCTAssertEqual(total(0), "25")
        attachScreenshot(named: "Large quick scores with step adjustments")
        let lastQuickScore = app.buttons["quickScore.12"]
        let quickGrid = app.scrollViews["quickScoreGrid"]
        if UIDevice.current.userInterfaceIdiom == .phone {
            XCTAssertTrue(lastQuickScore.isHittable)
            XCTAssertTrue(quickGrid.frame.insetBy(dx: -1, dy: -1).contains(lastQuickScore.frame))
        }
        for _ in 0..<4 where !lastQuickScore.isHittable { quickGrid.swipeUp() }
        XCTAssertTrue(lastQuickScore.isHittable)
        XCTAssertTrue(app.buttons["key.plusOne"].isHittable)
        XCTAssertTrue(app.buttons["key.minusOne"].isHittable)
        lastQuickScore.tap()
        XCTAssertEqual(total(0), "375")
        attachScreenshot(named: "All configured quick scores remain reachable")

        if app.buttons["key.mode"].exists { app.buttons["key.mode"].tap() }
        press("3", "plusOne", "next")
        XCTAssertEqual(total(0), "8", "Custom entry ignores the step")
        if app.buttons["key.mode"].exists {
            app.buttons["key.mode"].tap()
        } else {
            for _ in 0..<4 where !app.buttons["quickScore.1"].isHittable { quickGrid.swipeDown() }
        }
        app.buttons["quickScore.1"].tap()
        app.buttons["leaderboardButton"].tap()
        XCTAssertTrue(element("leaderboardRow.0").waitForExistence(timeout: 5))
        XCTAssertEqual(element("leaderboardRow.0").label, "Rank 1, Grace, 50 points")
        XCTAssertEqual(element("leaderboardRow.1").label, "Rank 2, Ada, 8 points")
        XCTAssertEqual(element("leaderboardRow.2").label, "Rank 3, Linus, 0 points")
        attachScreenshot(named: "Live leaderboard includes the score being entered")
        app.buttons["closeLeaderboardButton"].tap()
        XCTAssertTrue(app.buttons["quickScore.1"].waitForExistence(timeout: 5))
        XCTAssertEqual(element("keypadDisplay").label, "50")
        XCTAssertTrue(element("keypadTitle").label.contains("Grace"))
        press("plusOne")
        XCTAssertEqual(total(1), "55")
        hideKeypad()
        app.buttons["score.1.1"].tap()
        XCTAssertTrue(app.buttons["quickScore.1"].waitForExistence(timeout: 5))
        if UIDevice.current.userInterfaceIdiom == .pad {
            assertSimultaneousKeypads(stacked: false, lastQuickScore: 12)
            XCUIDevice.shared.orientation = .landscapeLeft
            assertSimultaneousKeypads(stacked: true, lastQuickScore: 12)
            attachScreenshot(named: "Both iPad keypads stacked in landscape")
            app.buttons["quickScore.0"].tap()
            press("7", "minusOne")
            XCTAssertEqual(total(1), "2")
            XCUIDevice.shared.orientation = .portrait
            assertSimultaneousKeypads(stacked: false, lastQuickScore: 12)
            XCTAssertEqual(element("keypadDisplay").label, "2")
            attachScreenshot(named: "Both iPad keypads side by side after rotating back")
            press("next", "0")
            XCTAssertEqual(app.buttons["key.next"].label, "New Round")
            XCTAssertEqual(app.buttons["key.next"].frame.minX, app.buttons["key.1"].frame.minX, accuracy: 1)
            XCTAssertEqual(app.buttons["key.next"].frame.maxX, app.buttons["key.plusOne"].frame.maxX, accuracy: 1)
            press("next")
            XCTAssertTrue(element("keypadTitle").label.contains("Round 2"))
        } else {
            XCTAssertFalse(app.buttons["key.1"].exists, "The chosen mode survives hiding the keypad")
        }
    }

    func testTallyQuickInputsAndLeaderboardInLandscape() {
        launch()
        makeQuickInputGame(tally: true)
        pickPlayers(["Ada", "Grace", "Linus"])
        tapStart()
        app.buttons["total.0"].tap()
        if UIDevice.current.userInterfaceIdiom == .pad {
            assertSimultaneousKeypads(stacked: false)
            attachScreenshot(named: "Both iPad tally keypads in portrait")
        }
        XCUIDevice.shared.orientation = .landscapeLeft
        waitForKeypadToSettle()
        if UIDevice.current.userInterfaceIdiom == .pad {
            assertSimultaneousKeypads(stacked: true)
        } else {
            assertPhoneAdvancePlacement(quickValues: false)
            app.buttons["key.mode"].tap()
            assertPhoneAdvancePlacement(quickValues: true)
        }
        app.buttons["quickScore.1"].tap()
        press("plusOne")
        XCTAssertEqual(total(0), "55")
        attachScreenshot(named: "Tally quick scores in landscape")
        app.buttons["leaderboardButton"].tap()
        XCTAssertTrue(element("leaderboardRow.0").waitForExistence(timeout: 5))
        XCTAssertEqual(element("leaderboardRow.0").label, "Rank 1, Ada, 55 points")
        XCTAssertEqual(element("leaderboardRow.1").label, "Rank 2, Grace, 0 points")
        XCTAssertEqual(element("leaderboardRow.2").label, "Rank 2, Linus, 0 points")
        attachScreenshot(named: "Tally leaderboard in landscape")
        app.buttons["closeLeaderboardButton"].tap()
        press("minusOne", "next")
        XCTAssertEqual(total(0), "50")
    }

    private func waitForKeypadToSettle() {
        let adjustment = app.buttons["key.plusOne"]
        var previousFrame = CGRect.null
        var stableSince = Date()
        var lastSample = "No keypad snapshot"
        let settled = NSPredicate { _, _ in
            guard let snapshot = try? self.app.snapshot(),
                  let viewport = self.findSnapshot(snapshot, identifier: "keypadViewport"),
                  let button = self.findSnapshot(snapshot, identifier: "key.plusOne") else {
                lastSample = "Snapshot missing keypad controls"
                return false
            }
            let frame = button.frame
            lastSample = "Window: \(snapshot.frame), keypad: \(viewport.frame), adjustment: \(frame)"
            if frame != previousFrame {
                previousFrame = frame
                stableSince = Date()
            }
            guard viewport.frame.intersection(snapshot.frame).contains(frame),
                  Date().timeIntervalSince(stableSince) >= 0.5 else { return false }
            let hittable = adjustment.isHittable
            lastSample += ", hittable: \(hittable)"
            return hittable
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: settled, object: adjustment)], timeout: 5), .completed, lastSample)
    }

    private func findSnapshot(_ root: any XCUIElementSnapshot, identifier: String) -> (any XCUIElementSnapshot)? {
        if root.identifier == identifier { return root }
        for child in root.children {
            if let found = findSnapshot(child, identifier: identifier) { return found }
        }
        return nil
    }

    private func assertPhoneAdvancePlacement(quickValues: Bool) {
        waitForKeypadToSettle()
        let next = app.buttons["key.next"]
        let plus = app.buttons["key.plusOne"]
        let minus = app.buttons["key.minusOne"]
        let mode = app.buttons["key.mode"]
        let placed = NSPredicate { _, _ in
            guard next.exists, plus.exists, minus.exists, mode.exists else { return false }
            guard [plus, minus, mode].allSatisfy({
                abs($0.frame.minX - next.frame.minX) <= 1 && abs($0.frame.width - next.frame.width) <= 1
            }), next.frame.minY >= mode.frame.maxY,
               next.frame.width >= 44, next.frame.height >= 44 else { return false }
            if quickValues {
                let grid = self.app.scrollViews["quickScoreGrid"]
                return grid.exists && abs(grid.frame.minY - plus.frame.minY) <= 1
                    && abs(grid.frame.maxY - next.frame.maxY) <= 1
            }
            return abs(self.app.buttons["quickScore.0"].frame.minY - next.frame.minY) <= 1
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: placed, object: next)], timeout: 5), .completed)
    }

    private func assertSimultaneousKeypads(stacked: Bool, lastQuickScore: Int = 3) {
        waitForKeypadToSettle()
        XCTAssertFalse(app.buttons["key.mode"].exists)
        assertAllKeypadKeysAreVisible()
        let digit = app.buttons["key.1"]
        let quickScore = app.buttons["quickScore.0"]
        let quickGrid = app.scrollViews["quickScoreGrid"]
        let next = app.buttons["key.next"]
        let adjustment = app.buttons["key.plusOne"]
        let delete = app.buttons["key.delete"]
        let placed = NSPredicate { _, _ in
            guard digit.exists, quickGrid.exists, next.exists, adjustment.exists, delete.exists else { return false }
            guard next.frame.minY >= delete.frame.maxY,
                  abs(next.frame.minX - digit.frame.minX) <= 1,
                  abs(next.frame.maxX - adjustment.frame.maxX) <= 1 else { return false }
            return stacked
                ? quickGrid.frame.maxY <= digit.frame.minY
                : quickGrid.frame.maxX <= digit.frame.minX
                    && abs(quickGrid.frame.minY - digit.frame.minY) <= 1
                    && quickGrid.frame.maxY >= next.frame.maxY - 1
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: placed, object: quickScore)], timeout: 5), .completed)
        XCTAssertTrue(quickScore.isHittable)
        XCTAssertGreaterThanOrEqual(quickScore.frame.width, 64)
        XCTAssertGreaterThanOrEqual(quickScore.frame.height, 44)
        let last = app.buttons["quickScore.\(lastQuickScore)"]
        let viewport = element("keypadViewport")
        let fits = NSPredicate { _, _ in
            guard last.exists, viewport.exists else { return false }
            return viewport.frame.intersection(self.app.frame).insetBy(dx: -1, dy: -1).contains(last.frame)
                && last.isHittable && last.frame.width >= 64 && last.frame.height >= 44
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: fits, object: last)], timeout: 5), .completed)
        if stacked {
            var lastFrames = "No keypad content area"
            let fillsHeight = NSPredicate { _, _ in
                guard let snapshot = try? self.app.snapshot(),
                      let area = self.findSnapshot(snapshot, identifier: "keypadContentArea"),
                      let next = self.findSnapshot(snapshot, identifier: "key.next"),
                      let display = self.findSnapshot(snapshot, identifier: "keypadDisplay") else { return false }
                lastFrames = "Area: \(area.frame), display: \(display.frame), next: \(next.frame)"
                return abs(next.frame.maxY - area.frame.maxY + 12) <= 2
                    && abs(display.frame.minY - area.frame.minY - 12) <= 2
            }
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: fillsHeight, object: viewport)], timeout: 5), .completed, lastFrames)
        } else if lastQuickScore >= 12 {
            XCTAssertEqual(app.buttons["quickScore.3"].frame.minY, quickScore.frame.minY, accuracy: 1)
        }
    }

    private func makeQuickInputGame(tally: Bool = false) {
        openGamePicker()
        let tarot = app.buttons["game.Tarot"]
        scrollListToReveal(tarot)
        tarot.press(forDuration: 1.2)
        app.buttons["Duplicate & Edit"].tap()
        if tally {
            let structure = dragFormToReveal(app.segmentedControls["structurePicker"])
            structure.buttons["Tally"].tap()
            XCTAssertTrue(structure.buttons["Tally"].isSelected)
        }
        let step = app.textFields["pointsStepField"]
        dragFormToReveal(step).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        step.typeText("0")
        XCTAssertEqual(step.value as? String, "0")
        XCTAssertFalse(app.buttons["saveGameButton"].isEnabled)
        step.typeKey(.rightArrow, modifierFlags: [])
        step.typeText(XCUIKeyboardKey.delete.rawValue + "5")
        XCTAssertEqual(step.value as? String, "5")
        if UIDevice.current.userInterfaceIdiom == .pad {
            // The native number-entry popover can cover the toolbar's Done button.
            app.navigationBars["New Game"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            if app.buttons["dismissGameKeyboardButton"].exists { tapGameKeyboardDone() }
        } else {
            tapGameKeyboardDone()
        }
        let keyboardDismissed = app.keyboards.firstMatch.waitForNonExistence(timeout: 5)
        if !keyboardDismissed { attachScreenshot(named: "Game form after Done") }
        XCTAssertTrue(keyboardDismissed)
        attachScreenshot(named: "Optional points step in the Game form")
        if !tally {
            let quickScore = app.textFields["newQuickScore"]
            for points in stride(from: 175, through: 375, by: 25) {
                dragFormToReveal(quickScore).tap()
                quickScore.typeText("\(points)")
                tapGameKeyboardDone()
            }
        }
        app.buttons["saveGameButton"].tap()
        let game = app.buttons["game.Tarot copy"]
        scrollListToReveal(game)
        game.tap()
    }

    private func tapGameKeyboardDone() {
        let done = app.buttons["dismissGameKeyboardButton"]
        let ready = NSPredicate { _, _ in done.exists && done.isHittable }
        let result = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: ready, object: done)], timeout: 5)
        if result != .completed { attachScreenshot(named: "Game toolbar Done not hittable") }
        XCTAssertEqual(result, .completed, "Game form Done must be hittable")
        done.tap()
    }

    func testTarotKeepsTheSelectedScoreVisibleWithTheKeypadOpen() {
        launch()
        startMatch("Tarot", players: ["Ada", "Grace", "Linus"])
        assertSelectedScoreIsVisible("score.1.0")
        press("next", "next", "0", "next")
        assertSelectedScoreIsVisible("score.2.0")
        assertKeypadPlacement(usesSidebar: false)
        assertKeypadFillsItsWidth()
        assertTarotQuickScoresAreVisible()
        attachScreenshot(named: "Selected Tarot score and keypad, portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        assertSelectedScoreIsVisible("score.2.0")
        assertKeypadPlacement(usesSidebar: app.frame.width >= 600)
        if app.frame.width >= 600 { assertKeypadIsCenteredVertically() }
        assertTarotQuickScoresAreVisible()
        attachScreenshot(named: "Selected Tarot score and keypad, landscape")
        press("1")
        hideKeypad()
        XCTAssertEqual(app.buttons["score.2.0"].value as? String, "1")
        attachScreenshot(named: "Tarot scorepad after hiding keypad, landscape")
    }

    func testLandscapeKeepsAllKeypadControlsVisibleWhenReopened() {
        launch()
        startMatch("Tarot", players: ["Ada", "Grace", "Linus"])
        XCUIDevice.shared.orientation = .landscapeLeft
        assertSelectedScoreIsVisible("score.1.0")
        assertAllKeypadKeysAreVisible()
        attachScreenshot(named: "All landscape keypad controls fit")
        press("1")
        hideKeypad()
        app.buttons["score.1.0"].tap()
        assertSelectedScoreIsVisible("score.1.0")
        assertAllKeypadKeysAreVisible()
        press("next")
        assertSelectedScoreIsVisible("score.1.1")
        attachScreenshot(named: "Landscape keypad reopens and advances")
    }

    private func assertAllKeypadKeysAreVisible() {
        let identifiers = (0...9).map { "key.\($0)" }
            + ["key.sign", "key.delete", "key.plusOne", "key.minusOne", "key.next"]
        var lastSample = "No keypad snapshot"
        let visible = NSPredicate { _, _ in
            guard let snapshot = try? self.app.snapshot(),
                  let keypad = self.findSnapshot(snapshot, identifier: "keypadViewport") else {
                lastSample = "Snapshot missing keypad viewport"
                return false
            }
            let viewport = keypad.frame.intersection(snapshot.frame).insetBy(dx: -1, dy: -1)
            for identifier in identifiers {
                guard let button = self.findSnapshot(snapshot, identifier: identifier) else {
                    lastSample = "Snapshot missing \(identifier)"
                    return false
                }
                lastSample = "\(identifier): \(button.frame), viewport: \(viewport)"
                guard viewport.contains(button.frame), button.frame.width >= 44,
                      button.frame.height >= 44 else { return false }
            }
            return true
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: visible, object: app)], timeout: 5), .completed, lastSample)
        for identifier in identifiers {
            let key = app.buttons[identifier]
            XCTAssertTrue(key.isHittable || key.wait(for: \.isHittable, toEqual: true, timeout: 5), "\(identifier) must be hittable")
        }
    }

    private func assertKeypadPlacement(usesSidebar: Bool) {
        let keypad = element("keypadViewport")
        let grid = element("scorepadViewport")
        let placed = NSPredicate { _, _ in
            guard keypad.exists, grid.exists else { return false }
            return usesSidebar ? keypad.frame.minX >= grid.frame.maxX - 1
                : keypad.frame.minY >= grid.frame.maxY - 1
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: placed, object: keypad)], timeout: 5), .completed)
    }

    private func assertKeypadFillsItsWidth() {
        let keypad = element("keypadViewport")
        let firstKey = app.buttons["key.1"]
        let adjustmentKey = app.buttons["key.plusOne"]
        let hasBothKeypads = UIDevice.current.userInterfaceIdiom == .pad && app.scrollViews["quickScoreGrid"].exists
        let leadingKeys = hasBothKeypads ? app.scrollViews["quickScoreGrid"] : firstKey
        let fillsWidth = NSPredicate { _, _ in
            guard keypad.exists, leadingKeys.exists, adjustmentKey.exists else { return false }
            return abs(leadingKeys.frame.minX - keypad.frame.minX - 12) <= 1
                && abs(keypad.frame.maxX - adjustmentKey.frame.maxX - 12) <= 1
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: fillsWidth, object: keypad)], timeout: 5), .completed)
    }

    private func assertKeypadIsCenteredVertically() {
        let header = [element("keypadTitle"), element("keypadDisplay"), app.buttons["hideKeypadButton"]]
        let next = app.buttons["key.next"]
        let teamName = element("teamName.0")
        let total = element("total.0")
        let centered = NSPredicate { _, _ in
            guard next.exists, teamName.exists, total.exists, header.allSatisfy(\.exists) else { return false }
            let top = header.map(\.frame.minY).min()!
            let bottom = next.frame.maxY
            let gridBottom = total.frame.maxY + 4 // Compact totals include padding below the text.
            let gridCenter = (teamName.frame.minY + gridBottom) / 2
            return abs((top + bottom) / 2 - gridCenter) <= 4
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: centered, object: next)], timeout: 5), .completed)
    }

    private func assertTarotQuickScoresAreVisible() {
        let keypad = element("keypadViewport")
        for identifier in (0..<4).map({ "quickScore.\($0)" }) + ["key.next"] {
            let button = app.buttons[identifier]
            let visible = NSPredicate { _, _ in
                guard button.exists, keypad.exists else { return false }
                let viewport = keypad.frame.intersection(self.app.frame)
                return viewport.insetBy(dx: -1, dy: -1).contains(button.frame)
                    && button.frame.width >= 44 && button.frame.height >= 44 && button.isHittable
            }
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: visible, object: button)], timeout: 5), .completed, identifier)
        }
    }

    func testLargeTextKeepsTheSelectedScoreAndKeypadUsable() {
        launch()
        startMatch("Tarot", players: ["Ada", "Grace", "Linus"])
        app.terminate()
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.buttons["matchRow"].firstMatch.waitForExistence(timeout: 10))
        app.buttons["matchRow"].firstMatch.tap()
        assertSelectedScoreIsVisible("score.1.0")
        if app.frame.width >= 600 { assertKeypadFillsItsWidth() }
        attachScreenshot(named: "Accessible score and keypad before entry")
        let keypad = element("keypadViewport")
        let digit = app.buttons["key.1"]
        for _ in 0..<5 {
            if digit.exists && digit.isHittable { break }
            keypad.swipeUp()
        }
        digit.tap()
        XCTAssertEqual(app.buttons["score.1.0"].value as? String, "1")
        assertSelectedScoreIsVisible("score.1.0")
        attachScreenshot(named: "Accessible score remains visible while keypad scrolls")
        XCUIDevice.shared.orientation = .landscapeLeft
        assertSelectedScoreIsVisible("score.1.0")
        for _ in 0..<8 {
            if app.buttons["key.next"].isHittable { break }
            keypad.swipeUp()
        }
        app.buttons["key.next"].tap()
        assertSelectedScoreIsVisible("score.1.1")
        attachScreenshot(named: "Accessible landscape keypad after advancing")
    }

    func testOpeningTheKeypadKeepsAnOlderRoundVisible() {
        launch()
        startMatch("Tarot", players: ["Ada", "Grace", "Linus"])
        for _ in 0..<10 { tap("newRoundButton") }
        app.buttons["hideKeypadButton"].tap()
        let rounds = element("roundsViewport")
        let first = app.buttons["score.1.0"]
        for _ in 0..<8 {
            if first.exists && first.isHittable { break }
            rounds.swipeDown()
        }
        first.tap()
        assertSelectedScoreIsVisible("score.1.0")
        attachScreenshot(named: "Older Round remains visible after opening keypad")
    }

    func testNextFollowsTeamsAcrossAHorizontalScorepad() {
        launch()
        startMatch("Skyjo", players: ["Ada", "Alan", "Albert", "Alice", "Alicia", "Alexandria Montgomery", "Alexandra Martin", "Grace"])
        for index in 0..<8 {
            assertSelectedScoreIsVisible("score.1.\(index)")
            if index < 7 { press("next") }
        }
        attachScreenshot(named: "Selected eighth Team follows horizontally")
        app.buttons["newRoundButton"].tap()
        assertSelectedScoreIsVisible("score.2.0")
        attachScreenshot(named: "Eight-player plus row opens next Round")
    }

    private func assertSelectedScoreIsVisible(_ identifier: String) {
        let cell = app.buttons[identifier]
        let rounds = element("roundsViewport")
        let grid = element("scorepadViewport")
        let visible = NSPredicate { _, _ in
            guard cell.exists, rounds.exists, grid.exists else { return false }
            let viewport = rounds.frame.intersection(grid.frame).intersection(self.app.frame)
            return !viewport.isEmpty && viewport.insetBy(dx: -1, dy: -1).contains(cell.frame)
                && cell.frame.height >= 44 - 0.001 && cell.isHittable
        }
        let expectation = XCTNSPredicateExpectation(predicate: visible, object: cell)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 5), .completed, identifier)
        XCTAssertTrue(cell.isSelected)
    }

    func testScoringTwoSkyjoRoundsTotalsEachPlayer() throws {
        launch()
        startMatch("Skyjo", players: ["Ada", "Grace"])

        // Round 1 opens on Ada.
        press("1", "2", "next", "5", "next")
        // "New Round" after the last Player: Round 2 opens on Ada.
        press("3", "sign", "next")

        XCTAssertTrue(app.staticTexts["partialTotalsNotice"].exists)
        XCTAssertEqual(total(0), "9")

        press("2", "0")

        XCTAssertEqual(total(0), "9")
        XCTAssertEqual(total(1), "25")
        XCTAssertFalse(app.staticTexts["partialTotalsNotice"].exists)
        XCTAssertTrue(app.images["leader.0"].exists, "Lowest Total leads in Skyjo")
        XCTAssertEqual(app.buttons["score.2.0"].value as? String, "-3")
        XCTAssertFalse(app.buttons["quickScore.0"].exists, "Skyjo declares no Quick scores")
        attachScreenshot(named: "Scorepad, portrait")
    }

    func testAMatchShowsAsInProgressAndResumesFromTheList() throws {
        launch()
        startMatch("Skyjo", players: ["Ada", "Grace"])
        press("7", "next", "next", "next")

        backToList()

        let row = app.buttons["matchRow"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["matchStatus"].label, "Round 2 · Grace leads 0", "Lowest Total leads in Skyjo")

        row.tap()

        XCTAssertTrue(app.staticTexts["total.0"].waitForExistence(timeout: 5))
        XCTAssertEqual(total(0), "7")
        XCTAssertEqual(total(1), "0", "Next on an untouched Score records an explicit 0")
        XCTAssertEqual(app.buttons["score.1.1"].value as? String, "0")
    }

    func testEveryMatchComesBackAfterAKillNewestFirst() throws {
        launch()
        startMatch("Skyjo", players: ["Ada", "Grace"])
        // Round 1 in full, then Round 2 left half scored: Ada has 8, Grace hasn't played.
        press("1", "2", "next", "5", "next", "8")
        backToList()
        startMatch("Skyjo", players: ["Linus", "Marie"])
        press("4")
        backToList()

        app.terminate()
        app.launch()

        let rows = app.buttons.matching(identifier: "matchRow")
        XCTAssertTrue(rows.element(boundBy: 1).waitForExistence(timeout: 10), "Both Matches should survive the kill")
        XCTAssertEqual(rows.count, 2)
        XCTAssertTrue(rows.element(boundBy: 0).label.contains("Linus"), "The Match started last is listed first")
        XCTAssertTrue(rows.element(boundBy: 1).label.contains("Ada"))

        rows.element(boundBy: 1).tap()

        XCTAssertTrue(app.staticTexts["total.0"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["score.1.0"].value as? String, "12")
        XCTAssertEqual(app.buttons["score.2.0"].value as? String, "8")
        XCTAssertEqual(app.buttons["score.2.1"].value as? String, "Not scored", "Round 2 is still half scored")
        XCTAssertEqual(total(0), "20")
        XCTAssertEqual(total(1), "5")
        XCTAssertTrue(app.staticTexts["partialTotalsNotice"].exists)
    }

    func testScoringWorksInLandscape() throws {
        launch(in: .landscapeLeft)
        startMatch("Skyjo", players: ["Ada", "Grace", "Linus"])

        press("4", "next", "1", "1", "next", "6")

        XCTAssertEqual(total(0), "4")
        XCTAssertEqual(total(1), "11")
        XCTAssertEqual(total(2), "6")
        XCTAssertFalse(app.buttons["quickScore.0"].exists, "Skyjo declares no Quick scores")
        attachScreenshot(named: "Scorepad, landscape")
    }

    func testThePlusRowStartsARoundAndGoesOnceTheMatchEnds() throws {
        launch()
        startRoundsFromThePlusRow()
    }

    func testThePlusRowWorksInLandscape() throws {
        launch(in: .landscapeLeft)
        startRoundsFromThePlusRow()
    }

    func testCorrectingAnOldScoreAndDeletingARoundRecomputeTheTotals() throws {
        launch()
        correctAnOldScoreAndDeleteARound()
        attachScreenshot(named: "Scorepad after a deleted Round, portrait")
    }

    func testCorrectingAnOldScoreAndDeletingARoundWorkInLandscape() throws {
        launch(in: .landscapeLeft)
        correctAnOldScoreAndDeleteARound()
        attachScreenshot(named: "Scorepad after a deleted Round, landscape")
    }

    func testHorizontalScrollingDoesNotOfferDeletionAndTheRoundMenuStillDeletes() throws {
        launch()
        // Five columns overflow a portrait iPhone, so a sideways drag scrolls.
        startMatch("Skyjo", players: ["Ada", "Grace", "Linus", "Marie", "Alan"])
        press("1", "next", "2", "next", "3", "next", "4", "next", "5", "next", "6")
        hideKeypad()

        let firstScore = app.buttons["score.1.0"]
        let start = firstScore.frame.midX
        let overflows = app.buttons["score.1.4"].frame.maxX > element("scorepadViewport").frame.maxX
        firstScore.swipeLeft()
        XCTAssertFalse(app.buttons["Delete Round"].exists)
        if overflows {
            XCTAssertLessThan(firstScore.frame.midX, start, "A sideways swipe scrolls the scorepad")
        }
        element("scorepadViewport").swipeRight()
        app.staticTexts["teamName.0"].swipeLeft()
        XCTAssertEqual(app.staticTexts["teamName.0"].label, "Ada", "Reordering requires holding the name first")
        if overflows {
            XCTAssertLessThan(firstScore.frame.midX, start, "A quick header swipe also scrolls the scorepad")
        }
        element("scorepadViewport").swipeRight()

        app.buttons["score.1.0"].press(forDuration: 1)
        let delete = app.buttons["Delete Round"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        delete.tap()

        XCTAssertTrue(app.buttons["score.2.0"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.buttons["score.1.0"].value as? String, "6", "Round 2 closes up to become Round 1")
        XCTAssertEqual(total(0), "6")
        XCTAssertEqual(total(1), "0")
    }

    func testPlayersStayOnTheRosterAndTheLastMatchsPlayersComePicked() throws {
        launch()
        startMatch("Skyjo", players: ["Grace", "Ada"])
        backToList()

        app.terminate()
        app.launch()
        openSetup("Skyjo")

        let (grace, ada) = (app.buttons["player.Grace"], app.buttons["player.Ada"])
        XCTAssertTrue(grace.waitForExistence(timeout: 5), "The roster should survive the kill")
        XCTAssertTrue(grace.isSelected)
        XCTAssertTrue(ada.isSelected)
        attachScreenshot(named: "Match setup, portrait")

        app.buttons["startMatchButton"].tap()

        XCTAssertTrue(app.staticTexts["teamName.0"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["teamName.0"].label, "Grace", "Players keep the last Match's seats")
        XCTAssertEqual(app.staticTexts["teamName.1"].label, "Ada")
    }

    func testRenamingOrDeletingAPlayerLeavesTheirMatchAsItWas() throws {
        launch(in: .landscapeLeft)
        startMatch("Skyjo", players: ["Ada", "Grcae"])
        press("1", "2", "next", "5")
        backToList()
        openSetup("Skyjo")

        let typo = app.buttons["player.Grcae"]
        XCTAssertTrue(typo.waitForExistence(timeout: 5))
        typo.swipeLeft()
        app.buttons["Rename"].tap()
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        let field = alert.textFields.firstMatch
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + "Grace")
        alert.buttons.matching(identifier: "confirmRenameButton").element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["player.Grace"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["player.Grace"].isSelected, "A rename keeps the Player picked")

        app.buttons["player.Ada"].swipeLeft()
        app.buttons["Delete"].tap()
        XCTAssertTrue(app.buttons["player.Ada"].waitForNonExistence(timeout: 5))
        attachScreenshot(named: "Match setup, landscape")

        app.buttons["BackButton"].tap()
        let cancel = app.buttons["cancelNewMatchButton"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        cancel.tap()
        let row = app.buttons["matchRow"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()

        XCTAssertTrue(app.staticTexts["total.0"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["teamName.0"].label, "Ada")
        XCTAssertEqual(app.staticTexts["teamName.1"].label, "Grcae", "A Match keeps the names it was played under")
        XCTAssertEqual(total(0), "12")
        XCTAssertEqual(total(1), "5")
    }

    func testAQuickScoreThenPlusOneEntersAScore() throws {
        launch()
        scoreTarotWithQuickScores()
        attachScreenshot(named: "Quick scores, portrait")
    }

    func testQuickScoresWorkInLandscape() throws {
        launch(in: .landscapeLeft)
        scoreTarotWithQuickScores()
        attachScreenshot(named: "Quick scores, landscape")
    }

    func testSkyjoAnnouncesATotalCrossing100AndTheLowestTotalWins() throws {
        launch()
        // An older Match left in progress, to be listed above the finished one.
        startMatch("Skyjo", players: ["Linus", "Marie"])
        press("4")
        backToList()

        startMatch("Skyjo", players: ["Ada", "Grace"])
        press("1", "0", "4", "next", "9", "next")

        let notice = element("endConditionNotice")
        XCTAssertTrue(notice.waitForExistence(timeout: 5), "Ada crossing 100 is announced")
        XCTAssertTrue(notice.label.contains("Grace would win"))

        // Scoring past the End condition stays possible.
        press("3")
        XCTAssertEqual(total(0), "107")
        XCTAssertTrue(notice.exists)
        attachScreenshot(named: "End condition announced, portrait")

        app.buttons["endMatchFromNotice"].tap()
        confirmEndMatch()

        let outcome = element("outcome")
        XCTAssertTrue(outcome.waitForExistence(timeout: 5))
        XCTAssertTrue(outcome.label.contains("Grace wins"))
        XCTAssertTrue(app.buttons["key.next"].waitForNonExistence(timeout: 5), "Ending slides the keypad away")

        backToList()

        let rows = app.buttons.matching(identifier: "matchRow")
        XCTAssertTrue(rows.element(boundBy: 1).waitForExistence(timeout: 5))
        XCTAssertTrue(rows.element(boundBy: 0).label.contains("Linus"), "In progress is listed above finished")
        XCTAssertTrue(rows.element(boundBy: 1).label.contains("Ada"))
        XCTAssertTrue(rows.element(boundBy: 1).label.contains("Grace won · 9"))

        // Listed below, but still the last Match started: its Players come picked.
        openSetup("Skyjo")
        XCTAssertTrue(app.buttons["player.Ada"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["player.Ada"].isSelected)
        XCTAssertTrue(app.buttons["player.Grace"].isSelected)
        XCTAssertFalse(app.buttons["player.Linus"].isSelected)
    }

    func testEndingAMatchInLandscape() throws {
        launch(in: .landscapeLeft)
        startMatch("Skyjo", players: ["Ada", "Grace", "Linus"])
        press("1", "0", "6", "next", "4", "next", "4", "next")

        let notice = element("endConditionNotice")
        XCTAssertTrue(notice.waitForExistence(timeout: 5), "The announcement shows in landscape too")
        XCTAssertTrue(notice.label.contains("Grace and Linus would tie"))
        XCTAssertTrue(app.buttons["endMatchFromNotice"].isHittable)
        attachScreenshot(named: "End condition announced, landscape")

        // Ending manually from the toolbar works too.
        let endMatch = app.buttons["endMatchButton"]
        XCTAssertTrue(endMatch.waitForExistence(timeout: 5))
        endMatch.tap()
        confirmEndMatch()

        let outcome = element("outcome")
        XCTAssertTrue(outcome.waitForExistence(timeout: 5))
        XCTAssertTrue(outcome.label.contains("Grace and Linus tie"))
        XCTAssertFalse(endMatch.exists)
        attachScreenshot(named: "Match ended, landscape")

        // Correcting an old Score corrects the Winner.
        app.buttons["score.1.1"].tap()
        press("7")
        XCTAssertTrue(outcome.label.contains("Linus wins"))

        backToList()
        let row = app.buttons["matchRow"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("Linus won · 4"))
        attachScreenshot(named: "Match list, landscape")
    }

    func testAMatchCanBeEndedBeforeItsEndCondition() throws {
        launch()
        startMatch("Skyjo", players: ["Ada", "Grace"])
        press("6", "next", "4")

        app.buttons["endMatchButton"].tap()
        confirmEndMatch()

        let outcome = element("outcome")
        XCTAssertTrue(outcome.waitForExistence(timeout: 5))
        XCTAssertTrue(outcome.label.contains("Grace wins"))
        XCTAssertFalse(element("endConditionNotice").exists)
    }

    func testTheDealPassesEachRoundAndCanBeHandedToSomeoneElse() throws {
        launch()
        passTheDealInTarot()
        attachScreenshot(named: "Dealer, portrait")
    }

    func testDealerTrackingWorksInLandscape() throws {
        launch(in: .landscapeLeft)
        passTheDealInTarot()
        attachScreenshot(named: "Dealer, landscape")
    }

    func testSettingUpABeloteMatchComposesTeamsAndScoresARound() throws {
        launch()
        composeBeloteTeamsAndScoreARound()
        attachScreenshot(named: "Belote scorepad, portrait")
    }

    func testBeloteTeamsWorkInLandscape() throws {
        launch(in: .landscapeLeft)
        composeBeloteTeamsAndScoreARound()
        attachScreenshot(named: "Belote scorepad, landscape")
    }

    func testCoincheScoresLikeAnyGame() throws {
        launch()
        scoreCoincheRounds()
        attachScreenshot(named: "Coinche scorepad, portrait")
    }

    func testCoincheScoringWorksInLandscape() throws {
        launch(in: .landscapeLeft)
        scoreCoincheRounds()
        attachScreenshot(named: "Coinche scorepad, landscape")
    }

    func testAGameThatDoesNotTrackTheDealerShowsNone() throws {
        launch()
        setUpMatch("Scrabble", players: ["Ada", "Grace"])
        XCTAssertFalse(app.segmentedControls["rotationPicker"].exists, "Scrabble has no Dealer to pass")
        tapStart()

        press("5", "next", "0", "next")

        XCTAssertFalse(app.buttons["dealer.1"].exists)
        XCTAssertFalse(app.buttons["dealer.2"].exists)
    }

    func testPointsTalliesWithPlusMinusAndTheKeypad() throws {
        launch()
        startMatch("Points", players: ["Ada", "Grace"])
        scorePointsWithPlusMinusAndTheKeypad()
        attachScreenshot(named: "Tally, portrait")

        // A Score is corrected from the history, like any other.
        scrollToReveal(app.buttons["history.4"])
        app.buttons["history.4"].tap()
        press("2", "0", "next")
        XCTAssertEqual(total(1), "19")
        attachScreenshot(named: "Tally history, portrait")

        backToList()
        let row = app.buttons["matchRow"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["matchStatus"].label, "Grace leads 19", "A Tally has no Round to report")
        row.tap()
        XCTAssertTrue(element("total.1").waitForExistence(timeout: 5), "A Tally Match reopens on the Tally view")
        XCTAssertEqual(total(0), "3")
        XCTAssertEqual(total(1), "19")
    }

    func testTallyingAndEndingPointsInLandscape() throws {
        launch(in: .landscapeLeft)
        startMatch("Points", players: ["Ada", "Grace", "Linus"])
        scorePointsWithPlusMinusAndTheKeypad()
        attachScreenshot(named: "Tally, landscape")

        app.buttons["endMatchButton"].tap()
        confirmEndMatch()

        let outcome = element("outcome")
        XCTAssertTrue(outcome.waitForExistence(timeout: 5))
        XCTAssertTrue(outcome.label.contains("Grace wins"))
        XCTAssertFalse(app.buttons["plus.0"].exists, "No Score is added to an ended Match")
        XCTAssertFalse(app.buttons["total.0"].exists, "An ended Match's Total is only a number")
        app.staticTexts["total.0"].tap()
        XCTAssertFalse(app.buttons["key.next"].waitForExistence(timeout: 2), "Tapping an ended Total opens no keypad")
        attachScreenshot(named: "Tally ended, landscape")
    }

    func testFirstLaunchOffersTheGamesAndACardStartsItsSetup() throws {
        launch()
        startSetupFromAGameCard("Tarot")
    }

    func testFirstLaunchWorksInLandscape() throws {
        launch(in: .landscapeLeft)
        startSetupFromAGameCard("Skyjo")
    }

    func testMatchRowsShowTheStandingOrTheWinnerAndHandleTies() throws {
        launch()
        listATiedMatchInPlayAndATiedFinishedOne()
        attachScreenshot(named: "Match list, portrait")
    }

    func testMatchRowsWorkInLandscape() throws {
        launch(in: .landscapeLeft)
        listATiedMatchInPlayAndATiedFinishedOne()
        attachScreenshot(named: "Match list with ties, landscape")
    }

    func testACustomGameIsCreatedKeptAndStartsAMatch() throws {
        launch()
        openGamePicker()
        tapInList(app.buttons["createGameButton"])

        let save = app.buttons["saveGameButton"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled, "A Game needs a name")
        let name = app.textFields["gameName"]
        name.tap()
        name.typeText("skyjo")
        XCTAssertFalse(save.isEnabled, "A built-in already goes by that name")
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + "Uno\n")
        XCTAssertTrue(save.isEnabled)

        let quickScore = dragFormToReveal(app.textFields["newQuickScore"])
        quickScore.tap()
        quickScore.typeText("50\n")
        quickScore.typeText("20\n")
        XCTAssertTrue(app.staticTexts["customQuickScore.20"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["customQuickScore.50"].exists)
        attachScreenshot(named: "Game form, portrait")
        save.tap()

        let uno = app.buttons["game.Uno"]
        scrollListToReveal(uno)
        let gameRows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'game.'"))
        XCTAssertEqual(gameRows.allElementsBoundByIndex.last?.identifier, "game.Uno", "Custom Games are listed below the built-ins")
        attachScreenshot(named: "Game picker with a custom Game, portrait")

        uno.tap()
        XCTAssertTrue(app.navigationBars["Uno"].waitForExistence(timeout: 5))
        pickPlayers(["Ada", "Grace"])
        tapStart()

        let quickScores = (0..<2).map { app.buttons["quickScore.\($0)"] }
        XCTAssertEqual(quickScores.map(\.label), ["20", "50"], "The Quick scores the Game was given")
        quickScores[1].tap()
        press("next")
        quickScores[0].tap()
        XCTAssertEqual(total(0), "50")
        XCTAssertEqual(total(1), "20")

        backToList()
        app.terminate()
        app.launch()

        openGamePicker()
        scrollListToReveal(app.buttons["game.Uno"])
    }

    func testABuiltInIsCopiedToEditAndItsCopyIsEditedThenDeletedLeavingItsMatch() throws {
        launch(in: .landscapeLeft)
        openGamePicker()

        let skyjo = app.buttons["game.Skyjo"]
        scrollListToReveal(skyjo)
        skyjo.press(forDuration: 1.2)
        let duplicate = app.buttons["Duplicate & Edit"]
        XCTAssertTrue(duplicate.waitForExistence(timeout: 5), "Long-pressing a built-in offers a copy")
        XCTAssertFalse(app.buttons["Edit"].exists, "A built-in itself is read-only")
        duplicate.tap()

        let name = app.textFields["gameName"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "Skyjo copy")
        attachScreenshot(named: "Game form, landscape")
        let target = dragFormToReveal(app.textFields["targetTotalField"])
        XCTAssertEqual(target.value as? String, "100")
        replaceText(in: target, with: "50")
        app.buttons["saveGameButton"].tap()

        XCTAssertTrue(skyjo.waitForExistence(timeout: 5), "The built-in stays as it was")
        // A landscape phone builds only the rows on screen: the copy, listed
        // last, exists once scrolled to.
        let copy = app.buttons["game.Skyjo copy"]
        scrollListToReveal(copy)
        attachScreenshot(named: "Game picker with a custom Game, landscape")
        copy.tap()
        pickPlayers(["Ada", "Grace"])
        tapStart()
        press("6", "0", "next", "5", "next")
        XCTAssertTrue(element("endConditionNotice").waitForExistence(timeout: 5), "The copy ends at its own target")
        backToList()

        openGamePicker()
        scrollListToReveal(copy)
        copy.swipeLeft()
        app.buttons["Edit"].tap()
        XCTAssertTrue(app.navigationBars["Edit Game"].waitForExistence(timeout: 5))
        replaceText(in: name, with: "Skyjo to 50")
        app.buttons["saveGameButton"].tap()

        let renamed = app.buttons["game.Skyjo to 50"]
        scrollListToReveal(renamed)
        XCTAssertFalse(copy.exists, "An edit keeps the Game in its place, under its new name")
        renamed.swipeLeft()
        app.buttons["Delete"].tap()
        XCTAssertTrue(renamed.waitForNonExistence(timeout: 5))

        app.buttons["cancelNewMatchButton"].tap()
        let row = app.buttons["matchRow"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("Skyjo copy"), "The Match keeps the Game it was played under")
        row.tap()
        XCTAssertTrue(app.navigationBars["Skyjo copy"].waitForExistence(timeout: 5))
        XCTAssertEqual(total(0), "60")
        XCTAssertTrue(element("endConditionNotice").exists, "Its target is still 50")
    }

    func testRematchingAFinishedMatchSetsUpTheSameTeamsWithNoScores() throws {
        launch()
        rematchAFinishedBeloteMatch()
    }

    func testRematchWorksInLandscape() throws {
        launch(in: .landscapeLeft)
        rematchAFinishedBeloteMatch()
    }

    func testAMatchIsDeletedFromTheListBySwipeOrMenuAfterConfirming() throws {
        launch()
        startMatch("Skyjo", players: ["Linus", "Marie"])
        press("3", "next", "4", "next")
        app.buttons["endMatchButton"].tap()
        confirmEndMatch()
        XCTAssertTrue(element("outcome").waitForExistence(timeout: 5))
        backToList()
        startMatch("Skyjo", players: ["Ada", "Grace"])
        press("5")
        backToList()

        let rows = app.buttons.matching(identifier: "matchRow")
        XCTAssertTrue(rows.element(boundBy: 1).waitForExistence(timeout: 5))
        let inProgress = rows.element(boundBy: 0)
        XCTAssertTrue(inProgress.label.contains("Ada"))

        // A partial swipe reveals Delete; Cancel leaves the Match where it was.
        inProgress.swipeLeft()
        let swipeDelete = app.buttons["Delete"]
        XCTAssertTrue(swipeDelete.waitForExistence(timeout: 5))
        swipeDelete.tap()
        XCTAssertTrue(
            app.staticTexts["It is still in progress. Its Scores will be gone for good."].waitForExistence(timeout: 5),
            "The dialog notes the Match is still in progress"
        )
        attachScreenshot(named: "Delete a Match in progress, portrait")
        cancelDeleteMatch()
        XCTAssertEqual(rows.count, 2, "Cancel leaves the Match untouched")
        XCTAssertTrue(rows.element(boundBy: 0).label.contains("Ada"))

        // A full swipe asks too, here on the finished Match.
        let finished = rows.element(boundBy: 1)
        XCTAssertTrue(finished.label.contains("Linus"))
        finished.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: finished.coordinate(withNormalizedOffset: CGVector(dx: -0.05, dy: 0.5)))
        XCTAssertTrue(app.staticTexts["Its Scores will be gone for good."].waitForExistence(timeout: 5))
        confirmDeleteMatch()
        XCTAssertTrue(rows.element(boundBy: 1).waitForNonExistence(timeout: 5))
        XCTAssertTrue(rows.element(boundBy: 0).label.contains("Ada"), "Only the finished Match went")

        // The long-press menu offers Delete as well.
        rows.element(boundBy: 0).press(forDuration: 1.2)
        let menuDelete = app.buttons["Delete"]
        XCTAssertTrue(menuDelete.waitForExistence(timeout: 5))
        menuDelete.tap()
        XCTAssertTrue(app.buttons["Delete Match"].waitForExistence(timeout: 5))
        attachScreenshot(named: "Delete a Match from its menu, portrait")
        confirmDeleteMatch()
        XCTAssertTrue(app.buttons["gameCard.Skyjo"].waitForExistence(timeout: 5), "With no Matches left, the Game cards return")
        assertNewMatchIsPinnedToTheBottom()

        app.terminate()
        app.launch()

        XCTAssertTrue(app.buttons["gameCard.Skyjo"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["matchRow"].exists, "A deleted Match stays gone after a relaunch")
    }

    // MARK: Helpers

    private func confirmDeleteMatch() {
        let confirm = app.buttons["Delete Match"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 5))
    }

    /// Cancels the delete dialog. A phone shows it as a popover from the row,
    /// where Cancel is a tap outside it rather than a button.
    private func cancelDeleteMatch() {
        let delete = app.buttons["Delete Match"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        let cancel = app.buttons["Cancel"]
        if cancel.exists {
            cancel.tap()
        } else {
            app.otherElements["PopoverDismissRegion"].firstMatch.tap()
        }
        XCTAssertTrue(delete.waitForNonExistence(timeout: 5))
    }

    /// Opens the Game picker from New Match.
    private func openGamePicker() {
        let newMatch = app.buttons["newMatchButton"]
        XCTAssertTrue(newMatch.waitForExistence(timeout: 10))
        newMatch.tap()
        XCTAssertTrue(app.buttons["game.Tarot"].waitForExistence(timeout: 5))
    }

    /// Scrolls the Game picker until the element can be tapped: a phone
    /// builds only the rows on screen, and a landscape one shows few.
    private func scrollListToReveal(_ element: XCUIElement) {
        for _ in 0..<4 where !(element.exists && element.isHittable) {
            app.collectionViews.firstMatch.swipeUp()
        }
        XCTAssertTrue(element.isHittable, "\(element.identifier) never came into reach")
    }

    /// Scrolls the custom Game form until the element can be tapped, by a held
    /// drag down its trailing margin: a swipe through the middle lands on the
    /// grid of symbols or a control and leaves the form where it is.
    @discardableResult
    private func dragFormToReveal(_ element: XCUIElement) -> XCUIElement {
        let form = self.element("gameForm")
        XCTAssertTrue(form.waitForExistence(timeout: 5))
        for _ in 0..<8 where !(element.exists && element.isHittable) {
            let keyboard = app.keyboards.firstMatch
            let startY = keyboard.exists ? min(0.75, (keyboard.frame.minY - form.frame.minY - 30) / form.frame.height) : 0.75
            form.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: startY))
                .press(forDuration: 0.1, thenDragTo: form.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.3)))
        }
        XCTAssertTrue(element.exists && element.isHittable, "\(element.identifier) never came into reach")
        return element
    }

    private func tapInList(_ element: XCUIElement) {
        scrollListToReveal(element)
        element.tap()
    }

    /// Types over whatever the field holds, from a tap at its trailing edge so
    /// the cursor lands after the text.
    private func replaceText(in field: XCUIElement, with text: String) {
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        let length = (field.value as? String)?.count ?? 0
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: length) + text)
    }

    /// A Belote Match with swapped Teams and a counter-clockwise deal, ended
    /// and rematched: setup opens on the same Teams, Seating and rotation with
    /// Start ready, and the new Match starts from nothing while the finished
    /// one keeps its Scores.
    private func rematchAFinishedBeloteMatch() {
        setUpMatch("Belote", players: ["Ada", "Grace", "Linus", "Marie"])
        dismissNameField()
        bringIntoReach(seat(team: 0, slot: 1)).tap()
        let swap = app.buttons["Swap with Grace"]
        XCTAssertTrue(swap.waitForExistence(timeout: 5))
        swap.tap()
        bringIntoReach(app.segmentedControls["rotationPicker"]).buttons["Counter-clockwise"].tap()
        tapStart()

        press("9", "1", "next", "7", "1")
        app.buttons["endMatchButton"].tap()
        confirmEndMatch()
        XCTAssertTrue(element("outcome").waitForExistence(timeout: 5))
        let rematch = app.buttons["rematchButton"]
        XCTAssertTrue(rematch.waitForExistence(timeout: 5), "A finished Match offers a Rematch")
        XCTAssertTrue(rematch.isHittable)
        attachScreenshot(named: "Rematch offered, \(orientationName)")
        rematch.tap()

        let setupBar = app.navigationBars.matching(identifier: "Belote")
            .containing(.button, identifier: "startMatchButton").firstMatch
        XCTAssertTrue(setupBar.waitForExistence(timeout: 5), "Setup opens on the same Game")
        XCTAssertTrue(app.buttons["player.Ada"].waitForExistence(timeout: 5))
        if !XCUIDevice.shared.orientation.isLandscape {
            attachScreenshot(named: "Rematch title before scroll, \(orientationName)")
            dragContentUp()
            XCTAssertTrue(setupBar.isHittable, "The setup title stays in the toolbar while scrolling")
            attachScreenshot(named: "Rematch title after scroll, \(orientationName)")
        }
        bringIntoReach(app.buttons["teamSeat.1.1"])
        XCTAssertEqual(seat(team: 0, slot: 0).label, "Ada")
        XCTAssertEqual(seat(team: 0, slot: 1).label, "Grace")
        XCTAssertEqual(seat(team: 1, slot: 0).label, "Linus")
        XCTAssertEqual(seat(team: 1, slot: 1).label, "Marie")
        XCTAssertTrue(app.buttons["startMatchButton"].isEnabled, "Same again is one tap")
        let counterclockwise = bringIntoReach(app.segmentedControls["rotationPicker"]).buttons["Counter-clockwise"]
        XCTAssertTrue(counterclockwise.isSelected, "The deal passes the same way")
        attachScreenshot(named: "Rematch setup, \(orientationName)")
        app.buttons["startMatchButton"].tap()

        // The finished Match's scorepad sits behind setup until the Rematch replaces it.
        XCTAssertTrue(app.buttons["rematchButton"].waitForNonExistence(timeout: 5), "The Rematch opens in play")

        XCTAssertEqual(app.staticTexts["teamName.0"].label, "Ada & Grace")
        XCTAssertEqual(app.staticTexts["teamName.1"].label, "Linus & Marie")
        XCTAssertEqual(total(0), "0", "Scores never carry over")
        XCTAssertEqual(total(1), "0")
        hideKeypad()
        XCTAssertEqual(dealer(inRound: 1), "Ada", "The same first seat deals")
        attachScreenshot(named: "Rematch in play, \(orientationName)")

        backToList()
        let rows = app.buttons.matching(identifier: "matchRow")
        XCTAssertTrue(rows.element(boundBy: 1).waitForExistence(timeout: 5))
        XCTAssertEqual(rows.count, 2, "The Rematch is a Match of its own")
        let statuses = app.staticTexts.matching(identifier: "matchStatus")
        XCTAssertEqual(statuses.element(boundBy: 0).label, "Round 1")
        XCTAssertEqual(statuses.element(boundBy: 1).label, "Ada & Grace won · 91", "The finished Match is untouched")
        attachScreenshot(named: "Match list after a Rematch, \(orientationName)")
    }

    /// With no Matches, every built-in Game is a card, New Match sits at the
    /// bottom, and a card opens setup straight on its Game's Players.
    private func startSetupFromAGameCard(_ game: String) {
        for name in ["Belote", "Coinche", "Tarot", "Rami", "Skyjo", "Scrabble", "Points"] {
            XCTAssertTrue(app.buttons["gameCard.\(name)"].waitForExistence(timeout: 10), "No card for \(name)")
        }
        XCTAssertFalse(app.buttons["matchRow"].exists)
        assertNewMatchIsPinnedToTheBottom()
        attachScreenshot(named: "First launch, \(XCUIDevice.shared.orientation.isLandscape ? "landscape" : "portrait")")

        tapGameCard(game)

        XCTAssertTrue(app.navigationBars[game].waitForExistence(timeout: 5), "Setup opens on \(game)")
        XCTAssertTrue(app.textFields["newPlayerName"].waitForExistence(timeout: 5))
        pickPlayers(["Ada", "Grace", "Linus"])
        tapStart()

        backToList()
        XCTAssertTrue(app.buttons["matchRow"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["gameCard.\(game)"].exists, "The cards give way to the Match list")
        assertNewMatchIsPinnedToTheBottom()
    }

    /// Taps a Game's card and waits for its setup. Seven Games overflow a
    /// phone in landscape, and the grid scrolls under the New Match bar pinned
    /// over it, where a card can't be tapped, so the card is scrolled clear
    /// first. A tap that lands on that button anyway opens the Game list
    /// instead: it is cancelled and the card tried once more, rather than
    /// failing on a mistimed scroll.
    private func tapGameCard(_ game: String) {
        let card = app.buttons["gameCard.\(game)"]
        let newMatch = app.buttons["newMatchButton"]
        XCTAssertTrue(card.waitForExistence(timeout: 10), "No card for \(game)")
        for attempt in 1...2 {
            for _ in 0..<5 where card.frame.maxY > newMatch.frame.minY {
                dragContentUp()
            }
            card.tap()
            if app.navigationBars[game].waitForExistence(timeout: 5) { return }
            let cancel = app.buttons["cancelNewMatchButton"]
            XCTAssertTrue(
                cancel.exists,
                "Tapping \(game)'s card opened neither its setup nor the Game list"
            )
            cancel.tap()
            XCTAssertTrue(card.waitForExistence(timeout: 5))
            XCTAssertEqual(attempt, 1, "\(game)'s card never opened its setup")
        }
    }

    /// Scrolls up by a held drag: a quick `swipeUp()` leaves the Game cards
    /// where they are.
    private func dragContentUp() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)))
    }

    /// A Match tied in play above a Match that ended tied, each row saying so.
    private func listATiedMatchInPlayAndATiedFinishedOne() {
        startMatch("Skyjo", players: ["Linus", "Marie"])
        press("3", "next", "3", "next")
        app.buttons["endMatchButton"].tap()
        confirmEndMatch()
        XCTAssertTrue(element("outcome").waitForExistence(timeout: 5))
        backToList()

        startMatch("Skyjo", players: ["Ada", "Grace"])
        press("5", "next", "5")
        backToList()

        let today = Date.now.formatted(date: .abbreviated, time: .omitted)
        let rows = app.buttons.matching(identifier: "matchRow")
        XCTAssertTrue(rows.element(boundBy: 1).waitForExistence(timeout: 5))
        let statuses = app.staticTexts.matching(identifier: "matchStatus")
        XCTAssertEqual(statuses.element(boundBy: 0).label, "Round 1 · Ada and Grace tied on 5")
        XCTAssertEqual(statuses.element(boundBy: 1).label, "Linus and Marie tied · 3")
        XCTAssertTrue(rows.element(boundBy: 1).label.contains("Skyjo"))
        XCTAssertTrue(
            rows.element(boundBy: 1).label.contains(today),
            "A finished Match shows the day it ended"
        )
        XCTAssertFalse(rows.element(boundBy: 0).label.contains(today), "A Match in play shows no date")
        assertNewMatchIsPinnedToTheBottom()
    }

    private func assertNewMatchIsPinnedToTheBottom() {
        let newMatch = app.buttons["newMatchButton"]
        XCTAssertTrue(newMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(newMatch.isHittable)
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThan(newMatch.frame.minY, window.maxY - 120, "New Match sits at the bottom, within thumb reach")
        XCTAssertEqual(newMatch.label, "New Match")
        XCTAssertEqual(newMatch.frame.width, newMatch.frame.height, accuracy: 1, "New Match is a round + button")
        XCTAssertEqual(newMatch.frame.midX, window.midX, accuracy: 2, "New Match is centered")
    }

    /// Scores three Rounds of Skyjo, retypes a Score from the first and deletes
    /// the second, checking the Totals, the leader and the Round numbers.
    private func correctAnOldScoreAndDeleteARound() {
        startMatch("Skyjo", players: ["Ada", "Grace"])
        press("4", "next", "9", "next")
        press("2", "0", "next", "2", "next")
        press("5", "next", "5", "next")
        XCTAssertEqual(total(0), "29")
        XCTAssertEqual(total(1), "16")
        XCTAssertTrue(app.images["leader.1"].exists, "Lowest Total leads in Skyjo")

        hideKeypad()
        let olderScore = app.buttons["score.1.1"]
        let rounds = element("roundsViewport")
        for _ in 0..<4 {
            if olderScore.exists && olderScore.isHittable { break }
            rounds.swipeDown()
        }
        XCTAssertTrue(olderScore.isHittable)
        olderScore.tap()
        assertSelectedScoreIsVisible("score.1.1")
        XCTAssertEqual(app.staticTexts["keypadDisplay"].label, "9")
        press("3", "0")
        assertSelectedScoreIsVisible("score.1.1")

        XCTAssertEqual(total(1), "37")
        XCTAssertTrue(app.images["leader.0"].exists, "The correction hands Ada the lead")
        XCTAssertFalse(app.images["leader.1"].exists)
        XCTAssertFalse(app.buttons["score.5.0"].exists, "Correcting a Score never starts a Round")

        // Done on an earlier Round's last Team puts the keypad away.
        press("next")
        XCTAssertTrue(app.buttons["key.next"].waitForNonExistence(timeout: 5))

        // Round 2 was misdealt.
        let expanded = XCTNSPredicateExpectation(predicate: NSPredicate { [self] _, _ in
            element("scorepadViewport").frame.width > app.windows.firstMatch.frame.width * 0.8
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [expanded], timeout: 5), .completed)
        app.buttons["score.2.0"].press(forDuration: 1)
        let delete = app.buttons["Delete Round"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        delete.tap()

        XCTAssertTrue(app.buttons["score.4.0"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.buttons["score.2.0"].value as? String, "5", "Round 3 closes up to become Round 2")
        XCTAssertEqual(app.buttons["score.3.0"].value as? String, "Not scored")
        XCTAssertEqual(total(0), "9")
        XCTAssertEqual(total(1), "35")
        XCTAssertTrue(app.images["leader.0"].exists)
    }

    /// A counter-clockwise Tarot Match: the deal wraps from the first seat to
    /// the last, is handed to someone else, and passes on from them.
    private func passTheDealInTarot() {
        setUpMatch("Tarot", players: ["Ada", "Grace", "Linus"])
        let rotation = app.segmentedControls["rotationPicker"]
        XCTAssertTrue(rotation.exists)
        rotation.buttons["Counter-clockwise"].tap()
        tapStart()

        // With the keypad up, a small phone has room for hardly any Rounds, so
        // it is put away whenever the badges are read.
        hideKeypad()
        XCTAssertEqual(dealer(inRound: 1), "Ada", "Seat 1 deals first")
        app.buttons["score.1.0"].tap()
        press("1", "next", "next", "0", "next")
        hideKeypad()
        XCTAssertEqual(dealer(inRound: 2), "Linus", "Counter-clockwise, the deal wraps round to the last seat")

        // A misdeal: Grace deals Round 2 instead.
        app.buttons["dealer.2"].tap()
        let grace = app.buttons["Grace"]
        XCTAssertTrue(grace.waitForExistence(timeout: 5))
        grace.tap()
        XCTAssertEqual(dealer(inRound: 2), "Grace")

        app.buttons["score.2.0"].tap()
        press("2", "next", "next", "0", "next")
        hideKeypad()

        XCTAssertEqual(dealer(inRound: 3), "Ada", "The deal passes on from whoever was handed it")
        XCTAssertEqual(dealer(inRound: 1), "Ada", "Earlier Rounds keep their Dealer")
    }

    /// Belote, the first Game whose Teams hold more than one Player: four seats
    /// compose two Teams, a swap changes them, and the scorepad scores the Teams
    /// while the deal still passes Player by Player.
    private func composeBeloteTeamsAndScoreARound() {
        setUpMatch("Belote", players: ["Ada", "Grace", "Linus", "Marie"])
        dismissNameField()

        // Seats alternate, so partners sit across the table from each other.
        XCTAssertEqual(seat(team: 0, slot: 0).label, "Ada")
        XCTAssertEqual(seat(team: 0, slot: 1).label, "Linus")
        XCTAssertEqual(seat(team: 1, slot: 0).label, "Grace")
        XCTAssertEqual(seat(team: 1, slot: 1).label, "Marie")
        attachScreenshot(named: "Belote setup, \(orientationName)")

        // Ada would rather play with Grace: swapping their seats changes both Teams.
        bringIntoReach(seat(team: 0, slot: 1)).tap()
        let swap = app.buttons["Swap with Grace"]
        XCTAssertTrue(swap.waitForExistence(timeout: 5))
        swap.tap()
        XCTAssertEqual(seat(team: 0, slot: 1).label, "Grace")
        XCTAssertEqual(seat(team: 1, slot: 0).label, "Linus")

        tapStart()

        // Two columns, one per Team, labelled with their Players.
        XCTAssertTrue(app.staticTexts["teamName.0"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["teamName.0"].label, "Ada & Grace")
        XCTAssertEqual(app.staticTexts["teamName.1"].label, "Linus & Marie")
        XCTAssertFalse(app.staticTexts["teamName.2"].exists, "Four Players make two columns, not four")
        XCTAssertFalse(app.buttons["key.sign"].exists, "A Belote Team never scores below 0")

        // A Round splits its 162 points between the two Teams.
        press("9", "1", "next", "7", "1")

        XCTAssertEqual(total(0), "91")
        XCTAssertEqual(total(1), "71")
        XCTAssertTrue(app.images["leader.0"].exists, "Highest Total leads in Belote")

        hideKeypad()
        XCTAssertEqual(dealer(inRound: 1), "Ada", "Seat 1 deals first")

        app.buttons["newRoundButton"].tap()
        hideKeypad()
        XCTAssertEqual(dealer(inRound: 2), "Linus", "The deal passes to seat 2 — a Player on the other Team")
    }

    /// New Round lives in the grid, not the toolbar: the + row under the last
    /// Round starts the next one whatever is scored, zeroing whoever wasn't,
    /// and goes away with the Match.
    private func startRoundsFromThePlusRow() {
        startMatch("Skyjo", players: ["Ada", "Grace"])
        XCTAssertTrue(app.buttons["endMatchButton"].exists)
        XCTAssertFalse(app.navigationBars.buttons["New Round"].exists, "End Match is the toolbar's only action")

        // Ada scores 5; Grace hasn't played when the + row is tapped.
        press("5")
        hideKeypad()
        tap("newRoundButton")

        XCTAssertTrue(app.buttons["key.next"].waitForExistence(timeout: 5), "Round 2 opens on Ada")
        XCTAssertTrue(app.buttons["score.2.0"].isHittable, "The grid scrolls to the new Round")
        XCTAssertEqual(app.buttons["score.2.0"].value as? String, "Not scored")
        // On a small phone the keypad leaves the grid room for the Round being
        // typed only: put it away to read Round 1.
        hideKeypad()
        XCTAssertEqual(app.buttons["score.1.0"].value as? String, "5")
        XCTAssertEqual(app.buttons["score.1.1"].value as? String, "0", "Grace's unscored Round 1 becomes 0")

        // Round 2 goes untouched: + leaves it a row of zeros and opens Round 3.
        tap("newRoundButton")

        let third = app.buttons["score.3.0"]
        XCTAssertTrue(third.waitForExistence(timeout: 5))
        XCTAssertTrue(third.isHittable, "The grid scrolls to the new Round")
        XCTAssertTrue(app.buttons["newRoundButton"].isHittable, "The + row shows under it")
        XCTAssertFalse(app.staticTexts["partialTotalsNotice"].exists)
        attachScreenshot(named: "Round 3 started from the + row, \(orientationName)")

        press("next")
        XCTAssertEqual(app.buttons["key.next"].label, "Next")
        press("0")
        XCTAssertEqual(app.buttons["key.next"].label, "New Round")
        hideKeypad()
        XCTAssertEqual(app.buttons["score.2.0"].value as? String, "0")
        XCTAssertEqual(app.buttons["score.2.1"].value as? String, "0")
        XCTAssertTrue(app.buttons["newRoundButton"].isHittable)
        attachScreenshot(named: "New Round + row, \(orientationName)")

        app.buttons["endMatchButton"].tap()
        confirmEndMatch()
        XCTAssertTrue(app.buttons["newRoundButton"].waitForNonExistence(timeout: 5), "An ended Match has no + row")
        attachScreenshot(named: "Ended Match without the + row, \(orientationName)")
    }

    private func scoreCoincheRounds() {
        setUpMatch("Coinche", players: ["Ada", "Grace", "Linus", "Marie"])
        dismissNameField()
        tapStart()
        XCTAssertEqual(app.staticTexts["teamName.0"].label, "Ada & Linus")
        XCTAssertEqual(app.staticTexts["teamName.1"].label, "Grace & Marie")

        XCTAssertTrue(app.buttons["key.next"].waitForExistence(timeout: 5), "The keypad opens straight away")
        XCTAssertTrue(app.staticTexts["Ada & Linus · Round 1"].exists, "The keypad is on the first Team")

        // Grace & Marie made an 80 contract.
        tap("score.1.1")
        XCTAssertEqual(app.buttons["quickScore.0"].label, "80", "The contracts are the Quick scores")
        tap("quickScore.0")
        XCTAssertEqual(total(1), "80")
        XCTAssertEqual(app.buttons["score.1.0"].value as? String, "Not scored")
        attachScreenshot(named: "Coinche Round 1 scored for one Team, \(orientationName)")

        XCTAssertEqual(app.buttons["key.next"].label, "Next")
        press("next")
        XCTAssertTrue(app.buttons["score.1.0"].isSelected)
        XCTAssertEqual(app.buttons["score.1.0"].value as? String, "Not scored")
        XCTAssertEqual(app.buttons["key.next"].label, "Next")
        press("0")
        XCTAssertEqual(app.buttons["key.next"].label, "New Round")
        press("next")
        XCTAssertTrue(app.staticTexts["Ada & Linus · Round 2"].exists, "The keypad is on the first Team")
        hideKeypad()
        XCTAssertEqual(app.buttons["score.1.0"].value as? String, "0", "The other Team gets an explicit 0")
        XCTAssertFalse(app.staticTexts["partialTotalsNotice"].exists, "Round 1 is fully scored")

        // Ada & Linus take Round 2 with 130.
        tap("score.2.0")
        press("1", "3", "0")
        XCTAssertEqual(total(0), "130")
        XCTAssertTrue(app.images["leader.0"].exists)

        // The keypad Override still reaches the other Team: 20 for belote in defence.
        press("next", "2", "0")
        XCTAssertEqual(total(1), "100")
        XCTAssertEqual(total(0), "130")
    }

    /// The Add Player field stays open for the next name; an empty submit puts
    /// it and the keyboard away, so the rest of the form is in reach.
    private func dismissNameField() {
        let field = app.textFields["newPlayerName"]
        guard field.exists else { return }
        field.typeText("\n")
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
    }

    private func seat(team: Int, slot: Int) -> XCUIElement {
        let menu = app.buttons["teamSeat.\(team).\(slot)"]
        XCTAssertTrue(menu.waitForExistence(timeout: 5), "No seat \(slot) on Team \(team + 1)")
        return menu
    }

    /// Scrolls a Form down until the element can be tapped. A Form only builds
    /// the rows on screen, so the element may not exist until it is scrolled
    /// to. A held drag rather than a swipe, which on a landscape sheet can pull
    /// the sheet away instead.
    @discardableResult
    private func bringIntoReach(_ element: XCUIElement) -> XCUIElement {
        for _ in 0..<4 where !(element.exists && element.isHittable) {
            dragContentUp()
        }
        XCTAssertTrue(element.isHittable, "\(element.identifier) never came into reach")
        return element
    }

    private var orientationName: String {
        XCUIDevice.shared.orientation.isLandscape ? "landscape" : "portrait"
    }

    private func hideKeypad() {
        let hide = app.buttons["hideKeypadButton"]
        XCTAssertTrue(hide.waitForExistence(timeout: 5))
        hide.tap()
        XCTAssertTrue(app.buttons["key.next"].waitForNonExistence(timeout: 5))
    }

    private func dealer(inRound number: Int) -> String? {
        let badge = app.buttons["dealer.\(number)"]
        XCTAssertTrue(badge.waitForExistence(timeout: 5), "No Dealer badge on Round \(number)")
        return badge.value as? String
    }

    /// Three +1 for Ada, a −1 then a 12 typed on Grace's Total, and no Round or
    /// Dealer anywhere.
    private func scorePointsWithPlusMinusAndTheKeypad() {
        XCTAssertFalse(app.buttons["key.next"].exists, "A Tally opens with the keypad away")
        XCTAssertFalse(app.buttons["newRoundButton"].exists)
        XCTAssertFalse(app.buttons["score.1.0"].exists, "A Tally has no Rounds")
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] 'Round' OR label CONTAINS[c] 'Dealer'")).firstMatch.exists)
        XCTAssertEqual(total(0), "0")

        tap("plus.0", "plus.0", "plus.0", "minus.1")
        XCTAssertEqual(total(0), "3")
        XCTAssertEqual(total(1), "-1")
        XCTAssertTrue(app.images["leader.0"].exists, "Highest Total leads in Points")

        XCTAssertFalse(app.buttons["keypad.1"].exists, "The Total opens the keypad: no # button")
        let graceTotal = app.buttons["total.1"]
        XCTAssertEqual(graceTotal.label, "Enter a Score for Grace")
        XCTAssertEqual(graceTotal.value as? String, "-1")
        graceTotal.tap()
        XCTAssertEqual(app.staticTexts["keypadTitle"].label, "Add to Grace")
        press("1", "2")
        XCTAssertEqual(total(1), "11", "The keypad lands its Score as typed")
        XCTAssertEqual(app.staticTexts["keypadTitle"].label, "Add to Grace", "Still adding once the first key records the Score")
        attachScreenshot(named: "Tally adding a Score, \(orientationName)")
        press("next")
        XCTAssertTrue(app.buttons["key.next"].waitForNonExistence(timeout: 5), "Done slides the keypad away")

        let history = app.buttons["history.4"]
        XCTAssertFalse(history.exists, "The history sits behind a disclosure")
        let disclosure = element("history")
        scrollToReveal(disclosure)
        disclosure.tap()
        scrollToReveal(history)
        XCTAssertTrue(history.waitForExistence(timeout: 5))
        XCTAssertEqual(history.value as? String, "+12")
        XCTAssertEqual(app.buttons["history.3"].value as? String, "-1")

        history.tap()
        XCTAssertEqual(app.staticTexts["keypadTitle"].label, "Grace", "A recorded Score is titled with its Team alone")
        attachScreenshot(named: "Tally correcting a Score, \(orientationName)")
        hideKeypad()
    }

    /// Scrolls the board down until the element is on screen: on a short
    /// landscape phone the history starts below the Teams, and its rows are
    /// only built once they scroll into view.
    private func scrollToReveal(_ element: XCUIElement) {
        for _ in 0..<5 where !(element.exists && element.isHittable) {
            app.scrollViews.firstMatch.swipeUp()
        }
    }

    private func tap(_ identifiers: String...) {
        for identifier in identifiers {
            let button = app.buttons[identifier]
            XCTAssertTrue(button.waitForExistence(timeout: 5), "No button \(identifier)")
            button.tap()
        }
    }

    /// Tarot's Quick scores in order, one nudged by ±1, and the keypad taking
    /// over from another.
    private func scoreTarotWithQuickScores() {
        startMatch("Tarot", players: ["Ada", "Grace", "Linus"])

        let quickScores = (0..<4).map { app.buttons["quickScore.\($0)"] }
        XCTAssertEqual(quickScores.map(\.label), ["25", "50", "100", "150"])
        XCTAssertFalse(app.buttons["quickScore.4"].exists)
        assertTarotQuickScoresAreVisible()

        // Ada: a Quick score, nudged up.
        quickScores[1].tap()
        press("plusOne", "plusOne")
        XCTAssertEqual(app.staticTexts["keypadDisplay"].label, "52")
        press("next")
        // Grace: a Quick score typed over — the keypad ignores Quick scores.
        quickScores[0].tap()
        press("3", "7", "next")
        assertTarotQuickScoresAreVisible()
        // Linus: nothing yet, then −1.
        press("minusOne")

        XCTAssertEqual(app.buttons["score.1.0"].value as? String, "52")
        XCTAssertEqual(total(0), "52")
        XCTAssertEqual(total(1), "37")
        XCTAssertEqual(total(2), "-1")
    }

    private func launch(in orientation: UIDeviceOrientation = .portrait) {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = orientation
        // Matches and Players are saved to disk, so each test gets a folder of
        // its own and starts with neither. Relaunching keeps the same folder.
        app.launchEnvironment["DATA_FOLDER"] = "UITests-\(UUID().uuidString)"
        app.launch()
    }

    private func startMatch(_ game: String, players: [String]) {
        setUpMatch(game, players: players)
        tapStart()
    }

    /// Opens the Game's setup with exactly these Players picked, in this order.
    private func setUpMatch(_ game: String, players: [String]) {
        openSetup(game)
        pickPlayers(players)
    }

    /// Picks exactly these Players, in this order, on the setup already open.
    private func pickPlayers(_ players: [String]) {
        // Unpick whoever the last Match left picked but isn't playing this one.
        // Identifiers are read up front: the query shrinks with every unpick.
        let picked = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH 'player.' AND selected == true"))
            .allElementsBoundByIndex.map(\.identifier)
        for identifier in picked where !players.map({ "player.\($0)" }).contains(identifier) {
            app.buttons[identifier].tap()
        }

        for name in players {
            let row = app.buttons["player.\(name)"]
            if row.exists {
                if !row.isSelected { row.tap() }
                continue
            }
            let field = app.textFields["newPlayerName"]
            if !field.exists {
                app.buttons["addPlayerButton"].tap()
            }
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.tap()
            field.typeText("\(name)\n")
            XCTAssertTrue(row.waitForExistence(timeout: 5), "\(name) should join the roster")
        }
    }

    private func tapStart() {
        app.buttons["startMatchButton"].tap()
        XCTAssertTrue(element("total.0").waitForExistence(timeout: 5))
    }

    private func openSetup(_ game: String) {
        let newMatch = app.buttons["newMatchButton"]
        XCTAssertTrue(newMatch.waitForExistence(timeout: 10))
        newMatch.tap()

        // The list only builds rows on screen: a short landscape phone has to
        // scroll to reach the last Games.
        let gameRow = app.buttons["game.\(game)"]
        XCTAssertTrue(app.buttons["game.Tarot"].waitForExistence(timeout: 5))
        for _ in 0..<3 where !gameRow.isHittable {
            app.collectionViews.firstMatch.swipeUp()
        }
        XCTAssertTrue(gameRow.waitForExistence(timeout: 5), "No Game \(game)")
        gameRow.tap()
    }

    private func backToList() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
        // Wait out the pop, so the next tap lands on the list rather than mid-transition.
        XCTAssertTrue(app.navigationBars["Matches"].waitForExistence(timeout: 5))
    }

    private func press(_ keys: String...) {
        for key in keys {
            let button = app.buttons["key.\(key)"]
            XCTAssertTrue(button.waitForExistence(timeout: 5), "No key \(key)")
            button.tap()
        }
    }

    private func confirmEndMatch() {
        let confirm = app.alerts.buttons["End Match"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
    }

    /// An element by identifier, whatever type its combined children expose it as.
    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    /// A Tally's Total is a button, whose value is the number, while its
    /// Match is in play; everywhere else it is text.
    private func total(_ teamIndex: Int) -> String {
        let tallyTotal = app.buttons["total.\(teamIndex)"]
        return tallyTotal.exists ? tallyTotal.value as? String ?? "" : app.staticTexts["total.\(teamIndex)"].label
    }

    /// Kept in the result bundle CI uploads, so a layout can be checked by eye.
    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

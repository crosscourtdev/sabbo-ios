import XCTest

final class StudyFlowTests: XCTestCase {
  func testWriteReviewAndLocalCompletion() {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launch()
    XCTAssertTrue(app.buttons["start-question"].waitForExistence(timeout: 10))
    app.buttons["start-question"].tap()
    let editor = app.textViews["answer-editor"]
    XCTAssertTrue(editor.waitForExistence(timeout: 5))
    editor.tap()
    editor.typeText("En undersøkelse må vurderes ut fra utvalg og metode.")
    app.buttons["submit-answer"].tap()
    XCTAssertTrue(app.buttons["Ditt svar"].waitForExistence(timeout: 5))
    app.swipeUp()
    app.buttons["Dette forsto jeg"].tap()
    XCTAssertTrue(
      app.staticTexts["Dagens seier!"].waitForExistence(timeout: 5))
  }
  func testGuidanceDoesNotCompleteDayAndBlankCannotSubmit() {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launch()
    app.buttons["start-question"].tap()
    XCTAssertFalse(app.buttons["submit-answer"].isEnabled)
    app.buttons["Jeg vet ikke ennå"].tap()
    XCTAssertTrue(app.buttons["Et mulig svar"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["submit-answer"].isEnabled)
  }
}


final class ResultFlowTests: XCTestCase {
  #if !targetEnvironment(macCatalyst)
  func testMicrophoneCheckOpensWithoutStartingAnExam() {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launchEnvironment["SABBO_SPEECH_CHECK_FIXTURE"] = "1"
    app.launch()
    app.tabBars.buttons["Øving"].tap()
    let test = app.buttons["Test mikrofon"]
    XCTAssertTrue(test.waitForExistence(timeout: 8))
    test.tap()
    XCTAssertTrue(app.buttons["Ta opp en setning"].waitForExistence(timeout: 5))
    let image = XCTAttachment(screenshot: app.screenshot())
    image.name = "Speech check"; image.lifetime = .keepAlways; add(image)
    app.buttons["Lukk"].tap()
    XCTAssertTrue(app.buttons["Start øving"].waitForExistence(timeout: 5))
  }

  func testOralMicrophoneStaysVisibleBesideLongExamMaterial() {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launchEnvironment["SABBO_ORAL_LAYOUT_FIXTURE"] = "1"
    app.launch()
    app.tabBars.buttons["Øving"].tap()
    let mic = app.buttons["Ta opp svar"]
    XCTAssertTrue(mic.waitForExistence(timeout: 6))
    XCTAssertTrue(mic.isHittable)
    let originalY = mic.frame.midY
    app.scrollViews.firstMatch.swipeUp()
    XCTAssertTrue(mic.isHittable)
    XCTAssertEqual(mic.frame.midY, originalY, accuracy: 4)
    XCTAssertFalse(app.buttons["Kopier til talemodus"].exists)
    XCTAssertFalse(app.buttons["Dette vurderes"].exists)
    let image = XCTAttachment(screenshot: app.screenshot())
    image.name = "Oral exam with pinned microphone"; image.lifetime = .keepAlways; add(image)
  }
  #endif

  func testWritingReportIsOwnerOnlyAndDisclosureIsInSettings() {
    let app = presentation("owner-review", large: true)
    #if targetEnvironment(macCatalyst)
    app.staticTexts["Sammen"].firstMatch.tap()
    #else
    app.tabBars.buttons["Sammen"].tap()
    #endif
    let day = app.buttons["timeline-day-presentation-day"]
    XCTAssertTrue(day.waitForExistence(timeout: 5)); day.tap()
    app.segmentedControls["result-person"].buttons.element(boundBy: 1).tap()
    let link = app.buttons["writing-activity-link-presentation-peer"]
    reveal(link, app: app)
    XCTAssertTrue(link.waitForExistence(timeout: 5)); link.tap()
    let summary = app.staticTexts["writing-summary"]
    reveal(summary, app: app)
    XCTAssertTrue(summary.waitForExistence(timeout: 5))
    XCTAssertTrue(summary.label.contains("1 avbrudd"))
    evidence(app, "Owner writing activity report with large text")
    app.terminate()

    app.launchEnvironment["SABBO_PRESENTATION_FIXTURE"] = "reading"
    app.launch()
    XCTAssertFalse(app.descendants(matching: .any)["writing-privacy"].exists)
    #if targetEnvironment(macCatalyst)
    app.staticTexts["Sammen"].firstMatch.tap()
    #else
    app.tabBars.buttons["Sammen"].tap()
    #endif
    XCTAssertTrue(day.waitForExistence(timeout: 5)); day.tap()
    XCTAssertFalse(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'writing-activity-link-'")).firstMatch.exists)
    #if targetEnvironment(macCatalyst)
    app.staticTexts["Innstillinger"].firstMatch.tap()
    #else
    app.tabBars.buttons["Innstillinger"].tap()
    #endif
    let privacy = app.buttons["writing-privacy-link"]
    for _ in 0..<8 where !privacy.isHittable {
      #if targetEnvironment(macCatalyst)
      app.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.7)).scroll(byDeltaX: 0, deltaY: -400)
      #else
      app.swipeUp()
      #endif
    }
    XCTAssertTrue(privacy.waitForExistence(timeout: 5)); privacy.tap()
    XCTAssertTrue(app.descendants(matching: .any)["writing-privacy"].waitForExistence(timeout: 5))
    evidence(app, "Settings-only writing activity disclosure")
  }
  func testCompletelyMissedSessionCanBeOpenedWrittenAndQueued() {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launchEnvironment["SABBO_MISSED_FIXTURE"] = "1"
    app.launch()
    #if targetEnvironment(macCatalyst)
    app.staticTexts["Sammen"].firstMatch.tap()
    #else
    app.tabBars.buttons["Sammen"].tap()
    #endif
    let section = app.descendants(matching: .any)["missed-sessions"].firstMatch
    XCTAssertTrue(section.waitForExistence(timeout: 5))
    section.tap()
    let day = app.descendants(matching: .any)["missed-day-missed-2026-10-12"].firstMatch
    XCTAssertTrue(day.waitForExistence(timeout: 5))
    let list = XCTAttachment(screenshot: app.screenshot())
    list.name = "Missed sessions including never opened"; list.lifetime = .keepAlways; add(list)
    day.tap()
    let editor = app.textViews["answer-editor"]
    XCTAssertTrue(editor.waitForExistence(timeout: 5))
    XCTAssertEqual(editor.value as? String, "")
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label == %@", "Du får karakter og tilbakemelding. En gyldig karakter gir like mange stjerner (1–6), én gang per økt. Sene svar gir ikke streak eller bonusrunde.")).firstMatch.exists)
    let opened = XCTAttachment(screenshot: app.screenshot())
    opened.name = "Missed session before writing"; opened.lifetime = .keepAlways; add(opened)
    editor.tap(); editor.typeText("Jeg sjekker avsenderen.")
    XCTAssertEqual(editor.value as? String, "Jeg sjekker avsenderen.")
    app.buttons["next-question"].tap()
    editor.tap(); editor.typeText("Jeg sammenligner metodene.")
    app.buttons["next-question"].tap()
    XCTAssertTrue(app.buttons["submit-session"].waitForExistence(timeout: 5))
    app.buttons["submit-session"].tap()
    XCTAssertTrue(app.staticTexts["Åpne appen på nett for å levere."].waitForExistence(timeout: 5))
    app.buttons["result-done"].tap()
    XCTAssertFalse(day.exists)
    // A missed assignment with a draft on another device restores that text.
    let draftedDay = app.descendants(matching: .any)["missed-day-missed-2026-10-11"].firstMatch
    if !draftedDay.exists { section.tap() }
    draftedDay.tap()
    XCTAssertTrue(editor.waitForExistence(timeout: 5))
    // Resume at the unanswered second part, while retaining the first answer.
    XCTAssertTrue(app.staticTexts["Hva vil du sammenligne?"].exists)
    XCTAssertEqual(editor.value as? String, "")
    app.buttons["Tilbake"].tap()
    XCTAssertEqual(editor.value as? String, "Utkast fra en annen enhet.")
    app.buttons["Lukk"].tap()
    #if targetEnvironment(macCatalyst)
    app.staticTexts["I dag"].firstMatch.tap()
    #else
    app.tabBars.buttons["I dag"].tap()
    #endif
    app.buttons["start-question"].tap()
    XCTAssertTrue(app.buttons["submit-answer"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["next-question"].exists)
  }
  private func open(_ state: String) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launchEnvironment["SABBO_RESULT_FIXTURE"] = state
    app.launch()
    app.buttons["start-question"].tap()
    XCTAssertTrue(app.buttons["result-done"].waitForExistence(timeout: 5))
    return app
  }
  func testResultDetailsAreOptionalAndDoneDoesNotOpenRewards() {
    let app = open("graded")
    XCTAssertTrue(app.staticTexts["Veiledende karakter 5 av 6"].exists)
    XCTAssertFalse(app.buttons["Svar og eksempelsvar"].exists)
    app.buttons["result-done"].tap()
    XCTAssertTrue(app.buttons["start-question"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["close-streak-reward"].exists)
  }
  func testPendingAndOfflineCanBothBeClosed() {
    for state in ["waiting", "offline"] {
      let app = open(state)
      XCTAssertFalse(app.staticTexts["Veiledende karakter 5 av 6"].exists)
      XCTAssertTrue(app.staticTexts[state == "waiting" ? "Mottatt · Vurderer …" : "Åpne appen på nett for å levere."].exists)
      app.buttons["result-done"].tap()
      XCTAssertTrue(app.buttons["start-question"].waitForExistence(timeout: 5))
      app.terminate()
    }
  }
}


extension ResultFlowTests {
  func testLateResultEarnsStarsWithoutStreakCredit() {
    let app = open("late")
    XCTAssertTrue(app.staticTexts["Levert for sent"].exists)
    XCTAssertTrue(app.staticTexts["Veiledende karakter 5 av 6"].exists)
    XCTAssertTrue(app.staticTexts["+5 stjerner"].exists)
    XCTAssertFalse(app.staticTexts["+1 dag i streaken"].exists)
    app.terminate()
  }
  func testLateResultKeepsGradeAndExplainsMissingRewards() {
    let app = open("late-no-stars")
    XCTAssertTrue(app.staticTexts["Levert for sent"].exists)
    XCTAssertTrue(app.staticTexts["Veiledende karakter 5 av 6"].exists)
    XCTAssertFalse(app.staticTexts["+5 stjerner"].exists)
    XCTAssertFalse(app.staticTexts["+1 dag i streaken"].exists)
  }
  func testApprovedExceptionDoesNotClaimRewardsAreMissing() {
    let app = open("exception")
    XCTAssertTrue(app.staticTexts["Levert for sent · Belønning godkjent"].exists)
    XCTAssertTrue(app.staticTexts["Veiledende karakter 5 av 6"].exists)
    XCTAssertFalse(app.staticTexts["Levert for sent"].exists)
  }
  func testGradeRevealKeepsTheFinalGradeAccessibleAndLands() {
    let app = open("graded")
    XCTAssertTrue(app.staticTexts["Veiledende karakter 5 av 6"].exists)
    let counting = XCTAttachment(screenshot: app.screenshot())
    counting.name = "Grade reveal counting"; counting.lifetime = .keepAlways; add(counting)
    XCTAssertTrue(app.staticTexts["Sterkt levert!"].waitForExistence(timeout: 6))
    let landed = XCTAttachment(screenshot: app.screenshot())
    landed.name = "Grade reveal landed"; landed.lifetime = .keepAlways; add(landed)
    app.buttons["result-done"].tap()
    XCTAssertTrue(app.buttons["start-question"].waitForExistence(timeout: 5))
  }
}


final class BonusFlowTests: XCTestCase {
  private func open(_ state: String) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launchEnvironment["SABBO_BONUS_FIXTURE"] = state
    app.launch()
    XCTAssertTrue(app.buttons["start-question"].waitForExistence(timeout: 8))
    let home = XCTAttachment(screenshot: app.screenshot())
    home.name = "Home bonus " + state; home.lifetime = .keepAlways; add(home)
    return app
  }
  func testLateDeliveryExplainsMissingBonus() {
    let app = open("too_late")
    XCTAssertTrue(app.staticTexts["Ingen bonusrunde i dag"].exists)
    XCTAssertFalse(app.buttons["start-bonus"].exists)
  }
  func testHomeCountersAndAchievements() {
    let app = open("waiting")
    XCTAssertTrue(app.buttons["home-counter-stars"].exists)
    XCTAssertTrue(app.buttons["home-counter-fire"].exists)
    let home = XCTAttachment(screenshot: app.screenshot())
    home.name = "Compact quest home"; home.lifetime = .keepAlways; add(home)
    app.buttons["home-counter-stars"].tap()
    XCTAssertTrue(app.navigationBars["Stjerner og achievements"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.segmentedControls["achievement-person"].exists)
    XCTAssertTrue(app.staticTexts["Studious"].exists)
    XCTAssertTrue(app.staticTexts["Drip check"].exists)
    let rewards = XCTAttachment(screenshot: app.screenshot())
    rewards.name = "Star rewards and achievements"; rewards.lifetime = .keepAlways; add(rewards)
    app.buttons["stars-reward-150"].tap()
    XCTAssertTrue(app.staticTexts["reward-unlock-day"].waitForExistence(timeout: 5))
    let gift = XCTAttachment(screenshot: app.screenshot())
    gift.name = "Locked star gift"; gift.lifetime = .keepAlways; add(gift)
    app.buttons["close-streak-reward"].tap()
    XCTAssertTrue(app.navigationBars["Stjerner og achievements"].waitForExistence(timeout: 5))
    app.buttons["Ferdig"].tap()
    let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"),
      object: app.navigationBars["Stjerner og achievements"])
    XCTAssertEqual(XCTWaiter.wait(for: [dismissed], timeout: 5), .completed)
    app.buttons["home-counter-fire"].tap()
    XCTAssertTrue(app.navigationBars["Streak"].waitForExistence(timeout: 5))
    let streak = XCTAttachment(screenshot: app.screenshot())
    streak.name = "Streak treasure chests"; streak.lifetime = .keepAlways; add(streak)
  }
  func testEarnedGiftOpensBeforeRevealingItsMessage() {
    let app = open("waiting")
    app.buttons["home-counter-stars"].tap()
    XCTAssertTrue(app.navigationBars["Stjerner og achievements"].waitForExistence(timeout: 5))
    app.buttons["stars-reward-50"].tap()
    XCTAssertTrue(app.staticTexts["reward-message"].waitForExistence(timeout: 6))
    XCTAssertFalse(app.staticTexts["reward-unlock-day"].exists)
    let chest = XCTAttachment(screenshot: app.screenshot())
    chest.name = "Opened star gift"; chest.lifetime = .keepAlways; add(chest)
    app.buttons["close-streak-reward"].tap()
    XCTAssertTrue(app.navigationBars["Stjerner og achievements"].waitForExistence(timeout: 5))
  }
  func testCountdownAndWardrobe() {
    let app = open("waiting")
    XCTAssertTrue(app.staticTexts["Klar om 3 t 0 min"].exists)
    XCTAssertFalse(app.buttons["start-bonus"].exists)
    app.buttons["avatar-picker"].tap()
    XCTAssertTrue(app.navigationBars["Mitt tilbehør"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["tomorrow-outfit"].exists)
    let wardrobe = XCTAttachment(screenshot: app.screenshot())
    wardrobe.name = "Tomorrow outfit wardrobe"; wardrobe.lifetime = .keepAlways; add(wardrobe)
    XCTAssertTrue(app.buttons["Blå caps"].isEnabled)
    XCTAssertFalse(app.buttons["Låst tilbehør"].isEnabled)
  }
  func testReadyBonusHidesCachedDailyAnswersAndFeedback() {
    let app = open("ready")
    app.buttons["start-question"].tap()
    XCTAssertTrue(app.staticTexts["Veiledende karakter 5 av 6"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.otherElements["bonus-answers-hidden"].exists || app.staticTexts["Svarene vises etter bonusrunden"].exists)
    XCTAssertFalse(app.staticTexts["Du vurderer kilden med relevante fagbegreper."].exists)
  }
}

extension ResultFlowTests {
  func testTimelineGroupsDailyAndBonusWithoutHistoryTab() {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launchEnvironment["SABBO_TIMELINE_FIXTURE"] = "1"
    app.launch()
    XCTAssertTrue(app.buttons["start-question"].waitForExistence(timeout: 10))
    #if targetEnvironment(macCatalyst)
    app.staticTexts["Sammen"].firstMatch.tap()
    #else
    app.tabBars.buttons["Sammen"].tap()
    XCTAssertFalse(app.tabBars.buttons["Historikk"].exists)
    #endif
    let day = app.buttons["timeline-day-fixture-result"]
    XCTAssertTrue(day.waitForExistence(timeout: 5))
    XCTAssertEqual(app.buttons.matching(identifier: "timeline-day-fixture-result").count, 1)
    let timeline = XCTAttachment(screenshot: app.screenshot())
    timeline.name = "Shared timeline"; timeline.lifetime = .keepAlways; add(timeline)
    day.tap()
    XCTAssertTrue(app.staticTexts["Veiledende karakter 5 av 6"].waitForExistence(timeout: 5))
    let bonusButton = app.segmentedControls["result-stage"].buttons["Bonusrunde"]
    XCTAssertFalse(app.staticTexts["Veiledende karakter 5 av 6"].frame.intersects(bonusButton.frame),
      "Decorative grade confetti must not cover the result selector's accessibility area")
    bonusButton.tap()
    XCTAssertTrue(app.staticTexts["Veiledende karakter 6 av 6"].waitForExistence(timeout: 5))
    let bonus = XCTAttachment(screenshot: app.screenshot())
    bonus.name = "Bonus result"; bonus.lifetime = .keepAlways; add(bonus)
    XCTAssertFalse(app.staticTexts["Veiledende karakter 3 av 6"].exists)
    XCTAssertFalse(app.buttons["Forbedre svaret"].exists)
    XCTAssertFalse(app.buttons["Øv en gang til"].exists)
    app.segmentedControls["result-stage"].buttons["Dagens økt"].tap()
    XCTAssertTrue(app.staticTexts["Veiledende karakter 5 av 6"].exists)
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = "Unified session results"; attachment.lifetime = .keepAlways; add(attachment)
  }
}


extension ResultFlowTests {
  func testSubmitLeadsToQuestionChoiceAndKeepsAutomaticallyMergedAnswer() {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launchEnvironment["SABBO_DRAFT_FIXTURE"] = "1"
    app.launch()
    XCTAssertTrue(app.buttons["start-question"].waitForExistence(timeout: 10))
    app.buttons["start-question"].tap()
    app.buttons["next-question"].tap()
    app.buttons["next-question"].tap()
    let submit = app.buttons["submit-session"]
    XCTAssertTrue(submit.waitForExistence(timeout: 5))
    XCTAssertTrue(submit.isEnabled)
    submit.tap()
    let choice = app.buttons["draft-choice-q1-remote"]
    XCTAssertTrue(choice.waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["draft-choice-q2-remote"].exists)
    XCTAssertFalse(app.buttons["confirm-draft-choices"].isEnabled)
    let before = XCTAttachment(screenshot: app.screenshot())
    before.name = "Choose the answer to submit"; before.lifetime = .keepAlways; add(before)
    choice.tap()
    app.buttons["confirm-draft-choices"].tap()
    XCTAssertTrue(submit.waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["Jeg undersøker avsenderen og metoden."].exists)
    XCTAssertTrue(app.staticTexts["Jeg sammenligner flere uavhengige kilder."].exists)
    XCTAssertTrue(submit.isEnabled)
    let after = XCTAttachment(screenshot: app.screenshot())
    after.name = "Review both resolved answers"; after.lifetime = .keepAlways; add(after)
    submit.tap()
    XCTAssertTrue(app.buttons["result-done"].waitForExistence(timeout: 5))
  }
}

extension ResultFlowTests {
  func testUpdateNoticeCanBeDismissedWithoutBlockingStudy() {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launchEnvironment["SABBO_UPDATE_FIXTURE"] = "1"
    app.launch()
    XCTAssertTrue(app.staticTexts["Oppdatering tilgjengelig"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.links["open-testflight"].exists || app.buttons["open-testflight"].exists)
    let shot = XCTAttachment(screenshot: app.screenshot())
    shot.name = "Update notice on home"; shot.lifetime = .keepAlways; add(shot)
    app.buttons["dismiss-update"].tap()
    XCTAssertFalse(app.staticTexts["Oppdatering tilgjengelig"].exists)
    XCTAssertTrue(app.buttons["start-question"].exists)
    app.buttons["start-question"].tap()
    XCTAssertFalse(app.buttons["dismiss-update"].exists)
  }
}


extension ResultFlowTests {
  private func presentation(_ mode: String, large: Bool = false) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launchEnvironment["SABBO_PRESENTATION_FIXTURE"] = mode
    if large { app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
    app.launch()
    XCTAssertTrue(app.buttons["start-question"].waitForExistence(timeout: 10))
    return app
  }
  private func reveal(_ element: XCUIElement, app: XCUIApplication) {
    for _ in 0..<12 {
      #if targetEnvironment(macCatalyst)
      let scroll = activeScroll(app)
      let viewport = scroll.frame
      // Lazy content may not have an accessibility frame until scrolled into view.
      let targetY = element.exists ? element.frame.midY : viewport.maxY + viewport.height
      // A partly clipped control can report hittable behind a fixed footer.
      // Bring it into the middle of the sheet before attempting the tap.
      let margin = viewport.height * 0.2
      if targetY >= viewport.minY + margin && targetY <= viewport.maxY - margin && element.isHittable { return }
      let limit = viewport.height * 0.6
      let distance = max(-limit, min(limit, viewport.midY - targetY))
      scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).scroll(byDeltaX: 0, deltaY: distance)
      #else
      if element.isHittable { return }
      let scroll = activeScroll(app)
      if element.exists && element.frame.midY < scroll.frame.minY {
        scroll.swipeDown(velocity: .slow)
      } else {
        scroll.swipeUp(velocity: .slow)
      }
      #endif
    }
  }
  private func activeScroll(_ app: XCUIApplication) -> XCUIElement {
    #if targetEnvironment(macCatalyst)
    // Catalyst exposes the sheet before its obscured background scroll view.
    app.scrollViews.allElementsBoundByIndex.first(where: { $0.isHittable }) ?? app.scrollViews.firstMatch
    #else
    app.scrollViews.allElementsBoundByIndex.last(where: { $0.isHittable }) ?? app.scrollViews.firstMatch
    #endif
  }
  private func evidence(_ app: XCUIApplication, _ name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
  }
  func testOwnerReadsPeerAnswerBeforeHandingIn() {
    let app = presentation("owner-review")
    #if targetEnvironment(macCatalyst)
    app.staticTexts["Sammen"].firstMatch.tap()
    #else
    app.tabBars.buttons["Sammen"].tap()
    #endif
    let day = app.buttons["timeline-day-presentation-day"]
    XCTAssertTrue(day.waitForExistence(timeout: 5)); day.tap()
    XCTAssertTrue(app.staticTexts["Dagens økt er ikke levert ennå."].waitForExistence(timeout: 5))
    let person = app.segmentedControls["result-person"]
    person.buttons.element(boundBy: 1).tap()
    let answer = app.staticTexts["Jeg starter med å undersøke hvem som står bak kilden."]
    reveal(answer, app: app)
    XCTAssertTrue(answer.exists)
    evidence(app, "Owner reviews submitted peer answer without own hand-in")
    let toggle = app.switches["compare-answers"]
    reveal(toggle, app: app)
    #if targetEnvironment(macCatalyst)
    toggle.tap()
    #else
    // iOS can report the switch hittable while it is under the navigation bar.
    // Return this known top-of-page control to the visible content before tapping.
    for _ in 0..<8 {
      let barBottom = app.navigationBars.firstMatch.frame.maxY
      if toggle.isHittable && toggle.frame.minY > barBottom + 12 { break }
      activeScroll(app).swipeDown(velocity: .slow)
    }
    XCTAssertGreaterThan(toggle.frame.minY, app.navigationBars.firstMatch.frame.maxY + 12)
    toggle.switches.firstMatch.tap()
    #endif
    let missingAnswer = app.staticTexts["Ikke levert ennå."]
    reveal(missingAnswer, app: app)
    XCTAssertTrue(missingAnswer.waitForExistence(timeout: 5))
    reveal(answer, app: app)
    XCTAssertTrue(answer.exists)
    evidence(app, "Owner comparison with only learner submitted")
  }
  func testOwnerCanSwitchToReadOnlyPeerAchievements() {
    let app = presentation("owner-review", large: true)
    app.buttons["home-counter-stars"].tap()
    let person = app.segmentedControls["achievement-person"]
    XCTAssertTrue(person.waitForExistence(timeout: 5))
    person.buttons.element(boundBy: 1).tap()
    XCTAssertTrue(app.staticTexts["42 stjerner"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["Mac debut"].exists)
    XCTAssertTrue(app.staticTexts["Låst opp"].exists)
    evidence(app, "Peer achievement selector with large text")
    reveal(app.staticTexts["2/3"], app: app)
    XCTAssertTrue(app.staticTexts["2/3"].isHittable)
    XCTAssertFalse(app.buttons["stars-reward-50"].exists)
    let collection = app.descendants(matching: .any)["reward-collection"].firstMatch
    XCTAssertTrue(collection.exists)
    XCTAssertFalse(collection.staticTexts["Egen fremdrift"].exists)
    evidence(app, "Read-only peer achievements with large text")
    reveal(person, app: app); person.buttons["Meg"].tap()
    reveal(app.staticTexts["7 stjerner"], app: app)
    XCTAssertTrue(app.staticTexts["7 stjerner"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["stars-reward-50"].exists)
    XCTAssertFalse(app.staticTexts["Mac debut"].exists)
  }
  func testLongAnswersCompareAtTheSameQuestionAndProtectLockedPeers() {
    for mode in ["reading", "locked"] {
      let app = presentation(mode)
      #if targetEnvironment(macCatalyst)
      app.staticTexts["Sammen"].firstMatch.tap()
      #else
      app.tabBars.buttons["Sammen"].tap()
      #endif
      let day = app.buttons["timeline-day-presentation-day"]
      XCTAssertTrue(day.waitForExistence(timeout: 5))
      evidence(app, "Searchable shared timeline " + mode)
      day.tap()
      let toggle = app.switches["compare-answers"]
      XCTAssertTrue(toggle.waitForExistence(timeout: 5))
      // Wait for the result reveal to land before switching presentation modes.
      XCTAssertTrue(app.staticTexts["Sterkt levert!"].waitForExistence(timeout: 6))
      reveal(toggle, app: app)
      #if targetEnvironment(macCatalyst)
      toggle.tap()
      #else
      // SwiftUI exposes both a labelled row and its actual UIKit switch.
      let control = toggle.switches.firstMatch
      XCTAssertTrue(control.exists)
      control.tap()
      #endif
      XCTAssertEqual(toggle.value as? String, "1")
      let next = app.buttons["Neste oppgave"]
      reveal(next, app: app); next.tap()
      XCTAssertTrue(app.staticTexts["Oppgave 2"].exists)
      evidence(app, "Question comparison " + mode)
      if mode == "locked" {
        XCTAssertFalse(app.staticTexts["Jeg sammenligner utvalgene."].exists)
      } else {
        reveal(app.staticTexts["Jeg sammenligner utvalgene."], app: app)
        XCTAssertTrue(app.staticTexts["Jeg sammenligner utvalgene."].exists)
        evidence(app, "Both answers and criteria")
      }
      app.terminate()
    }
  }
  func testSwitchingPeopleRetainsQuestionAndBonusStage() {
    let app = presentation("reading")
    app.buttons["start-question"].tap()
    let next = app.buttons["Neste oppgave"]
    reveal(next, app: app); next.tap()
    XCTAssertTrue(app.staticTexts["Oppgave 2"].exists)
    let person = app.segmentedControls["result-person"]
    for _ in 0..<8 {
      if person.buttons.element(boundBy: 1).isHittable { break }
      activeScroll(app).swipeDown()
    }
    person.buttons.element(boundBy: 1).tap()
    XCTAssertTrue(app.staticTexts["Oppgave 2"].exists)
    app.segmentedControls["result-stage"].buttons["Bonusrunde"].tap()
    XCTAssertTrue(app.staticTexts["Ingen bonusbesvarelse fra denne personen ennå."].waitForExistence(timeout: 5))
    evidence(app, "Peer bonus empty state")
    person.buttons["Meg"].tap()
    XCTAssertTrue(app.segmentedControls["result-stage"].buttons["Bonusrunde"].isSelected)
    XCTAssertTrue(app.staticTexts["Oppgave 2"].exists)
    evidence(app, "Person switch retains question and bonus round")
  }
  func testWritingResumesQuestionAndKeepsKeyboardNavigationAvailable() {
    let app = presentation("writing")
    app.buttons["start-question"].tap()
    XCTAssertTrue(app.staticTexts["Oppgave 2 av 2"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["next-question"].isEnabled)
    let editor = app.textViews["answer-editor"]
    reveal(editor, app: app); editor.tap()
    // Let each edit reach SwiftUI and the local draft before continuing. A
    // stale first-character render used to put subsequent input behind it.
    editor.typeText("J")
    XCTAssertEqual(editor.value as? String, "J")
    editor.typeText("eg sammenligner to forklaringer.")
    XCTAssertEqual(editor.value as? String, "Jeg sammenligner to forklaringer.")
    editor.typeText(XCUIKeyboardKey.delete.rawValue)
    editor.typeText(".\nBegge må undersøkes.")
    let answer = "Jeg sammenligner to forklaringer.\nBegge må undersøkes."
    XCTAssertEqual(editor.value as? String, answer)
    XCTAssertFalse(app.buttons["Ferdig med å skrive"].exists)
    XCTAssertTrue(app.buttons["next-question"].isHittable)
    evidence(app, "Writing with keyboard navigation")
    #if !targetEnvironment(macCatalyst)
    XCTAssertTrue(app.keyboards.firstMatch.exists)
    // Interactive dismissal follows the finger only after it crosses into
    // the keyboard. XCUI's default swipe stops just above that boundary.
    let origin = app.coordinate(withNormalizedOffset: .zero)
    let keyboardTop = app.keyboards.firstMatch.frame.minY
    let dragStart = origin.withOffset(CGVector(dx: 12, dy: keyboardTop - 140))
    let dragEnd = origin.withOffset(CGVector(dx: 12, dy: app.frame.maxY - 12))
    dragStart.press(forDuration: 0.05, thenDragTo: dragEnd)
    XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
    evidence(app, "Keyboard dismissed by scrolling")
    reveal(editor, app: app); editor.tap()
    XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
    #endif
    app.buttons["Lukk"].tap()
    app.buttons["start-question"].tap()
    XCTAssertTrue(app.staticTexts["Oppgave 2 av 2"].waitForExistence(timeout: 5))
    reveal(editor, app: app)
    XCTAssertEqual(editor.value as? String, answer)
    app.buttons["next-question"].tap()
    reveal(app.buttons["submit-session"], app: app)
    XCTAssertTrue(app.buttons["submit-session"].isEnabled)
    evidence(app, "Long answer final review")
  }
  func testLargeTextShowsUntruncatedNextStepAndCriterionLabels() {
    let app = presentation("reading", large: true)
    app.buttons["start-question"].tap()
    let advice = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Beskriv hvilke opplysninger")).firstMatch
    reveal(advice, app: app)
    XCTAssertTrue(advice.label.contains("mulige forklaringer."))
    evidence(app, "Large text full next step")
    let criterion = app.staticTexts["Sammenligne kildenes metode og avsender"]
    reveal(criterion, app: app)
    XCTAssertTrue(criterion.exists)
    XCTAssertTrue(app.staticTexts["Godt oppfylt"].exists)
    evidence(app, "Large text named criterion")
  }
}

extension BonusFlowTests {
  func testRewardsAppearOnceInOverlayAndStayOutOfDailyCard() {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launchEnvironment["SABBO_BONUS_FIXTURE"] = "won"
    app.launchEnvironment["SABBO_REWARD_OVERLAY_FIXTURE"] = "reset"
    app.launch()
    XCTAssertTrue(app.buttons["reward-overlay-done"].waitForExistence(timeout: 8))
    XCTAssertTrue(app.staticTexts["reward-overlay-stars"].exists)
    XCTAssertTrue(app.staticTexts["Studious"].exists)
    let overlay = XCTAttachment(screenshot: app.screenshot())
    overlay.name = "One-time grouped reward overlay"; overlay.lifetime = .keepAlways; add(overlay)
    app.buttons["reward-overlay-done"].tap()
    XCTAssertTrue(app.buttons["start-question"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.staticTexts["+5 stjerner"].exists)
    XCTAssertFalse(app.staticTexts["Nytt tilbehør!"].exists)
    XCTAssertFalse(app.staticTexts["Tilbehør vunnet!"].exists)
    let home = XCTAttachment(screenshot: app.screenshot())
    home.name = "Daily card after reward dismissal"; home.lifetime = .keepAlways; add(home)
    app.terminate()
    app.launchEnvironment["SABBO_REWARD_OVERLAY_FIXTURE"] = "relaunch"
    app.launch()
    XCTAssertTrue(app.buttons["start-question"].waitForExistence(timeout: 8))
    XCTAssertFalse(app.buttons["reward-overlay-done"].waitForExistence(timeout: 2))
    app.buttons["avatar-picker"].tap()
    XCTAssertTrue(app.navigationBars["Mitt tilbehør"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["Blå caps"].isEnabled)
  }
}
extension ResultFlowTests {
  func testCatchupStarsUseOneTimeOverlayWithoutStreakOrBonus() {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launchEnvironment["SABBO_RESULT_FIXTURE"] = "late"
    app.launchEnvironment["SABBO_REWARD_OVERLAY_FIXTURE"] = "reset"
    app.launch()
    XCTAssertTrue(app.buttons["reward-overlay-done"].waitForExistence(timeout: 8))
    XCTAssertTrue(app.staticTexts["reward-overlay-stars"].exists)
    let card = app.descendants(matching: .any)["reward-overlay-card"].firstMatch
    XCTAssertTrue(card.exists)
    let window = app.windows.firstMatch.frame
    // Catalyst exposes the modal's entire accessibility region as the container.
    // Measure the visible card content from its title through its close button.
    let title = app.staticTexts["Godt jobbet!"].firstMatch
    XCTAssertTrue(title.exists)
    let content = title.frame.union(app.buttons["reward-overlay-done"].frame)
    XCTAssertEqual(content.midX, window.midX, accuracy: 30)
    XCTAssertEqual(content.midY, window.midY, accuracy: 45)
    XCTAssertLessThan(content.height, window.height * 0.85)
    let centered = XCTAttachment(screenshot: app.screenshot())
    centered.name = "Centered compact reward card"; centered.lifetime = .keepAlways; add(centered)
    XCTAssertFalse(app.staticTexts["+1 dag på rad"].exists)
    XCTAssertFalse(app.buttons["start-bonus"].exists)
    app.buttons["reward-overlay-done"].tap()
    app.buttons["start-question"].tap()
    XCTAssertTrue(app.buttons["result-done"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["+5 stjerner"].exists)
    app.buttons["result-done"].tap()
    XCTAssertFalse(app.buttons["reward-overlay-done"].waitForExistence(timeout: 2))
  }
}

extension BonusFlowTests {
  func testRewardOverlayWaitsUntilReturningHome() {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launchEnvironment["SABBO_BONUS_FIXTURE"] = "won"
    app.launchEnvironment["SABBO_REWARD_OVERLAY_FIXTURE"] = "reset-deferred"
    app.launch()
    XCTAssertFalse(app.buttons["reward-overlay-done"].waitForExistence(timeout: 2))
    #if targetEnvironment(macCatalyst)
    app.staticTexts["I dag"].firstMatch.tap()
    #else
    app.tabBars.buttons["I dag"].tap()
    #endif
    XCTAssertTrue(app.buttons["reward-overlay-done"].waitForExistence(timeout: 8))
    app.buttons["reward-overlay-done"].tap()
    XCTAssertTrue(app.buttons["start-question"].waitForExistence(timeout: 5))
  }
}

extension ResultFlowTests {
  func testNewsBesideCountersExplainsMorningEventAndCloses() {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launch()
    let news = app.buttons["home-news"]
    XCTAssertTrue(news.waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["home-counter-fire"].exists)
    XCTAssertTrue(app.buttons["home-counter-stars"].exists)
    XCTAssertLessThan(news.frame.maxX, app.buttons["home-counter-fire"].frame.minX)
    XCTAssertEqual(news.value as? String, "1 ulest nyhet")
    let home = XCTAttachment(screenshot: app.screenshot())
    home.name = "News beside home counters"; home.lifetime = .keepAlways; add(home)
    news.tap()
    XCTAssertTrue(app.staticTexts["Dobbel XP-helg: doble stjerner!"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Fredag 13.–søndag 15. november")).firstMatch.exists)
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "før kl. 12, norsk tid")).firstMatch.exists)
    let announcement = XCTAttachment(screenshot: app.screenshot())
    announcement.name = "Morning double stars news"; announcement.lifetime = .keepAlways; add(announcement)
    app.buttons["news-done"].tap()
    XCTAssertTrue(news.waitForExistence(timeout: 5))
    XCTAssertEqual(news.value as? String, "Ingen uleste nyheter")
    XCTAssertTrue(app.buttons["start-question"].exists)
    news.tap()
    app.buttons["news-done"].tap()
    XCTAssertEqual(news.value as? String, "Ingen uleste nyheter")
  }
  func testUnreadNewsStaysLeftOfStreakWithLargeText() {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
    app.launch()
    let news = app.buttons["home-news"], fire = app.buttons["home-counter-fire"]
    XCTAssertTrue(news.waitForExistence(timeout: 5))
    XCTAssertTrue(news.isHittable && fire.isHittable)
    XCTAssertLessThan(news.frame.maxX, fire.frame.minX)
    XCTAssertEqual(news.value as? String, "1 ulest nyhet")
    let image = XCTAttachment(screenshot: app.screenshot())
    image.name = "Unread news left of streak with large text"; image.lifetime = .keepAlways; add(image)
    news.tap()
    let done = app.buttons["news-done"]
    XCTAssertTrue(done.waitForExistence(timeout: 5) && done.isHittable)
    done.tap()
    XCTAssertEqual(news.value as? String, "Ingen uleste nyheter")
  }
  func testRewardCardKeepsCloseButtonReachableWithLargeText() {
    let app = XCUIApplication()
    app.launchEnvironment["SABBO_UI_TEST"] = "1"
    app.launchEnvironment["SABBO_BONUS_FIXTURE"] = "won"
    app.launchEnvironment["SABBO_REWARD_OVERLAY_FIXTURE"] = "reset"
    app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
    app.launch()
    let done = app.buttons["reward-overlay-done"]
    XCTAssertTrue(done.waitForExistence(timeout: 8))
    XCTAssertTrue(done.isHittable)
    let image = XCTAttachment(screenshot: app.screenshot())
    image.name = "Reward card with large text"; image.lifetime = .keepAlways; add(image)
    done.tap()
    XCTAssertTrue(app.buttons["start-question"].waitForExistence(timeout: 5))
  }
}

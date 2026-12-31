import XCTest
final class Edge: XCTestCase {
 func testTiming() {
  let app=XCUIApplication()
  app.launchArguments=["-controlMode","Flick"]
  app.launch()
  XCTAssertTrue(app.staticTexts["COPPER DOME"].waitForExistence(timeout:6))
  app.buttons["Timing"].tap()
  let lock=app.buttons["Lock direction"]
  XCTAssertTrue(lock.waitForExistence(timeout:4))
  let kick=app.buttons["Set distance and kick"]
  XCTAssertFalse(kick.exists)
  lock.tap()
  XCTAssertTrue(kick.waitForExistence(timeout:4))
  let snap = XCTAttachment(screenshot:app.screenshot())
  snap.name="Timing";snap.lifetime = .keepAlways;add(snap)
  kick.tap()
  let button=app.buttons.matching(NSPredicate(format:"label IN %@", ["Retry kick","Next kick"])).firstMatch
  XCTAssertTrue(button.waitForExistence(timeout:7))
  let after = XCTAttachment(screenshot:app.screenshot())
  after.name="Result";after.lifetime = .keepAlways;add(after)
  button.tap()
  XCTAssertTrue(lock.waitForExistence(timeout:3))
  app.buttons["Flick"].tap()
  XCTAssertTrue(app.staticTexts["Flick up to kick"].waitForExistence(timeout:3))
  XCTAssertFalse(kick.exists)
 }
 func testUpright() {
  let app=XCUIApplication()
  app.launchArguments=["-controlMode","Flick","-shoes","rookie"]
  app.launch()
  let start=app.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.77))
  let w=app.frame.width-28
  start.press(forDuration:0.15,thenDragTo:start.withOffset(CGVector(dx:-w*0.135,dy:-w*0.30)))
  XCTAssertTrue(app.staticTexts["OFF THE POST"].waitForExistence(timeout:10))
  XCTAssertTrue(app.buttons["Retry kick"].exists)
  XCTAssertFalse(app.staticTexts["IT’S GOOD!"].exists)
  let snap = XCTAttachment(screenshot:app.screenshot())
  snap.name="Post"; snap.lifetime = .keepAlways; add(snap)
 }
 func testButton() {
  let app=XCUIApplication()
  app.launchArguments=["-controlMode","Flick"]
  app.launch()
  let start=app.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.77))
  start.press(forDuration:0.15,thenDragTo:start.withOffset(CGVector(dx:-(app.frame.width-28)*0.07625,dy:-(app.frame.width-28)*0.2055)))
  XCTAssertTrue(app.staticTexts["COIN HIT!"].waitForExistence(timeout:10))
  let button=app.buttons["Next kick"]
  XCTAssertTrue(button.waitForExistence(timeout:10))
  button.coordinate(withNormalizedOffset:CGVector(dx:0.055,dy:0.5)).tap()
  XCTAssertTrue(app.staticTexts["2/10"].waitForExistence(timeout:5))
  func capture(_ name:String) {
    let snap = XCTAttachment(screenshot:app.screenshot())
    snap.name=name
    snap.lifetime = .keepAlways
    add(snap)
  }
  capture("Kick2")
  let right=app.coordinate(withNormalizedOffset:CGVector(dx:0.68,dy:0.77))
  right.press(forDuration:0.15,thenDragTo:right.withOffset(CGVector(dx:0,dy:-(app.frame.width-28)*0.1873)))
  XCTAssertTrue(app.staticTexts["COIN HIT!"].waitForExistence(timeout:10))
  button.tap()
  XCTAssertTrue(app.staticTexts["3/10"].waitForExistence(timeout:5))
  capture("Kick3")
 }
}

extension Edge {
 // Run against a staging service only.
 func testBoard() throws {
  try XCTSkipUnless(ProcessInfo.processInfo.environment["BOARD_STAGING"] == "1")
  let app=XCUIApplication()
  app.launchArguments=["-controlMode","Flick","-shoes","rookie"]
  app.launch()
  for i in 1...3 {
   let start=app.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.77))
   let w=app.frame.width-28
   start.press(forDuration:0.15,thenDragTo:start.withOffset(CGVector(dx:-w*0.135,dy:-w*0.30)))
   let next=app.buttons[i==3 ? "See leaderboard":"Retry kick"]
   XCTAssertTrue(next.waitForExistence(timeout:8))
   next.tap()
  }
  let input=app.textFields.firstMatch
  XCTAssertTrue(input.waitForExistence(timeout:5))
  input.tap()
  input.typeText("a1b")
  let post=app.buttons["Post score"]
  XCTAssertFalse(post.isEnabled)
  input.typeText("c")
  post.tap()
  XCTAssertTrue(app.staticTexts["You made the top 10!"].waitForExistence(timeout:12))
  let snap=XCTAttachment(screenshot:app.screenshot())
  snap.name="Board"; snap.lifetime = .keepAlways; add(snap)
  app.buttons["Play again"].tap()
  XCTAssertTrue(app.staticTexts["0/5"].waitForExistence(timeout:5))
 }
}

extension Edge {
 func testBrowse() {
  let app=XCUIApplication()
  app.launchArguments=["-controlMode","Flick","-shoes","rookie"]
  app.launch()
  let board=app.buttons["Leaderboard"]
  XCTAssertTrue(board.waitForExistence(timeout:6))
  let snap=XCTAttachment(screenshot:app.screenshot())
  snap.name="Main"; snap.lifetime = .keepAlways; add(snap)
  let start=app.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.77))
  start.press(forDuration:0.15,thenDragTo:start.withOffset(CGVector(dx:-(app.frame.width-28)*0.07625,dy:-(app.frame.width-28)*0.2055)))
  XCTAssertTrue(app.buttons["Next kick"].waitForExistence(timeout:8))
  app.buttons["Next kick"].tap()
  XCTAssertTrue(app.staticTexts["3/25"].waitForExistence(timeout:5))
  board.tap()
  XCTAssertTrue(app.staticTexts["TOP 10"].waitForExistence(timeout:5))
  XCTAssertFalse(app.buttons["Post score"].exists)
  XCTAssertFalse(app.textFields.firstMatch.exists)
  XCTAssertTrue(app.progressIndicators.firstMatch.waitForNonExistence(timeout:12))
  let shot=XCTAttachment(screenshot:app.screenshot())
  shot.name="Browse"; shot.lifetime = .keepAlways; add(shot)
  app.buttons["Back to game"].tap()
  XCTAssertTrue(app.staticTexts["3/25"].waitForExistence(timeout:5))
  XCTAssertTrue(app.staticTexts["2/10"].exists)
 }
}

import Testing

@testable import ErwinCore

/// A swipe of 0.25 trackpad heights opens the overview the whole way; the whole way takes 300 ms.
@Suite("OverviewSwipe")
struct OverviewSwipeTests {
  private let distance = 0.25
  private let whole = Duration.milliseconds(300)

  private func swipe(opening: Bool, travel: Double) -> OverviewSwipe {
    var swipe = OverviewSwipe(isOpening: opening)
    swipe.move(travel: travel, distance: distance)
    return swipe
  }

  @Test(arguments: [(true, 0.1, 0.4), (true, 0.25, 1.0), (false, -0.05, 0.8), (false, -0.25, 0.0)])
  func itFollowsTheFingers(_ opening: Bool, _ travel: Double, _ progress: Double) {
    #expect(abs(swipe(opening: opening, travel: travel).progress - progress) < 1e-9)
  }

  @Test func pastEitherEndItGivesALittle() {
    let past = swipe(opening: true, travel: 0.5).progress
    #expect(past > 1 && past < 1.5)
    let before = swipe(opening: true, travel: -0.1).progress
    #expect(before < 0 && before > -0.4)
  }

  @Test(arguments: [
    // Past halfway it opens, short of it it falls back.
    (true, 0.15, 0.0, true), (true, 0.1, 0.0, false),
    // A flick up opens it from anywhere; one down while opening falls back.
    (true, 0.03, 0.5, true), (true, 0.2, -0.5, false),
    // Closing: past halfway down it closes, a flick down closes it, short of it stays shown.
    (false, -0.15, 0.0, false), (false, -0.03, -0.5, false), (false, -0.1, 0.0, true),
  ])
  func onReleaseItSettlesShownOrHidden(
    _ opening: Bool, _ travel: Double, _ velocity: Double, _ isShown: Bool
  ) {
    let ending = swipe(opening: opening, travel: travel)
      .end(velocity: velocity, distance: distance, wholeDuration: whole)
    #expect(ending.isShown == isShown)
    #expect(ending.motion.end == (isShown ? 1 : 0))
  }

  @Test func itSettlesFromWhereTheFingersLeftIt() {
    let ending = swipe(opening: true, travel: 0.2)
      .end(velocity: 0, distance: distance, wholeDuration: whole)
    #expect(abs(ending.motion.start - 0.8) < 1e-9)
    #expect(ending.motion.duration < .milliseconds(61))
  }

  @Test func fallingBackSettlesVisibly() {
    let ending = swipe(opening: true, travel: 0.01)
      .end(velocity: 0, distance: distance, wholeDuration: whole)
    #expect(!ending.isShown)
    #expect(ending.motion.duration == whole * SwipeSession.returnShare)
  }
}

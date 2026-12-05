import Testing

@testable import ErwinCore

@Suite("OverviewMotion")
struct OverviewMotionTests {
  private let whole = Duration.milliseconds(300)

  @Test func theWholeWayTakesTheWholeDuration() {
    let opening = OverviewMotion(from: 0, to: 1, wholeDuration: whole)
    #expect(opening.duration == whole)
    #expect(opening.progress(after: .zero) == 0)
    #expect(opening.progress(after: whole) == 1)
    #expect(opening.isFinished(after: whole))
    #expect(!opening.isFinished(after: .milliseconds(299)))
  }

  @Test func partOfTheWayTakesItsShare() {
    let closing = OverviewMotion(from: 0.5, to: 0, wholeDuration: whole)
    #expect(closing.duration == .milliseconds(150))
    #expect(closing.progress(after: .zero) == 0.5)
    #expect(closing.progress(after: .milliseconds(150)) == 0)
  }

  @Test func itStartsFastAndSlowsToAStop() {
    let opening = OverviewMotion(from: 0, to: 1, wholeDuration: whole)
    let firstTenth = opening.progress(after: .milliseconds(30))
    let lastTenth = 1 - opening.progress(after: .milliseconds(270))
    #expect(firstTenth > 0.1)
    #expect(lastTenth < 0.1)
  }

  @Test func goingNowhereEndsAtOnce() {
    let still = OverviewMotion(from: 1, to: 1, wholeDuration: whole)
    #expect(still.isFinished(after: .zero))
    #expect(still.progress(after: .zero) == 1)
  }

  @Test func startingElsewhereItTakesTheSameTime() {
    let settle = OverviewMotion(from: 0.8, to: 1, wholeDuration: whole).starting(at: 0.6)
    #expect(settle.start == 0.6)
    #expect(settle.end == 1)
    #expect(abs(settle.duration / .milliseconds(60) - 1) < 1e-9)
  }

  @Test func pastTheEndItStaysThere() {
    #expect(OverviewMotion(from: 1, to: 0, wholeDuration: whole).progress(after: .seconds(1)) == 0)
  }

  @Test func aShortMoveTakesAtLeastTheMinimum() {
    let back = OverviewMotion(
      from: 0.1, to: 0, wholeDuration: whole, minimumDuration: .milliseconds(180))
    #expect(back.duration == .milliseconds(180))
    let still = OverviewMotion(from: 0, to: 0, wholeDuration: whole, minimumDuration: .seconds(1))
    #expect(still.duration == .zero, "going nowhere still ends at once")
  }
}

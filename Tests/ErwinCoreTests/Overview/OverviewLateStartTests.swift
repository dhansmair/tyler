import Testing

@testable import ErwinCore

@Suite("OverviewLateStart")
struct OverviewLateStartTests {
  @Test(arguments: [(0.2, 0.0), (0.6, 0.5), (1.0, 1.0), (0.1, 0.0)])
  func theRestOfTheWayOpensItTheWholeWay(_ progress: Double, _ drawn: Double) {
    #expect(abs(OverviewLateStart(at: 0.2).drawn(at: progress) - drawn) < 1e-9)
  }

  @Test func pastTheEndItStillGives() {
    #expect(OverviewLateStart(at: 0.2).drawn(at: 1.1) > 1)
  }

  @Test func startingAtTheStartChangesNothing() {
    #expect(OverviewLateStart(at: 0).drawn(at: 0.3) == 0.3)
  }

  @Test func startingPastTheEndShowsItOnlyThere() {
    let late = OverviewLateStart(at: 1.05)
    #expect(late.drawn(at: 0.9) == 0)
    #expect(late.drawn(at: 1.05) == 1.05)
  }
}

import Testing

@testable import ErwinCore

/// Four workspaces, the second current; 0.3 trackpad widths move the highlight one card.
@Suite("OverviewRowSwipe")
struct OverviewRowSwipeTests {
  private let distance = 0.3

  private func swipe(offset: Double) -> OverviewRowSwipe {
    var swipe = OverviewRowSwipe(display: DisplayKey("laptop"), current: 1, count: 4)
    swipe.move(offset: offset, distance: distance)
    return swipe
  }

  @Test(arguments: [(-0.15, 1.5), (0.15, 0.5), (-0.6, 3.0), (0.0, 1.0)])
  func theHighlightFollowsTheFingers(_ offset: Double, _ position: Double) {
    #expect(abs(swipe(offset: offset).position - position) < 1e-9)
  }

  @Test func pastEitherEndItGivesALittle() {
    let past = swipe(offset: -1.2).position
    #expect(past > 3 && past < 4)
    let before = swipe(offset: 0.6).position
    #expect(before < 0 && before > -1)
  }

  @Test(arguments: [
    // The nearest card; a flick goes on to the next one its way, one card further at most.
    (-0.2, 0.0, 2), (-0.05, 0.0, 1), (-0.05, -1.0, 2), (0.05, 1.0, 0), (-0.6, 0.0, 3),
    (-1.2, -2.0, 3),
  ])
  func onReleaseItSettlesOnACard(_ offset: Double, _ velocity: Double, _ card: Int) {
    #expect(swipe(offset: offset).end(velocity: velocity, distance: distance) == card)
  }
}

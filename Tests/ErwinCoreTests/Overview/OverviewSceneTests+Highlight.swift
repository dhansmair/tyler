import CoreGraphics
import Testing

@testable import ErwinCore

/// Three cards 100 wide, 50 apart, the second current.
@Suite("OverviewScene: the highlight")
struct OverviewSceneHighlightTests {
  private let display = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1000, height: 600),
    visibleFrame: CGRect(x: 0, y: 25, width: 1000, height: 575))

  private func row(count: Int = 3) -> OverviewScene.Row {
    let cards = (0..<count).map { index in
      OverviewScene.Card(
        number: index + 1, isCurrent: index == 1,
        frame: CGRect(x: 100 + 150 * index, y: 200, width: 100, height: 60), windows: [])
    }
    return OverviewScene.Row(display: display, cards: cards)
  }

  @Test func withoutAPositionItIsAroundTheCurrentCard() {
    #expect(row().highlightFrame(at: nil) == CGRect(x: 250, y: 200, width: 100, height: 60))
  }

  @Test(arguments: [(0.0, 100.0), (2.0, 400.0), (1.5, 325.0), (0.25, 137.5)])
  func aPositionIsACardOrBetweenTwo(_ position: Double, _ left: Double) {
    #expect(
      row().highlightFrame(at: position) == CGRect(x: left, y: 200, width: 100, height: 60))
  }

  /// A swipe gives a little past either end.
  @Test(arguments: [(-0.2, 70.0), (2.2, 430.0)])
  func pastTheEndsItGoesOnTheSameWay(_ position: Double, _ left: Double) {
    let frame = row().highlightFrame(at: position)
    #expect(abs((frame?.minX ?? 0) - left) < 0.001)
  }

  @Test func aRowOfOneCardHasItsCard() {
    #expect(row(count: 1).highlightFrame(at: 0.4)?.minX == 100)
  }

  @Test func aRowOfNoCardsHasNone() {
    #expect(row(count: 0).highlightFrame(at: nil) == nil)
  }
}

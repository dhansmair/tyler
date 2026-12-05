import CoreGraphics

/// A sideways swipe in the overview: the current workspace's highlight follows the fingers along
/// a display's row of cards, and on release settles on one, which becomes the current workspace
/// (see `Snap`). Fingers moving left move it towards the next workspace, as they bring the next
/// one in outside the overview; `distance` of their travel moves it one card.
package struct OverviewRowSwipe: Equatable, Sendable {
  package let display: DisplayKey
  /// The card that was current when the swipe began.
  package let start: Int
  package let count: Int
  /// Where the highlight is along the row, in cards: 0 is the first, 1.5 halfway between the
  /// second and the third; it gives a little past either end.
  package private(set) var position: Double

  package init(display: DisplayKey, current: Int, count: Int) {
    self.display = display
    start = current
    self.count = count
    position = Double(current)
  }

  /// The fingers have gone `offset` trackpad widths to the right (negative is left) since the
  /// swipe began.
  package mutating func move(offset: Double, distance: Double) {
    guard distance > 0, count > 0 else { return }
    position = Snap.resisted(Double(start) - offset / distance, within: [0, Double(count - 1)])
  }

  /// The card it settles on, the fingers lifting at `velocity` trackpad widths a second.
  package func end(velocity: Double, distance: Double) -> Int {
    guard distance > 0, count > 0 else { return start }
    let cards = (0..<count).map { CGFloat($0) }
    let target = Snap.target(
      offset: position, velocity: -velocity / distance, points: cards,
      flickVelocity: SwipeSession.flickVelocity)
    return Int(target.rounded()).clamped(to: 0...(count - 1))
  }
}

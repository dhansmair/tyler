/// A swipe up that opens the overview, or one down that closes it, from the fingers' travel to
/// the overview's progress (0 the display as it is, 1 the overview shown): it follows the
/// fingers, gives a little past either end, and on release settles shown or hidden like the
/// sideways swipe (see `Snap`). It decides; the caller draws.
package struct OverviewSwipe: Equatable, Sendable {
  /// How a swipe ends once the fingers lift.
  package struct Ending: Equatable, Sendable {
    package let isShown: Bool
    /// From where the fingers left it to shown or hidden.
    package let motion: OverviewMotion
  }

  /// The release speed, in progress per second, from which a swipe goes on the way it was going
  /// even if it is less than halfway: the sideways swipe's, a whole overview a second.
  package static let flickVelocity = SwipeSession.flickVelocity

  package let isOpening: Bool
  package private(set) var progress: Double

  package init(isOpening: Bool) {
    self.isOpening = isOpening
    progress = isOpening ? 0 : 1
  }

  /// The fingers have gone `travel` up (negative is down) since the swipe began, and `distance`
  /// opens it the whole way; both in trackpad heights.
  package mutating func move(travel: Double, distance: Double) {
    guard distance > 0 else { return }
    let start: Double = isOpening ? 0 : 1
    progress = Snap.resisted(start + travel / distance, within: [0, 1])
  }

  /// The fingers lifted moving at `velocity` trackpad heights a second. Going back to where it
  /// began takes at least the sideways swipe's share of the whole way, so it settles visibly.
  package func end(velocity: Double, distance: Double, wholeDuration: Duration) -> Ending {
    let speed = distance > 0 ? velocity / distance : 0
    let target = Snap.target(
      offset: progress, velocity: speed, points: [0, 1], flickVelocity: Self.flickVelocity)
    let isShown = target >= 1
    let isReturn = isShown != isOpening
    return Ending(
      isShown: isShown,
      motion: OverviewMotion(
        from: progress, to: target, wholeDuration: wholeDuration,
        minimumDuration: isReturn ? wholeDuration * SwipeSession.returnShare : .zero))
  }
}

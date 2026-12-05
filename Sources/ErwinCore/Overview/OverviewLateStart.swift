/// A swipe up whose overview shows only part of the way in, once the current workspaces'
/// pictures are in (`devdocs/delays-and-heuristics.md`): where the fingers are then, `start`, is
/// its first frame, the display as it is, and the rest of their way to 1 opens it the whole way.
/// Catching up with the fingers instead would show as a jump.
package struct OverviewLateStart: Equatable, Sendable {
  package let start: Double

  package init(at start: Double) {
    self.start = start
  }

  /// What is drawn when the fingers are at `progress`.
  package func drawn(at progress: Double) -> Double {
    guard start > 0 else { return progress }
    guard start < 1 else { return progress >= 1 ? progress : 0 }
    return max(0, (progress - start) / (1 - start))
  }
}

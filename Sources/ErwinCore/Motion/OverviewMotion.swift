/// The overview's progress moving over time from one value to another, between the display as it
/// is (0) and the overview shown (1): opening, closing, or settling after a swipe. A move of the
/// whole way takes `wholeDuration`, a shorter one its share of it (but at least
/// `minimumDuration`), so a close that starts half open takes half as long. It starts fast and
/// slows to a stop.
package struct OverviewMotion: Equatable, Sendable {
  package let start: Double
  package let end: Double
  package let duration: Duration

  package init(
    from start: Double, to end: Double, wholeDuration: Duration, minimumDuration: Duration = .zero
  ) {
    self.start = start
    self.end = end
    duration = start == end ? .zero : max(wholeDuration * abs(end - start), minimumDuration)
  }

  /// The same move, in the same time, from `progress` instead: from where the drawing is, when it
  /// lags behind what decided the move.
  package func starting(at progress: Double) -> OverviewMotion {
    OverviewMotion(start: progress, end: end, duration: duration)
  }

  private init(start: Double, end: Double, duration: Duration) {
    self.start = start
    self.end = end
    self.duration = duration
  }

  package func progress(after elapsed: Duration) -> Double {
    guard duration > .zero else { return end }
    return start + (end - start) * Easing.easeOut(elapsed / duration)
  }

  package func isFinished(after elapsed: Duration) -> Bool {
    elapsed >= duration
  }
}

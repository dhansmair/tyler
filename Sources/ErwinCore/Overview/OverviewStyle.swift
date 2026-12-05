/// How the overview lays out and draws its cards, as the domain takes it from `[overview]` and
/// `animations.overview` (the config converts, as it does for `LayoutGaps`).
package struct OverviewStyle: Equatable, Sendable {
  /// The share of its size each window keeps in a card, shrunk around its own centre.
  package var shrink: Double
  /// How far each window moves away from its card's centre: 1 leaves it where it is.
  package var spread: Double
  /// The blur on the wallpaper behind the cards, in points; 0 leaves it sharp.
  package var blur: Double
  /// How long opening and closing take.
  package var duration: Duration
  /// The space beside the row of cards, in points.
  package var margin: Double
  /// The space between two cards, in points.
  package var spacing: Double
  /// The largest share of the display's height a card may take.
  package var heightShare: Double

  package init(
    shrink: Double = 0.85, spread: Double = 1.1, blur: Double = 2,
    duration: Duration = .milliseconds(300), margin: Double = 56, spacing: Double = 36,
    heightShare: Double = 0.62
  ) {
    self.shrink = shrink
    self.spread = spread
    self.blur = blur
    self.duration = duration
    self.margin = margin
    self.spacing = spacing
    self.heightShare = heightShare
  }
}

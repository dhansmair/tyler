/// What a swipe did: sideways or up or down, it begins, moves and ends. Travel and velocities are
/// in trackpad widths sideways and trackpad heights up or down: an offset of 0.25 means the fingers
/// moved a quarter of the trackpad to the right since the swipe began (negative is to the left),
/// a travel of 0.25 a quarter of it up (negative is down). Knows nothing about what the swipe
/// does; that is up to whoever listens.
package enum SwipeUpdate: Equatable, Sendable {
  case began
  case moved(offset: Double)
  /// The fingers lifted (or more joined). `velocity` is in trackpad widths per second over the
  /// last moments of the swipe.
  case ended(velocity: Double)
  /// Up or down, the way the fingers first went.
  case verticalBegan(VerticalSwipe)
  case verticalMoved(travel: Double)
  /// The fingers lifted (or more joined), or turned sideways (with no velocity).
  case verticalEnded(velocity: Double)
}

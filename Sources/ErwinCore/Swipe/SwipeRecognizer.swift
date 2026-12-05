import CoreGraphics
import Foundation

/// Turns touch frames into a swipe with a given number of fingers. A sideways swipe starts once the
/// fingers have travelled `lockDistance` mostly sideways, a swipe up or down once they have
/// travelled it clearly up or down (`verticalShare` of the way, or mostly once they have gone
/// `decisiveDistance`), and the travel counts from there, so the content doesn't jump when it
/// starts to move. Until then the contact is undecided. A swipe up or down that turns sideways
/// ends where it is, with no velocity. Any change in the number of
/// fingers ends a swipe, and fingers land and lift one at a time, so a 3-finger swipe is framed by
/// 1- and 2-finger frames that don't count.
///
/// Travel is smoothed with a `OneEuroFilter`: one trackpad width moves the content several
/// display widths, so the sensor's jitter would otherwise make slowly moving windows twitch. The
/// release velocity comes from the raw positions.
package struct SwipeRecognizer: Equatable, Sendable {
  private enum State: Equatable, Sendable {
    case idle
    /// The right number of fingers are down, but they haven't moved far enough to decide.
    case pending(start: CGPoint)
    case sideways(Tracking)
    /// Up or down; `contact` is where the fingers landed, to tell when it turns sideways.
    case vertical(Tracking, contact: CGPoint)
    /// Ended while the fingers stay down: nothing more until their number changes.
    case done
  }

  /// A swipe being followed along one axis, from where it started.
  private struct Tracking: Equatable, Sendable {
    let start: CGPoint
    /// Recent (time, travel) pairs for the velocity.
    var samples: [Sample]
    var smoothing: OneEuroFilter

    init(start: CGPoint, time: TimeInterval) {
      self.start = start
      samples = [Sample(time: time, travel: 0)]
      smoothing = SwipeRecognizer.smoothing
      _ = smoothing.filter(0, at: time)
    }

    /// Takes the travel at `time` and returns it smoothed.
    mutating func follow(_ travel: Double, at time: TimeInterval, window: TimeInterval) -> Double {
      samples.append(Sample(time: time, travel: travel))
      samples.removeAll { $0.time < time - window }
      return smoothing.filter(travel, at: time)
    }

    var velocity: Double {
      guard let first = samples.first, let last = samples.last, last.time > first.time else {
        return 0
      }
      return (last.travel - first.travel) / (last.time - first.time)
    }
  }

  private struct Sample: Equatable, Sendable {
    let time: TimeInterval
    let travel: Double
  }

  package let fingers: Int
  /// How far, in trackpad widths, the fingers must move before the swipe's axis is decided.
  let lockDistance: Double
  /// How much more up or down than sideways the fingers must have moved for a swipe up or down,
  /// so a sideways swipe that starts with a little drift stays sideways.
  let verticalShare: Double
  /// How far, in trackpad sizes, the fingers must have moved for the way they went most to decide,
  /// so a steep swipe up that isn't `verticalShare` up still starts.
  let decisiveDistance: Double
  /// How far back, in seconds, the release velocity looks.
  let velocityWindow: TimeInterval
  private var state = State.idle

  /// Hard smoothing while the fingers move slowly (a 2 Hz cutoff), rising to about 30 Hz at the
  /// speed of a quick swipe (1.5 trackpad widths per second).
  package static let smoothing = OneEuroFilter(minimumCutoff: 2, speedCoefficient: 20)

  package init(
    fingers: Int = 3, lockDistance: Double = 0.015, verticalShare: Double = 2,
    decisiveDistance: Double = 0.045, velocityWindow: TimeInterval = 0.05
  ) {
    self.fingers = fingers
    self.lockDistance = lockDistance
    self.verticalShare = verticalShare
    self.decisiveDistance = decisiveDistance
    self.velocityWindow = velocityWindow
  }

  /// Whether a sideways swipe is in progress.
  var isSwiping: Bool {
    if case .sideways = state { return true }
    return false
  }

  /// Takes the next frame and returns what the swipe did in it: nothing, or a swipe beginning,
  /// moving or ending, sideways or up or down.
  package mutating func feed(_ frame: TouchFrame) -> [SwipeUpdate] {
    guard frame.positions.count == fingers, let mean = Self.mean(of: frame.positions) else {
      return end()
    }
    switch state {
    case .idle:
      state = .pending(start: mean)
      return []
    case .done:
      return []
    case .pending(let start):
      return decide(from: start, at: mean, time: frame.time)
    case .sideways(var tracking):
      let travel = tracking.follow(
        Double(mean.x - tracking.start.x), at: frame.time, window: velocityWindow)
      state = .sideways(tracking)
      return [.moved(offset: travel)]
    case .vertical(var tracking, let contact):
      // Turned sideways: it ends where it is.
      guard abs(mean.y - contact.y) >= abs(mean.x - contact.x) else {
        state = .done
        return [.verticalEnded(velocity: 0)]
      }
      // Positions grow upwards (`NSTouch.normalizedPosition`).
      let travel = tracking.follow(
        Double(mean.y - tracking.start.y), at: frame.time, window: velocityWindow)
      state = .vertical(tracking, contact: contact)
      return [.verticalMoved(travel: travel)]
    }
  }

  /// Whether the fingers, down at `start`, have moved far enough sideways or up or down to say
  /// which.
  private mutating func decide(from start: CGPoint, at mean: CGPoint, time: TimeInterval)
    -> [SwipeUpdate]
  {
    let across = abs(mean.x - start.x)
    let along = mean.y - start.y
    if across >= lockDistance, across > abs(along) {
      state = .sideways(Tracking(start: mean, time: time))
      return [.began]
    }
    let share = max(across, abs(along)) >= decisiveDistance ? 1 : verticalShare
    if abs(along) >= lockDistance, abs(along) >= across * share {
      state = .vertical(Tracking(start: mean, time: time), contact: start)
      return [.verticalBegan(along > 0 ? .upward : .downward)]
    }
    return []
  }

  /// The fingers changed: a swipe in progress ends, anything else starts over.
  private mutating func end() -> [SwipeUpdate] {
    defer { state = .idle }
    switch state {
    case .sideways(let tracking): return [.ended(velocity: tracking.velocity)]
    case .vertical(let tracking, _): return [.verticalEnded(velocity: tracking.velocity)]
    case .idle, .pending, .done: return []
    }
  }

  private static func mean(of positions: [CGPoint]) -> CGPoint? {
    guard !positions.isEmpty else { return nil }
    let count = CGFloat(positions.count)
    return CGPoint(
      x: positions.map(\.x).reduce(0, +) / count, y: positions.map(\.y).reduce(0, +) / count)
  }
}

import CoreGraphics
import Foundation

/// How one display's row of the overview looks between the display as it is (progress 0) and the
/// overview shown (progress 1): a camera zooming out of one card, its target, which covers the
/// display at 0. The other cards keep their places in the row, so at 0 they wait off screen
/// beside the target, as a parked workspace's windows do, and come in through the display's edges
/// as the camera zooms out. Built once per opening or closing, read every frame.
package struct OverviewZoom: Equatable, Sendable {
  /// Maps a point of the row, in Accessibility coordinates, to where it is drawn: scaled by
  /// `scale` about a fixed point, the one the zoom goes out of.
  package struct Camera: Equatable, Sendable {
    package let scale: CGFloat
    package let offset: CGPoint

    package func apply(_ point: CGPoint) -> CGPoint {
      CGPoint(x: point.x * scale + offset.x, y: point.y * scale + offset.y)
    }

    package func apply(_ rect: CGRect) -> CGRect {
      CGRect(
        origin: apply(rect.origin),
        size: CGSize(width: rect.width * scale, height: rect.height * scale))
    }
  }

  /// The number of the card the camera zooms out of, or nil if the row has no cards.
  package let target: Int?
  /// The target's scale at progress 0, where it covers the display.
  private let fullScale: CGFloat
  /// The one point the zoom leaves in place.
  private let fixedPoint: CGPoint

  /// `target` is the number of the card to zoom out of or into; the row's current card if the
  /// row has no card of that number.
  package init(row: OverviewScene.Row, target: Int?) {
    let card =
      row.cards.first { $0.number == target }
      ?? row.cards.first(where: \.isCurrent) ?? row.cards.first
    self.target = card?.number
    guard let card, card.frame.width > 0, card.frame.width < row.display.frame.width else {
      fullScale = 1
      fixedPoint = .zero
      return
    }
    let display = row.display.frame
    let scale = display.width / card.frame.width
    // The point that `scale` about it takes the card's corner to the display's.
    fullScale = scale
    fixedPoint = CGPoint(
      x: (card.frame.minX * scale - display.minX) / (scale - 1),
      y: (card.frame.minY * scale - display.minY) / (scale - 1))
  }

  /// The camera at `progress`. The scale goes evenly in log scale, so each frame zooms out by the
  /// same factor.
  package func camera(at progress: Double) -> Camera {
    let scale = CGFloat(exp(log(Double(fullScale)) * (1 - Self.clamped(progress))))
    return Camera(
      scale: scale,
      offset: CGPoint(x: fixedPoint.x * (1 - scale), y: fixedPoint.y * (1 - scale)))
  }

  /// Where `window` is in its card at `progress`, before the camera: where it is on the display at
  /// 0, a little apart from the others at 1.
  package func frame(of window: OverviewScene.Window, at progress: Double) -> CGRect {
    window.miniature.interpolated(to: window.loosened, by: CGFloat(Self.clamped(progress)))
  }

  private static func clamped(_ progress: Double) -> Double {
    progress.clamped(to: 0...1)
  }
}

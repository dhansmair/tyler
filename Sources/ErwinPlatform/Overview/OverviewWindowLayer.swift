import AppKit
import ErwinCore

/// One window in the overview: a layer at its miniature in its card, with the window's picture
/// placed so the window covers it. A picture taken with its shadow shows the window as macOS
/// draws it, corners and shadow included; one without gets a soft shadow and rounded corners
/// of its own, so windows read as separate.
@MainActor
final class OverviewWindowLayer {
  /// A window's corners on the display, in points, for a picture without them.
  private static let cornerRadius: CGFloat = 10
  /// How long a picture that comes in late takes to fade in, in seconds.
  private static let lateFade = 0.15

  let window: OverviewScene.Window
  /// At the window's miniature, in its card's coordinates; the zoom transforms it.
  let layer = CALayer()
  private let picture = CALayer()
  /// The card's, from the display to it.
  private let scale: CGFloat

  init(_ window: OverviewScene.Window, in card: CGRect, picture: WindowPicture?) {
    self.window = window
    scale = window.miniature.width / max(window.frame.width, 1)
    layer.frame = window.miniature.offsetBy(dx: -card.minX, dy: -card.minY)
    self.picture.contentsGravity = .resize
    self.picture.minificationFilter = .trilinear
    layer.addSublayer(self.picture)
    place(picture)
    layer.opacity = picture == nil ? 0 : 1
  }

  /// A picture that came in after the overview opened: it fades in.
  func show(_ picture: WindowPicture) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    place(picture)
    CATransaction.commit()
    let fade = CABasicAnimation(keyPath: "opacity")
    fade.fromValue = layer.presentation()?.opacity ?? 0
    fade.toValue = 1
    fade.duration = Self.lateFade
    layer.opacity = 1
    layer.add(fade, forKey: "fade")
  }

  private func place(_ shown: WindowPicture?) {
    picture.contents = shown?.image
    let radius = shown?.hasShadow == true ? 0 : Self.cornerRadius * scale
    picture.cornerRadius = radius
    picture.masksToBounds = radius > 0
    layer.shadowOpacity = radius > 0 ? 0.35 : 0
    layer.shadowColor = NSColor.black.cgColor
    layer.shadowRadius = 5
    layer.shadowOffset = .zero
    layer.shadowPath = CGPath(
      roundedRect: layer.bounds, cornerWidth: radius, cornerHeight: radius, transform: nil)
    guard let shown, shown.hasShadow, shown.window.width > 0 else {
      picture.frame = layer.bounds
      return
    }
    let fit = layer.bounds.width / shown.window.width
    picture.frame = CGRect(
      x: -shown.window.minX * fit, y: -shown.window.minY * fit,
      width: CGFloat(shown.image.width) * fit, height: CGFloat(shown.image.height) * fit)
  }
}

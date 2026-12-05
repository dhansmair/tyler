import AppKit
import ErwinCore
import ErwinRuntime

/// One display's row of the overview, drawn in layers: the wallpaper behind, sharp at first and
/// blurred as it opens, then each workspace's windows' pictures with the workspace numbers below.
/// A workspace has no background of its own: its card is where its windows are. Everything is drawn
/// from a progress between the display as it is (0) and the overview (1), as `OverviewZoom` has
/// it: it opens by zooming out of the current workspace and closes by zooming into a card, so its
/// first and last frames are the display as it is. A display link moves the progress over time.
final class OverviewView: NSView {
  /// One workspace's layers: `holder` carries the zoom, `lift` grows under the pointer and holds
  /// the windows.
  private struct Card {
    let card: OverviewScene.Card
    /// The card in `root`'s coordinates.
    let frame: CGRect
    let holder = CALayer()
    let lift = CALayer()
    let label = CATextLayer()
    var windows: [OverviewWindowLayer] = []
  }

  /// The highlight around the current workspace, in points, whatever the zoom.
  private enum Border {
    /// How long it takes to glide to the current workspace, in seconds.
    static let glide = 0.18
    static let width: CGFloat = 3
    static let gap: CGFloat = 6
    static let cornerRadius: CGFloat = 12
  }

  /// The progress moving over time, from the display link's first frame.
  private struct Run {
    let motion: OverviewMotion
    var startTime: CFTimeInterval?
    let completion: () -> Void
  }

  private static let log = ErwinLog(category: "indicator")

  /// What a click hits, in Accessibility coordinates.
  var onClick: (CGPoint) -> Void = { _ in }
  private(set) var row: OverviewScene.Row
  private let style: OverviewStyle
  /// Holds the cards with its origin at the top left, as Accessibility's coordinates have it.
  private let root = CALayer()
  /// The wallpaper as it is on the display, under `background`, its blurred and dimmed copy.
  private let wallpaper = CALayer()
  private let background = CALayer()
  /// Around the current workspace's card, or between two cards while a swipe moves it.
  private let highlight = CALayer()
  /// Where `highlight` is along the row, in cards, while a swipe moves it; else on the current
  /// workspace.
  private var highlightPosition: Double?
  private var cards: [Card] = []
  private var hovered: Int?
  private var zoom: OverviewZoom
  /// Where the drawing is now: 0 until it opens.
  private var progress = 0.0
  /// Drawn where the fingers are, each time they move, rather than catching up with them.
  private var isFollowing = false
  /// Shown part of the way into a swipe up: where the fingers were then is its first frame.
  private var lateStart: OverviewLateStart?
  private var run: Run?
  private var link: CADisplayLink?
  /// For a picture that comes in late.
  private var windowLayers: [WindowID: OverviewWindowLayer] = [:]

  init(row: OverviewScene.Row, style: OverviewStyle, pictures: WindowCapture.Pictures) {
    self.row = row
    self.style = style
    zoom = OverviewZoom(row: row, target: nil)
    super.init(frame: CGRect(origin: .zero, size: row.display.frame.size))
    wantsLayer = true
    layer?.backgroundColor = NSColor.black.cgColor
    for (layer, picture) in [
      (wallpaper, pictures.wallpapers[row.display.id]),
      (background, pictures.backgrounds[row.display.id]),
    ] {
      layer.frame = bounds
      layer.contents = picture
      layer.contentsGravity = .resizeAspectFill
      self.layer?.addSublayer(layer)
    }
    root.frame = bounds
    root.isGeometryFlipped = true
    layer?.addSublayer(root)
    cards = row.cards.map { makeCard($0, pictures: pictures) }
    highlight.borderColor = NSColor.controlAccentColor.cgColor
    highlight.borderWidth = Border.width
    highlight.cornerRadius = Border.cornerRadius
    root.addSublayer(highlight)
    apply(progress: 0)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { nil }

  // MARK: - Drawing

  private func makeCard(_ card: OverviewScene.Card, pictures: WindowCapture.Pictures) -> Card {
    let origin = row.display.frame.origin
    var drawn = Card(card: card, frame: card.frame.offsetBy(dx: -origin.x, dy: -origin.y))
    let size = drawn.frame.size
    drawn.holder.frame = drawn.frame
    drawn.lift.frame = CGRect(origin: .zero, size: size)
    drawn.holder.addSublayer(drawn.lift)
    for window in card.windows {
      let drawnWindow = OverviewWindowLayer(
        window, in: card.frame, picture: pictures.windows[window.id])
      drawn.lift.addSublayer(drawnWindow.layer)
      drawn.windows.append(drawnWindow)
      windowLayers[window.id] = drawnWindow
    }
    root.addSublayer(drawn.holder)
    label(drawn)
    return drawn
  }

  /// The workspace's number below its card, in the view's own coordinates (origin at the
  /// bottom left), where text isn't drawn upside down; `apply` places it.
  private func label(_ card: Card) {
    card.label.string = NSAttributedString(
      string: "\(card.card.number)",
      attributes: [
        .font: NSFont.systemFont(ofSize: 15, weight: .semibold), .foregroundColor: NSColor.white,
      ])
    card.label.alignmentMode = .center
    card.label.contentsScale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
    layer?.addSublayer(card.label)
  }

  private static func transform(from frame: CGRect, to target: CGRect) -> CATransform3D {
    let moved = CATransform3DMakeTranslation(target.midX - frame.midX, target.midY - frame.midY, 0)
    return CATransform3DScale(moved, target.width / frame.width, target.height / frame.height, 1)
  }

  /// A window's picture that came in after the overview opened: it fades in.
  func show(_ picture: WindowPicture, of windowID: WindowID) {
    windowLayers[windowID]?.show(picture)
  }

  /// The display's current workspace changed while shown, or a swipe ended: `row` has the same
  /// cards. The highlight glides to the current one.
  func update(_ row: OverviewScene.Row) {
    guard row.cards.map(\.number) == self.row.cards.map(\.number) else {
      Self.log.warning(
        "overview update skipped - display \(row.display.id) - its workspaces changed while shown")
      return
    }
    self.row = row
    highlightPosition = nil
    aim(at: nil)
    apply(progress: progress, gliding: true)
  }

  /// Follows a sideways swipe: the highlight at `position` along the row, in cards.
  func highlight(at position: Double) {
    highlightPosition = position
    apply(progress: progress)
  }

  // MARK: - Opening and closing

  /// Draws it where the fingers are, at `progress`, zoomed out of this display's current
  /// workspace. Shown for the first time part of the way into a swipe up, that is its first frame
  /// (`OverviewLateStart`); after a settle cut short, it catches up over a short motion rather
  /// than jumping.
  func follow(_ progress: Double) {
    aim(at: nil)
    if run == nil, !isFollowing, self.progress == 0 {
      lateStart = OverviewLateStart(at: progress)
      isFollowing = true
    }
    let drawn = lateStart?.drawn(at: progress) ?? progress
    guard run != nil || !isFollowing else {
      apply(progress: drawn)
      return
    }
    start(OverviewMotion(from: self.progress, to: drawn, wholeDuration: style.duration)) {
      [weak self] in self?.isFollowing = true
    }
  }

  /// Moves it as `motion` has it, shown or closed into the card of `number` (this display's
  /// current one if it has no such card); `completion` runs once it is there.
  func settle(
    _ motion: OverviewMotion, into number: Int?, completion: @escaping () -> Void = {}
  ) {
    aim(at: number)
    isFollowing = false
    lateStart = nil
    if motion.end <= 0 {
      hovered = nil
      for card in cards { card.lift.transform = CATransform3DIdentity }
    }
    start(motion.starting(at: progress), completion: completion)
  }

  private func aim(at number: Int?) {
    guard OverviewZoom(row: row, target: number).target != zoom.target else { return }
    zoom = OverviewZoom(row: row, target: number)
  }

  private func start(_ motion: OverviewMotion, completion: @escaping () -> Void) {
    run = Run(motion: motion, completion: completion)
    if link == nil {
      let link = displayLink(target: self, selector: #selector(step))
      link.add(to: .main, forMode: .common)
      self.link = link
    }
  }

  @objc private func step(_ link: CADisplayLink) {
    guard var run else {
      stopLink()
      return
    }
    let start = run.startTime ?? link.timestamp
    run.startTime = start
    let elapsed = Duration.seconds(link.targetTimestamp - start)
    apply(progress: run.motion.progress(after: elapsed))
    guard run.motion.isFinished(after: elapsed) else {
      self.run = run
      return
    }
    self.run = nil
    stopLink()
    run.completion()
  }

  private func stopLink() {
    link?.invalidate()
    link = nil
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    if window == nil { stopLink() }
  }

  /// Draws the row at `progress`: the wallpaper blurring, each card where the camera puts it, its
  /// windows between where they are on the display and a little apart, the current one's
  /// border, and its number.
  private func apply(progress: Double, gliding: Bool = false) {
    Self.log.debug(
      "overview drawn - display \(row.display.id) - progress \(String(format: "%.4f", progress))")
    self.progress = progress
    let camera = zoom.camera(at: progress)
    let origin = row.display.frame.origin
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    background.opacity = Float(progress.clamped(to: 0...1))
    for card in cards {
      let drawn = camera.apply(card.card.frame).offsetBy(dx: -origin.x, dy: -origin.y)
      card.holder.transform = Self.transform(from: card.frame, to: drawn)
      for drawnWindow in card.windows {
        let window = drawnWindow.window
        drawnWindow.layer.transform = Self.transform(
          from: window.miniature, to: zoom.frame(of: window, at: progress))
      }
      card.label.frame = CGRect(
        x: drawn.minX, y: bounds.height - drawn.maxY - 30, width: drawn.width, height: 20)
      card.label.opacity = Float(progress.clamped(to: 0...1))
    }
    highlight.opacity = Float(progress.clamped(to: 0...1))
    placeHighlight(camera: camera, gliding: gliding)
    CATransaction.commit()
  }

  /// The highlight around the card at its position, or between the two it is between, as the
  /// camera draws them.
  private func placeHighlight(camera: OverviewZoom.Camera, gliding: Bool) {
    guard let around = row.highlightFrame(at: highlightPosition) else { return }
    let origin = row.display.frame.origin
    CATransaction.begin()
    CATransaction.setDisableActions(!gliding)
    CATransaction.setAnimationDuration(Border.glide)
    highlight.frame = camera.apply(around).offsetBy(dx: -origin.x, dy: -origin.y)
      .insetBy(dx: -Border.gap, dy: -Border.gap)
    CATransaction.commit()
  }

  // MARK: - The pointer

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    trackingAreas.forEach(removeTrackingArea)
    addTrackingArea(
      NSTrackingArea(
        rect: bounds, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self))
  }

  override func mouseMoved(with event: NSEvent) {
    let number = row.cards.first { $0.frame.contains(location(of: event)) }?.number
    guard number != hovered else { return }
    hovered = number
    CATransaction.begin()
    CATransaction.setAnimationDuration(0.15)
    for card in cards {
      card.lift.transform =
        card.card.number == number ? CATransform3DMakeScale(1.035, 1.035, 1) : CATransform3DIdentity
    }
    CATransaction.commit()
  }

  override func mouseDown(with event: NSEvent) {
    onClick(location(of: event))
  }

  /// Where `event` happened, in Accessibility coordinates.
  private func location(of event: NSEvent) -> CGPoint {
    let point = convert(event.locationInWindow, from: nil)
    return CGPoint(
      x: row.display.frame.minX + point.x, y: row.display.frame.minY + bounds.height - point.y)
  }
}

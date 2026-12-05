import AppKit
import ErwinCore
import ErwinRuntime
import ErwinServer

/// The real `OverviewPresenter`: takes the pictures, then shows a panel per display
/// (`OverviewPanel`, `OverviewView`). Its panel takes the keys once it settles shown, for Esc and
/// the workspace numbers; the manager gives the focus back when the overview closes.
@MainActor
package final class MacOverviewPresenter: OverviewPresenter {
  /// What the drawing does once the panels are up: they wait for the current workspaces'
  /// pictures, so the first frame is the display as it is.
  private enum Goal {
    case follow(Double)
    case settle(OverviewMotion)
  }

  private static let log = ErwinLog(category: "indicator")
  private static let escape: UInt16 = 53

  package let events: AsyncStream<OverviewEvent>
  private let continuation: AsyncStream<OverviewEvent>.Continuation
  private let capture = WindowCapture()
  private var scene: OverviewScene?
  private var panels: [OverviewPanel] = []
  /// Late pictures that came in before the panels were up.
  private var earlyPictures: [WindowID: WindowPicture] = [:]
  /// Zooming into a card, until they go.
  private var closingPanels: [OverviewPanel] = []
  /// Taking the pictures, before anything shows.
  private var opening: Task<Void, Never>?
  private var goal = Goal.follow(0)
  private var keyMonitor: Any?

  package init() {
    (events, continuation) = AsyncStream.makeStream()
  }

  package var canTakePictures: Bool { capture.isPermitted }

  package func show(_ scene: OverviewScene) throws(OverviewFailure) {
    try prepare(scene)
    settle(OverviewMotion(from: 0, to: 1, wholeDuration: scene.style.duration))
  }

  package func prepare(_ scene: OverviewScene) throws(OverviewFailure) {
    guard capture.isPermitted else {
      capture.askForPermission()
      throw .noScreenRecording
    }
    opening?.cancel()
    removeKeyMonitor()
    removeClosingPanels()
    for panel in panels { panel.orderOut(nil) }
    panels = []
    self.scene = scene
    earlyPictures = [:]
    goal = .follow(0)
    opening = Task { [weak self, capture] in
      let pictures = await capture.pictures(for: scene) { windowID, picture in
        self?.showLate(picture, of: windowID, in: scene)
      }
      guard !Task.isCancelled else { return }
      self?.present(scene, pictures)
    }
  }

  package func track(_ progress: Double) {
    goal = .follow(progress)
    for view in views { view.follow(progress) }
  }

  package func settle(_ motion: OverviewMotion) {
    goal = .settle(motion)
    guard motion.end > 0 else {
      close(motion, into: nil)
      return
    }
    guard !panels.isEmpty else { return }
    for view in views { view.settle(motion, into: nil) }
    takeKeys()
  }

  package func highlight(_ position: Double, on display: DisplayKey) {
    views.first { $0.row.display.key == display }?.highlight(at: position)
  }

  /// Each display shows its current workspace. Its windows aren't taken again: the overview has
  /// every window at full size from when it opened.
  package func refresh(_ scene: OverviewScene) {
    guard self.scene != nil else { return }
    self.scene = scene
    for view in views {
      if let row = scene.rows.first(where: { $0.display.id == view.row.display.id }) {
        view.update(row)
      }
    }
  }

  package func hide(into number: Int?) {
    let duration = scene?.style.duration ?? .zero
    close(OverviewMotion(from: 1, to: 0, wholeDuration: duration), into: number)
  }

  /// Zooms into the card of `number`, from wherever each display's drawing is, and then the
  /// panels go; before they are up, nothing shows.
  private func close(_ motion: OverviewMotion, into number: Int?) {
    opening?.cancel()
    opening = nil
    removeKeyMonitor()
    scene = nil
    for panel in panels {
      (panel.contentView as? OverviewView)?.settle(motion, into: number) {
        [weak self, weak panel] in
        guard let self, let panel else { return }
        panel.orderOut(nil)
        closingPanels.removeAll { $0 === panel }
      }
    }
    closingPanels += panels
    panels = []
  }

  private var views: [OverviewView] {
    panels.compactMap { $0.contentView as? OverviewView }
  }

  private func present(_ scene: OverviewScene, _ taken: WindowCapture.Pictures) {
    var pictures = taken
    pictures.windows.merge(earlyPictures) { current, _ in current }
    earlyPictures = [:]
    for row in scene.rows {
      guard let frame = PrimaryScreen.appKitRect(fromAX: row.display.frame) else {
        Self.log.warning("overview skipped - display \(row.display.id) - no screen listed")
        continue
      }
      let panel = OverviewPanel(frame: frame)
      let view = OverviewView(row: row, style: scene.style, pictures: pictures)
      view.onClick = { [weak self] in self?.clicked(at: $0) }
      panel.contentView = view
      panel.setFrame(frame, display: false)
      panel.orderFrontRegardless()
      panels.append(panel)
    }
    switch goal {
    case .follow(let progress):
      for view in views { view.follow(progress) }
    case .settle(let motion):
      for view in views { view.settle(motion, into: nil) }
      takeKeys()
    }
    Self.log.info("overview shown - \(panels.count) displays")
  }

  /// The panel under the pointer takes the keys, for Esc and the workspace numbers.
  private func takeKeys() {
    guard keyMonitor == nil else { return }
    let mouse = NSEvent.mouseLocation
    let key = panels.first { $0.frame.contains(mouse) } ?? panels.first
    key?.makeKey()
    keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      self?.pressed(event) == true ? nil : event
    }
  }

  /// A picture that came in after the overview opened, while that overview is still shown.
  private func showLate(_ picture: WindowPicture, of windowID: WindowID, in shown: OverviewScene) {
    guard scene == shown else { return }
    guard !panels.isEmpty else {
      earlyPictures[windowID] = picture
      return
    }
    for view in views { view.show(picture, of: windowID) }
  }

  private func clicked(at point: CGPoint) {
    guard let scene else { return }
    continuation.yield(scene.card(at: point).map { .picked($0.number) } ?? .dismissed)
  }

  /// Whether the overview took the key: Esc, or the number of one of its workspaces.
  private func pressed(_ event: NSEvent) -> Bool {
    guard let scene else { return false }
    if event.keyCode == Self.escape {
      continuation.yield(.dismissed)
      return true
    }
    guard let number = event.charactersIgnoringModifiers.flatMap({ Int($0) }),
      scene.rows.contains(where: { $0.cards.contains { $0.number == number } })
    else { return false }
    continuation.yield(.picked(number))
    return true
  }

  private func removeKeyMonitor() {
    if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
    keyMonitor = nil
  }

  private func removeClosingPanels() {
    for panel in closingPanels { panel.orderOut(nil) }
    closingPanels = []
  }
}

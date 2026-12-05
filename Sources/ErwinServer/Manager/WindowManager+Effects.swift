import CoreGraphics
import ErwinCore
import ErwinProtocol

extension WindowManager {
  var context: ControllerContext {
    ControllerContext(
      registry: registry, displays: connectedDisplays, config: config, log: log,
      isRunning: state == .running, movingWindows: animatingWindows,
      dragSession: drag?.session, crossingWindows: mover.crossing,
      isSettling: displaySettling.isPending, slideDuration: animator.duration,
      isPrimaryButtonDown: pointer?.isPrimaryButtonDown ?? false,
      mouseLocation: pointer?.location,
      allowsDrag: interaction.allowsDrag)
  }

  @discardableResult
  func run(_ effects: [Effect]) -> Setbacks {
    var setbacks = Setbacks()
    var hasMoved = false
    defer { if hasMoved { refreshGapCursor() } }
    for effect in effects {
      switch effect {
      case .reconcile, .place, .placeInPassing, .nudge, .carry, .carryFrame, .animate, .preview,
        .restoreOriginalFrames:
        setbacks.unplaced += move(effect)
        hasMoved = true
      case .focus, .focusCurrentWorkspace:
        focus(effect, &setbacks)
      case .endSlideOrSwipe, .forgetDrag, .releaseCrossings, .applyPointerSettings,
        .rememberOriginalFrames:
        updateState(effect)
      case .close(let windowID):
        setbacks.actionFailure = close(windowID)
      case .selectTab(let index, let group):
        // Its app didn't come forward, so the keys wouldn't reach the tab.
        guard setbacks.focusFailure == nil else { break }
        setbacks.actionFailure = selectTab(index, of: group)
      case .findMissedWindows:
        windowSystem.trackUntrackedWindows()
      case .showLayoutNotice, .showOverview, .hideOverview, .followOverview:
        setbacks.actionFailure = present(effect) ?? setbacks.actionFailure
      }
    }
    return setbacks
  }

  /// What erwind shows on screen itself: the layout notice and the overview. Returns why it
  /// couldn't.
  private func present(_ effect: Effect) -> String? {
    switch effect {
    case .showLayoutNotice(let layout, let area):
      layoutNotice?.show(layout.rawValue, in: area)
    case .showOverview(let scene):
      return showOverview(scene)
    case .hideOverview(let number):
      hideOverview(into: number)
    case .followOverview(let step):
      return followOverview(step)
    case .endSlideOrSwipe, .forgetDrag, .reconcile, .place, .placeInPassing, .nudge, .carry,
      .carryFrame, .animate, .preview, .focus, .focusCurrentWorkspace, .close, .selectTab,
      .restoreOriginalFrames, .rememberOriginalFrames, .applyPointerSettings, .releaseCrossings,
      .findMissedWindows:
      log.error("effect not presented - \(effect) - not one erwind shows")
    }
    return nil
  }

  /// Returns how many windows could not be placed.
  private func move(_ effect: Effect) -> Int {
    switch effect {
    case .reconcile(let force, let keys): reconcileWindows(force: force, on: keys)
    case .place(let placements): place(placements)
    case .placeInPassing(let placements):
      mover.place(placements, inPassing: true, known: registry).failures
    case .nudge(let nudges): nudge(nudges)
    case .carry(let nudge): carry(nudge)
    case .carryFrame(let placement): carry(placement)
    case .animate(let transition): animate(transition)
    case .preview(let placements, let duration): preview(placements, over: duration)
    case .restoreOriginalFrames(let windowIDs): restoreOriginalFrames(of: windowIDs)
    case .focus, .focusCurrentWorkspace, .endSlideOrSwipe, .forgetDrag, .releaseCrossings,
      .applyPointerSettings, .rememberOriginalFrames, .close, .findMissedWindows,
      .showLayoutNotice, .showOverview, .hideOverview, .followOverview, .selectTab:
      0
    }
  }

  private func focus(_ effect: Effect, _ setbacks: inout Setbacks) {
    switch effect {
    case .focus(let windowID):
      do {
        try requestFocus(windowID)
      } catch {
        setbacks.focusFailure = FocusFailure(windowID: windowID, error: error)
      }
    case .focusCurrentWorkspace:
      if let problem = focusCurrentWorkspace() { setbacks.unfocused = problem }
    case .reconcile, .place, .placeInPassing, .nudge, .carry, .carryFrame, .animate, .preview,
      .restoreOriginalFrames,
      .endSlideOrSwipe, .forgetDrag, .releaseCrossings, .applyPointerSettings,
      .rememberOriginalFrames, .close, .findMissedWindows, .showLayoutNotice, .showOverview,
      .hideOverview, .followOverview, .selectTab:
      break
    }
  }

  private func updateState(_ effect: Effect) {
    switch effect {
    case .endSlideOrSwipe: endSlideOrSwipe()
    case .forgetDrag: forgetDrag()
    case .releaseCrossings(let windowIDs): mover.release(windowIDs)
    case .rememberOriginalFrames(let frames): mover.remember(originalFrames: frames)
    case .applyPointerSettings: applyPointerSettings()
    case .reconcile, .place, .placeInPassing, .nudge, .carry, .carryFrame, .animate, .preview,
      .restoreOriginalFrames,
      .focus, .focusCurrentWorkspace, .close, .findMissedWindows, .showLayoutNotice, .showOverview,
      .hideOverview, .followOverview, .selectTab:
      break
    }
  }

  /// Returns why the window didn't close, if it didn't.
  private func close(_ windowID: WindowID) -> String? {
    do {
      try mover.close(windowID, known: registry)
      return nil
    } catch {
      log.error("window closing failed - \(named(windowID)) - \(error.description)")
      return "cannot close window \(windowID.rawValue): \(error.description)"
    }
  }

  /// Returns why the tab wasn't shown, if it wasn't.
  private func selectTab(_ index: Int, of group: WindowID) -> String? {
    do {
      try mover.selectTab(index, of: group, known: registry)
      return nil
    } catch {
      log.error("tab selecting failed - \(named(group)) - tab \(index + 1): \(error.description)")
      return "cannot show tab \(index + 1) of window \(group.rawValue): \(error.description)"
    }
  }

  /// Focuses the current workspace's focused window, or takes the focus from a parked window if
  /// the workspace has none. The lists can hold a window that went away, while the displays
  /// settle or before a quit is reported, so only one still there counts. Returns why that failed,
  /// if it did, for the command's reply.
  @discardableResult
  func focusCurrentWorkspace() -> String? {
    let workspace = workspaces.current
    let candidates =
      [workspace.lastFocused, workspace.focused].compactMap { $0 } + workspace.windows
      + workspace.shownFloating
    guard let target = candidates.first(where: isStillThere) else {
      return unfocusParkedWindow()
    }
    do {
      try requestFocus(target)
      return nil
    } catch {
      let problem = "cannot focus window \(target.rawValue): \(error.description)"
      log.error("window focusing failed - \(named(target)) - \(error.description)")
      return problem
    }
  }

  /// An empty workspace has nothing to focus, but the window that had focus (parked now, or on
  /// another display) would still get every key typed. A window floated on no workspace stays on
  /// screen, so it keeps focus.
  private func unfocusParkedWindow() -> String? {
    guard let focusedID = registry.focusedID, rows.location(showing: focusedID) != nil else {
      return nil
    }
    do {
      try mover.unfocus()
      return nil
    } catch {
      let problem = "cannot take focus from window \(focusedID.rawValue): \(error.description)"
      log.error("window unfocusing failed - \(named(focusedID)) - \(error.description)")
      return problem
    }
  }

  func respond(_ decide: () throws(Refusal) -> Decision) -> Response {
    let decision: Decision
    do {
      decision = try decide()
    } catch {
      return Response(error)
    }
    let setbacks = run(decision.effects)
    if let failure = setbacks.focusFailure { return .error(failure.description) }
    if let failure = setbacks.actionFailure { return .error(failure) }
    return outcome(decision.summary, setbacks)
  }

  @discardableResult
  func reconcileWindows(force: Bool = false, on keys: Set<DisplayKey>? = nil) -> Int {
    let frame = { (windowID: WindowID) in self.registry.window(withID: windowID)?.frame }
    let desired =
      tiling.restingPlacements(on: keys)
      + tiling.floatingPlacementsToBringBack(on: keys, frame: frame)
    let moves = Reconciler.moves(toward: desired) { registry.window(withID: $0)?.frame }
    return place(force ? desired : moves)
  }

  @discardableResult
  func restoreOriginalFrames(of windowIDs: [WindowID]) -> Int {
    recordLanded(mover.restoreOriginalFrames(of: windowIDs, known: registry))
  }
}

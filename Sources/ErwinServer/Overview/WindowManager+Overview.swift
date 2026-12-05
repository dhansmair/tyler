import CoreGraphics
import ErwinCore
import ErwinProtocol

/// `erwin overview` and what the user does in the overview. `OverviewController` decides.
extension WindowManager {
  /// `workspace focus` while the overview is shown moves the current workspace in it rather than
  /// closing it.
  func switchWorkspaceInOverview(_ target: WorkspaceTarget) -> Response {
    if let failure = beginCommand(keepingOverview: true) { return failure }
    return respond { () throws(Refusal) in
      try overviewController.switchWorkspace(target, model: &model)
    }
  }

  package func setOverview(_ mode: OverviewMode) -> Response {
    let action: OverviewController.Action
    do {
      action = try overviewController.action(for: mode, isShown: isOverviewOnScreen)
    } catch {
      return Response(error)
    }
    switch action {
    case .show:
      if let failure = beginCommand() { return failure }
      return respond { overviewController.show(model: model) }
    case .hide:
      return respond { overviewController.hide() }
    }
  }

  /// A swipe up opening the overview is a command, as `overview show` is.
  func beginOverviewSwipe(_ direction: VerticalSwipe) {
    guard let overviewPresenter,
      let (swipe, decision) = overviewController.beginSwipe(
        direction, isShown: isShowingOverview,
        canTakePictures: overviewPresenter.canTakePictures, model: model)
    else {
      log.debug("overview swipe skipped - \(direction) - off, no pictures, or the other way")
      return
    }
    if swipe.isOpening, let failure = beginCommand() {
      log.info("overview swipe skipped - \(failure)")
      return
    }
    isShowingOverview = false
    if let failure = run(decision.effects).actionFailure {
      log.warning("overview swipe failed - \(direction) - \(failure)")
      return
    }
    overviewSwipe = swipe
    log.info("\(decision.summary ?? "overview swipe") - \(direction)")
  }

  /// Each move only redraws erwind's own panels, so it needs no pacing.
  func moveOverviewSwipe(to travel: Double) {
    guard var swipe = overviewSwipe else { return }
    let effect = overviewController.moveSwipe(&swipe, travel: travel)
    overviewSwipe = swipe
    run([effect])
  }

  func endOverviewSwipe(velocity: Double) {
    guard let swipe = overviewSwipe else { return }
    let (isShown, decision) = overviewController.endSwipe(swipe, velocity: velocity)
    overviewSwipe = nil
    if isShown { isShowingOverview = true }
    log.info("overview swipe ended - \(decision.summary ?? "")")
    run(decision.effects)
  }

  /// A sideways swipe while the overview is shown.
  func beginOverviewRowSwipe(at location: CGPoint) {
    guard let swipe = overviewController.beginRowSwipe(at: location, model: &model) else {
      log.debug("overview swipe skipped - sideways - off, or one workspace")
      return
    }
    overviewRowSwipe = swipe
  }

  /// Each move only redraws erwind's own panels, so it needs no pacing.
  func moveOverviewRowSwipe(to offset: Double) {
    guard var swipe = overviewRowSwipe else { return }
    let effect = overviewController.moveRowSwipe(&swipe, offset: offset)
    overviewRowSwipe = swipe
    run([effect])
  }

  /// A switch at the end is a command, as `workspace focus` is.
  func endOverviewRowSwipe(velocity: Double) {
    guard let swipe = overviewRowSwipe else { return }
    overviewRowSwipe = nil
    if let failure = beginCommand(keepingOverview: true) {
      log.warning("overview swipe failed - \(failure)")
      run(overviewController.abandonRowSwipe(model: model).effects)
      return
    }
    let decision = overviewController.endRowSwipe(swipe, velocity: velocity, model: &model)
    log.info("overview swipe ended - sideways - \(decision.summary ?? "stayed")")
    run(decision.effects)
  }

  func abandonOverviewRowSwipe() {
    guard overviewRowSwipe != nil else { return }
    overviewRowSwipe = nil
    run(overviewController.abandonRowSwipe(model: model).effects)
  }

  /// Ends a swipe of the overview early, closing it back out to the current workspaces.
  func abandonOverviewSwipe() {
    guard let swipe = overviewSwipe else { return }
    overviewSwipe = nil
    run(overviewController.abandonSwipe(swipe).effects)
  }

  /// Starts listening to the overview, if there is one. Subscribes once, like the pointer.
  func startOverview() {
    guard let overviewPresenter, overviewPump == nil else { return }
    let events = overviewPresenter.events
    overviewPump = Task { [weak self] in
      for await event in events {
        self?.apply(event)
      }
    }
  }

  func apply(_ event: OverviewEvent) {
    guard isOverviewOnScreen else {
      log.info("overview event skipped - \(event) - the overview isn't shown")
      return
    }
    log.info("overview event - \(event)")
    switch event {
    case .picked(let number):
      // Into the card first: a command's start closes the overview back out.
      hideOverview(into: number)
      if let failure = beginCommand() {
        log.warning("overview pick failed - workspace \(number) - \(failure)")
        return
      }
      run(overviewController.pick(number, model: &model).effects)
    case .dismissed:
      run(overviewController.hide().effects)
    }
  }

  /// Returns why it couldn't be shown.
  func showOverview(_ scene: OverviewScene) -> String? {
    guard let overviewPresenter else { return "erwind has no overview" }
    do {
      try overviewPresenter.show(scene)
    } catch {
      log.warning("overview showing failed - \(error.description)")
      return error.description
    }
    isShowingOverview = true
    return nil
  }

  /// Closes the overview, or ends its swipe, closing it.
  func hideOverview(into number: Int?) {
    guard isOverviewOnScreen else { return }
    overviewPresenter?.hide(into: number)
    isShowingOverview = false
    overviewSwipe = nil
  }

  /// Returns why the overview couldn't get ready for a swipe.
  func followOverview(_ step: Effect.OverviewStep) -> String? {
    guard let overviewPresenter else { return "erwind has no overview" }
    switch step {
    case .prepare(let scene):
      do {
        try overviewPresenter.prepare(scene)
      } catch {
        log.warning("overview preparing failed - \(error.description)")
        return error.description
      }
    case .track(let progress):
      overviewPresenter.track(progress)
    case .settle(let motion):
      overviewPresenter.settle(motion)
    case .refresh(let scene):
      overviewPresenter.refresh(scene)
    case .highlight(let position, let display):
      overviewPresenter.highlight(position, on: display)
    }
    return nil
  }

  private var overviewController: OverviewController { OverviewController(context: context) }
}

import ErwinCore

/// The slide that brings another workspace into view.
extension WorkspaceController {
  /// Makes the workspace at `index` of the focused display current: the current windows slide
  /// out sideways by the width of the visible frame and park, the target's slide in from the
  /// other side, or `instantly` jump there. Focus stays where it is: a command focuses the
  /// workspace afterwards.
  func show(
    _ index: Int, direction: ScrollDirection, instantly: Bool = false, model: inout Model
  ) -> [Effect] {
    var effects = context.endInteractionEffects(model)
    let context = context.endingInteraction
    // Sync before switching, never after: the target's windows are parked, and a parked frame
    // can overlap a neighbouring display more than this one, which would drop them.
    effects += SyncController(context: context).sync(model: &model).effects
    model.rows = context.rowsRememberingFloatingFrames(model.rows)
    guard let display = context.display(for: model.rows.focusedKey) else {
      model.rows.focused.select(index)
      return effects
    }
    let plan = slidePlan(to: index, direction: direction, on: display, rows: model.rows)
    model.rows.focused.select(index)
    var transition = plan.transition
    if instantly { transition.duration = .zero }
    effects.append(.animate(transition))
    return effects
  }

  /// How the windows move when the workspace at `index` comes into view from `direction`: the
  /// current workspace's windows leave from where they are, the target's come in, its floating
  /// ones to where they were.
  func slidePlan(
    to index: Int, direction: ScrollDirection, on display: DisplayInfo, rows: DisplayRows
  ) -> SlidePlan {
    let row = rows.focused
    // Only windows in view leave: windows out of view in a scrolling layout are parked already.
    let inView = row.current.placements(on: display, gaps: context.gaps).map(\.id)
    let leaving = context.currentPlacements(of: inView + row.current.shownFloating)
    let entering =
      row[index].placements(on: display, gaps: context.gaps)
      + row[index].floatingPlacements(
        on: display, among: context.displays, current: context.frame(of:))
    var plan = SlidePlan(
      to: index, direction: direction, leaving: leaving, entering: entering, on: display)
    plan.park(unseen: context.currentPlacements(of: row.current.hidden), on: display)
    return plan
  }
}

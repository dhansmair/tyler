import CoreGraphics
import ErwinCore

/// The overview of every display's workspaces: whether a command shows or hides it, what it
/// shows, and what a pick in it does.
struct OverviewController {
  enum Action: Equatable {
    case show
    case hide
  }

  let context: ControllerContext

  func action(for mode: OverviewMode, isShown: Bool) throws(Refusal) -> Action {
    switch (mode, isShown) {
    case (.show, true): throw .message("the overview is already shown")
    case (.hide, false): throw .message("the overview isn't shown")
    case (.show, false), (.toggle, false): .show
    case (.hide, true), (.toggle, true): .hide
    }
  }

  /// While `gestures.overview` is on, a swipe up opens the overview and one down closes it, into
  /// the current workspaces, as Esc does; a swipe the other way is left to macOS (Mission
  /// Control, App Exposé). A swipe never asks for the Screen Recording permission: a swipe meant
  /// for Mission Control mustn't bring up macOS's prompt, so without it a swipe does nothing.
  func beginSwipe(
    _ direction: VerticalSwipe, isShown: Bool, canTakePictures: Bool, model: Model
  ) -> (swipe: OverviewSwipe, decision: Decision)? {
    guard context.config.gestures.overview, canTakePictures else { return nil }
    switch (direction, isShown) {
    case (.upward, false):
      return (
        OverviewSwipe(isOpening: true),
        Decision("overview swipe began", effects: [.followOverview(.prepare(scene(model)))])
      )
    case (.downward, true):
      return (OverviewSwipe(isOpening: false), Decision("overview swipe began"))
    case (.upward, true), (.downward, false):
      return nil
    }
  }

  func moveSwipe(_ swipe: inout OverviewSwipe, travel: Double) -> Effect {
    swipe.move(travel: travel, distance: context.config.gestures.overviewDistance)
    return .followOverview(.track(swipe.progress))
  }

  /// The fingers lifted: the overview settles shown or hidden. Closing, it gives the keys it took
  /// back to the current workspace.
  func endSwipe(_ swipe: OverviewSwipe, velocity: Double) -> (isShown: Bool, decision: Decision) {
    let ending = swipe.end(
      velocity: velocity, distance: context.config.gestures.overviewDistance,
      wholeDuration: OverviewStyle(context.config).duration)
    let settle = Effect.followOverview(.settle(ending.motion))
    if ending.isShown { return (true, Decision("overview shown", effects: [settle])) }
    if swipe.isOpening { return (false, Decision("overview swipe fell back", effects: [settle])) }
    return (false, Decision("overview hidden", effects: [settle, .focusCurrentWorkspace]))
  }

  /// A command came during the swipe: the overview closes back out to the current workspaces.
  func abandonSwipe(_ swipe: OverviewSwipe) -> Decision {
    let closing = OverviewMotion(
      from: swipe.progress, to: 0, wholeDuration: OverviewStyle(context.config).duration)
    let focus: [Effect] = swipe.isOpening ? [] : [.focusCurrentWorkspace]
    return Decision(
      "overview swipe abandoned", effects: [.followOverview(.settle(closing))] + focus)
  }

  /// `workspace focus` while the overview is shown: the workspace comes into view behind it at
  /// once, and the overview shows it as the current one. The keys stay with the overview, for
  /// Esc and the numbers, until it closes and hands them to the current workspace.
  func switchWorkspace(_ target: WorkspaceTarget, model: inout Model) throws(Refusal) -> Decision {
    let switching = try switchBehind(target, handingKeysBack: false, model: &model)
    return Decision(
      switching.summary, effects: switching.effects + [.followOverview(.refresh(scene(model)))])
  }

  /// A sideways swipe while the overview is shown moves the current workspace of the display
  /// under the pointer (`location`), as it does outside the overview: no session if sideways
  /// swipes are off or the row has one workspace.
  func beginRowSwipe(at location: CGPoint, model: inout Model) -> OverviewRowSwipe? {
    guard context.config.gestures.swipe else { return nil }
    model.focusDisplay(under: location, in: context)
    let row = model.rows.focused
    guard row.count > 1 else { return nil }
    return OverviewRowSwipe(
      display: model.rows.focusedKey, current: row.currentIndex, count: row.count)
  }

  func moveRowSwipe(_ swipe: inout OverviewRowSwipe, offset: Double) -> Effect {
    swipe.move(offset: offset, distance: context.config.gestures.swipeDistance)
    return .followOverview(.highlight(swipe.position, on: swipe.display))
  }

  /// The fingers lifted: the workspace the highlight settles on comes into view, as with
  /// `workspace focus`; on the one it began on, the highlight goes back to it.
  func endRowSwipe(
    _ swipe: OverviewRowSwipe, velocity: Double, model: inout Model
  ) -> Decision {
    let settled = swipe.end(velocity: velocity, distance: context.config.gestures.swipeDistance)
    guard let position = model.rows.position(of: swipe.display) else {
      return abandonRowSwipe(model: model)
    }
    // A display change during the swipe can have taken workspaces off the row.
    let row = model.rows[position]
    let index = min(settled, row.count - 1)
    guard index >= 0, index != swipe.start else { return abandonRowSwipe(model: model) }
    let number = row.number(at: index)
    do {
      return try switchWorkspace(.number(number), model: &model)
    } catch {
      context.log.warning("overview swipe failed - workspace \(number) - \(error)")
      return abandonRowSwipe(model: model)
    }
  }

  /// The highlight goes back to the current workspace.
  func abandonRowSwipe(model: Model) -> Decision {
    Decision(effects: [.followOverview(.refresh(scene(model)))])
  }

  func show(model: Model) -> Decision {
    Decision("overview shown", effects: [.showOverview(scene(model))])
  }

  private func scene(_ model: Model) -> OverviewScene {
    OverviewScene(
      rows: model.rows, displays: context.displays, gaps: context.gaps,
      style: OverviewStyle(context.config), current: context.frame(of:))
  }

  /// erwind took the keyboard focus for the overview's keys, so the current workspace gets it
  /// back.
  func hide() -> Decision {
    Decision("overview hidden", effects: [.hideOverview(into: nil), .focusCurrentWorkspace])
  }

  /// The workspace picked comes into view behind the overview, which is closing into its card,
  /// and gets the keys; if it can't, the current one gets them back. The zoom into the card is
  /// the switch, so the windows don't slide as well: they would go on after it.
  func pick(_ number: Int, model: inout Model) -> Decision {
    do {
      return try switchBehind(.number(number), handingKeysBack: true, model: &model)
    } catch {
      context.log.warning("overview pick failed - workspace \(number) - \(error)")
      return Decision(effects: [.focusCurrentWorkspace])
    }
  }

  /// The windows jump to their places behind the overview, which shows the switch. The current
  /// workspace gets the keys only `handingKeysBack`: until the overview closes, they are its.
  private func switchBehind(
    _ target: WorkspaceTarget, handingKeysBack: Bool, model: inout Model
  ) throws(Refusal) -> Decision {
    let switching = try WorkspaceController(context: context).switchWorkspace(
      target, instantly: true, model: &model)
    let effects = switching.effects.filter { $0 != .focusCurrentWorkspace }
    return Decision(
      switching.summary, effects: effects + (handingKeysBack ? [.focusCurrentWorkspace] : []))
  }
}

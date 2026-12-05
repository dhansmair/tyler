import ErwinCore

/// The overview of every display's workspaces. The real one takes pictures of the windows and
/// draws them in panels of erwind's own (`ErwinPlatform.MacOverviewPresenter`); tests use a fake.
@MainActor
package protocol OverviewPresenter: AnyObject {
  /// What the user picks in the overview, from the moment the manager starts.
  var events: AsyncStream<OverviewEvent> { get }
  /// Whether it may take pictures of the windows (the Screen Recording permission).
  var canTakePictures: Bool { get }
  /// Shows `scene` on every display in it; the pictures come in without holding up the caller.
  /// Without the Screen Recording permission it opens macOS's prompt and shows nothing.
  func show(_ scene: OverviewScene) throws(OverviewFailure)
  /// Closes the overview, into the card of workspace `number` if given, or back out to the
  /// current workspaces.
  func hide(into number: Int?)
  /// Gets `scene` ready for a swipe to open it: its pictures are taken, and it shows at the
  /// swipe's progress once the current workspaces' are in.
  func prepare(_ scene: OverviewScene) throws(OverviewFailure)
  /// Draws the overview at `progress` (0 the display as it is, 1 shown), zoomed out of the
  /// current workspaces.
  func track(_ progress: Double)
  /// Moves the overview to where `motion` ends: shown, or closed into the current workspaces,
  /// after which it goes.
  func settle(_ motion: OverviewMotion)
  /// The current workspaces changed while it is shown (`scene` has them): it shows which they
  /// are.
  func refresh(_ scene: OverviewScene)
  /// Moves display `display`'s highlight to `position` along its row, in cards (1.5 is halfway
  /// between the second and the third), following a swipe; `refresh` puts it back on the
  /// current workspace.
  func highlight(_ position: Double, on display: DisplayKey)
}

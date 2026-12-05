import ErwinCore

@testable import ErwinServer

/// An `OverviewPresenter` that remembers what it showed, how a swipe drew it and how it was
/// closed, and sends what a test picks in it.
@MainActor
package final class FakeOverviewPresenter: OverviewPresenter {
  package let events: AsyncStream<OverviewEvent>
  private let continuation: AsyncStream<OverviewEvent>.Continuation
  /// Whether erwind has the Screen Recording permission.
  package var canTakePictures = true
  /// Getting ready for a swipe fails although it may take pictures: the permission went
  /// meanwhile.
  package var failsToPrepare = false
  package private(set) var shown: [OverviewScene] = []
  /// Each close: the card it closed into, or `nil` back out to the current workspaces.
  package private(set) var hidden: [Int?] = []
  package private(set) var prepared: [OverviewScene] = []
  /// Each progress a swipe drew.
  package private(set) var tracked: [Double] = []
  package private(set) var settled: [OverviewMotion] = []
  /// Each scene it was told of while shown, its current workspaces changed.
  package private(set) var refreshed: [OverviewScene] = []
  /// Each position a sideways swipe moved the highlight to.
  package private(set) var highlighted: [Double] = []
  package private(set) var permissionPrompts = 0
  /// On screen, or settling there.
  package private(set) var isShown = false

  package init() {
    (events, continuation) = AsyncStream.makeStream()
  }

  package func show(_ scene: OverviewScene) throws(OverviewFailure) {
    try askForPermission()
    shown.append(scene)
    isShown = true
  }

  package func hide(into number: Int?) {
    hidden.append(number)
    isShown = false
  }

  package func prepare(_ scene: OverviewScene) throws(OverviewFailure) {
    try askForPermission()
    if failsToPrepare { throw .noScreenRecording }
    prepared.append(scene)
  }

  package func track(_ progress: Double) {
    tracked.append(progress)
  }

  package func settle(_ motion: OverviewMotion) {
    settled.append(motion)
    isShown = motion.end == 1
  }

  package func refresh(_ scene: OverviewScene) {
    refreshed.append(scene)
  }

  package func highlight(_ position: Double, on display: DisplayKey) {
    highlighted.append(position)
  }

  package func send(_ event: OverviewEvent) {
    continuation.yield(event)
  }

  private func askForPermission() throws(OverviewFailure) {
    guard canTakePictures else {
      permissionPrompts += 1
      throw .noScreenRecording
    }
  }
}

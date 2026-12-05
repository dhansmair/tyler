import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinProtocol
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// The overview of every display's workspaces (`Scenario.overview`).
@Suite("Overview")
@MainActor
struct OverviewScenarios {
  private func makeScenario(config: Config = Config()) async -> Scenario {
    await Scenario.overview(config: config)
  }

  @Test func showingItHandsOverEveryDisplaysWorkspaces() async throws {
    let scenario = await makeScenario()

    #expect(await scenario.command("overview show") == .message("overview shown"))

    let scene = try #require(scenario.overview.shown.last)
    #expect(scene.rows.map { $0.cards.map(\.number) } == [[1, 2, 3, 4], [5, 6, 7, 8]])
    #expect(scene.rows.map { $0.cards.filter(\.isCurrent).map(\.number) } == [[1], [5]])
    let parked = try #require(scene.rows[0].cards[1].windows.first)
    #expect(parked.id == WindowID(3))
    #expect(scenario.isParked(3), "the window stays parked")
    #expect(FakeDisplays.main.visibleFrame.contains(parked.frame), "shown in its slot")
  }

  @Test func toggleShowsItThenHidesIt() async {
    let scenario = await makeScenario()

    await scenario.command("overview toggle")
    #expect(scenario.overview.isShown)
    await scenario.command("overview toggle")

    #expect(!scenario.overview.isShown)
    #expect(scenario.overview.hidden == [nil])
    #expect(scenario.focused == 1, "the keys go back to the window that had them")
  }

  @Test func showingItTwiceOrHidingItWhenItIsntShownChangesNothing() async {
    let scenario = await makeScenario()

    #expect(await scenario.command("overview hide") == .message("the overview isn't shown"))
    await scenario.command("overview show")
    #expect(await scenario.command("overview show") == .message("the overview is already shown"))
    #expect(scenario.overview.shown.count == 1)
    #expect(scenario.overview.hidden.isEmpty)
  }

  @Test func pickingAWorkspaceSwitchesToItAndClosesIntoItsCard() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")

    scenario.overview.send(.picked(2))
    await scenario.runUntilQuiet()

    #expect(scenario.overview.hidden == [2])
    #expect(scenario.shown == [2, 5])
    #expect(scenario.focused == 3)
    #expect(scenario.isParked(1) && scenario.isParked(2))
  }

  /// The zoom into the card is the switch: the windows don't slide behind it as well, which
  /// would go on after the overview has closed.
  @Test func pickingAWorkspaceSwitchesWithoutASlide() async {
    let scenario = await Scenario.overview(animates: true)
    await scenario.command("overview show")
    scenario.windowSystem.clearRecordedCalls()

    scenario.overview.send(.picked(2))
    await scenario.runUntilQuiet()

    #expect(scenario.windowSystem.nudges.isEmpty)
    #expect(scenario.shown == [2, 5])
    #expect(scenario.isParked(1) && !scenario.isParked(3))
  }

  @Test func pickingAWorkspaceOnTheOtherDisplayFocusesIt() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")

    scenario.overview.send(.picked(5))
    await scenario.runUntilQuiet()

    #expect(scenario.overview.hidden == [5])
    #expect(scenario.focusedDisplay == 2)
    #expect(scenario.focused == 4)
  }

  /// A pick is a command: it cancels the wait for a focus on a parked window (here Cmd-Tab to
  /// window 3 just before), which would otherwise bring that window's workspace in after it.
  @Test func aPickCancelsAPendingFocusOnAParkedWindow() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")
    scenario.harness.windowSystem.send(.focused(WindowID(3)))
    await scenario.harness.settle()

    scenario.overview.send(.picked(5))
    await scenario.runUntilQuiet()

    #expect(scenario.shown == [1, 5])
    #expect(scenario.focused == 4)
  }

  @Test func pickingTheCurrentWorkspaceGivesItTheKeysBack() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")
    scenario.windowSystem.clearRecordedCalls()

    scenario.overview.send(.picked(1))
    await scenario.runUntilQuiet()

    #expect(scenario.overview.hidden == [1])
    #expect(scenario.shown == [1, 5])
    #expect(scenario.focused == 1)
  }

  @Test func dismissingItLeavesTheWorkspacesAsTheyWere() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")

    scenario.overview.send(.dismissed)
    await scenario.runUntilQuiet()

    #expect(scenario.overview.hidden == [nil])
    #expect(scenario.shown == [1, 5])
    #expect(scenario.focused == 1)
  }

  @Test func whatIsPickedAfterItClosedIsIgnored() async {
    let scenario = await makeScenario()
    await scenario.command("overview toggle")
    await scenario.command("overview toggle")

    scenario.overview.send(.picked(2))
    await scenario.runUntilQuiet()

    #expect(scenario.shown == [1, 5])
    #expect(scenario.overview.hidden == [nil])
  }

  @Test func anotherCommandClosesIt() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")

    await scenario.command("window move-to-workspace 2")

    #expect(scenario.overview.hidden == [nil])
    #expect(scenario.isParked(1))
  }

  /// erwind took the keys for the overview; a command that focuses nothing itself mustn't leave
  /// them with erwind.
  @Test func aCommandThatClosesItGivesTheKeysBack() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")
    scenario.windowSystem.clearRecordedCalls()

    await scenario.command("layout next")

    #expect(scenario.overview.hidden == [nil])
    #expect(scenario.focused == 1)
  }

  @Test func withoutScreenRecordingItAsksAndShowsNothing() async {
    let scenario = await makeScenario()
    scenario.overview.canTakePictures = false

    let response = await scenario.command("overview show")

    #expect(response == .error(OverviewFailure.noScreenRecording.description))
    #expect(scenario.overview.permissionPrompts == 1)
    #expect(await scenario.command("overview hide") == .message("the overview isn't shown"))
  }

  @Test func withTilingOffItIsRefused() async {
    let scenario = await makeScenario()
    await scenario.command("tiling off")

    #expect(await scenario.command("overview show") == .error(Refusal.tilingOffText))
    #expect(scenario.overview.shown.isEmpty)
  }

  @Test func focusDoesntFollowTheMouseUnderIt() async {
    var following = Config()
    following.mouse.focusFollows = true
    following.mouse.gapResize = false
    let scenario = await makeScenario(config: following)
    await scenario.command("overview show")
    scenario.windowSystem.clearRecordedCalls()

    await scenario.movePointer(to: CGPoint(x: 1300, y: 600))

    #expect(scenario.windowSystem.focusCalls.isEmpty)
  }

  @Test func stoppingErwindClosesIt() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")

    await scenario.stop()

    #expect(scenario.overview.hidden == [nil])
  }
}

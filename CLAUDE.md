# erwin

A personal window manager for macOS, written in Swift. It replaces AeroSpace and Amethyst for one specific workflow:

- **xmonad-style tiling.** Each workspace is an ordered *list* of windows with a clear prev/next and a master (the first window). Typical use is two windows side by side, or one on the left and two stacked on the right. New layouts must be easy to add.
- **Workspaces side by side in a row**, like pages. You move left and right between them, and the view snaps to one. Each physical display has its own row.
- **Server plus CLI.** `erwind` runs in the background and owns all window state. `erwin` is a small client that sends one command and prints the reply. Hotkeys are not built in: bind keys to `erwin` commands with skhd, Karabiner or Raycast.

Windows are controlled through the macOS Accessibility API (no SIP changes). Workspaces work by parking the windows of inactive workspaces just past an edge of their display that touches no other display (the right edge, or the left one if a display lies to the right), and switching slides horizontally: macOS won't let a window leave through the top or bottom of the screen (measured; see `Parking` and `devdocs/macos-behaviour.md`). Nothing slides onto another display: on a display with a neighbour beside it, switches are instant.

**Terms:** a *display* is a physical screen; a *workspace* is one page of a display's row of workspaces. Don't use "monitor" for a screen, in code or docs (AppKit's event monitor API keeps its name). `docs/manual.md` (Concepts) defines the user-facing terms.

## Status

**Keep this section current.** Whenever a feature is complete or its state changes (built, unit tested, checked against real windows, dropped), update it in the same commit.

Every feature in `docs/manual.md` is built and unit tested, and most are in daily use on real windows; the strip layout is **experimental** (`devdocs/strip-layout.md`: its state; its bugs and open questions are issues labelled `strip`; keep it current when the strip changes). The latest release is in `CHANGELOG.md`; how a release is made is in `devdocs/design.md` (Releases). 0.2.0 was released before a run of the testing catalogue; that run is in `devdocs/test-runs/0.2.0.md` (six rows fail, each with an issue). 0.2.1 was checked only on the rows its fixes touch (`devdocs/test-runs/0.2.1.md`). 0.3.0 had a full run (`devdocs/test-runs/0.3.0.md`): one row fails (DISP-TILE) and nine weren't run. 0.4.0 ran the 19 rows its changes touch (`devdocs/test-runs/0.4.0.md`), the first run partly in a tart VM: all pass, DISP-TILE included; it found #125 (fixed) and #127. 0.5.0 renamed tyler to erwin and ran 13 rows (`devdocs/test-runs/0.5.0.md`), 12 in a tart VM: 11 pass; WIN-TABS fails on Move Tab to New Window (#151) and BAR-CLICKS on the Mac (#152), both known issues of the release. 0.5.1 ran the 6 rows its changes touch (`devdocs/test-runs/0.5.1.md`), on the Mac, mostly with posted keys and mouse events: all pass, WIN-TABS (#151 fixed) and BAR-CLICKS (#152 fixed) included. 0.6.0 adds the `float`, `hstack` and `vstack` layouts; its run (`devdocs/test-runs/0.6.0.md`) records their two rows, LAYOUT-FLOAT and LAYOUT-STACK, both passing on the branch builds that added them, the other rows not run. Native tab groups are done: a group tiles as one window (#114), with `window focus next-tab`/`prev-tab` (#138) and `focus.tabs = "within"` (#141), which makes `window focus next`/`prev` walk tabs too; their rows ran in the VM for 0.5.0. Since #155 what a tab change did is decided from the app's states, not from the order of its notifications, checked by traces recorded on real apps (`live-check ax-events --trace`) and replayed at every split of a burst; WIN-TABS passes with it in Ghostty and Finder on macOS 27 (Merge All Windows is seen at the next click, #160); not run in TextEdit, Terminal or the macOS 26 VM. A window its app doesn't list gives up its slot (`isUnlisted`), so a wrong guess about tabs costs a reshuffle, not an empty slot: built and unit tested, used through the same run; a restored Ghostty group's hidden tab wasn't reproduced on real windows. The `float` layout (no window tiled; each floats and parks with its workspace) is built and unit and scenario tested; LAYOUT-FLOAT passed on real windows (#180), apart from a swipe, a modifier drag and a display beside another, which weren't run. The `hstack` and `vstack` layouts (every window side by side, or above each other) are built and unit and scenario tested, mouse resizing and moves included; LAYOUT-STACK passed on real windows (`devdocs/test-runs/2026-12-05-stack-layouts.md`), apart from the modifier, a swipe and a display beside another; an app's minimum width can outgrow an hstack's columns (Safari at four windows on a laptop display). The overview of the workspaces (`erwin overview show|hide|toggle`: every display's workspaces as cards with pictures of their windows, taken with ScreenCaptureKit; it opens as a camera zooming out of the current workspace, a three-finger swipe up opens it as far as the fingers go and down closes it, the current workspace has a border, and a sideways swipe or `workspace focus` moves between workspaces while it is shown) is built and unit and scenario tested, and was used on real windows while it was built; its catalogue rows (OVERVIEW-*) haven't run yet. Next: `devtools/e2e`, running the catalogue's automated rows.

Where things are written down:
- `devdocs/architecture.md`: the target architecture (the layers from input to effects, ErwinCore's bounded contexts and which way their dependencies point, the rules), with a diagram, and how far the code is from it. Read it before adding a type, a folder or a dependency between parts.
- `devdocs/design.md`: the design decisions and why. Add a decision when it is made.
- `devdocs/macos-behaviour.md`: what macOS was measured to do (parking limits, display changes, event taps). Record new measurements there.
- `devdocs/macos-vm.md`: running erwin in a macOS VM (setup with `devtools/vm-setup`, input from the host, `tart exec`) and what was measured there.
- `devdocs/testing-strategy.md`: the three layers of tests (unit, scenario, end to end) and where a new test goes. Read it before writing a test.
- `devdocs/testing-catalogue.md`: the end-to-end catalogue, what to run on real windows before every release; `devdocs/test-runs/` holds each run.
- GitHub issues are the only list of bugs, limitations and what isn't built, labelled `bug`, `limitation`, `enhancement`, `question`, `unchecked` and `strip` (`gh issue list --label bug`, `gh issue view <n>`). No page in the repository lists them, so there is nothing to keep in step: a new one gets an issue with a label, and a commit that fixes one says `Fixes #<n>`. A limit that will stay, a fact of the design, goes in the manual (Limits).
- `devdocs/focus.md`: what focus should do and which real situations each rule exists for, each with its test. Read it before changing how erwin reacts to a focus.
- `devdocs/delays-and-heuristics.md`: every timer and rule of thumb, why it is there and what it is based on. Update it when one changes.
- `devdocs/REFACTORING.md`: the ranked refactoring and performance backlog.
- `docs/`: for users. `docs/manual.md` is the manual (concepts, running erwind, the config file and the command reference); `install-from-source.md`, `layouts.md`, `features.md`, `keybindings.md` and `troubleshooting.md` sit beside it. Keep them in step when behaviour, settings or commands change.
- `plans/`: the plan for each piece of work still to do, git-ignored (local working notes, not published); delete a plan once its work is done and its lasting decisions are in `devdocs/design.md`. Keep plans there, not in `~/.claude`.

## Layout

```
Sources/
  ErwinRuntime/  erwin as a running program: ErwinLog, Paths (the socket, log, state and config files), ErwinVersion; ErwinCore doesn't depend on it
  ErwinCore/     the domain, pure, a folder per feature:
    Windows/, Displays/, Geometry/  what everything builds on: window types and Placement; display types and DisplayArrangement (numbers, neighbours, parking edges); geometry helpers
    Layouts/       the protocols, LayoutStates and LayoutKind in Layout.swift; a folder per layout with the layout and its state (Tall/TallLayout.swift, Tall/TallLayoutState.swift); what tall and grid share in Columns/; the strip, the only ScrollingLayout, in Strip/
    Workspaces/    Workspace (the ordered tiling list; the view of a scrolling layout in Workspace+View), WorkspaceRow, DisplayRows (a row per display, workspace homes, the focused display), WorkspaceSync (which windows each workspace holds), ScrollDirection, the command arguments (what commands talk about: ListTarget, WorkspaceTarget, DisplayTarget and the like, which the wire protocol carries)
    Placement/     where tiling puts each window on its display: Parking, TilingSnapshot (slots, windows in view, parking spots), Workspace+Parking, Reconciler (which windows are off from where they should be)
    Swipe/         the trackpad swipe: SwipeRecognizer (touches to travel), SwipeSession (where the windows go and where the swipe settles), OneEuroFilter, Snap
    Drag/          DragSession: what dragging a tiled window previews and what dropping it does (an arrival on another display, a resize, a move to another place)
    Pointer/       what the pointer is over and may do: PointerCheck, PointerFocus, a modifier+click or drag (ModifierKeys, ModifierGesture, ResizeEdges), a press in a gap (GapGrab)
    Motion/        animation tracks and easing, and the motion decided ahead: SlidePlan (a workspace switch), ScrollPlan, ViewScroll and ViewSnapshot (a scrolling layout's view), all giving a Transition
    Overview/      the overview of the workspaces: OverviewScene (each display's cards and the windows in them), OverviewLayout (where cards and miniatures go), OverviewStyle, OverviewZoom (a row at each step of the zoom between the display and the overview); its swipes, OverviewSwipe and OverviewRowSwipe, are in Swipe/
    Diagnostics/, Lifecycle/ (SavedState, the restart handover)
  ErwinConfig/   Config and its sections, ConfigSource, the TOML parser and writer, SampleConfig (docs/erwin.toml built in, through the symlink in Sample/); above the domain, which it parses the file into
  ErwinProtocol/ what erwind and its clients agree on: Wire/ (requests, responses, ServerStatus, Unix sockets) and Indicator/ (IndicatorSnapshot and the Indicator protocol: what every menu bar item is given)
  ErwinServer/   server logic around the @MainActor WindowManager, a folder per feature:
    Manager/       WindowManager (start, stop, the window events, `handle`), the controllers' shared types (Effect, Decision, Refusal, ControllerContext), running effects (+Effects: also laying out, focusing the current workspace, restoring original frames) and the command entries (+Commands: also beginCommand); the slide, swipe or drag in progress and how each ends in Interaction.swift
    Input/         WindowEventInterpreter: what a window event means (a move, a focus that is erwind's own echo, a window closed, lists that may have changed)
    Tiling/        TilingController: the tiling commands (retile, focus, swap, float, close, tiling on|off) and reconcile (the lists after a window event)
    Model/         Model (the rows, the bookkeeping, whether tiling is on), WindowRegistry, WindowBookkeeping (floated windows, windows that have been on a workspace), keeping the lists in step with the windows and app assignments (SyncController)
    Motion/        the slide (Slide, +Slide), WindowMover (the one place that moves and focuses windows, with the original frames and the windows crossing to another display), Animator, Throttle (pacing steps), Debounce (acting once things are quiet: the pointer at rest, the displays settled)
    Workspaces/    WorkspaceController: switching workspaces with a slide, sending windows to another one, a focus change bringing a workspace into view; putting windows back (+Workspaces)
    Displays/ (DisplayController: the display commands, the displays settling, `window list`; display focus on the Model; following display changes), Layouts/ (LayoutController: the layout, ratio and strip size commands), Overview/ (OverviewController: `erwin overview`, a pick in it)
    Swipe/         SwipeController (how a swipe begins and where it settles); the swipe in progress (Swipe) and its pacing (+Swipe)
    Drag/          DragController (when a drag starts, its preview, following a resize, the drop; with the modifier too), the drag in progress (Drag) and its pacing (+Drag, +ModifierDrag)
    FocusFollowsMouse/  FocusFollowsMouseController, waiting for the pointer to rest
    GapCursor/     GapHover: the resize cursor over the gap under the pointer, and when it is checked again
    Pointer/       the pointer's events, each handed to its feature
    Config/        ConfigController (`config get|set`, what a new config changes), reading the file for `config reload`; Indicator/: menu bar updates; Diagnostics/: `erwin debug`; Lifecycle/: the restart handover
    IPC/           IPCServer, CommandRouter
    Ports/         the protocols in front of macOS (WindowSystem, PointerInput, WindowStacking, …) and the events they speak
  ErwinIndicators/ the menu bar items behind the Indicator protocol: pure models (TextTitle, IndicatorMenu, WorkspaceMap), unit tested, and thin AppKit classes (TextIndicator, MapIndicator, IndicatorGroup, the shared MenuBuilder)
  ErwinPlatform/ real macOS code, a folder per port with its real implementation `Mac<Port>` and what only it uses: WindowSystem/ (MacWindowSystem: all apps; AppConnection: one app, its windows, notifications, moves and step queue; AppTabs and TabGroups: its native tab groups, one window per group; AXBridge: the typed AX calls; AXClient and WorkspaceClient: the dumb seams over AX and NSWorkspace), PointerInput/ (MacPointerInput and the event taps: TrackpadGestureListener for swipes, PointerMoveListener for the pointer's moves, MouseButtonInterceptor for drags with the modifier), DisplayProvider/ (NSScreen), WindowStacking/ (the window under the pointer), AccessibilityGate/, GapCursor/ (the window that shows the resize cursor over a gap), LayoutNotice/ (the brief notice naming a layout just chosen), Overview/ (MacOverviewPresenter, its panels and view, WindowCapture: the windows' pictures), TextEditor/ (Open config: EditorLaunch, a pure choice of the editor and the terminal, and TextEditor, which carries it out); the window system is unit tested through AXClient and WorkspaceClient, and EditorLaunch on its own, the rest isn't, so keep it thin
  ErwinClient/   argv parsing, response formatting, IPC client
  erwind/        server executable (thin)
  erwin/         CLI executable (thin)
devtools/      live-check: checks against real windows (see .claude/skills/live-check); erwin-use: switch between installs; install-swiftlint: the SwiftLint CI pins; vm-setup: a tart VM set up for erwin (devdocs/macos-vm.md); demo-video: the scripted part of the README's video; site-keyframes: writes the homepage's animation from its step table
site/          the homepage: static HTML and CSS, the animation in pure CSS, its keyframes written by devtools/site-keyframes (change its step table, not the keyframes), and one script for the menu bar clock; published to GitHub Pages by .github/workflows/pages.yml
Tests/         one test target per library (ErwinRuntimeTests, ErwinCoreTests, ErwinConfigTests, ErwinProtocolTests, …) that mirrors its sources: `<Type>Tests.swift` or `<Type>Tests+<Aspect>.swift` beside where `<Type>.swift` is (ErwinCoreTests/Layouts/Tall/TallLayoutTests+Resize.swift); ErwinScenarioTests holds the scenario tests, a folder per feature of ErwinServer (`Drag/SwapScenarios.swift`); ErwinTestSupport holds what the server test targets share (the fakes, `ManagerHarness`)
```

Keep the executables thin. Logic goes in the libraries, and anything that touches macOS (AX, NSScreen, timers) goes behind a protocol so tests can use fakes.

## Commands

```bash
make build     # swift build
make test      # swift test with the flags below; use this, not plain `swift test`
make test-unit / make test-scenario   # one layer of tests (devdocs/testing-strategy.md)
make test-scenario FILTER=WorkspaceSwitch   # only the tests whose name matches; works with all three
make install   # release build, copied to ~/.local/bin (docs/install-from-source.md)
make format    # swift format over the whole tree, in place
make lint      # swift format lint and swiftlint (with TOOLCHAIN_DIR set) over the whole tree
make check     # lint and test: what the pre-commit hook checks
devtools/erwin-use [brew|local|main|<folder>]   # which install `erwin` is, and restart erwind from it
```

- **Use `make test`.** The Makefile adds the flags the Command Line Tools need for Swift Testing and its macro plugin; `plugin for module 'TestingMacros' not found` means they were missing. A Claude Code hook (`.claude/hooks/guard-swift-test.sh`) refuses a bare `swift test`; for a few tests, pass `FILTER`.
- **Run the pieces by hand:** `.build/debug/erwin start` (log in `~/.erwin/erwin.log`), then `.build/debug/erwin window list`. After `make build`, run `erwin restart`: a running `erwind` keeps the old code. Restart keeps every window where it is; `stop` puts windows back. `ERWIN_SOCKET=/tmp/x.sock` uses another socket.
- **Accessibility permission** goes to `Erwin.app`, or to the terminal that runs a bare `erwind`; which build runs which is in `docs/install-from-source.md` and the manual (Running erwind). **Never suggest switching off or removing that grant while `erwind` runs**: macOS can then stop all input until a forced restart (`devdocs/macos-behaviour.md`, "Events and taps"). Say `erwin stop` first.
- **`erwind` tiles your windows as soon as it has permission.** Stopping it puts every window back; a crash or `kill -9` leaves other workspaces' windows parked until the next `erwin start`. `erwin tiling off` leaves windows alone.
- **Use `main`, not `master`, in Swift identifiers.** SwiftLint's `inclusive_language` rule rejects `master`. The CLI and wire format still say `master` (`ListTarget.main = "master"`).
- macOS has no `timeout`. To bound a command that might hang, use `perl -e 'alarm N; exec @ARGV' <command>`.
- **Install SwiftLint with `devtools/install-swiftlint`**, not Homebrew: it puts CI's version, the portable build, in `~/.local/bin`, while Homebrew's formula needs a full Xcode where it has no bottle (a new macOS). Without full Xcode, plain `swiftlint` crashes looking for sourcekitd; `make lint` and the pre-commit hook set `TOOLCHAIN_DIR=/Library/Developer/CommandLineTools`.
- **swift-format owns layout.** Where SwiftLint rejects what the formatter produces, turn that check off in `.swiftlint.yml`; don't write the code around it. SwiftLint keeps what a formatter can't check. Its complexity limit (10) and 5-parameter limit apply: group parameters into a struct rather than splitting logic arbitrarily. A Claude Code hook (`.claude/hooks/format-and-lint-swift.sh`) formats each Swift file after an edit and lints it as the pre-commit hook will, so a file or type grown past the length limits shows at the edit, while the change is still small to move.
- **Pre-commit** (`.pre-commit-config.yaml`) is installed in `.git/hooks`. Every commit is checked for conflict markers. One that touches Swift files also formats them, then runs format lint, SwiftLint and the tests, and is blocked at the first that fails. A commit blocked by formatting leaves the formatted files in the working tree: stage them and commit again. Don't bypass it with `--no-verify`.
- **CI** (`.github/workflows/check.yml`) runs `make check` in a fresh checkout on a macOS runner only when asked: on a PR labelled `run-check` (`gh pr edit <n> --add-label run-check`; every push runs it again while the label is there, and removing it skips it), or by hand (`gh workflow run check --ref <branch>`). Otherwise its `check` is skipped, which counts as passed, so a PR doesn't wait for a runner: hosted macOS runners are often queued for long, and the pre-commit hook runs the same checks. It uses the SwiftLint that `devtools/install-swiftlint` pins: change the pin there, and run it locally, when SwiftLint changes.

## Design principles

These guide every change: modularity, abstraction, grouping what belongs together, separation of concerns, with code sliced by feature. When a change would break one, restructure instead, or say why not. `devdocs/architecture.md` shows the structure they add up to.

**Every change fits the architecture, fixes included.** Before writing one, check where it goes in `devdocs/architecture.md`. If it doesn't fit as the architecture stands (it needs a new port, layer or bounded context, a dependency that points up, a decision outside its controller, or a change to the architecture itself), stop and discuss how to implement it with the maintainer first. A quick fix that doesn't fit is the start of strapped-on code.

- **Input, intent, update, effects.** Every input (a request, a window event, a gesture, a display change) is turned into an intent in domain words; one controller per feature handles it, updates the model and returns effects; the shell carries them out. A controller decides, it doesn't move windows.
- **Desired state, reconciled.** The model is projected to the frame each window should have, and only what differs from what macOS reports is moved. Echoes of erwind's own moves are filtered where inputs are interpreted, in one place.

- **Slice by feature.** Code that changes together lives together: a feature's types, its state and its tests sit in one folder (as `Sources/ErwinCore/Layouts/Tall/` and its tests do), not spread by kind (all models here, all handlers there).
- **One type per file, named after it**, so the file tree is an index of the types: `DisplayTarget` is in `DisplayTarget.swift`, a feature's extension of it in `DisplayTarget+Feature.swift`. The folder groups a family of types. A private helper type is nested in the type that uses it. Its tests are `DisplayTargetTests.swift` (or `DisplayTargetTests+Aspect.swift`) at the mirrored path in `Tests/`; scenario tests, which drive `WindowManager`, are in ErwinScenarioTests instead, named after the behaviour and in the folder of their feature (`Displays/MoveToDisplayScenarios.swift`). SwiftLint (`file_name`, `one_declaration_per_file`) and `devtools/check-test-paths` check this.
- **Every piece of state has one owner.** Mutable state is `private` to the type that owns it. Others change it through that type's methods, which say what they do (`slide(to:)`), never through its fields. "Internal so the extensions can reach it" is a sign the state needs an owner.
- **Separate deciding from doing.** Decisions are pure values in ErwinCore (`SlidePlan`, `ScrollPlan`, `Snap`, `PointerCheck`), unit tested without fakes; the server carries them out. One place in the server moves and focuses windows; only ErwinPlatform talks to macOS.
- **Dependencies point one way.** `WindowManager` composes the parts and connects them. A part never holds a reference back to `WindowManager` or to a part above it: it is handed the shared model it needs (`inout` to change it) and returns what happened. In ErwinCore, a context imports only the contexts below it (windows and displays, then Tiling, then Placement, Motion and the rest; see `devdocs/architecture.md`); an import that would point up means a type is in the wrong place. SwiftLint's custom rules in `.swiftlint.yml` reject the common cases.
- **A new feature is a new type, not another `extension WindowManager`.** It is a controller in its own folder, with its decisions in ErwinCore. What stays `extension WindowManager` is the feature's input handling and pacing, never a decision.
- **One name per concept, the one users see.** Code uses the words of `docs/` (a display is a display, not a monitor). Rename when the two drift apart.
- **Name a type after its responsibility, not its technology.** Only the lowest layer, whose responsibility is a technology, is named after it (`AXBridge`, `AXClient`). A port's real implementation is `Mac<Port>`, its fake `Fake<Port>`; the ports live in `ErwinServer/Ports/`, and ErwinPlatform has a folder per port.
- **Abstractions earn their place.** A protocol needs two real implementations or a test seam. Prefer concrete `final class`es and structs, and keep the hot paths (each frame of a slide or swipe, each pointer move) free of existentials and allocation.

## Coding guidelines

@devdocs/coding-guidelines.md

## Testing notes

- **Test at the lowest layer where the bug could show** (`devdocs/testing-strategy.md`): a unit test for one decision, a scenario test (`Scenario`) for a behaviour seen from outside the server, real windows only for what macOS decides.
- All tests use Swift Testing (XCTest isn't available without Xcode).
- Don't block in `read()` on Swift concurrency's cooperative pool in tests. A task-group version of the concurrent-clients test failed most runs; plain threads pass. The cause is suspected, not verified.
- A test that writes more than the socket buffer (~8 KB) on the same thread that later reads will deadlock.
- Test socket paths must stay short (macOS limit ~104 bytes), so use `/tmp/erwin-<id>.sock`, not `$TMPDIR`.
- The raw Accessibility and `NSWorkspace` calls can't be unit tested (they need a live GUI and permission), so they sit behind `AXClient` and `WorkspaceClient`, dumb one-to-one seams: test the window system above them against `FakeAXClient` and `FakeWorkspaceClient` (`Tests/ErwinPlatformTests/WindowSystem/`), and what macOS itself does with the catalogue in `devdocs/testing-catalogue.md`.
- **Scenario tests start from a `Scenario`** (`Tests/ErwinScenarioTests/Scenario.swift`): a context, an input, what the user sees. A test that needs what a `Scenario` can't give (the permission loop that erwind's main runs, a state file from an older erwind, no pointer input) says why and builds the manager with `ManagerHarness`, as the server's unit tests that need a manager do (`Tests/ErwinTestSupport/`, with the fakes, `settle()` and the list and frame helpers; it is a plain target, so it can't import Testing, and its declarations are `package`). Don't copy setup into a suite. `settle()` must stay `@MainActor`: a nonisolated version yields off the main actor and never lets the manager's event pump run.
- **Check real windows with the `live-check` skill** (`devtools/live-check`): window stacking, the menu bar item, where macOS really puts a window, and a replay of the slide. Use it after changing anything that moves windows, and to run the rows of `devdocs/testing-catalogue.md`.

## Working mode

- **Work in small increments.** One self-contained change at a time (a fix, one slice of a feature, a doc update), each building, tested and documented on its own; one pull request per fix, feature slice or backlog item.
- **Refactor behind tests.** Before a refactoring, add tests for any behaviour it touches that the tests don't clearly cover, in a commit of their own, so the refactoring commit changes no test (only setup). Check that each new test can fail: break the guarded code on purpose, see the test fail, and put the code back. `devdocs/REFACTORING.md` is the backlog.
- **Review a feature once it works.** When the last increment of a feature (or a fix that took several) is in, re-read everything its branch changed (`git diff main...HEAD`) against the design principles below: a decision that ended up in the server instead of ErwinCore, the same code written twice, state without one owner, names that no longer fit what a type does, comments the code already says. Do the small finds right away, each as its own refactoring commit behind the tests, and put larger ones in `devdocs/REFACTORING.md`. The feature isn't done until this pass is. Features built one increment at a time drift: each step looks fine alone, and only the whole diff shows what to tidy.
- **One commit per increment**, made as soon as it is done and the checks pass, with a message that says what changed and why. Don't bundle unrelated changes. If the working tree already holds other changes (the user's, or an earlier increment's), keep them out of the commit.
- **Every change reaches `main` through a pull request** (see Pull requests); `main` takes no direct pushes. The maintainer reviews and merges code. **A pull request that changes documentation only** (Markdown in `docs/`, `devdocs/`, `CLAUDE.md`, the README, the changelog; no code, tests, config or tools) the agent merges itself, without waiting for a review.
- **The pre-commit hook stashes unstaged changes but not untracked files**, so it compiles new files that belong to a later commit. When committing part of the tree, set those aside first with `git stash push -u -- <paths>`.

- **Nothing about anyone's personal setup.** The repository is public. Code, comments, tests, docs, plans and commit messages describe a setup in general terms ("an external display above the built-in one", "the Dock on the left"), never the developer's own: no display models, no machine paths or account names, no tools only one person runs. Never write down what was on screen: window and tab titles, document names, page contents, the windows someone had open (log lines and `erwin window list` output included; the coding guidelines keep titles out of the log for the same reason). App names stay where they explain a behaviour ("Firefox refuses the parking spot"). Give the reason for a decision, not "the user said" or "the user found". Measurements stay, with the setup described generically. No hook checks this: read your diff and commit message for it before committing.

## Fixing a bug

A fix built on a guessed cause gets in the way once the real cause turns up, and a fix put where it was easiest to write ends up strapped on. In #43, a retry for stale Accessibility elements was written before the cause was known (the lock screen, already recorded in `devdocs/macos-behaviour.md`), and the screen lock reached nine files before it got a port of its own. So:

- **Diagnose first.** Find the cause and the evidence for it before writing a fix: the log, `erwin debug`, a repro. Look up the conditions involved (sleep, the lock screen, displays, an app that doesn't answer) in `devdocs/macos-behaviour.md` and the GitHub issues, closed ones included. When the evidence can't tell the possible causes apart, the first commit adds what tells them apart (a log line, a measurement), and the maintainer reproduces with it; the fix comes after.
- **Then find where the fix belongs, before writing code.** The plan (in `plans/`), and later the PR description, answers: which layer owns the decision; which existing port or type gives the facts it needs, or which new one and why; which controller decides and which effects it returns; which files change, and why each. Many files for one small fact means the fact has no home yet: give it one (a port, a type) instead of threading it through. `devdocs/architecture.md` is the map. If the fix doesn't fit it, discuss the approach with the maintainer before writing it (see "Every change fits the architecture" above).
- **Then the fix, test first.** The regression test follows from the confirmed cause and fails before the fix.
- **A bug only macOS shows is fixed once the check on real windows passes.** The fix may reach `main` before that: its PR says the fix is unverified and uses `Refs #<n>`, not `Fixes`, so the issue stays open until the check passes.

## Pull requests

- **Work on a branch in a worktree:** `git worktree add -b <kind>/<name> ../erwin-<name> main`, with `fix/`, `feature/`, `refactor/` or `docs/` as the kind. The main checkout stays on `main`, so no other agent and not the maintainer is moved to another branch. If the main checkout has a `local.mk` (git-ignored), copy it into the new worktree (`cp local.mk ../erwin-<name>/`): without its `SIGN_ID`, `make build` there makes no signed `Erwin.app`, and an `erwind` restarted from that build needs the Accessibility permission again.
- **Keep a PR small and focused:** one fix, one feature slice or one backlog item. A feature too big for one review lands in several PRs, each working on its own. Merge `main` into the branch when it moves.
- **Open it as a draft early** (`gh pr create --draft`), so parallel work can see it. Mark it ready once `make check` passes, the review pass is done (see "Review a feature once it works"), and, for anything that moves windows, the check on real windows has passed or the description says it hasn't (see Fixing a bug); it then waits for review. Ask for CI (`run-check`) when a fresh checkout is worth it: a change to the build, the Makefile, `Package.swift` or the toolchain, or a commit the hook didn't check.
- **The description carries the reasoning:** the problem; for a fix, the cause and its evidence; where the change sits in the architecture, and why there; the tests; what was checked on real windows and what wasn't. The reviewer shouldn't have to rebuild it from the commits.
- **Review it yourself first:** run the `code-review` skill on the branch and deal with what it finds before asking for a review.
- **PRs are squash merged, so don't rewrite a branch for tidiness.** The squash leaves one commit on `main`, so a branch keeps its commits as they came, detours included. The PR's title and description become that commit's story; put `Fixes #<n>` in the description.
- **Restack a stacked PR by rebasing, once the PR below it is squash merged.** `main` then holds the lower branch's changes under a new hash, and merging `main` into the upper branch conflicts wherever the upper branch changed the lower one's files. Replay only the upper branch's own commits onto `main` instead: `git fetch origin`, then `git rebase --onto origin/main <lower tip> <kind>/<name>`, where `<lower tip>` is the lower PR's last commit (`gh pr view <lower PR> --json headRefOid -q .headRefOid`, which works after its branch is deleted). Check `git diff origin/main...HEAD` shows only the upper PR's work, run `make check`, then `git push --force-with-lease origin <kind>/<name>` and set the PR's base to `main` (`gh pr edit <n> --base main`). This is the one case for a force-push; `.claude/settings.json` asks before each one. Restack the next PR up the same way when this one is merged.
- **One outward action per Bash call.** Run each push and each `gh` write in a call of its own, apart from local work: a permission check that blocks one refuses the whole command, and the local steps with it.
- **Push with the branch named**, from the worktree: `git push -u origin <kind>/<name>` (later `git push origin <kind>/<name>`). `.claude/settings.json` allows exactly these for the four kinds, so they run without asking; a bare `git push`, or `git -C <path> push`, matches no rule and asks.
- **Only the maintainer merges code,** with "Squash and merge". The agent stops at a ready PR. A documentation-only PR the agent opens ready (not as a draft), checks its diff for personal details, and merges itself (its `check` is skipped unless asked for, which counts as passed): `gh pr merge <n> --squash --delete-branch`, then the steps below. `Fixes #<n>` closes the issue on merge. After the merge: `git pull` in the main checkout, then `make build` and `erwin restart` there, so the `erwin` on the PATH and the running `erwind` are `main`'s; then remove the worktree and the branch, locally and on GitHub.

## Parallel agents

Two agents often work in this repository at once (for example one on a feature, one on the refactoring backlog), sharing one machine, one checkout of `main` and one running `erwind`. What has worked:

- **Claim before starting.** Before working on a `devdocs/REFACTORING.md` item or a feature, check the open PRs (`gh pr list`) and `plans/` for overlap, and say which files the two pieces of work share. Claim the work by opening its draft PR, titled after the item.
- **Each agent works in its own worktree** (see Pull requests). Two agents in one checkout get in each other's way: the pre-commit hook stashes the other agent's unstaged edits while it checks (and a write meanwhile can make the stash pop conflict), it compiles the other agent's untracked files, and edits to the same file get mixed into one commit. Never switch the main checkout to another branch: that changes files under whoever works there.
- **Builds in a worktree don't update the `erwin` on the PATH**, which is usually the main checkout's `.build/debug/erwin`. Don't remove a worktree while its agent may still be running in it. If the running `erwind` was started from a worktree, `make build` and `erwin restart` from the main checkout before removing it: its binary lives in the worktree. After a PR merges, the other agent rebases and re-reads the files that changed before editing them.
- **A squash merge gives new hashes.** After a PR is squash merged, `git branch -d <name>` may say the branch is "not fully merged" although every commit is there. Check with `git diff <name> main` before using `-D`.
- **One `erwind` at a time.** `erwin restart` starts the `erwind` next to the `erwin` you run, so a restart from a worktree replaces the shared one (and a restart from `main` replaces the worktree's). An older build can't read a state file that names a newer layout and starts afresh, which can leave windows parked: go back with `erwin stop` from the newer build, then `erwin start` from the older one. The same goes for a newer state file version. Agree before restarting `erwind` for a live check.

## Agentic engineering

The erwin development team wants to continuously improve the agentic engineering setup,
including harness engineering, guardrails, hooks, and automation.

The goal is maintaining code quality and resilience, and streamlining the workflow.

**Proactively offer tips and best practices.** When you notice a moment where a better harness
would have helped - a hook that would have caught something, a `CLAUDE.md` line that would have
prevented a wrong turn, a task worth splitting across parallel agents, a skill or subagent worth
defining, a plan worth writing first - say so briefly, in-line with the work. Don't wait to be
asked, and don't let it swallow the actual task.

Name the concrete trigger (what went wrong or nearly did) and the specific fix, and offer to
implement it. Not "use a hook", but "that `backend.` import slipped through; a rule would catch it - want me to add it?"

Harness pieces get added one at a time, when the need is felt - never inherited as a wall of config.

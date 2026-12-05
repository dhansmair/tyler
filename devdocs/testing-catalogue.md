# Testing against real windows

The end-to-end catalogue: what to run on real windows before every release, and after changing
anything the rows touch. The logic behind every row is already covered by a scenario test (the
last column; suites in `Tests/ErwinScenarioTests/<Feature>/`, unit tests in their mirrored
folder). A row is here only for what the fakes can't show: what macOS does with erwind's calls
(`testing-strategy.md`, "Where a test goes"). The catalogue says what to run, not what ran: each
run is written down in `test-runs/` (see "Recording a run"). What a check measured goes into
`macos-behaviour.md`.

## Automated first

Every row is meant to run without a person, in `devtools/e2e`: driven by `erwin` commands,
AppleScript, `open`, posted keys (`live-check key`) and posted mouse events, and checked with
`erwin window list --json`, `erwin debug windows` and `live-check`. A row that needs a person says
`yes` in the **Manual** column; its action says what the person does. Only what can't be posted
or read back is manual: trackpad gestures (macOS has no public way to post them), plugging
displays and the lid, sleep, unlocking the screen, the Accessibility grant, a setting that needs a
logout, what the menu bar looks like (reading it needs Screen Recording), and another user
account.

When a way is found to automate a manual row, its `yes` goes. Until `devtools/e2e` exists, the
automated rows are run by hand too, with `live-check` for what it can read.

**Why** says what only real macOS shows:

| Why | What |
|---|---|
| AX | whether an Accessibility call (a move, a raise, a focus, the close button) does what it says, and the notifications an app sends |
| clamp | where macOS lets a window go: parking at an edge, minimum sizes, character cells, a shorter display |
| tap | whether an event tap sees the event, and what the press lands on |
| timing | a real app's speed: animations, slow and hung apps |
| macOS | what macOS does by itself: focus after a close, cmd-tab, display changes, sleep, Spaces |
| menu bar | what AppKit shows in the menu bar |
| process | the executables, files on disk, permissions, launching |

A row's context is the setup it needs (the heading of its table). A run without that setup (a
second display, the lid) skips the row and says so.

Escape hatches while checking: `erwin tiling off` brings every window back; `erwin stop` puts
every window where it was before erwind moved it. Act on windows by their id
(`erwin window list`), never on whichever window happens to be focused, and leave windows that
aren't part of the check alone.

## Start and stop

One display, `tall`, a few windows on two workspaces.

| Manual | Id | Action | Expected | Why | Logic in |
|---|---|---|---|---|---|
| | LIFE-START | `erwin start` with windows open | They tile: one on the left, the rest stacked on the right, the menu bar and the Dock left out | AX | WindowEventScenarios |
| | LIFE-DETACH | `erwin start` in a new terminal window, then close that window | erwind keeps running | process | |
| | LIFE-STOP | `erwin stop` with windows parked on other workspaces | Every window is back where it was before erwind moved it, parked ones included | AX | RestoreScenarios |
| | LIFE-RESTART | `make build`, `erwin status`, `erwin restart`, with a window floated and a workspace in the strip | `status` warns that the binary is newer; after the restart every window is on its workspace and in its slot, the strip keeps its view and sizes, and nothing moved | AX | RestartScenarios, StripScenarios |
| | LIFE-KILL | `kill -9` erwind with windows parked, `erwin start`, `erwin stop` | `start` tiles the parked windows again; `stop` then leaves them in view | AX | RestoreScenarios |
| | LIFE-SLOW-APP | `erwin restart` while an app with a parked window is stopped (`kill -STOP`, `kill -CONT` 1.5 s later) | The window is missing from the list, then back on its workspace and in its slot, unmoved | timing | RestartScenarios |
| | LIFE-CONFIG | Start with a broken config file; fix it; change `gaps.inner` in the file and `erwin config reload`; break it again and reload | The start logs the error and uses the defaults; the reload retiles with the new gaps; the broken reload is an error and moves nothing | process | ConfigReloadScenarios |
| | LIFE-CONFIG-EDIT | `erwin config edit` with `$EDITOR` set to a script that changes the file, and without a terminal | The editor runs in place and the config reloads after it; without a terminal, the file opens as with Open config | process | |
| yes | LIFE-LOCKED | A job that waits for the lock, then runs `erwin start` (see below the table); lock the screen; unlock | erwind waits, and tiles once unlocked | macOS | WindowAccessScenarios |
| yes | LIFE-LOCKED-RESTART | A job that waits for the lock, then runs `erwin restart`, with a workspace in the strip; lock the screen; unlock | Every window is back on its workspace and in its place, nothing moves, and `erwin stop` still puts them back | macOS | RestartScenarios |
| yes | LIFE-PERMISSION | After a new login, `erwin start`; then `erwin stop`, switch the terminal's Accessibility off, `erwin start` | `status` reports `access sees the windows`; without the grant, the start fails with the fix | process | WindowAccessScenarios |
| yes | LIFE-INSTALL | `make install`, `erwin restart` from `~/.local/bin` | Every event tap works (a swipe, focus follows mouse, a modifier drag) without a new permission prompt | process | |
| yes | LIFE-APP | With a code-signing identity: `make install SIGN_ID=<identity>`, `~/.local/bin/erwin start`, turn on `Erwin.app`; then `make install` of a changed build and `erwin restart` | The dialog appears and `Erwin.app` is listed; `start` copies the app into `~/Applications`, and Spotlight finds Erwin; once on, erwind tiles by itself; the update copies the new build, restarts without a new prompt and nothing moves; every event tap works | process | DaemonControllerAppTests, DaemonControllerInstalledAppTests |
| yes | LIFE-APP-ADHOC | Without `SIGN_ID`: `make install`, `~/.local/bin/erwin start`, turn on `Erwin.app`; then `make install` of a changed build and `~/.local/bin/erwin restart` | The update puts every window back, `restart` says why, the dialog appears and `Erwin.app` is listed once, switched off; once on, every window is back on its workspace and in its slot | process | DaemonControllerAdHocAppTests, RestartOntoAnotherGrantScenarios |
| yes | LIFE-APP-SWITCH | `erwin restart` from an erwind under the terminal's grant onto `Erwin.app`, and back (`make install` without `SIGN_ID`, `erwin restart`) | Each time the old erwind puts its windows back first and `restart` says why; once the new one has its grant, every window is back on its workspace and in its slot, the other workspaces' windows parked | process | DaemonControllerAppTests, RestartOntoAnotherGrantScenarios |
| yes | LIFE-FRESH | A fresh clone on another user account, following the README word for word | It builds, installs, asks for the grant and tiles | process | |

For the locked rows, start the command from a job that waits for the lock rather than from a
timer, which the person may miss:

```sh
until ioreg -n Root -d1 | grep -q '"IOConsoleLocked" = Yes'; do sleep 0.5; done; sleep 3; erwin start
```

Never switch the grant off while erwind runs: macOS can then stop all input until a forced
restart (`macos-behaviour.md`, "Events and taps").

## Windows and apps

One display, `tall`.

| Manual | Id | Action | Expected | Why | Logic in |
|---|---|---|---|---|---|
| | WIN-OPEN-QUIT | Open a window; quit an app with several windows | The new window goes in after the focused one; all of the quitting app's windows leave | AX | WindowEventScenarios |
| | WIN-NEW-PROCESS | Open two windows of a terminal that starts a process for each window, by its shortcut (posted keys); `window swap` | The new window has the focus, and the swap moves it | macOS | NewWindowFocusScenarios |
| | WIN-KINDS | TextEdit in the background: `make new document` by AppleScript; File > Open; a Save panel | The document tiles; the Open panel floats; the Save panel shows as `dialog` and floats | AX | WindowEventScenarios |
| | WIN-STATES | Minimize, fullscreen and float a window, then undo each | `window list` flags `min`, `full`, `floated` and `focused`, with sensible `SLOT` values; the rest retile; undoing brings it back | AX | WindowEventScenarios |
| | WIN-HIDE | With an app on two workspaces beside other windows: Cmd-H, then bring it back from the Dock and with Cmd-Tab; hide it, go to a third workspace, bring it back; `erwin restart` and `erwin stop` while it is hidden | The others retile across its slot at once, and `window list` flags `hidden`; each window comes back to its own workspace and place, parked if that isn't on screen, and the focused one brings its workspace into view; macOS focusing a parked window after the hide isn't followed; `stop` puts it back | AX | HiddenAppScenarios |
| | WIN-MIN-SIZE | Tile System Settings and a terminal | Each ends where expected (System Settings keeps its minimum size, the terminal snaps to its cells), and `window list` shows the real frames | clamp | |
| | WIN-BY-HAND | Move and resize a floated window with the mouse | `window list` shows its new frame | AX | WindowEventScenarios |
| | WIN-CLOSE | `window close` on a tiled and a floated window, with tiling off, and on an edited TextEdit document | Each closes and the rest retile; the edited document asks to save and stays listed until it closes | AX | CloseWindowScenarios |
| | WIN-CLOSE-QUIET | Close the last window of an app that quits with it (Calculator, or Find My), then `window swap` | The closed window's slot goes at that command | AX | |
| | WIN-CLOSE-FOCUS | Close a window whose app has another window on a parked workspace | erwind stays on the current workspace (#12) | macOS | |
| | WIN-CLOSE-NEXT | Close the focused master of three windows of one app, the third focused last, with `window close`, the close button and cmd-W; then quit an app whose window sits between two of another app | The window that took the closed one's place gets the focus each time, not the app's pick (#126) | macOS | FocusSuccessorScenarios |
| [Window](manual.md#window) | WIN-TABS | In Ghostty and Finder, beside another window: open two tabs; select each by click and by keyboard; `window move-to-workspace` and back; close the shown tab; Move Tab to New Window; Merge All Windows, then click into the group; go full screen and back | The group keeps one slot throughout, nothing jumps or swaps, and the hidden tabs never get a slot of their own; the whole group moves; the moved-out tab is tiled as a new window; the merged window gives up its slot at the click; `window list` lists one window per group | AX | TabGroupScenarios |
| | WIN-NEXT-TAB | In Ghostty with three tabs, beside another window: `window focus next-tab` three times, then `prev-tab` three times; click another app, then `next-tab`; hold the key bound to `next-tab` so it repeats | Each tab is shown in turn in the group's slot, with keyboard focus; past the last tab the next window is focused (a group on its first tab), past the first the previous one (a group on its last tab); with another app in front, the group comes forward on the next tab, and the focus ends on the tab shown (not on the one hidden); a repeating key walks the tabs in order, none skipped | AX | TabFocusScenarios |
| | WIN-FOCUS-WITHIN-TABS | With `focus.tabs = "within"` (`erwin config set focus.tabs within`), in Ghostty with three tabs beside another window: `window focus next` five times, then `prev` five times; `window focus master` | `next` and `prev` walk every tab and window as `next-tab` and `prev-tab` do; `master` focuses the first window without changing a tab | AX | FocusWithinTabsScenarios |
| | WIN-SLOW-LAUNCH | Cold-launch a slow app; bring an app that ran out of attach attempts to the front | Its windows tile; the late one attaches when it comes to the front | timing | |

## `tall`, three windows

One display unless the action says otherwise.

| Manual | Id | Action | Expected | Why | Logic in |
|---|---|---|---|---|---|
| | TALL-COMMANDS | `window focus next\|prev`, `window swap next\|prev\|master`, `layout next`, `layout ratio`, `window float on` and `off` (each twice), `workspace retile`, `tiling off` and `on` | The focus and the raise reach the right window, and the frames are those of `docs/layouts.md`. `tiling on` puts every window of every workspace on the current one (`manual.md`): put the others back after | AX | TilingCommandScenarios |
| | TALL-ANIM | `window swap` between master and stack several times in a row; close a window (`window close` and its close button), minimize one, float one; all again with `animations.swap` and `animations.retile` at `0` | The windows slide and resize into their new slots without dropped frames (the `finished` lines at `info`); at `0` they jump | timing | SwapAnimationScenarios, RetileAnimationScenarios |
| | TALL-FLOAT | `window float on` and `off` on the only window of a workspace, on the right one of two side by side, and on the top right one of three in `tall`; all again with `animations.retile` at `0` | Floated, the window slides 30 points toward the middle, shrinking by 60 points at both ends only along a side it spanned, and no edge lines up with a tiled window; the others slide into place with it; tiled again, it slides back into its slot, in the place in the list it had; at `0` they jump | AX | FloatAnimationScenarios, FloatPlaceScenarios, FloatedFrameTests |
| | TALL-RESIZE | Drag the main window's right edge, and the edge between stacked windows; `erwin restart` | The dividers move live and the dragged window snaps into its slot on release; the restart keeps the stack heights | timing | MouseResizeScenarios |
| | TALL-MOVE-DRAG | Drag a stacked window by its title bar over the others and drop it; sweep across several windows; drop in a gap; drag across the column divider; in `full`; all with `animations.drop` at its default `0` and at `250` | The windows make room at the slot under the pointer, animated; on release the dragged window goes into its slot (back into its own outside the tiled area) and the ones in between shift: at `0` they jump, at `250` they slide; a gap keeps the preview; the divider moves a window between the sections; in `full` nothing moves | tap | MoveByDragScenarios, DragPreviewAnimationScenarios, DropAnimationScenarios, MainSectionDragScenarios |
| | TALL-DRAG-SMALL | Drag System Settings, a window its app keeps smaller than its slot, by its sidebar | The preview shows and the drop moves it | tap | MoveByDragScenarios |
| | TALL-MODIFIER | Option-drag a window; Option-right-drag in each quarter of a window, in `tall` and the strip; both on a floated window; Option+click, Option+right-click, Option+double-click; press over the desktop and the menu bar; let go of Option mid-drag; press during a slide | Moves and resizes follow the pointer; a floated window moves and resizes freely; the clicks reach the app; nothing is grabbed over the desktop or the menu bar; the interceptor is armed only while Option is held (the log at `debug`) | tap | ModifierDragScenarios |
| | TALL-GAP | With `gaps.inner` set: drag the vertical gap, the gap between stacked windows, a gap under a floated window, where gaps cross; click in a gap; move the pointer into and out of gaps on every display and Space, during a slide and a drag | The vertical gap moves the ratio, the other gap the heights, the focus stays; the floated window gets its press; nothing where gaps cross; a click does nothing; the resize cursor shows over gaps only, goes during a slide and stays during a drag | tap | GapResizeScenarios, GapCursorScenarios |
| | TALL-FFM | With focus follows mouse on: rest the pointer on each window; on an empty workspace on another display (it gets the focus); sweep quickly across; switch workspaces with the pointer still; rest on a parked sliver, a float over a tiled window, an open menu, an auto-hidden Dock; drag a divider | A rest focuses the window under it; a sweep focuses nothing; a still pointer keeps its focus; a sliver switches no workspace; the float gets the focus; menus stay open | tap | FocusFollowsMouseScenarios |

## `grid`

| Manual | Id | Action | Expected | Why | Logic in |
|---|---|---|---|---|---|
| | GRID-FRAMES | `layout set grid` with 4, 5 and 9 windows | The frames of `docs/layouts.md`, gaps included, every window on screen (`live-check stacking`) | clamp | GridScenarios |
| | GRID-MOUSE | On the built-in and an external display: resize a column edge with the mouse and with the modifier; move a window by drag; focus follows mouse | The grid follows the edge; the windows in between shift on a move; the focus follows | tap | MouseResizeScenarios, MoveByDragScenarios |

## `float`

| Manual | Id | Action | Expected | Why | Logic in |
|---|---|---|---|---|---|
| | LAYOUT-FLOAT | `layout set float` with three windows; move and resize them by hand and with the modifier; switch workspaces and back, once by swipe; open a new window; `layout set tall`; again in `float`, switch away and `erwin restart`, then back; on a display with a neighbour beside it | Choosing `float` moves nothing; each window stays where it is put and comes back there after a switch, a swipe and a restart; a new window stays where it opened; `tall` tiles them in list order; beside a neighbour the switch is instant and nothing shows on the other display | clamp | FloatLayoutScenarios |
| | LAYOUT-STACK | `layout set hstack` with three windows, then four in a terminal and a browser; drag the edge between two, and the gap with `gaps.inner` set; drag a window onto another slot; again in `vstack`; `erwin restart`, then each stack again | Side by side, then above each other, in list order; each app fills its slot or `window list` shows the width or height it kept; both windows by a dragged edge or gap follow, the others stay; a dropped window takes the slot and the ones between move along; each stack's sizes come back after the restart and apart from the other's | clamp | StackScenarios, MouseResizeScenarios, GapResizeScenarios |

## Strip (experimental)

| Manual | Id | Action | Expected | Why | Logic in |
|---|---|---|---|---|---|
| | STRIP-SCROLL | `layout set strip` with more windows than fit; `window focus next` to the end and back; `window size quarter`, `half`, `full` | The view scrolls to the focused window and the rest wait parked; a `full` window after a `half` one shows its first half at the right edge; scrolling back brings every window back | clamp | StripScenarios |
| | STRIP-DOCK | With the Dock on the left, scroll windows out on the left | They stop beside the Dock, park at the right edge (`strip-layout.md`) and come back | clamp | StripScenarios |
| | STRIP-QUARTER-MIN | `window size quarter` on System Settings and its neighbour | No window overlaps another; `window list` shows the real frames | clamp | |
| | STRIP-CLICK | Click a parked window's sliver, and the partly visible window | Each scrolls into view | tap | StripScenarios |
| | STRIP-SIDE | Beside a display on the right, scroll windows out | The partly visible window parks instead | clamp | StripScenarios |

## Layout notice

| Manual | Id | Action | Expected | Why | Logic in |
|---|---|---|---|---|---|
| | NOTICE-SHOW | `layout next`, then several times quickly; `layout set` with the layout already set | The name shows in the middle of the focused display for about 0.75 s and fades, in the system's look, light or dark. Quick repeats show one notice with the latest name, then one fade. The focused window keeps the focus | The look and the fade are AppKit's and the window server's | `MacLayoutNotice` |
| | NOTICE-POINTER | While it shows, `debug at` at its middle, and a click there | The window beneath is on top, grab and focus as without the notice, and the click reaches that window | Only the window server shows what is under the pointer | `MacWindowStacking` |
| | NOTICE-OFF | `config set layouts.notice false`, then `layout next` | No notice | Scenario tests cover the decision; this checks the file's setting end to end | `LayoutController` |

## Overview

| Manual | Id | Action | Expected | Why | Logic in |
|---|---|---|---|---|---|
| | OVERVIEW-SHOW | Two displays, windows on two workspaces of each (one parked, one floating); `overview show` | Each display shows its row of workspaces below the menu bar, which stays visible; every window at its slot, the parked ones too, a little apart, with its real contents; the wallpaper behind, lightly blurred; the current workspace of each display has a border. It zooms out of the current workspace, the other workspaces coming in through the display's edges, nothing crossing onto the other display; its first frame is the screen as it was, shadows and corners included | The pictures and the look are ScreenCaptureKit's and the window server's | `MacOverviewPresenter`, `OverviewScene` |
| | OVERVIEW-PICK | Click another workspace's card; then show it again and type a workspace's number on the other display | The card zooms in while that workspace comes into view behind it; the focus goes to its focused window, on the other display for the number | Clicks and keys reach erwind's panel only on real input | `MacOverviewPresenter`, `OverviewController` |
| | OVERVIEW-CLOSE | Show it, press Esc; show it, click beside the cards; show it, run `workspace focus next` from a hotkey, then `window swap next` | Esc and the click zoom back into the current workspace and give its window the keys back; `workspace focus` switches behind the overview and moves the border, which stays open, with its pictures unchanged and none grey; `window swap` closes it into the workspace the border is on | Keyboard focus moves between apps only on real windows | `MacOverviewPresenter`, `OverviewController` |
| | OVERVIEW-SAFE | Show it; press Cmd-Option-Esc; move the pointer over a window behind it; swipe | Force Quit opens above the overview; focus doesn't follow the pointer; the windows behind it don't slide | The window levels are the window server's | `OverviewPanel` |
| | OVERVIEW-SWIPE | Mission Control on four fingers; swipe up slowly with three fingers, stopping and going back a little on the way, then down; a short swipe up; a quick short flick up; a sideways swipe that drifts up at its start; a swipe down with the pointer over another workspace's card; then `config set gestures.overview false` and swipe up | The overview follows the fingers both ways, starting from the screen as it is without a jump, and settles shown or closed when they lift; the short one falls back, the flick opens it; the drifting swipe switches workspaces without opening it; down closes into the current workspace, not the card under the pointer; with the setting off, nothing | A real trackpad gives the touches; the VM's swipes have none | `SwipeRecognizer`, `OverviewController` |
| | OVERVIEW-ROW-SWIPE | Two displays; show the overview; with the pointer on one display, swipe sideways slowly by about one workspace and lift; a short sideways swipe; a flick; then Esc | The border follows the fingers along that display's row only; past halfway or on the flick it settles on the next card and that workspace comes into view behind the overview at once; the short one goes back; Esc closes into the workspace the border is on and gives it the keys | A real trackpad gives the touches | `OverviewRowSwipe`, `OverviewController` |
| | OVERVIEW-PERMISSION | With Screen Recording off for erwind, `overview show` | It fails with what to do, and macOS lists erwind under Screen & System Audio Recording | The permission is macOS's | `WindowCapture` |

## Workspaces

One display, `tall`.

| Manual | Id | Action | Expected | Why | Logic in |
|---|---|---|---|---|---|
| | WS-SWITCH | `workspace focus next\|prev\|<n>` many times, an empty workspace included; `window move-to-workspace` with and without `--follow`; open a window after a switch; all again with a floated window on the workspace, moved by hand first, on a display with and without a neighbour beside it, and Cmd-Tab to it while it is parked | Each switch slides and ends with the right windows in view; parked windows stay hidden at the edge; an empty workspace leaves no parked window focused; the new window opens on the current workspace; the floated window parks and comes back where it was put; Cmd-Tab brings its workspace into view | clamp | WorkspaceSwitchScenarios, WorkspaceAnimationScenarios, MoveToWorkspaceScenarios, FloatedWindowSwitchScenarios |
| | WS-CMD-TAB | cmd-tab to the app of a parked window (posted keys) | Its workspace comes into view | macOS | MoveToWorkspaceScenarios |
| | WS-TILING-OFF | `tiling off` with parked windows | Every window is in view and the screen is usable | clamp | WorkspaceSwitchScenarios |
| | WS-APPS | With `apps.<app>.workspace` set: a new window of the app, running and cold-launched; one opened with `open -g`; `erwin restart` with the app frontmost | The window lands on its workspace and the view follows; the background one stays parked; after the restart every window is still on the workspace it was on | macOS | AppAssignmentScenarios |

## Swipes

One display.

| Manual | Id | Action | Expected | Why | Logic in |
|---|---|---|---|---|---|
| yes | SWIPE-SWITCH | A full, a slow and a short three-finger swipe; a four-finger swipe | The full and slow swipes switch smoothly; the short one goes back; the four-finger one does nothing (a vertical one shows the overview: OVERVIEW-SWIPE) | tap | SwipeScenarios, SwipeRecognizerTests |
| yes | SWIPE-STRIP | Swipe across a strip | The windows follow the fingers, the partly visible one too | tap | StripSwipeScenarios |
| yes | SWIPE-SLOW-APP | Swipe, on workspaces and across a strip, with a slow app (Firefox) on screen | The windows keep up with the fingers | timing | |

## Two displays, one above the other

| Manual | Id | Action | Expected | Why | Logic in |
|---|---|---|---|---|---|
| | DISP-TILE | `erwin start`; switch workspaces on each display | Each display has its own row; parked windows stay on their display; commands act on the focused display, and the menu bar items follow it | clamp | DisplayTilingScenarios, FocusedDisplayScenarios |
| | DISP-COMMANDS | `window move-to-display [--follow]`, `workspace move-to-display`, between displays of different heights | The windows arrive in their slots, at the full height of the display they are on | clamp | MoveToDisplayScenarios, MoveWorkspaceToDisplayScenarios |
| | DISP-DRAG | Drag a window onto the other display, by its title bar and with the modifier; across `tall`'s column divider there; with `animations.drop` at `250` | The preview shows on the other display, and the drop slides the window into its slot there, in the section under the pointer, its size changing on the way without being cut short | tap | DragAcrossDisplaysScenarios |
| yes | DISP-SWIPE | Swipe on each display | The display under the pointer switches | tap | SwipeUnderPointerScenarios |
| yes | DISP-UNPLUG | Unplug the external display; plug it back in | Every window finds its place; the external display's workspaces wait parked and come back | macOS | DisplayChangeScenarios |
| yes | DISP-SLEEP-UNPLUG | With the screen locked as the Mac sleeps: unplug the external display while it sleeps, wake it, unlock | Every window is tiled, `erwin debug windows` lists none untracked, and the log has no `window forgetting` lines | macOS | DisplayChangeScenarios |
| yes | DISP-LID | Close and open the lid; a long sleep in which the external display drops off | Every window finds its place | macOS | DisplayChangeScenarios |

## Displays side by side

| Manual | Id | Action | Expected | Why | Logic in |
|---|---|---|---|---|---|
| | SIDE-PARK | Switch workspaces on each display | Each display parks at a free edge, nothing crosses onto the other display, switches are instant | clamp | DisplayTilingScenarios, WorkspaceAnimationScenarios |
| yes | SIDE-SPACES | The same with "Displays have separate Spaces" on | The same | macOS | |
| | SIDE-THREE | The same with three displays | The same | clamp | |

## Menu bar

| Manual | Id | Action | Expected | Why | Logic in |
|---|---|---|---|---|---|
| yes | BAR-CLICKS | Click a map thumbnail (after a move onto it); right-click the map and pick Reload config, Open config (also with no config file) and Quit erwin; open the text item's menu | The click switches; the menus open under their item and each entry does what it says | menu bar | IndicatorScenarios |
| | BAR-TEXT | Switch workspaces and layouts; `[indicators.text]` and `[indicators.map]` `enabled` with `erwin config reload`; `tiling off` | `live-check menubar` reads the text following each change; each item hides and shows; `tiling off` hides the map | menu bar | IndicatorScenarios, ConfigReloadScenarios |
| yes | BAR-LOOKS | The map for `tall` with 1–3 windows, `full` and the strip, through `window focus next`, `layout ratio` and a mouse resize; 10 workspaces; light and dark menu bars | The map matches `erwin window list` and follows each change; empty workspaces are faint; 10 workspaces fit; it reads in both menu bars | menu bar | WorkspaceMapTests |

## Hung apps

| Manual | Id | Action | Expected | Why | Logic in |
|---|---|---|---|---|---|
| | HUNG-SLIDE | `kill -STOP` an app with a window on a workspace, switch to it and back several times; `kill -CONT`, wait 5 s, switch | Each AX call to it stalls 1 s, not about 6 s; for the next 5 s switches don't wait for it (`app skipping started`, no 1 s placement in the slide lines); after the pause its windows move again | timing | |

## Recording a run

Each release run is written to `devdocs/test-runs/<version>.md` (a run between releases, to
`<date>-<what>.md`):

```markdown
# 0.2.0

- Date: 2026-11-02
- macOS: 26.7
- Build: <commit>
- Displays: the built-in display, an external display above it
- Skipped contexts: displays side by side, three displays

| Id | Result | Notes |
|---|---|---|
| LIFE-START | pass | |
| DISP-LID | fail | #51 |
| SIDE-PARK | skipped | no display beside |
```

Every row of the catalogue appears, as `pass`, `fail` or `skipped`. A failure blocks the release
or links the issue it is known as. Describe the setup in general terms, never the developer's own
(CLAUDE.md, "Nothing about anyone's personal setup").

# What macOS does

Measured with `devtools/live-check` on macOS 26.7 (Apple silicon), October 2026, unless noted.
These facts are why erwin parks and slides the way it does (`design.md`); they are hard to find in
Apple's documentation. Re-measure after a major macOS update, and record new findings here with the
macOS version and the setup described in general terms.

## Where a window may go

- **A window must overlap its display's visible frame (Dock excluded) by at least 1 point
  horizontally.** `x = visibleMaxX − 1` and `x = visibleMinX − width + 1` are accepted; anything
  further out is pulled back to 40 points inside. With the Dock on the left, the left limit leaves
  a 56-point strip of the window beside the Dock.
- **Vertically, macOS clamps in both directions.** A position above the menu bar lands just below
  it; one below the screen lands at `maxY − 32`. So a window can't slide out through the top or
  bottom, which is why erwin's slide is horizontal.
- **A display without the menu bar still keeps a strip clear at the top** (30 points measured on an
  external display). Maximised windows there stop below it.
- **`NSScreen.visibleFrame` is only right once the process has created `NSApplication.shared`**;
  before that it reports the whole display.
- **A position write can be lost on a window crossing displays.** A new terminal moved from the
  built-in display to the external one above it stayed at the position of the write before, with
  the size asked for, 1 window in a dozen or so (macOS 26.7.2, 2026-10-31, opening several in a row).
  What loses it isn't known. Going to a wider display, the width can also stop at the old display's
  right edge: asked for 2548 at x = -299, a window got 2099, ending at x = 1800 (#74). A second write
  gives the frame asked for, so `WindowMover` writes it again when a crossing window didn't land.
- **A window that crosses onto a shorter display is cut to that display's height** and keeps that
  size when it comes back. Another reason nothing slides onto a neighbouring display.
- **A window that reaches past the bottom of its display onto the display below is clamped when it
  shrinks to just above that edge.** With the bottom edge asked for within about 25 points above
  the display's (23 points clamped, 33 not), macOS puts it 63 points onto the display below
  instead; asked for higher up, the window gets the size asked for. A window already at that line
  seems not to shrink at all. A window that lies on its display shrinks as asked, and growing it
  stops at the display's edge. So a window that reaches past the edge (moved before it was
  resized, or rounded up by a terminal) can't shrink into a slot at the bottom of the display:
  `MacWindowSystem.setFrame` first moves it up so it doesn't reach past its new frame. Measured
  2026-10-12 on a terminal window at the bottom of an external display above the built-in one,
  with `live-check resize`.
- **Dialogs are accepted anywhere**, even past the edges, and their position isn't reported back.
  They aren't tiled, so this doesn't matter for parking.
- **Some apps enforce a minimum size** (System Settings: 723 × 470) and terminals snap to character
  cells, so a window may not fill its slot exactly. Ghostty 1.3 rounds a height set through AX up
  to the next whole row, even with `window-step-resize` off (asked for 630 points it took 640, for
  643 it took 662), so a bottom window can reach a few points past its display.

- **While the screen is locked, the Accessibility API reports no windows**: an `erwind` started
  then found none (`erwin window list`: "no windows", `erwin debug windows`: 0 windows), while the
  window server still listed every one (`live-check stacking`). Seen 2026-10-13 on macOS 26.7,
  checked with `ioreg -n Root -d1 | grep IOConsoleLocked`.

## Window kinds

Measured 2026-10-14 on macOS 26.7, with TextEdit and a probe that read each window's role,
subrole, title-bar buttons and whether its size can be set:

| Window | Subrole | Full screen button | Close, minimize | Size settable |
|---|---|---|---|---|
| Untitled document made by AppleScript while TextEdit is in the background | `AXDialog` | yes | yes | yes |
| The same documents once TextEdit has been frontmost | `AXStandardWindow` | yes | yes | yes |
| A document opened from a file | `AXStandardWindow` | yes | yes | yes |
| The About window | `AXDialog` | no | yes | no |
| The Open panel (File > Open) | `AXStandardWindow` | no | no | yes |
| Outlook's reminder popup (measured 2026-10-27) | `AXStandardWindow` | no | yes | no |

- **The subrole changes when the app first becomes active**, with no notification erwind hears, so
  a kind read from the subrole once stays wrong. The buttons are there from the start (read
  0.3 s after the window appeared).
- **The normal windows of the other apps checked** (a terminal, an editor, browsers, Office apps,
  an Electron app) all have close, minimize and full screen buttons and a size that can be set.
  `WindowKind.classify` relies on that. Not measured: windows of apps whose green button only
  zooms (an option of several terminals and editors) presumably lack the full screen button
  while they can be resized, so a missing button alone doesn't make a dialog.

## Native tabs

Measured with Ghostty, Finder and TextEdit on macOS 26.7, November 2026, with tiling off, recording
the Accessibility notifications and the window server's list side by side (now
`devtools/live-check ax-events`). Ghostty, Finder, TextEdit and Terminal again on macOS 27.2,
November 2026, with tiling on, recorded with `ax-events --trace` and replayed, settled at every
point a burst can be split at, in `MacWindowSystemTests+<App>TabTraces.swift` (the macOS 26
sequences, transcribed, in `+TabTracesMacOS26.swift`). The apps behave alike except where said.
The points on hidden tabs' frames, tabs shown while parked and Ghostty's
focus after a new tab were measured in Ghostty with tiling on, which still tiles each tab as a
window of its own ([#114](https://github.com/dhansmair/erwin/issues/114)).

- **Each tab is a window, and `AXWindows` lists only the selected one.** The selected tab has an
  `AXTabGroup` child with one `AXTabButton` per tab. A hidden tab keeps its window number and stays
  in the window server's list, off screen, and nothing is destroyed when it is hidden.
- **Selecting a tab sends `AXMainWindowChanged` and nothing else**, with no
  `AXFocusedWindowChanged`, the same from the keyboard (`cmd+1`, `cmd+shift+]`, `ctrl+tab`), the
  menu or a click. If the tab being shown has another frame than the one it replaces, it first
  moves or resizes to that frame, in the same millisecond.
- **Hidden tabs that have been shown keep the group's frame.** A tab that hasn't been shown since it
  joined the group keeps the frame it had (see Merge All Windows below). Once erwind writes frames
  to hidden tabs they differ too, which is why showing a tab moved it in the first recording.
- **A hidden tab's frame doesn't matter.** Writing it changes nothing on screen, and it is
  replaced when the tab is shown.
- **A new tab sends `AXMainWindowChanged`, then `AXWindowCreated`,** in the same millisecond, and
  the new tab has the group's frame. Finder sends `AXFocusedWindowChanged` first as well. On
  macOS 27.2 Finder sends the same three a millisecond apart, not in the same millisecond, and the
  first already reads the new tab with the group's tab count (#153).
- **Closing the selected tab sends `AXMainWindowChanged` for the next tab, then
  `AXUIElementDestroyed`,** in the same millisecond.
- **Merge All Windows sends no notification at all.** `AXWindows` shrinks to the one window that
  holds the group, which gains tabs. The windows that joined it are no longer listed and keep their
  own frames until they are shown, so a joined tab's frame is not the group's.
- **Move Tab to New Window sends `AXMainWindowChanged` for the group, then `AXWindowMoved`,
  `AXFocusedWindowChanged` and `AXMainWindowChanged` for the moved tab, and no
  `AXWindowCreated`.** Both are listed again, and the moved one sits 29 points right of and below
  the group (Finder, TextEdit) or near the top left of the display (Ghostty). On macOS 27.2
  Finder put it near the top left of the display; TextEdit, Terminal and Ghostty near the
  display's left edge, 29 points below the group's top.
- **In full screen the shown tab has no `AXTabGroup` child.** Entering and leaving full screen
  creates a transient window the size of the display, destroyed about 300–500 ms later. Selecting a
  tab in full screen resizes the shown tab to the full screen frame, while hidden tabs keep the
  frame from before; leaving full screen resizes the hidden tabs back.
- **Writing a hidden tab's frame sends `AXWindowMoved` and `AXWindowResized` for it,** although
  nothing changes on screen. When a tab is added, Ghostty also resizes the hidden tabs to the
  group's frame.
- **A tab shown while parked comes back on screen.** It takes the group's frame wherever its own
  frame was, even when that frame was a parking spot.
- **A new tab in Ghostty sends no `AXFocusedWindowChanged`**, so the window an app last reported as
  focused can be a hidden tab.
- **`AXPress` on a tab button selects that tab** in Ghostty, Finder and TextEdit, whether the app is
  in front or not, and sends only `AXMainWindowChanged`. It doesn't bring the app to the front.
- **`AXPress` on a tab of a window that isn't main switches the tab silently**, with no
  notification at all. **A click on it** makes that window main: Ghostty sends two
  `AXMainWindowChanged` and no `AXFocusedWindowChanged` (measured in a VM, macOS 26).
- **Every entry of `AXTabs` is a tab, in the order shown; the selected one has `AXValue` 1.** The
  others have 0, or sometimes no `AXValue` at all (seen on tabs not yet shown, and on Ghostty tabs
  restored from its saved state), so test for 1, not for 0.
- **A window on another Space isn't listed in `AXWindows` either.** With one window of an app full
  screen and another on the desktop Space of the same display, `AXWindows` listed only the full
  screen one, and nothing was destroyed: to `AXWindows`, a window on another Space looks like a
  hidden tab. The window server tells them apart: `SLSCopySpacesForWindows` (SkyLight, private)
  gives a window on another Space its Space, and a hidden tab none; `CGWindowListCopyWindowInfo`
  has both off screen. A window shown on a display's current Space has that Space.
- **Finder makes a short window taller as its tab bar appears.** In a tiled window 312 points
  high, the first new tab opened 320 high at the same top left corner and width, and so did the
  next (measured in a VM, macOS 26). An unconstrained window kept its frame.
- **Terminal moves a window's top up as its first tab bar appears.** It opens the first tab with
  the window's left edge and width but taller, fitted onto the display: a tiled window in the
  bottom half of a display (top 652 points above the display's bottom edge, 640 high) got a tab
  33 points higher and 685 high; one filling the display, 6 points higher and 1410 high. Both
  ended on the display's bottom edge. Later tabs keep the group's frame. Otherwise Terminal is as
  above: one listed window with an `AXTabGroup` of 28 points, `AXTabs` buttons with `AXValue` 1
  and 0, a new tab's `AXMainWindowChanged` then `AXWindowCreated`, a tab selected sending only
  `AXMainWindowChanged`. Measured with `live-check ax-events`, macOS 26 (#146). On macOS 27.2
  the first tab kept the window's top and was 36 points taller (a tiled window 289 high, its tab
  325), and the window it opened over shrank by 9 points as it was hidden.
- **Closing a hidden tab sends nothing about it** to an observer that never registered on it (it
  was never listed, so erwind never saw it): only the shown tab's `AXResized` and `AXMoved`, as
  its tab bar goes (TextEdit, macOS 27.2, a tab closed with AppleScript). A hidden tab that was
  once shown sends its `AXUIElementDestroyed`.
- **An app busy with a new tab can list no windows for a moment.** Finder on macOS 27.2 answered
  `AXWindows` with none, once in a millisecond poll beside a new tab and once in a tab settle of
  erwind's, while its window was open the whole time; whether the read failed or returned an
  empty list wasn't told apart. erwind takes a failed read for no information and reads again.
- **erwind's moves come 4 ms after the notification they answer**, while an app's own moves
  after a tab change come within 1 or 2 ms (TextEdit moving a tab out, macOS 27.2). Recording a
  burst with tiling on mixes the two, so `ax-events --trace` takes frames from the burst's first
  3 ms and records later changes as erwind's placements.
- **A native tab bar is an `AXTabGroup` child of the window, 28 points high.** A tab view is one
  too: TextEdit's settings window has an `AXTabGroup` child 589 points high, whose two panes are
  `AXRadioButton`/`AXTabButton` like native tabs (measured in a VM, macOS 26). The windows of
  Firefox, VS Code, Obsidian and Microsoft Teams, which draw tab bars of their own, have none
  among their direct children. Safari not checked.
- **Ghostty with `macos-titlebar-style = hidden` has no tab groups.** A new tab opens a window of
  its own, with `AXFocusedWindowChanged`, `AXMainWindowChanged` and `AXWindowCreated`, listed in
  `AXWindows` like any window. With `tabs` (tabs in the title bar) the tabs behave as with the
  default style.

## Speed

- **An AX position write takes 1–3 ms.** A slide is limited by the number of windows and by slow
  apps, not by AX itself. An app that doesn't answer blocks the caller up to the messaging timeout
  (erwind sets 1 s).
- **The window list** (`CGWindowListCopyWindowInfo`, on-screen only) takes about 0.6 ms with 50
  windows, and 20–30 ms on the first call in a process.
- **The window under a mouse-down** takes 1–5 ms.
- **What slides, swipes and drags cost** (the `finished` lines at `log.level` `info`; one display,
  workspaces of 1–4 windows of terminals, an editor and browsers; macOS 26.7, October 2026, before
  the speed-ups of October 2026):

  | Interaction | Frames | Longest gap | Per write | Slowest write |
  |---|---|---|---|---|
  | Slide (2–4 windows) | 19–29 of 31 | 16–56 ms | 0.5–1.8 ms | 5–47 ms (a browser, a terminal) |
  | Swipe (quick, 3–4 windows) | 3–7 | 17–35 ms | 1–2.5 ms | 2–9 ms |
  | Resize by an edge or a gap (`tall`, 3 windows) | 9–32 | 110–180 ms | 18–23 ms | 28–43 ms (a terminal) |

  Position writes are cheap, and a slide loses frames to the odd slow write: one browser write of
  47 ms cost a slide 8 of its 31 frames. A swipe step takes its writes plus the throttle's 8 ms,
  about 17–20 ms. Resizing is ten times slower per write: each neighbour gets a full `setFrame`
  (size, position, size, read back), and a terminal reflows on every size change. One resize of
  about 5 s spent 2.2 s in writes on the main thread and brought back 472 window updates, each
  read in full.

  With two writes per neighbour while a resize is in progress (`FrameWrite.inPassing`, no read
  back) a write takes 6–10 ms (14–16 ms with more windows), and a resize gets 2–4 times as many
  steps. A drag's longest gap also counts the time the pointer rested, so it says little.

## Displays that change

- **Display ids and UUIDs stay the same** across unplugging and replugging, clamshell mode, sleep
  and rearranging. UUIDs (`CGDisplayCreateUUIDFromDisplayID`) also survive a reboot.
- **Each change arrives as a burst**: reconfiguration callbacks, a `didChangeScreenParameters`
  notification, more callbacks with their flags, and a second notification about 0.3 s later. One
  second after the last notification, `NSScreen` is current and macOS has finished moving windows.
- **Unplugging** moves the windows of the display that went away onto the remaining one, resized to
  fit (some partly off screen). **Replugging or opening the lid** puts every window back exactly.
- **Clamshell mode** makes the external display the main one at (0, 0); the Dock and the built-in
  display's windows move to it.
- **macOS pulls parked windows back on screen when the displays change**, even on a display that
  stayed. So after every change erwind places every window again.
- **Plugging a display in also sends `activeSpaceDidChange`.**
- **A short sleep and wake** sends only `willSleep`, `screensDidSleep`, `screensDidWake` and
  `didWake`.
- **An external display unplugged while the Mac sleeps** (seen three times, 2026-10-24, macOS 26,
  with the screen locked as soon as the Mac sleeps): the displays change at the full wake and
  settle about a second after the display comes on, while the lock screen is still up. Every
  write to a window then answered `invalidUIElement`, and no app listed any window, as the
  locked screen above predicts; after the unlock every window was listed again (#43).
- **"Displays have separate Spaces"** doesn't change the parking limits above.

## Events and taps

- **Trackpad gestures**: a listen-only `CGEventTap` for gesture events (type 29) gets every touch
  frame, even with 3- and 4-finger swipes assigned to Spaces; `NSEvent(cgEvent:).allTouches()` gives
  finger count and positions. A global `NSEvent` monitor for `.gesture` gets nothing. A 3-finger
  swipe gives 30–55 frames (about 100 per second) and about 0.2 trackpad widths of travel; fingers
  land and lift one at a time, so short blips with other finger counts happen.
- **Pointer moves**: a listen-only tap for `.mouseMoved` sees synthetic moves that a global
  `NSEvent` monitor doesn't. A move with a button held is `mouseDragged`.
- **An active session tap** (`.defaultTap`) on mouse down, dragged and up can swallow events and
  needed no permission beyond the terminal's existing grants. Posting a held click again (marked in
  `eventSourceUserData` so the tap lets it through) works, click count included.
- **A slow tap is turned off** (`tapDisabledByTimeout`, seen with the main thread blocked 1.5 s).
  Turning it back on works, but the press in progress is lost: the app gets the drags and the
  mouse-up without the mouse-down. The callback is told late: in a probe (2026-10-21, macOS 26.7,
  a listen-only `flagsChanged` tap sleeping 1.5 s per event, events posted every 0.5 s),
  `CGEvent.tapIsEnabled` read `false` 2.5 s in, and the `tapDisabledByTimeout` event reached the
  callback about 5 s after that, once the queued events had drained. An erwind whose callback
  turned its gesture tap back on at that event was found, after a wake from sleep, with the
  gesture tap off and nothing more in the log: swipes stayed dead until a restart. erwind now
  checks its taps every 2 s with `tapIsEnabled` instead of waiting to be told.
- **Minimizing** (measured 2026-10-12, macOS 26.7, a terminal window minimized with Cmd-M and
  restored from the Dock, three times): `AXMinimized` already reads `true` when
  `kAXWindowMiniaturizedNotification` arrives, and `false` when `kAXWindowDeminiaturizedNotification`
  does, and stays so 100 and 500 ms later. Reading the attribute at the notification is reliable.
- **Hiding an app** (measured 2026-11-02, macOS 26.7.2, TextEdit hidden with Cmd-H twice and
  brought back from the Dock and with Cmd-Tab, then a hide by process id with System Events):
  - A hide changes nothing a window reports and sends no notification per window: no move, no
    resize, no minimize, no destroy.
  - The app notifications come in this order: `AXApplicationHidden`, the next app's
    `didActivateApplicationNotification`, then `didHideApplicationNotification`, 2 to 10 ms apart.
    `NSRunningApplication.isHidden` could still read `false` at `AXApplicationHidden` (twice of
    three), and read `true` at every `didHideApplicationNotification`.
  - An unhide, the same from the Dock and with Cmd-Tab: the app's
    `didActivateApplicationNotification` first, with `isHidden` still `true`, then
    `AXApplicationShown` and `didUnhideApplicationNotification` 18 to 29 ms later, with `isHidden`
    `false`. The app sends no `AXFocusedWindowChanged`: its focus has to be read at the activation.
  - macOS activates the app used before the hidden one, and focuses that app's window even if it
    is parked (once, in the hide by process id).
  - `CGWindowListCopyWindowInfo` with `.optionIncludingWindow` and the id of a hidden window
    returns an empty list, though `.optionAll` still has the window (#116). So
    `WindowStacking.containsWindow` says a hidden window is gone, before erwind hears of the hide,
    and the parked window macOS focused was declined as after a close.
  - An app launched by an AppleScript `make new document` (TextEdit, not running before) starts
    hidden: `didHideApplicationNotification` comes about 250 ms before its first window is
    reported (2026-11-05). So an app can be hidden from its first window on, without Cmd-H.
  - A window taking frame writes while hidden: `erwin stop` with TextEdit hidden wrote both its
    windows back to their original frames, and both showed there on the unhide (2026-11-05).
- **Revoking Accessibility with an active tap alive can stop all input** (reported on Apple's
  developer forums, threads 844416 and 735204, FB24619068, macOS 15 to 27; seen once here on
  macOS 26.7, not reproduced on purpose): with a `.defaultTap` session tap in place, even one
  passing every event through and getting no `tapDisabled…` event, switching off or removing the
  responsible app's grant leaves the pointer moving but clicks and keys undelivered, until a forced
  restart. Listen-only taps are not affected. Per the reports, removing the entry with `−` leaves
  `AXIsProcessTrusted()` true and posts no `com.apple.accessibility.api` notification; switching
  it off does both. Never try it with an active tap in place on a Mac in use. With erwind's
  interceptor disarmed (no active tap; listen-only taps still in place), revoking the terminal's
  grant left input working, and erwind noticed and removed its taps (2026-10-15, twice).
- **Arming the active tap when the modifier goes down** (measured 2026-10-15, macOS 26.7, a probe
  with a listen-only `flagsChanged` tap that creates a `.defaultTap` mouse tap when Option alone is
  held and invalidates it otherwise, on the main run loop, and a listen-only mouse tap as the
  reference; nothing swallowed):
  - Creating, adding and enabling the tap costs 0.04 ms (median of 1000; rarely about 30 ms),
    removing it 0.02 ms, so arming at every Option press while typing costs nothing to speak of.
  - Idle main thread: the `flagsChanged` callback runs 0.56 ms after the event (median, max
    1.05 ms) and the tap is live 0.89 ms after it (p90 1.17 ms). 49 of 51 Option-clicks were
    caught. One missed click came 0.87 ms after Option, about as good as pressing both at once.
    The other missed click wasn't armed, for no reason the probe recorded.
  - Main thread blocked 300 ms every 500 ms: the callback waits for the main thread (median 67 ms,
    max 305 ms), and 8 of 24 Option-clicks came before the tap was live and went to the app.
    Every press after the tap was live was caught. With an always-on tap, that busy main thread
    would instead have held every click in the system as long.
  - Option-to-click gaps of quick, deliberate presses: median 106–137 ms, the fastest 5 ms.
- **No new permission prompt** was needed for any of these taps from a terminal that already had
  Accessibility.

- **An app with only off-screen windows may refuse to be observed** (seen once, 2026-10-12, macOS
  26.7): an Electron app whose only window was minimized or hidden wasn't attached after a
  restart (`erwin debug windows` listed it under "apps erwind can't observe"); brought to the
  front, it attached and its window tiled. Why it refused isn't known: the reason is only in a
  `Logger` debug line.
- **A freshly launched app comes to the front before it can be observed** (seen 2026-10-14,
  macOS 26.7, a terminal whose shortcut starts a new process for each window, twice in a row):
  the first attach failed registering `kAXWindowCreatedNotification`, while the app's
  `didActivateApplicationNotification` had already come. The retry attached it and tiled its
  window, but nothing read its focused window, so erwind kept the previous window as focused and
  `window swap` moved that one. Attaching the frontmost app now reads its focus.
- **An app that quits by itself posts no `didTerminateApplicationNotification`** (measured
  2026-10-14, macOS 26.7): Find My, a Mac Catalyst app, quits when its last window closes, and a
  listener got its launch notification but no terminate notification within 15 s, nor did the
  window send `kAXUIElementDestroyedNotification`. AX calls to its windows then fail with
  `cannotComplete` (-25204), not `invalidUIElement`. The app does leave
  `NSWorkspace.runningApplications` (a KVO removal, on the main thread) and its `isTerminated`
  turns true, at the same moment. The `NSRunningApplication` in that removal already says -1 for
  its `processIdentifier` (measured 2026-10-14 with Calculator), so it can't name the app that
  quit: compare the process ids still running instead. An app told to quit (Calculator, `quit app`) shows up in all of
  them.

## erwind as an app of its own

Measured 2026-10-24 on macOS 26.7, with the release `erwind` in a hand-made bundle (`Info.plist`
with a bundle ID, `CFBundleExecutable=erwind`, `LSUIElement`), ad-hoc signed, launched with `open`,
from a terminal that held Accessibility itself:

- **Launched through LaunchServices, erwind is responsible for itself.** Its parent was launchd, and
  `AXIsProcessTrusted()` said no although the terminal had the grant.
- **The prompt works for an `LSUIElement` app**: `AXIsProcessTrustedWithOptions` with the prompt
  option showed the system's dialog.
- **System Settings lists the app by its file name** (`Erwin.app`), not by `CFBundleName`
  (measured 2026-10-25 with a bundle named "Erwin (development)" in its `Info.plist`, launched
  from the build folder of a checkout, which was listed).
- **From a folder under `/private/tmp` the app got no entry in the list**, although the dialog
  appeared, also after quitting and reopening System Settings. The same bundle in
  `~/Applications` was listed after its prompt.
- **Spotlight finds a real app in `~/Applications`, and nothing else tried** (measured
  2026-10-25, never-launched copies with their own bundle IDs, searched with `mdfind` and
  Spotlight): one under `/opt/homebrew/Cellar/…` wasn't indexed after more than three minutes, nor
  a symlink in `~/Applications` to one in a hidden folder; a Finder alias (a bookmark file) in
  `~/Applications` was, but Spotlight lists it as "alias".
- **The grant follows the bundle ID and the signature, not the path.** The same signed bundle
  copied to another folder and launched from there was trusted at once, so a new install path per
  version (Homebrew's Cellar) costs nothing by itself.
- **A different build in the same bundle is a new identity.** An ad-hoc signature's designated
  requirement is the code's hash (`codesign -d -r-` printed only `cdhash H"…"`): another
  `erwind` in the bundle, re-signed ad-hoc, wasn't trusted while the switch stayed on.
- **Switching it off and on again doesn't help** (measured 2026-10-25, a probe app that only
  logs `AXIsProcessTrusted()`, two ad-hoc builds in one bundle): after the toggle, the new build
  was still not trusted, launched fresh too, while the old build still was: the entry stays tied
  to the old build's hash. `tccutil reset` (or removing the entry with −) and a new grant made
  the new build trusted on its next launch.
- **`tccutil reset Accessibility <bundle id>` works without `sudo`**, run while no erwind was
  running. It prints its "Successfully reset" line twice even for one entry. The next launch
  prompted again.
- **`tccutil reset` finds the bundle ID through LaunchServices** (measured 2026-10-25): with the
  app deleted, or rebuilt in place but not yet launched, it failed with `No such bundle
  identifier` (OSStatus -10814) and left the entry in System Settings; after `lsregister -f` on
  the bundle it succeeded. Launching an app registers it. So reset before deleting an app, and
  register a new one before resetting its entry.
- **A grant given while erwind waits** was picked up by the waiting process within its one-second
  check after the reset; the first time (the very first entry for the bundle ID) it wasn't, and only
  a relaunch made erwind trusted. Why the two differed isn't known. The probe above, a process
  without a run loop, never picked a grant up while it ran, only on its next launch: that may be
  what a run loop changes, so it says nothing about erwind. Again on 2026-10-30 (macOS 26.7.2, an
  update between two ad-hoc builds): a first grant was picked up by the waiting erwind, the grant
  after the update wasn't within a minute, and `erwin restart` of the same build was trusted.
- **No Input Monitoring is needed.** With only the app's Accessibility grant, every tap came up
  (`input` in `erwin status`), and three-finger swipes, dragging and resizing with the modifier,
  and focus follows mouse all worked.
- **Launched with `open`, erwind's stderr goes nowhere**, so nothing reached `~/.erwin/erwin.log`,
  which `erwin start` fills by redirecting stderr. A bundled erwind has to open its log itself.

## Menu bar

Measured 2026-12-04 on macOS 27.2, with a probe app's status item (an image 152 points wide,
`sendAction(on: .leftMouseUp)`) and clicks posted at 15 % and 85 % of its width, on a built-in
display with an external display above it:

- **A status item's click comes at the middle of the item, wherever it was.** Both clicks gave
  `NSApp.currentEvent.locationInWindow` = (84, 19.5) in the item's 168 by 39 point window;
  `NSEvent.mouseLocation` was the real point. Taking the event's location made every click on the
  map pick the thumbnail nearest the middle: with four, workspace 2 (#152). On macOS 26.6 (one
  display, a VM) the event's location was right.
- **The menu bar is drawn by the Window Server, status items included.**
  `CGWindowListCopyWindowInfo` lists one Window Server window per display at layer 24 and no
  on-screen window of the app's own. AppKit's `NSStatusBarWindow`s still have frames, and the
  item's frame moves between displays as the pointer does, though not always to the display the
  pointer is on.
- **Not measured:** a click in the menu bar of the display that the item's window wasn't on at
  that moment (the probe's item sat behind the notch there).

## The cursor from the background

Measured 2026-10-14 on macOS 26.7, with erwind in the background and the pointer moved by synthetic
moves into the gap between two tiled windows, the desktop behind it (a screenshot with the cursor):

- **`NSCursor.set()` alone is undone at once**, even after the private
  `CGSSetConnectionProperty(…, "SetsCursorInBackground", true)`: the arrow showed.
- **A window of erwind's under the pointer that takes mouse events**, with a tracking area
  (`.activeAlways`) setting the cursor on enter and move, plus that private call, shows the resize
  cursor. Whether it works without the private call was not settled (the screen changed under the
  test).

## Window layers

- Normal windows 0, the Dock 20, the menu bar 24 (one per display), status items 25, the desktop and
  wallpaper far below 0.
- **The Dock's window covers its whole display** at layer 20, above every app window. Anything that
  asks for the topmost window under the pointer must skip it.
- **Notification Centre can cover a whole display too** (seen 2026-10-12, macOS 26.7): a window
  named "Notification Center" at layer 21, on screen, exactly the frame of the display with the
  menu bar, above every app window and the Dock's. It wasn't there an hour earlier and appeared
  without anyone opening Notification Centre, probably with a notification, and stayed. Until
  erwind skipped it, it turned off focus follows mouse and dragging with the modifier on that
  display (found with `erwin debug at`). erwind now skips every window above the normal layer
  whose frame is a whole display's (`PointerFocus.isOverlay`).
- **While the screen is shared, the cursor is a window** (seen 2026-10-12, macOS 26.7, sharing a
  display in a video call): owner "Window Server", named "Cursor", about 28×40 under the pointer,
  at layer 2147483630 (`kCGCursorWindowLevel`). It is always the topmost window under the pointer,
  so until erwind skipped it, dragging with the modifier passed every press on to the app, and focus
  follows mouse did nothing, on every display. The window server's privacy indicators
  ("StatusIndicator", the mic and camera dots) sit at the same layer, and the call app's red border
  round the shared display at 2147483631 (`kCGMaximumWindowLevel`), a whole display's frame. Clicks
  go through all of them. erwind skips every window at the cursor's layer or above.
- Open menus are expected at layer 101 (`kCGPopUpMenuWindowLevel`); not measured.
- **The Force Quit window is at layer 996** (measured 2026-12-05, macOS 27.2, opened with
  Cmd-Option-Esc): owner loginwindow, just below the screen saver's 1000. A window of erwind's at
  the screen saver's level covers it: a full-screen one that stops answering then leaves no way to
  force quit anything, and the Mac looks frozen. That happened once with a prototype of the
  overview; erwind's own full-screen windows stay below the menu bar (`design.md`, Overview).

## Window pictures (ScreenCaptureKit)

Measured 2026-12-04 and 05 with a prototype of the overview, on macOS 27.2 (a built-in Retina
display and an external display above it) and in the macOS 26.6 VM. ScreenCaptureKit needs the
Screen Recording permission of the app responsible for the process, and a connection to the window
server (a process without one stops in `CGS_REQUIRE_INIT`; one that has touched AppKit has it).

- **Every window erwind tracks can be captured**, wherever it is:
  `SCContentFilter(desktopIndependentWindow:)` with `SCScreenshotManager.captureImage` gave a full
  picture of windows in view, parked past a display's edge, of a hidden app, and minimized. About
  25 ms a window at full resolution on the Mac, 130 to 250 ms for six windows in the VM.
- **A parked window's picture stays current.** On the Mac, two captures 65 s apart differed in a
  parked window showing a VM (its clock) and in a hidden app's window; minimized windows didn't change, as their picture
  is taken when they are minimized. Browsers and Electron apps, which slow their drawing when
  hidden, weren't checked parked.
- **`SCWindow.frame` can be out of date**: it gave a window 1,000 points wider than the frame
  Accessibility and erwind reported, and the picture at that size was 56% transparent. Capturing
  `sourceRect` at erwind's own size gave a full picture.
- **Each display has its own scale.** A picture sized with the main display's 2× scale of a window
  on a 1× display filled a quarter of it; `SCContentFilter.pointPixelScale` gives the right one.
- **The wallpaper** is captured as the display filtered to the windows below layer 0 (the desktop
  and its icons).
- **A translucent window's picture comes out opaque.** Measured 2026-12-05 on macOS 27.2 with a
  terminal set to 0.95 background opacity and a background blur: each of its windows captured
  with alpha 1 everywhere, its background solid, nothing of what lies behind it. Setting
  `SCStreamConfiguration.backgroundColor` to clear, `shouldBeOpaque` to false, or a BGRA sRGB
  pixel format changed nothing. A window's picture keeps alpha where it has none at all (the
  transparent strips of a hidden tab bar captured with alpha 0), so the opaque background is
  what the window gives the capture, not the capture flattening it. Whether a translucent
  window without the background blur keeps its alpha wasn't measured.

## Raising without focusing

Measured 2026-10-12 on macOS 26.7, two displays, with a one-off probe (focus window A the way
erwind does: app frontmost, `AXRaise`, main; then 150 ms later `AXRaise` on window B alone):

- **`AXRaise` alone never puts a window above the focused one.** B goes to the top of its own app's
  windows, and stops there: with A in another app, below all of A's app's windows; with A in the
  same app, just below A.
- **It doesn't move the keyboard focus.** The frontmost app and its focused window stay A's.
- So keeping a window in front of the focused one (a floating layer) can't be done with public
  API: it takes focusing it, or setting its window level (private API, SIP changes).

## An app's focus across displays

Measured 2026-10-30 on macOS 26.7.2, two displays, with a one-off probe: an Electron editor with a
window A on one display and a window B on the other, B the one it remembers as focused, and
another app in front. Six tries each, the probe's own AX observer and a read on activation.

| Focusing A | B reported on the way | Ends on B |
|---|---|---|
| Frontmost, raise, main, focused (`AXBridge.raise`) | 3 of 6 | 0 |
| Main and focused, frontmost, raise | 6 of 6 | 4 of 6 |
| Raise, main and focused, frontmost last | 6 of 6 | 6 of 6 |
| A posted click on A's title bar | 6 of 6, from the read on activation; no notification | 0 |

- **With both windows on one display, B never showed** after erwind's calls, in the editor or in a
  plain AppKit app; a posted click showed it once in about five tries in each. So it needs an
  app with windows on two displays, not a parked window.
- **The order of the calls can't avoid it:** frontmost first is the best of the three, and the
  others leave the wrong window focused.
- **A came within 21 ms of B** in every try that ended on A, and 18 ms in a log of erwind itself.
  `WorkspaceController.parkedFocusSettling` waits longer than that.
- **Not a passing state:** opening a new window (`code -n`) focused a window parked on the other
  display 12 ms later, and closing a window focused the same app's parked window (#12). No focus
  event followed either, so these get past the wait.

Measured 2026-10-30 on macOS 26.7.2, two displays, AppKit fixture apps, three tries each, before
erwind declined these focuses:

| Case | macOS | erwind |
|---|---|---|
| Close a window, same app parked on the same display | Focuses the parked window within 1 ms | Switched, 3 of 3 |
| The same, a sibling in view, the parked window used more recently | Focuses the parked window | Switched, 3 of 3 |
| Close a window, same app parked on the other display | Focuses the parked window within 1 ms | Switched, 3 of 3 |
| Quit an app, another app's window parked | Focuses that window | Switched, 3 of 3 |
| Close an app's last window, the app stays | No focus event | No switch, 3 of 3 |

- **The focus can come before the quit reaches erwind:** 14 to 22 ms before in 2 of 3 fixture
  quits, 41 to 49 ms before in 3 of 3 TextEdit quits. Closes came first in all 12 fixture tries and
  in the one logged on VS Code windows. A quit of VS Code wasn't measured: an isolated instance
  never showed a window.
- **The window server knows of a quit first:** asked with `CGWindowListCopyWindowInfo` when the next
  app's activation arrived, the quitting app's window was already gone in 6 of 6 quits (fixtures
  and TextEdit, 0.2 to 2 ms before the activation). In 3 of 3 controls, with the other app brought
  forward and the window staying, it was on screen. **A close is the other way round:** the window
  server keeps the window for about 265 ms, but `.destroyed` reaches erwind first. So between them
  the two sources tell at the end of the 60 ms wait, in either order.
- **macOS picks across displays:** closing a terminal, the last window of its process, focused a
  window in view on the other display 16 ms later, with windows left on the closing display
  (macOS 26.7.2, 2026-10-31, 3 closes in erwind's log, 11 to 22 ms). What it picks by isn't known: see
  the next line.
- **A sibling on the closing display, the parked window on the other one:** macOS focused the
  sibling, though the parked window was the more recent, in 6 of 6 tries (fixture apps only).
- **Focus can end on the remembered window after erwind's own focus:** the echo came, the parked
  window's focus 1 ms later, then nothing for 700 ms, so the wait ran out and the display switched
  (#87). Repeatable with two VS Code windows on two displays: swipe the one you were in away, then
  rest the pointer on the other. The remembered window came 23 ms after the request, the wanted one
  1 ms later, and the remembered one again 21 ms after that. AppKit fixture windows on two displays
  didn't do it in 12 tries (macOS 26.7.2, in a separate process, nothing parked).
- **A second focus can land:** in the 4 cases seen with VS Code, focusing the wanted window again
  when the wait ended came back in 6 to 12 ms and no other focus followed. The app ended on the
  remembered window in 4 of about 15 repeats; in 16 other cases a focus only passed through it.

- **An app can come to the front before it has a window.** A terminal started with `open -n` did,
  in a burst of them: its activation arrived 185 ms before its window, the read then found no focused
  window, and neither a focus notification nor an activation followed, though macOS showed the window
  as focused. So when a window opens in the frontmost app and erwind knows no focus in that app, it
  reads one.

## The focus after a close

Measured 2026-11-23 on macOS 27.2.1, one display, with erwind's log at `debug` (#126): AppKit
fixture apps and a separate Ghostty instance, each on a workspace of their own. Closed with
`erwin window close`, the close button (pressed through Accessibility) and cmd-W (posted).

| Case | What gets the focus | Its focus event, against `.destroyed` |
|---|---|---|
| A fixture's focused window closes, two siblings in view (3 tries each way) | The sibling focused most recently, not the window that takes the closed one's place in the list | 4 to 16 ms before, 9 of 9 |
| The same, the other sibling parked (3 tries) | The sibling in view, which was also the more recent | 5 to 12 ms before |
| The app's last window in view closes, a sibling parked (1 try) | The parked sibling; erwind declined it at the end of its wait | The same millisecond |
| The last window of an app that keeps running, another app in view (2 tries) | Nothing: no focus event | — |
| Quitting the app with the focus (2 tries) | The next app's window, through its activation | 18 to 22 ms before |
| Ghostty, four windows closed one after another (6 closes, all three ways) | The sibling focused most recently, here also the window before it in the list | 4 to 14 ms before in 5, the same millisecond in 1 |
| Ghostty, the instance's last window | A window of another Ghostty process, parked; erwind declined it | 11 ms after |

- **The app's pick usually arrives before the close.** On macOS 26.7 it came about 50 ms after
  (#126); here it came first in 17 of the 18 closes of a window with a sibling. So when the close
  reaches erwind, the window it last saw focused is usually the app's pick already, not the window
  that closed.
- **The app picks by recency, not by the list:** in every case where the two differed (9 of 9), the
  fixture focused its most recently focused other window.
- The two-display cases of the section above weren't repeated: only one display was connected.

## Synthetic input (for live checks)

- A synthetic click on a status item only arrives after a mouse move onto it.
- A click posted with `maskControl` leaves later synthetic events with control held, unless a
  control key-up is posted.
- A synthetic Escape doesn't close a status item menu.
- Seen 2026-10-26 (macOS 26.7): posted moves onto erwind's map item, then a posted click or a
  150 ms press, didn't reach it (no switch, nothing logged), while posted clicks reached an app's
  menu in the same session. Clicks on the item stay manual until that is understood.
- Seen 2026-11-29 in a tart VM (macOS 26.6.2 guest, one display): a move, a mouse down and a mouse
  up posted at the HID tap 60 ms apart, from a process started through `tart exec`, did reach the
  map item, and each of its four thumbnails switched to its workspace. A System Events `click at`
  at the same points didn't.
- On a display with a notch, a status item that doesn't fit beside it is hidden, without notice
  (seen 2026-10-26, macOS 26.7: switching the text item on moved the map behind the notch).
- Screen capture needs Screen Recording permission, so what the menu bar looks like needs a person's
  eyes.
- Input a person makes can be told from posted input (measured 2026-11-01, macOS 26.7.2): in a
  listen-only tap, a posted event carries the poster's process in `eventSourceUnixProcessID`, and a
  person's has 0. `CGEventSource.secondsSinceLastEventType` can't tell them apart: a posted move
  resets it, even from a private event source.
- `NSCursor.currentSystem` reads the cursor on screen without Screen Recording (measured 2026-11-01,
  macOS 26.7.2): its image size and hot spot tell erwind's resize cursor over a gap (24×18) from
  the others, so that check needs no eyes.
- The window server's list gives the alpha of a window fading out, sampled every 20 ms, without
  Screen Recording (the same day): enough to time the layout notice.

## Following the log

`/usr/bin/tail -F` follows a file that is renamed and created again: it prints what the new file
holds and keeps following it, which is what a restart does to the log. Measured on a scratch file.

## Not measured yet

Assumptions the Accessibility layer is built on that no measurement has confirmed:

- The size, position, size sequence in `AXBridge.setFrame` is needed (a single position and size
  write may do).
- Making the app frontmost and then raising the window (`AXBridge.raise`) works for every app.
- `MacWindowSystem`'s attach retries (6 × 500 ms) are enough for apps that launch slowly.
- `erwind` needs `NSApplication.run()` rather than `dispatchMain()`.

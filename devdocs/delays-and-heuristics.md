# Delays and heuristics

Every timer and rule of thumb in erwin, with why it is there and what it is based on. Plain visual
constants, such as the menu bar item's sizes, are left out. Keep this page current when one
changes. The measurements behind the values are in `macos-behaviour.md`, the decisions in
`design.md`.

The focus group is where most of the guessing is, because those values depend on macOS behaviour
that can only be measured.

## Focus: deciding what a focus event means

| What | Value | Why | Based on |
|---|---|---|---|
| A focus on a parked window must last before erwind follows it (`parkedFocusSettling`) | 60 ms | Apps pass through the remembered window | Measured: passes within 21 ms |
| The window a focus nobody asked for left still counts as the focused one, should it close (`focusHandoverMemory`) | 60 ms | On macOS 27 the app's pick arrives before the close it answers | Measured on 27.2.1: the pick 4 to 16 ms before the close, a quit 18 to 22 ms after the next app's focus |
| A closed window still counts as where the focus came from (`closedFocusMemory`) | 60 ms | A pick after the close is taken back to the successor; a cmd-tab later is the user's | Measured: 1 to 22 ms on macOS 26.7.2, about 50 ms in #126's log on 26.7, near the edge. The value is a judgment |
| erwind's request stays remembered (`focusRequestMemory`) | 200 ms | An app ending on its remembered window counts as an answer to that request | Measured: slowest 120 ms. Small sample |
| Second request | Once, then a 60 ms wait, then follow | Keys never stay on a parked window | 8 of 8 held |

Rules with no timer:

- **erwind's own focus:** a focus event erwind expected is ignored once. If the app never sends it,
  the expectation can go stale (#11).
- **Who chose the window:** if the standard window that held the focus is gone, macOS picked the
  next one. Gone means missing from the registry or from the window server.
- **The successor:** a focus in view on another listed window after such a close is taken back to
  the window that took the closed one's place, on the closed window's display, at once, with no
  wait, as nothing slides. A window on no workspace is followed.
- **Only standard windows count:** a dialog closing and focusing a parked window is taken as
  intended.
- **Chains:** in a chain of focuses, the first window counts.

Which window counts as new:

- **New:** a window on no workspace that has never been on one, and wasn't there when erwind started
  or when tiling came back on. It joins the focused display, unless its app has a workspace or it
  opens under the pointer: browsers open a torn-off tab's window after the button comes up, up to
  1.6 s later.
- **Its first focus** doesn't move the focused display: the window may be anywhere, and it is about
  to move.

## Mouse

| What | Value | Why |
|---|---|---|
| `focus-delay`: the pointer must rest before focus follows it | 100 ms (configurable) | Avoids focusing everything the pointer passes over |
| `follow-interval`: pacing of drag steps | 16 ms (configurable) | Keeps up with fast input |
| A modifier press becomes a drag | 4 points of movement | Below that it is a click, which is passed on to the app |
| Smallest side when resizing | 50 points | Keeps a window usable |

A rest on an empty workspace focuses it, keys included, unless a whole-display overlay other than the
Dock covers it or a floated window has the focus; a rest over the wallpaper of a workspace with windows
does nothing. Focus follows mouse skips parked windows, windows above the normal layer, and anything while a menu
is open. The Dock and Notification Centre count as overlays when they cover a whole display.

## Swipes

| What | Value | Why |
|---|---|---|
| `swipe-distance`: travel for a whole workspace | 0.3 trackpad widths (configurable) | Feel |
| Fingers must move before the direction locks | 0.015 widths | Separates sideways from vertical |
| A swipe up or down locks only if it went at least this many times further up or down than sideways | 2 | A sideways swipe often starts with a little drift up; it stays sideways rather than starting the overview |
| Past this, the way the fingers went most decides, even if not twice as far up or down | 0.045 trackpad sizes (three times the lock) | A steep swipe up would otherwise never lock and do nothing; a drift is decided sideways well before |
| Release speed is read over the last | 50 ms | Reflects the flick, not the whole swipe |
| Flick speed that finishes a swipe under halfway | 1 display width per second | Feel |
| `overview-distance`: travel that opens or closes the overview the whole way | 0.25 trackpad heights (configurable) | Feel; the trackpad is shorter than it is wide, so less than `swipe-distance` |
| The overview's swipe opens or closes on release past | Half of `overview-distance` | As the sideways swipe |
| Flick speed that opens or closes the overview from anywhere | A whole `overview-distance` per second | The sideways swipe's flick |
| Falling back after a short overview swipe takes at least | 0.6 of `animations.overview` | As the sideways swipe's return: settles visibly rather than snaps |
| A sideways swipe in the overview moves the highlight one workspace per | `swipe-distance` | The sideways swipe's, so the same fingers go as far in the overview as outside it |
| A swipe up shows the overview once the current workspaces' pictures are in | 60 to 100 ms after it locks, measured with two to four windows | Its first frame must be the display as it is. Where the fingers are then is its first frame and the rest of their way opens it the whole way (`OverviewLateStart`): catching up with them showed as a jump |
| Going back takes at least | 60% of a slide | Settles visibly instead of snapping |
| Smoothing filter | 2 Hz when slow, up to about 30 Hz at quick speed | Steady when slow, responsive when fast |

## Slides and animation

| What | Value |
|---|---|
| Workspace slide | 250 ms, one frame every 8 ms |
| `swap`, `retile` | 250 ms each (configurable) |
| `drop` | 0 ms, at once (configurable) |
| `drag-preview` | 200 ms (configurable) |

## Slow or unresponsive apps

| What | Value | Why |
|---|---|---|
| A single Accessibility call may block | 1 s | Stops one app freezing erwind |
| An app that timed out is left alone for | 5 s | Otherwise it costs a second per window on every switch |
| Connecting to a new app | 6 tries, 500 ms apart | Apps aren't always ready when launched |

## Moving windows

A window crossing displays is written a second time, once, if it didn't land within a point of where
it was asked to. Nothing else is: a window on its own display keeps the size its app chose.

## Displays and the lock screen

| What | Value | Why |
|---|---|---|
| Wait after the last display change | 1 s | Measured: changes arrive over about 0.3 s, and macOS has finished by 1 s |
| Check for unlock | Every 1 s | macOS shows no windows at the lock screen |

- A window belongs to the display it overlaps most.
- A window counts as parked if 1 to 2 points of it still overlap the visible area.
- A move is skipped if the window is already close enough to its target.

## Layout notice

The notice holds for 0.5 s and fades over 0.25 s (`MacLayoutNotice`): picked by eye on a real display, where 0.5 s in all was too short to read.

## Background and lifecycle

| What | Value | Why |
|---|---|---|
| Re-enable event taps macOS turned off | Every 2 s | macOS disables slow taps |
| Check the Accessibility permission | Every 1 s | Starts, or removes taps, promptly |
| Restart hand-over file valid for | 60 s | Window IDs get reused after a reboot |
| `erwin start` and `stop` timeouts, access check, polling | 10 s, 10 s, 4 s, 100 ms | The client waits for `erwind` |

## Deciding what a window is

`WindowKind.classify` can't rely on what apps report, because they misreport it in both directions:

- A dialog that offers full screen counts as a document (TextEdit's untitled documents).
- A standard window that can be neither closed nor minimized counts as a dialog.
- A window without full screen that can't be resized counts as a dialog, depending on its role.

## Tab groups

`TabGroups` decides what changed in an app's tab groups between two reads of the app. A hidden tab
and a window on another Space both leave `AXWindows` without being destroyed, and erwind uses
public API only, so it goes by rules of thumb (`macos-behaviour.md`, Native tabs). The rules are
about states, never about which notifications came or in which order: what the app lists, the tab
counts and frames, and the windows tracked and destroyed. Which window became main is read only to
report the focus afterwards.

| What | Value | Why | Based on |
|---|---|---|---|
| A tab burst whose app couldn't list its windows, or listed them without a window first seen in the burst that became main or had the focus in it (a tab opened in the background is neither, and never listed), is read again (`AppTabs.readRetryDelay`), up to 5 times, then what it held is reported as it is | 100 ms | A failed read isn't an app without windows: taking it for one took the next new tab for a window of its own and left an empty slot. Nor is a window the app notifies of before listing it a window of its own: taken for one, it couldn't take the shown tab's place once listed | Finder busy with a new tab on macOS 27.2 listed nothing for a moment; Finder, Ghostty and TextEdit notify of a new tab, or of the tab shown after a move out, as it is created; how long such a spell lasts isn't measured, so the values are a judgment |

- **A burst is settled after the notifications already waiting**, as `PendingReads` is, not after
  a timer. It opens on a main window change, a window created or closed in an app with a tab
  group (a new tab may be created before it is main), a window created in an app with a window
  unlisted (leaving full screen creates a transient one), and some focus changes; windows first seen
  and shown windows destroyed wait for it. Elsewhere a window created is reported at once: a burst
  would hold every window, sheet and dialog until a read of the app's windows, and up to 5 of them
  when that read fails. Every recorded new tab sends its main window change or focus first. macOS
  doesn't promise which notifications arrive together: Finder on macOS 27.2 sends a new tab's
  three a millisecond apart (#153), so a settle can fall between any two, and each settle must
  conclude the same from what it reads. The recorded traces are replayed with every split
  (`MacWindowSystemTests+TabTraces`), and with the app still showing its state from before the
  burst up to any of its notifications: its new windows there but not listed yet.
- **A window already reported never takes another's place.** Only a hidden tab listed again does,
  or a window first seen in the burst, and only over a window that left the list or closed: at its
  left edge and width, its top there or up to 50 points (a tab bar, 28 measured, and room) higher.
  A new tab opens over the group (Finder makes it taller when a short window gets its tab bar;
  Terminal makes it taller, on macOS 26 moving its top up to fit it on the display, by 33 and 6
  points measured, #146). A window first seen counts only if it shows a tab group (a new tab, or a
  tab of a group open since before erwind started, whose hidden tabs erwind has never seen), or if
  it is the last tab left as the shown one closed: then the closed one was destroyed, or has the
  very same frame and showed a tab group, its close still to come (#157); a window leaving full
  screen leaves a transient window of its frame behind, so a frame alone isn't enough. A window coming into view from another Space
  keeps a frame of its own, unless both happen to be tiled alike.
- **Every window reported but not listed may be the one a tab replaces**, but those that left
  since the last read come first, then a tab moved out (below), and only then those that left
  before. A read that came up short (an app busy with a new tab listed nothing) then can't hide
  the shown tab from the next new tab, while a window away on another Space in the group's place
  isn't taken for the tab a group shows after a move out.
- **A hidden tab listed again takes the place of the one window that left since the last read**,
  if none is where it opens.
- **The slot follows the group's frame (#151).** A tab shown where a window still listed was, while
  that window has moved away, takes its place, and the moved window is new: Move Tab to New Window
  moves the shown tab out, and the group shows its next tab where the moved one was. Only a window
  that lost tabs counts, as the moved tab is alone in its window afterwards, and any other may just
  not have been read back since erwind moved it. Where the moved window was is where erwind last
  set its frame, which no move of the app's changes, so its move may be read before or after the burst opens; for a window erwind hasn't
  placed, where it was last read.
- **None of these guesses decides whether a slot exists.** Each settle marks every window the
  app doesn't list as unlisted, which gives up its slot (`design.md`), so a wrong guess costs a
  reshuffle, not an empty slot. A read listing none of the app's windows marks nothing.
- **A native tab bar is an `AXTabGroup` at most 50 points high.** It measured 28; a tab view
  (TextEdit's settings) is an `AXTabGroup` child of the window too, but hundreds of points high,
  and its panes would otherwise count as tabs.
- **A focus opens a burst only where it can matter**: the window focused is first seen, the app has
  hidden tabs, it has two windows or more (a merge needs two), or a window of it is unlisted (it
  may be back from another Space, and only a read of the app's windows gives it its slot back). Otherwise nothing is read, as
  every read is a round trip to the app on the main thread.
- **Tab counts and frames are read only when a rule needs them**: counts for the windows listed for
  the first time, and for the windows listed both times when one left the list, a window is new in
  an app with a tab group (it may have left a group), a hidden tab is listed again or a hidden tab
  closed; frames for the windows that may take another's place and, beside them, the windows
  listed both times with a tab group. Otherwise a settle reads `AXWindows` alone.
- **A merge is a window listed at the last settle that left the list without closing, while the
  windows listed both times gained at least as many tabs.** Windows on other Spaces were never
  listed, so they don't count. macOS reports nothing for Merge All Windows, so it is seen at the
  app's next focus, main window change or activation.

## The ones to watch

`focusHandoverMemory`, `closedFocusMemory` and `focusRequestMemory` are the newest and have the least data behind them, and
a slow app could miss either. The result is then the old jump, not lost focus. #11 is the other weak
spot, because it has no timer at all. `parkedFocusSettling` adds 60 ms to every real switch to a
parked window, such as cmd-tab, which is the price of all of this.

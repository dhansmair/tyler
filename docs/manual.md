# erwin manual

erwin is a tiling window manager for macOS. It has two parts:

- **`erwind`**, the server. It runs in the background, keeps track of your windows and moves them.
- **`erwin`**, the command-line client. Each call sends one command to `erwind` and prints the reply.

erwin has no hotkeys of its own. To drive it from the keyboard, bind keys to `erwin` commands with a tool such as skhd, Karabiner-Elements or Raycast: see [Keybindings](keybindings.md).

This manual explains the concepts, running `erwind`, the config file and every command. The other pages:

- [Layouts](layouts.md): `tall`, `grid`, `full`, `hstack`, `vstack`, `float` and the experimental `strip`
- [Features](features.md): swiping, the mouse, the menu bar, several displays, app assignments
- [Keybindings](keybindings.md): binding keys to `erwin` commands
- [Troubleshooting](troubleshooting.md): when windows go missing or nothing happens

What erwin can't do by its design is under [Limits](#limits) at the end of this manual; bugs and what isn't built yet are the [open issues](https://github.com/dhansmair/erwin/issues).

## Concepts

erwin arranges windows on displays. Each display holds a row of workspaces, each workspace holds an ordered list of windows, and a layout turns that list into window positions.

### Display

A physical screen: the built-in screen of a laptop or an external display. Displays are numbered: the main display (the one with the menu bar) is 1, the others follow from left to right, then from top to bottom. Each display has its own row of workspaces and tiles its own windows.

Commands act on the *focused display*: the display of the focused window, or the one a command or a rest of the pointer last went to. See [Several displays](features.md#several-displays).

### Workspace

A set of windows with its own tiling list, layout and master ratio. A display has four workspaces by default (`workspaces.count` in the [config file](#configuration)), side by side in a row like pages. Workspace numbers are shared by all displays and run from left to right: with four each, the main display has 1 to 4 and a second display 5 to 8. Every tiled window belongs to exactly one workspace.

Exactly one workspace per display is on screen. Switching to another one (`erwin workspace focus`, a [swipe](features.md#swiping-between-workspaces), a click in the menu bar) slides its windows into view: going to the next workspace, the current windows leave to the left and the next ones come in from the right.

The windows of the workspaces that aren't on screen are *parked*: moved just past the edge of the display, at their own height, with only a one-point column visible. They are still open, and Cmd-Tab still lists them. Focusing a parked window, for example with Cmd-Tab, switches to its workspace.

### Window

erwin sorts every window into one of three kinds:

- **Tiled** windows belong to a workspace and are placed by its layout. Normal app windows are tiled.
- **Floated** windows are ones you took out of tiling with `erwin window float`. They stay on their workspace, without a slot: erwin leaves them where you put them, after moving a floated window a little out of its slot so it is plain to see that it floats.
- **Never-tiled** windows are dialogs, sheets, panels and other special windows, and windows that can't be resized and have no full screen button (a reminder popup, Calculator). erwin leaves them alone, and `window float off` can't tile them.

A floated window keeps its place in its workspace's list, so tiling it again puts it back where it was. It is parked with its workspace and comes back with it, to where it was when the workspace left the screen; dragged onto another display, it joins that display's current workspace, still floating. Never-tiled windows belong to no workspace, so they stay visible whichever workspace is on screen. Minimized windows and windows in native fullscreen leave the tiling list. A floated one floats again when it comes back, on the current workspace. When they come back, they are tiled on the current workspace. The windows of a hidden app (Cmd-H) give up their slots but keep their place: when the app is shown again, each goes back to its workspace and its place in the list, and if one of them takes the focus, its workspace comes into view. So does a window its app no longer lists: a window on another Space, or the hidden tab of a tab group (below) that erwin took for a window of its own. When the app lists it again, it takes its slot again; no slot stays empty for a window that isn't shown.

A native tab group (Ghostty, Finder, TextEdit, Terminal) is one window to erwin, the tab you see: it takes one slot, and selecting, opening or closing a tab keeps that slot. Commands act on the tab shown, so they move the whole group; `window close` closes that tab, as the close button does. A tab moved to a window of its own (Window › Move Tab to New Window) is tiled as a new window, and a window merged into a group (Window › Merge All Windows) gives up its slot.

New windows are tiled on the current workspace of the focused display, wherever they first appear, right after the focused window (in `tall`, never in the master section: a window opened while a master has the focus goes to the top of the stack), unless the [config file](#configuration) assigns their app to another workspace ([`apps.<app>.workspace`](features.md#app-assignments)).

### Tiling list

Each workspace keeps its tiled windows in an ordered list. The first window is the *master*. A window's position in the list is its *slot* (1 is the master). Every window has a next and a previous window, and both wrap around at the ends of the list. `erwin window focus` moves the focus along the list and `erwin window swap` reorders it.

### Layout

A layout turns the tiling list into window frames, within the display's visible area (the screen without the menu bar and the Dock). Each workspace has its own layout (`erwin layout set`): `tall` (the master section on the left, the others stacked on the right), `grid` (columns two windows high), `full` (every window fills the area), `hstack` (every window side by side), `vstack` (every window above the next), `float` (no window is tiled: each stays where you put it) or the experimental `strip` (a row of columns that scrolls). The *master section* of `tall` is the first windows of the list, stacked in the left column: the master alone, unless `erwin window promote` moves more windows there. The *master ratio* is the master column's share of the width in `tall` (`erwin layout ratio`). *Gaps* are the space between neighbouring windows and around them. See [Layouts](layouts.md).

## Running erwind

```bash
erwin start    # start erwind in the background
erwin status   # is it running, and which build?
erwin restart  # after rebuilding or installing a new version; windows stay put
erwin stop
```

`erwin start` runs the `erwind` that sits in the same folder as `erwin` (after following symlinks), detached from the terminal: closing the terminal doesn't stop it. Its output goes to `~/.erwin/erwin.log`, which starts empty on every start; the previous run's log is kept as `~/.erwin/erwin.log.1`. `erwin start` waits until `erwind` answers, at most 10 seconds, and shows the end of the log if `erwind` exits right away. It then checks that `erwind` can reach your windows (see `access` under [status](#status)), waiting up to 4 seconds for apps that haven't answered yet, and fails with the reason and the fix if it can't. `erwind` keeps running then.

You can also run `erwind` yourself in a terminal, which keeps its output there; that's handy for debugging.

**As an app.** If a `Erwin.app` sits in the same folder as `erwin` (Homebrew and `make install` put it there, see the README), `erwin start` launches it instead, through macOS, without taking the focus. An installed one runs from a copy in `~/Applications`, where Spotlight finds it: `erwin start` and `restart` copy it there when the copy is missing or another build, and say so; `erwin status` warns when a new build waits next to `erwin`. You can also start `erwind` by opening Erwin from Spotlight. A development build (`make build`) runs where it was built. `erwind` then runs as an app of its own and needs the permission for `Erwin.app`, not for the terminal, and `erwind` opens `~/.erwin/erwin.log` itself. `erwin start` hands it `ERWIN_SOCKET`, `ERWIN_CONFIG`, `PATH`, `EDITOR` and `VISUAL`, which macOS wouldn't pass on. If the `erwind` inside `Erwin.app` is older than the one beside it (after a plain `swift build`), `start` refuses and says how to rebuild it. An app signed ad hoc (built without `SIGN_ID`) is a new app to macOS with every build: its entry in System Settings stays on but no longer works. `erwin restart` onto a new build of it puts every window back where it was, hands the workspaces over, removes the old entry once the old `erwind` has quit, and starts the new one, which asks for the permission; once you turn it on, the windows go back to their workspaces.

`erwind` needs Accessibility permission. macOS grants it to the app that starts `erwind`, so grant it in System Settings > Privacy & Security > Accessibility to the terminal you run `erwin start` (or `erwind`) in, or to `Erwin.app` when `erwind` runs as an app. Without it, `erwind` still runs and answers `erwin ping`, and the other commands print what to do. Once you grant the permission, `erwind` picks it up within a second; you don't have to restart it. It also waits, and says so, while macOS refuses its Accessibility calls although the permission is on (a stale entry; see [Troubleshooting](troubleshooting.md#nothing-is-tiled-or-commands-say-there-is-no-permission)), and while the screen is locked, when macOS shows it no windows.

Run `erwin stop` before you switch off or remove that permission: taking it away while `erwind` runs can stop all keyboard and mouse input until a forced restart (see [Troubleshooting](troubleshooting.md#nothing-is-tiled-or-commands-say-there-is-no-permission)). If the permission is switched off anyway, `erwind` stops watching the mouse at once, leaves every window where it is and waits for the permission; once it is back, `erwind` carries on with its workspaces.

[`erwin overview`](#overview) also needs the Screen Recording permission, for the same app, in System Settings > Privacy & Security > Screen & System Audio Recording; nothing else does. `erwind` asks for it the first time you show the overview.

As soon as it has the Accessibility permission, `erwind` tiles the windows on the main display, ordered left to right as they were on screen.

**Stopping.** `erwin stop`, Ctrl-C in the terminal running `erwind`, or SIGTERM (`pkill erwind`) all stop it cleanly: `erwind` puts every window it moved back where it was, parked windows included. A crash or `kill -9` skips this step, and windows of other workspaces stay parked at the edge of the display. Run `erwin start` to get them back: it tiles every window it finds, parked ones included, and a later `erwin stop` leaves them in view.

**Restarting** with `erwin restart` is different: the old `erwind` leaves every window where it is and writes its workspaces (windows, order, focus, layouts, floated windows) to `~/.erwin/erwin.state.json`. The new `erwind` carries on from that file and deletes it, so nothing moves and every window stays on its workspace. Windows closed in between are left out; windows opened in between join the current workspace, or their app's assigned workspace.

**After a rebuild** the running `erwind` is still the old version, and a newer `erwin` may send it commands it doesn't know (`unknown request: erwind is probably older than erwin`). `erwin status` warns when the `erwind` binary has changed since it started. Run `erwin restart`.

Only one `erwind` can run per socket. Starting a second one fails with `already running`.

## Configuration

`erwind` reads its settings from `~/.config/erwin/erwin.toml` when it starts. Set `ERWIN_CONFIG` to use another file. When the file is missing, `erwind` writes the sample there as it starts (see below). The file is still optional: every setting has a default, so you can delete what you don't change. After editing it, run `erwin config reload` to apply it without restarting `erwind`. To try a setting without editing the file, `erwin config set gaps.inner 8` changes it until `erwind` stops or the file is reloaded, and `erwin config get gaps.inner` shows it; see [config set](#config-set).

[`erwin.toml`](erwin.toml) next to this manual is that sample: every setting at its default and a comment each. `erwind` never replaces a file that is there, so after an update it is where to look for new settings. The example below changes a few settings; the table after it lists them all.

```toml
# ~/.config/erwin/erwin.toml

[gaps]
inner = 8    # between neighbouring windows
outer = 12   # between the windows and the edge of the screen

[mouse]
follow-interval = 16   # milliseconds between steps of the layout following a drag
focus-follows = true   # the window the pointer rests on gets the focus
focus-delay = 100      # milliseconds the pointer rests before that
modifier = "option"    # drag anywhere in a window with this held to move it, right-drag to resize
gap-resize = true      # drag the gap between two windows to move the divider

[layouts]
cycle = ["tall", "full", "strip"]   # what `erwin layout next` goes through, in order
default = "full"                    # the layout new workspaces start with

[workspaces]
count = 6    # workspaces per display

[displays.1]
workspaces = [1, 2, 3, 4]   # the main display's workspaces

[displays.2]
workspaces = [5, 6, 7, 8]   # the second display's

[gestures]
fingers = 3            # fingers for swiping between workspaces
swipe-distance = 0.3   # trackpad widths to swipe a whole workspace across

[indicators.text]
enabled = false   # show only the map in the menu bar

[apps.Firefox]
workspace = 3        # new Firefox windows open on workspace 3
icon = "\uf269"      # a Nerd Font glyph instead of the app's icon on the map

[apps."com.mitchellh.ghostty"]   # an app can also be named by its bundle ID
workspace = 2
icon = "terminal"                # or an SF Symbol
```

| Setting | Meaning | Default |
| --- | --- | --- |
| `gaps.inner` | Space between neighbouring tiled windows | `0` |
| `gaps.outer` | Space between the tiled windows and the edge of the display's visible area | `0` |
| `mouse.follow-interval` | Least time between two steps of following the mouse (a window resized by its edge, a gap dragged, a window moved or resized with the modifier), in milliseconds (0 to 1000) | `16` |
| `mouse.focus-follows` | Whether the window or empty workspace the pointer rests on gets the focus (`true` or `false`, see [Focus follows mouse](features.md#focus-follows-mouse)) | `false` |
| `mouse.focus-delay` | How long the pointer rests on a window or empty workspace before it gets the focus, in milliseconds (0 to 1000) | `100` |
| `mouse.modifier` | The keys that, held while dragging anywhere in a window, move it (left button) or resize it (right): `"none"`, or names from `ctrl`, `option`, `cmd` and `shift` joined by `+` (see [Moving and resizing with the modifier](features.md#moving-and-resizing-with-the-modifier)) | `"option"` |
| `mouse.gap-resize` | Whether dragging the gap between two tiled windows moves the divider between them (`true` or `false`, see [Resizing with the mouse](features.md#resizing-with-the-mouse)); needs `gaps.inner` | `true` |
| `focus.tabs` | Whether `erwin window focus next` and `prev` walk the tabs of a native tab group (`"within"`, as `next-tab` and `prev-tab` do) or go from window to window (`"skip"`) | `"skip"` |
| `layouts.cycle` | The layouts `erwin layout next` and the menu go through, in order: a list of `"tall"`, `"grid"`, `"full"`, `"hstack"`, `"vstack"`, `"float"` and `"strip"`, each at most once. Any layout can still be set by name | `["tall", "grid", "full"]` |
| `layouts.notice` | Whether choosing a layout (an `erwin layout set` or `next`, or the menu) briefly shows its name in the middle of the display | `true` |
| `layouts.default` | The layout every workspace starts with: `"tall"`, `"grid"`, `"full"`, `"hstack"`, `"vstack"`, `"float"` or `"strip"`. Workspaces that already exist keep theirs on `erwin config reload` and `erwin restart`; only new ones (from a larger `workspaces.count`, a new display) start with the new default. `erwin stop` and `erwin start` apply it everywhere | `"tall"` |
| `workspaces.count` | How many workspaces each display has (1 to 10) | `4` |
| `displays.<n>.workspaces` | The numbers of display `<n>`'s workspaces (1 to 99, at most 10 per display) | `count` each, numbered on from the previous display |
| `gestures.swipe` | Whether a sideways trackpad swipe moves between workspaces (`true` or `false`) | `true` |
| `gestures.fingers` | How many fingers that swipe takes (3 or 4) | `3` |
| `gestures.swipe-distance` | How far your fingers travel to swipe a whole workspace across, in trackpad widths (0.1 to 1.0): lower is more sensitive | `0.3` |
| `gestures.overview` | Whether a swipe up with `gestures.fingers` fingers shows the [overview](#overview) and a swipe down hides it (`true` or `false`). A swipe never asks for the Screen Recording permission: without it, the swipe does nothing. macOS's Mission Control takes the same swipe up: give it four fingers or turn it off first (see [Overview of the workspaces](features.md#overview-of-the-workspaces)) | `false` |
| `gestures.overview-distance` | How far your fingers travel up or down to open or close the overview the whole way, in trackpad heights (0.1 to 1.0); past half of it, it opens or closes when they lift, and a quick flick does it from anywhere | `0.25` |
| `animations.swap` | How long [`erwin window swap`](#window-swap) takes to move the windows to their new places, in milliseconds (0 to 1000); 0 moves them at once | `250` |
| `animations.drag-preview` | How long the preview of a [drag](features.md#moving-windows-by-dragging) takes to move a window to where a drop would put it, on the dragged window's own display or on another one, in milliseconds (0 to 1000); 0 moves it at once | `200` |
| `animations.retile` | How long the windows that stay on a workspace take to slide into their new slots when one leaves it (sent to another workspace, closed, minimized, floated, its app quit), and how long a window takes to move out of its slot when floated and back into it when tiled again, in milliseconds (0 to 1000); 0 moves them at once. In the `strip` layout they always move at once | `250` |
| `animations.drop` | How long the windows take to move into their slots when you drop a [dragged](features.md#moving-windows-by-dragging) window, the dropped window included, changing size on the way, in milliseconds (0 to 1000); 0 moves them at once. A drop that ends a resize, and one in the `strip` layout, always moves them at once. Until they are there, a new drag or a press with the modifier isn't taken up | `0` |
| `animations.overview` | How long the overview of the workspaces takes to open out of the current workspace and to close into the one you choose, in milliseconds (0 to 1000); 0 shows and hides it at once | `300` |
| `overview.shrink` | The share of its size each window keeps in the overview, shrunk around its own middle so the windows of a workspace stand apart (0.5 to 1.0) | `0.85` |
| `overview.spread` | How far each window moves away from the middle of its workspace in the overview: 1.0 leaves it in place, up to 1.5. A window never leaves its workspace's miniature | `1.1` |
| `overview.blur` | How much the wallpaper behind the overview is blurred, in points (0 to 30); 0 leaves it sharp | `2.0` |
| `indicators.text.enabled` | Whether the menu bar shows the workspace numbers (`1 [2] 3 4  ▥`) | `true` |
| `indicators.map.enabled` | Whether the menu bar shows the map of the workspaces | `true` |
| `indicators.map.show-icons` | Whether the map shows each window's app icon | `true` |
| `indicators.map.icon-font` | The font of glyph icons set by `apps.<app>.icon` (family or PostScript name) | `"Symbols Nerd Font"` |
| `editor.command` | What the menu's Open config and [`erwin config edit`](#config-edit) outside a terminal run, with the config file's path appended: a shell command such as `"open -na Ghostty --args -e nvim"` (run by `/bin/sh`, so give a full path if a program isn't found). Empty runs `$VISUAL` or `$EDITOR`, read from your login shell if `erwind` doesn't have them: an editor with its own windows (`code`, `zed`, `subl`, …) as it is, a terminal editor in [your terminal](#config-edit). Without either, the first of `nvim`, `hx`, `micro` and `kak` that is installed, and else the default text editor | `""` |
| `log.level` | What `erwind` writes to `~/.erwin/erwin.log`: `"error"`, `"warning"` (what you should know, such as an app it gave up on), `"info"` (each decision: a focus, a press with the modifier passed on to the app, a dropped notification) or `"debug"` (every step, such as each rest of the pointer). See [Troubleshooting](troubleshooting.md#where-to-look) | `"warning"` |
| `apps.<app>.workspace` | The number of the workspace that new windows of `<app>` open on | none |
| `apps.<app>.icon` | An SF Symbol's name, or one glyph, that the map shows on `<app>`'s windows instead of its icon | none |

Gaps are whole numbers in points, the unit macOS uses for window positions (on a Retina display, one point is two pixels).

Workspace numbers are shared by all displays: each number belongs to one display. Each `[displays.<n>]` table holds the settings of one display, by display number (1 is the main display, the one with the menu bar). Without a list of `workspaces`, a display gets `workspaces.count` workspaces, numbered on from the previous display: with the default of 4, the main display has 1 to 4 and a second display 5 to 8. With one, it gets those, and a display without one gets `workspaces.count` workspaces numbered after the highest listed one. A display's workspaces are always in number order. Workspaces of a display that isn't connected wait on the main display's row, and go back when it is.

Changing `workspaces.count` or a display's `workspaces` and running `erwin config reload` takes effect at once. New workspaces are added in number order. When you remove workspaces, their windows move to the last workspace of their display, after the windows already there; if the workspace on screen was removed, the new last one comes into view.

Each `[apps.<app>]` table holds the settings of one app; it lists only what it sets. Name the app as the `APP` column of `erwin window list` shows it, or by its bundle ID (`osascript -e 'id of app "Firefox"'` prints it); both ignore case. Quote names with spaces or dots: `[apps."Google Chrome"]`, `[apps."org.mozilla.firefox"]`. Where an app has a table by bundle ID and one by name, a setting in the bundle ID's table wins.

`workspace` sends the app's new windows to a workspace: one of the shared numbers above (1 to 99); if any display lists its `workspaces`, it must be one of those. An assignment applies once, when a window is tiled for the first time; see [App assignments](features.md#app-assignments). Changing it and running `erwin config reload` affects windows opened afterwards, not the ones already open.

`icon` gives the app an SF Symbol or a Nerd Font glyph on the map instead of its icon; see [Menu bar items](features.md#menu-bar-items) for how to write them.

`mouse.follow-interval` trades smoothness for keeping up with slow apps; see [Resizing with the mouse](features.md#resizing-with-the-mouse).

The file is [TOML](https://toml.io). erwin reads the parts of TOML its settings need: tables, keys, numbers, strings, booleans and comments. Unknown settings are errors, so a typo doesn't go unnoticed. If the file has an error when `erwind` starts, it prints the error and starts with the defaults; fix the file and run `erwin config reload`.

## Command reference

```
erwin <command> [arguments]
erwin <window|workspace|layout|display|config|debug> <command> [arguments]
erwin --version
```

Commands are grouped by what they act on: `erwin window focus next` focuses a window, `erwin workspace focus next` a workspace, `erwin config set` a setting. The commands about `erwind` itself, and `tiling`, stand alone. `erwin window` (or `workspace`, `layout`, `display`, `config`, `debug`) on its own lists the commands it has. The `debug` commands are for finding problems, and their output may change in any release.

`erwin --version` prints the version of `erwin`, such as `erwin 0.1.0`; `erwin status` also shows the version of the running `erwind`.

| Command | What it does |
| --- | --- |
| `start` | Start `erwind` in the background |
| `stop` | Stop `erwind`; windows go back where they were |
| `restart` | Stop `erwind` and start it again, keeping the windows in place |
| `status` | Show whether `erwind` is running, and which build |
| `ping` | Check that `erwind` is running |
| `tiling on\|off\|toggle` | Start or stop tiling |
| `window list [--json]` | Show the windows `erwind` is tracking |
| `window focus next\|prev\|master\|next-tab\|prev-tab` | Move focus within the tiling list, or to another tab |
| `window swap next\|prev\|master` | Swap the focused window with another one |
| `window promote` | Move the focused window into the master section of `tall` |
| `window demote` | Move the focused window out of the master section of `tall` |
| `window float on\|off\|toggle` | Float the focused window, or tile it again |
| `window close` | Close the focused window |
| `window size half\|full\|quarter\|next` | Size the focused window in the strip layout |
| `window move-to-workspace prev\|next\|<n> [--follow]` | Send the focused window to another workspace |
| `window move-to-display prev\|next\|<n> [--follow]` | Send the focused window to another display |
| `workspace focus prev\|next\|<n>` | Switch to another workspace |
| `workspace move-to-display prev\|next\|<n>` | Move the current workspace to another display |
| `workspace retile` | Put every tiled window back into its slot |
| `layout set tall\|grid\|full\|hstack\|vstack\|strip\|float` | Choose the layout |
| `layout next` | Switch to the next layout of `layouts.cycle` |
| `layout ratio +<step>\|-<step>` | Widen or narrow the master column |
| `display focus prev\|next\|<n>` | Focus another display |
| `logs [--level debug\|info\|warning\|error]` | Show `erwind`'s log and follow it |
| `config get [<setting>]` | Show a setting, or every setting |
| `config set <setting> <value>` | Change a setting until `erwind` stops or the config is reloaded |
| `config reload` | Read the config file again and apply it |
| `config edit` | Open the config file in your editor |
| `debug at [<x> <y>] [--json]` | Show what `erwind` sees and does at a point on screen |
| `debug windows [--json]` | Show where `erwind`'s picture of the windows differs from what macOS reports |

Commands that change windows act on the current workspace. All of them except `start`, `stop`, `restart`, `status`, `logs`, `ping`, `tiling`, `window list`, `window close` and the `config` commands need tiling to be on; with tiling off they print ``tiling is off (use `erwin tiling on`)``.

### start, stop, restart

```bash
erwin start
erwin stop
erwin restart
```

`start` starts `erwind` in the background (see [Running erwind](#running-erwind)) and prints its pid. If `erwind` is already running, it says so and does nothing. Either way it checks that `erwind` can reach the windows: if `access` (see [status](#status)) needs fixing, `start` prints the fix and exits with status 1, leaving `erwind` running; a locked screen gets a note. `restart` checks the new `erwind` the same way.

`stop` asks `erwind` to quit, which puts every window back where it was, and waits until it has. It is not an error if `erwind` isn't running.

`restart` stops `erwind` and starts it again, keeping every window where it is and on its workspace (see [Running erwind](#running-erwind)): use it after `make build` or `make install`. An `erwind` from before restarts kept windows can't hand them over; it is stopped normally, its windows go back where they were, and `restart` says so. When the new `erwind` runs from elsewhere than the old one (from `Erwin.app` instead of the bare `erwind`, or another copy of the app), it holds a permission of its own, maybe not yet given, and couldn't move parked windows until then: the old one puts every window back where it was and still hands its workspaces over, and the new one puts the windows back on their workspaces once it has the permission. `restart` says so.

An `erwind` started before these commands existed can't be stopped this way; `erwin` says so. Stop it once with `pkill erwind` (or Ctrl-C), then use `erwin start`.

### status

```bash
erwin status
```

```
erwind is running (pid 4711, up 2h 5m)
  version 0.1.0
  binary  /Users/you/.local/bin/erwind
  config  /Users/you/.config/erwin/erwin.toml
  tiling  on
  access  sees the windows
  input   swipes, pointer moves, modifier key, mouse buttons
```

`tiling` is `on`, `off` or `waiting for Accessibility permission`. `access` says whether `erwind` can reach the windows:

| `access` | Meaning |
| --- | --- |
| `sees the windows` | All is well. |
| `no Accessibility permission` | Grant it; `erwind` starts by itself once it's there. |
| `Accessibility calls refused although the permission is on` | The permission's entry is probably stale; a warning says how to fix it. |
| `sees none of the windows on screen` | `erwind` tracks windows but none of those on screen: the same fix. |
| `waiting for the screen to be unlocked` | macOS shows no windows while the screen is locked; `erwind` starts once it is unlocked. |
| `some apps haven't answered yet` | Right after a start; `erwind` is still trying them. |

`input` lists what `erwind` listens for, as the config asks: `swipes` (`gestures`), `pointer moves` (focus follows mouse and the resize cursor over gaps), `modifier key` and `mouse buttons` (dragging with the modifier or in a gap); `none` when it listens for nothing. `(refused by macOS)` follows a listener macOS wouldn't allow. macOS turns a listener off when `erwind` is slow to answer it (just after waking from sleep, say); `erwind` turns it back on within 2 seconds, and a line under `input` says how often and when last, such as `swipes turned off by macOS once (last 5m ago), turned back on`.

 If the `erwind` binary has changed since it started, or `erwind` is another version than `erwin`, a warning suggests `erwin restart`. Exits with status 1 if `erwind` isn't running.

### logs

```bash
erwin logs                  # the last 50 lines, then new ones as they come; Ctrl-C ends it
erwin logs | grep pointer   # the last 50 lines
erwin logs --level debug    # more detail, from now on
```

Shows the end of `~/.erwin/erwin.log` (with `ERWIN_SOCKET`, the log next to that socket) and keeps following it, across `erwin restart` too. When its output isn't a terminal, it prints the last 50 lines and exits. It reads the file, so it works while `erwind` isn't running, and shows what the last run wrote. An `erwind` run by hand in a terminal logs to that terminal, not to the file.

The log holds warnings and errors unless you change [`log.level`](#configuration), so it can stay quiet for a long time. `--level` first does `erwin config set log.level <level>`, and needs `erwind` running. The level stays after you press Ctrl-C, until `erwin config reload` or until `erwind` stops or restarts: `debug` writes many lines a second to the file while it lasts.

### ping

```bash
erwin ping
```

Prints `pong` if `erwind` is running.

### tiling

```bash
erwin tiling on
erwin tiling off
erwin tiling toggle
```

`tiling off` stops `erwind` from moving windows. Windows on the current workspace stay where they are, and windows parked on other workspaces come back to where they were before `erwind` moved them. Use it when something goes wrong, or before arranging windows by hand.

`tiling on` tiles every eligible window onto the current workspace, keeping the order the list had before. Windows opened while tiling was off go to their app's assigned workspace, if it has one.

### overview

```bash
erwin overview show
erwin overview hide
erwin overview toggle
```

`overview show` shows every display's workspaces side by side, each as a miniature of the display with its windows in it, scaled evenly so they keep their shape and their controls shrink with them. Windows of a workspace that isn't on screen show where they are when it is, not where they wait parked. The windows of a workspace stand a little apart (`overview.shrink`, `overview.spread`), over your wallpaper, blurred a little (`overview.blur`). The current workspace of each display has a border. It opens by zooming out of the current workspace, the other workspaces coming in from beside it, and closes by zooming into the one you choose (`animations.overview`, see [Configuration](#configuration)). The menu bar stays visible.

With `gestures.overview = true`, a swipe up with three fingers on the trackpad shows it too, and a swipe down hides it (`gestures.fingers` sets the fingers). The overview follows your fingers: it opens as far as they have gone, and when you lift them it opens the whole way if they went more than half of `gestures.overview-distance`, or with a quick flick, and closes again otherwise. A swipe down closes into the current workspaces, as Esc does.

Click a workspace, or type its number (1 to 9), to switch to it and close the overview; Esc or a click beside the workspaces closes it into the current workspaces. While it is shown, a sideways swipe moves between the workspaces of the display under the pointer, as it does outside the overview: the border follows your fingers, and the workspace it settles on comes into view behind the overview. [`workspace focus`](#workspace-focus) does the same, so a key bound to it moves the border too. Any other `erwin` command that changes windows closes the overview (`window list`, `status`, `config` and `debug` don't), and while it is shown, focus doesn't follow the mouse and drags do nothing. `overview hide` closes it without switching, and `toggle` shows it or hides it, which suits a key binding.

The miniatures are pictures of the windows, taken when the overview opens: they don't change while it is shown. Taking them needs the Screen Recording permission, for the same app that has the Accessibility permission (see [Running erwind](#running-erwind)). Without it, `overview show` fails and macOS asks for it; allow it and try again. A tab group shows its tab in front; minimized windows and windows in native fullscreen aren't on a workspace, so they don't show.

### window list

```bash
erwin window list
erwin window list --json
```

Shows every window `erwind` knows about, one per row:

| Column | Meaning |
| --- | --- |
| `ID` | The system's window number |
| `WORKSPACE` | The workspace (from 1) the window is tiled on, or `-` |
| `SLOT` | The position in that workspace's tiling list (1 is the master), or `-` |
| `APP` | The application |
| `TITLE` | The window title |
| `FRAME` | Position and size, as `x,y widthxheight` in points from the top-left of the main display |
| `DISPLAY` | The physical display the window is on |
| `FLAGS` | Any of `focused`, `min` (minimized), `full` (native fullscreen), `hidden` (its app is hidden; it shows its workspace but no slot), `unlisted` (its app doesn't list it: on another Space, or a hidden tab; it shows its workspace but no slot), `floated` (floated with `window float`, or on a workspace in the `float` layout), `dialog`, `float` (a floating panel), `other` (a window that is never tiled) |

`--json` prints the same information as a JSON array, for scripts.

### window focus

```bash
erwin window focus next    # the next window in the list (wraps to the first)
erwin window focus prev    # the previous window (wraps to the last)
erwin window focus master  # the first window
erwin window focus next-tab  # the next tab of the focused window's tab group
erwin window focus prev-tab  # the previous tab
```

Focuses a tiled window on the current workspace and brings its app to the front.

`next-tab` and `prev-tab` show the tab after or before the one shown in the focused window's native tab group (Ghostty, Finder, TextEdit, Terminal), as clicking it would; the tab takes the group's slot and the focus. Past the group's last tab, `next-tab` moves on to the next window in the list and, if that is a tab group, shows its first tab; past the first tab, `prev-tab` moves to the previous window and shows its last tab. So the two walk every tab of the workspace in order, and `prev-tab` always goes back to where `next-tab` came from. A window without tabs counts as one tab, so there `next-tab` is `next`. `next` and `prev` go from window to window, never through the tabs of a group, unless `focus.tabs` in the [configuration](#configuration) is `"within"`: then they walk the tabs just as `next-tab` and `prev-tab` do, and one pair of keys goes through every window and tab. `master` always focuses the first window.

### window swap

```bash
erwin window swap next
erwin window swap prev
erwin window swap master
```

Swaps the focused window with its neighbour in the list (wrapping around) or with the master, then re-tiles. The two windows slide into each other's slots, changing size on the way, taking `animations.swap` milliseconds (0 swaps them at once). The focused window moves and keeps the focus. If the focused window already is the master, `window swap master` swaps it with the second window. While the focused window floats, nothing changes and `erwin` says so.

### window promote, window demote

```bash
erwin window promote
erwin window demote
```

Move the focused window between the master section and the stack of the `tall` layout. `window promote` moves a window from the stack to the bottom of the master section, which then holds one more window, stacked in the left column; promoting the last window of the stack leaves one column. `window demote` moves a window from the master section to the top of the stack. Demoting the only master gives its place to the window after it. The windows slide to their new slots as in [`window swap`](#window-swap), taking `animations.swap` milliseconds. A window that already is in that section stays where it is and `erwin` says so; in another layout `erwin` says that only `tall` has a master section. Each workspace keeps its own master section; when a master closes, the section shrinks with it. While the focused window floats, neither command changes anything.

### window float

```bash
erwin window float on      # float the focused window
erwin window float off     # tile it again
erwin window float toggle  # float it if it is tiled, tile it if it floats
```

`on` takes the focused window out of tiling, leaving it in its place in the workspace's list without a slot, and moves it 30 points toward the middle of its display, so none of its edges lines up with the tiled windows behind it. Along a side where the window reached from edge to edge it can't move, so it shrinks instead, leaving 60 points free on both ends: the only window on a workspace shrinks on every side, the right one of two side by side moves left and gets shorter; `off` puts a floated window back into its slot, in the place in the list it had. The window and the windows that make room for it or take its place slide over `animations.retile` milliseconds (in the `strip` layout a floated window stays where it is, and the others jump). If the window already is in that state, nothing changes and `erwin` says so (`already floating`, `already tiled`). Windows that are never tiled (dialogs, panels) can't be floated. In the `float` layout every window already floats where it is, so `on` and `off` move nothing: they only decide whether the window keeps floating once the workspace has another layout.

### window close

```bash
erwin window close
```

Closes the focused window, as its close button does: the app keeps running, and an app with unsaved changes may first ask whether to save them. The rest of the workspace re-tiles once the window is gone, the windows sliding into their new slots over `animations.retile` milliseconds, and the window that takes its place in the list gets the focus (the new last window if it was last), whichever window its app would pick. A floated window hands the focus to its workspace's focused window, and a workspace left empty keeps none. The same goes however the focused window closes: its close button, cmd-W or its app quitting. With tiling off, macOS decides which window gets the focus next. It closes any focused window, tiled, floated or never tiled, and works with tiling off. A window without a close button (some panels) can't be closed this way.

### window size

```bash
erwin window size half     # half the width, the full height (the default)
erwin window size full     # the whole width and height
erwin window size quarter  # stack it with the next window: half the width, half the height each
erwin window size next     # cycle: half, full, quarter, half, ...
```

Sets the focused window's size in the `strip` layout and prints it. Like the strip layout, this command is experimental and may change. `quarter` stacks two windows in one column: the focused window on top and the next window below it. If the next window already shares a column (or there is none), the previous window goes on top instead. Setting either window of a stacked pair to `half` or `full` puts the other back to `half`, and so does closing, floating or moving one of them away.

Other layouts ignore the size but keep it for when the workspace switches to `strip`. A window forgets its size when it leaves tiling (minimized, closed), and keeps it while it floats, while its app is hidden and when it moves to another workspace (a `quarter` arrives as `half`).

### window move-to-workspace

```bash
erwin window move-to-workspace next
erwin window move-to-workspace 2
erwin window move-to-workspace prev --follow
```

Sends the focused window to another workspace, where it becomes the focused window. Without `--follow` the window slides away towards its new workspace (to the right for `next`, to the left for `prev`), while the remaining windows slide into their new slots (taking `animations.retile` milliseconds), and you stay on the current workspace. With `--follow` you switch to the target workspace along with the window. Sending away the last window of the current workspace leaves no window focused, as on any empty workspace.

Only tiled windows can be moved.

### window move-to-display

```bash
erwin window move-to-display 2
erwin window move-to-display next --follow
```

Sends the focused window to the workspace on screen on another display. It goes in after the window focused there, takes its slot at once and becomes that workspace's focused window; the windows it leaves re-tile. Without `--follow` the focus stays on the window's old display (on the window that last had focus there, or none if the workspace is now empty); with `--follow` the focus goes along with the window. `next` and `prev` count from the window's display and wrap. To send a window to a workspace that isn't on screen, use `window move-to-workspace` with its number.

Only tiled windows can be moved.

### workspace focus

```bash
erwin workspace focus next  # the next workspace (after the last comes the first)
erwin workspace focus prev  # the previous workspace (before the first comes the last)
erwin workspace focus 3     # workspace 3 (workspaces are numbered from 1)
```

Switches to another workspace. The current windows slide out and are parked, the target workspace's windows slide in, and focus goes to the window that last had focus there, floated or tiled. On an empty workspace no window has focus (erwind itself becomes the active app), so what you type doesn't reach a parked window. Floated windows slide out and in with their workspace; on a workspace with only floated windows, focus goes to one of them.

Focusing a parked window yourself, for example with Cmd-Tab, also switches to its workspace, a floated one too.

### workspace move-to-display

```bash
erwin workspace move-to-display 2
erwin workspace move-to-display next
```

Moves the focused display's current workspace, with its windows, layout and number, to another display. There it joins the row in number order, comes on screen and gets the focus; the workspace that was on screen there is parked. The display it left shows its next workspace (or the previous one if it was the last). Nothing slides: the windows jump.

The workspace belongs to its new display from then on: if that display is unplugged, the workspace waits on display 1, and it goes back when the display returns, also after `erwin restart`. `erwin config reload` keeps it there too. A display's only workspace can't be moved away.


### workspace retile

```bash
erwin workspace retile
```

Puts every tiled window on the current workspace back into its slot, for example after an app moved or resized one of its windows itself. Windows you drag with the mouse snap back on their own (see [Resizing with the mouse](features.md#resizing-with-the-mouse)).

### layout set, layout next

```bash
erwin layout set tall
erwin layout set grid
erwin layout set full
erwin layout set hstack # side by side
erwin layout set vstack # above each other
erwin layout set strip  # experimental
erwin layout set float
erwin layout next       # the next layout of layouts.cycle: tall, grid, full, tall, ...
```

Sets the layout of the current workspace and prints its name, and briefly shows the name in the middle of the display (`layouts.notice` in the [configuration](#configuration) turns that off). `strip` is experimental (see [Layouts](layouts.md#strip--experimental)), so `layout next` leaves it out unless `layouts.cycle` in the [configuration](#configuration) lists it; it leaves out `hstack`, `vstack` and `float` too. From a layout the cycle doesn't list, `layout next` goes to the cycle's first.

### layout ratio

```bash
erwin layout ratio +0.05  # widen the master column
erwin layout ratio -0.05  # narrow it
```

Changes the master column's share of the width in the `tall` layout. The sign is required. Only `tall` has a master ratio: in any other layout `erwin` says so and nothing changes. The ratio starts at 0.5 and stays between 0.1 and 0.9; at a limit, `erwin` says so and nothing moves.

### display focus

```bash
erwin display focus 2     # display 2 (the main display is 1; see Display)
erwin display focus next  # the next display (after the last comes the first)
erwin display focus prev  # the previous display (before the first comes the last)
```

Makes another display the focused one, so the commands that follow act on it, and focuses the window that last had focus on its current workspace. Nothing moves, not even the pointer. If that workspace is empty, no window has focus, as after `erwin workspace focus` to an empty workspace. With one display, `next` and `prev` stay on it.

### config get

```bash
erwin config get gaps.inner                           # 8
erwin config get gaps                                 # the [gaps] table
erwin config get 'apps."com.mitchellh.ghostty".icon'  # quote names with dots
erwin config get                                      # every setting
```

Prints the setting `erwind` uses now, named as in the [config file](#configuration): the file's value, the default, or what `config set` changed. A table of settings prints as the file would write it, and no name prints every setting, defaults included, as a file `erwind` would read the same way. App names ignore case. A setting that isn't set (an app's `icon`, a display's `workspaces`) is an error, as is a name that isn't a setting.

### config set

```bash
erwin config set gaps.inner 8
erwin config set layouts.default strip            # a word needs no quotes
erwin config set layouts.cycle '["tall", "strip"]'
erwin config set apps.Slack.workspace 3
```

Changes one setting until `erwind` stops or `erwin config reload` reads the file again, to try a setting without editing the file; `erwin restart` drops it too. It takes effect as if the file said so, and is checked as the file is: a value that can't be used is an error and changes nothing. Values are written as in the file (`8`, `true`, `"tall"`, `[1, 2]`); a word without quotes is a string. `erwin status` lists the settings `config set` changed.

### config reload

```bash
erwin config reload
```

Reads the config file again and applies it, dropping what `config set` changed. Windows on the current workspace move to their new frames at once; the other workspaces use the new settings when you switch to them. With tiling off, nothing moves until you turn it back on.

Prints `reloaded <path>`. If the file has an error, `erwin config reload` prints it with its line number, exits with status 1, and the current settings stay, `config set` changes included. If there is no file, the defaults apply.

### config edit

```bash
erwin config edit
```

Opens the config file in an editor, writing the sample config there first if there is none. In a terminal with `$VISUAL` or `$EDITOR` set, it runs that editor right there and waits for it; when you quit the editor, it runs `erwin config reload` and prints what that prints. If `erwind` isn't running, it edits the file `erwind` would read (`ERWIN_CONFIG` or `~/.config/erwin/erwin.toml`) and doesn't reload.

Run from a hotkey, without a terminal, or with neither variable set, it asks `erwind` to open the file as the menu's Open config does: with [`editor.command`](#configuration) if you set it, else in `$VISUAL` or `$EDITOR`, else in the first of `nvim`, `hx`, `micro` and `kak` that is installed, else in your default text editor. vim, vi and nano aren't looked for: they come with macOS, so having them doesn't say you use them.

macOS has no setting for a default terminal, so a terminal editor opens in the first of: one of Ghostty, iTerm2, kitty, WezTerm and Alacritty that you made open `.command` scripts (iTerm2's Make iTerm2 Default Term does); one of those that runs, then Terminal if it runs; one of those that is installed; Terminal. Set `editor.command` to choose yourself.

It prints `opened <path>`, and needs `erwind` running. Run `erwin config reload` after saving.

### debug at

```bash
erwin debug at            # where the pointer is
erwin debug at 300 400    # a point in screen coordinates: from the top left of the main display
erwin debug at --json
```

Shows what `erwind` sees at a point on screen and what it would do there, for finding out why [focus follows mouse](features.md#focus-follows-mouse) or [dragging with the modifier](features.md#moving-and-resizing-with-the-modifier) does nothing: the display the point is on and its visible frame, the window on top there with its workspace (as `erwind` sees it: windows that clicks go through, such as the Dock's, which covers its whole display, or the cursor while the screen is shared, are left out; a window `erwind` doesn't track is named by the app or process that owns it), whether a menu is open, whether a slide, swipe or drag is under way, and whether tiling is on. The last two lines say whether a press with the modifier would grab the window and whether focus would follow the mouse to it, each with the reason when not:

```
point        300,300, on display 1, visible frame 55,39 1745x1130
on top       window 10705 (Ghostty "~"), layer 0, workspace 1
menu open    no
interaction  idle
tiling       on
modifier     option
grab         yes, window 10705
focus        no: the window on top has the focus already
```

To check a point the pointer has to be at, such as over a window, run it after a pause and move the pointer there meanwhile: `sleep 3; erwin debug at`. Like every `debug` command, its output may change in any release.

### debug windows

```bash
erwin debug windows
erwin debug windows --json
```

Reads every window `erwind` tracks again and shows where that differs from what `erwind` believes: whether a window is minimized, fullscreen or hidden, its frame, its title and its kind. `erwind` reads a window again only when its app reports a change, so a change it missed (a window that stays in the layout after being minimized, for example) shows here:

```
13595  Ghostty  minimized  erwind: no  macOS: yes
windows erwind doesn't track:
  14001 Finder "Copy", dialog
apps erwind can't observe: Busy
```

Two lines are about the focus, both naming the window macOS focuses now in the first column and under `macOS:`. A `focus` line means `erwind` has another window (or none) as focused: it missed macOS reporting the change, so commands such as `window close` act on that other window. A `workspace-focus` line means the window's workspace has another window as focused, the one `window focus` and `window swap` act on. Right after an `erwin` command moves the focus, either can show for a moment, until macOS reports the new focus. If macOS reports no focused window, the focus isn't compared.

After the differences come the windows of the apps `erwind` observes that it doesn't track, and the apps it couldn't observe at all, whose windows it therefore leaves alone. Some apps refuse while none of their windows is on screen; `erwind` tries again when such an app comes to the front. When everything matches it prints `no differences in <n> windows`. It moves nothing and changes nothing; `erwin restart` reads every window again.

## Exit status and errors

| Exit status | Meaning |
| --- | --- |
| 0 | The command succeeded. Any message is printed to standard output. |
| 1 | `erwind` refused or failed (for example `no tiled windows`), isn't running, or has no Accessibility permission; for `start` and `restart`, also when `erwind` can't reach the windows. The reason is printed to standard error. |
| 2 | The command line is wrong. `erwin` prints what's wrong, followed by the usage summary. |

If some windows couldn't be moved (an app refused, or a window closed meanwhile), or the window that should get the focus refused it, the command still succeeds and prints what it did followed by what went wrong, for example `workspace focus 2; 1 window could not be placed` or `workspace focus 2; cannot focus window 4242: …`.

`tiling on` and `tiling off` also succeed before Accessibility permission is granted: erwind remembers the choice and applies it once it starts, and the reply says so.

## Environment

| Variable | Meaning |
| --- | --- |
| `ERWIN_CONFIG` | Path of the config file. Default: `~/.config/erwin/erwin.toml`. |
| `ERWIN_SOCKET` | Path of the socket `erwin` and `erwind` talk over. Default: `~/.erwin/erwin.sock`. Set the same value for both to run a separate instance. `erwin start` writes the log next to it, with `.log` instead of `.sock`. |

## Limits

These come from how erwin works and from what macOS allows, and are not expected to change. Bugs, and what isn't built yet, are the [open issues](https://github.com/dhansmair/erwin/issues).

- **Parked windows show as a thin column at the edge of the display**, as macOS keeps every window at least one point on screen. With the Dock on the left, windows parked at the left edge show a 56-point strip beside the Dock.
- **On a display with another display beside it, switching workspaces is instant** rather than a slide, so no window passes over the other display. The middle display of three has no free edge, and its parked windows lie on a neighbour.
- **Displays are numbered by position**, so a different display in the same place gets the same workspaces.
- **A crash or `kill -9` leaves windows parked** until the next `erwin start`, which tiles them again.
- **Native fullscreen windows, windows on other macOS Spaces and menu bar apps** are left alone.
- **erwin notices a window leaving or rejoining its app's list only when it reads that app's windows**: after a tab change, the app's focus changing while it has two windows or more, and, in an app with tab groups, a window opening or closing. While one of an app's windows is away, any focus change or window opening in that app reads them. A window that goes to another Space without any of these keeps its slot until then.
- **A window merged into a tab group gives up its slot only when its app next changes focus** (a click, a tab selected, the app coming to the front), as macOS reports nothing for Merge All Windows. erwin can't ask macOS which Space a window is on, so a window with tabs that comes into view from another Space at the top left corner and width of its app's window before would be taken for a tab of it.
- **`window focus next-tab` and `prev-tab` don't see the tabs of a window in native fullscreen**, which has no tab bar to read: there they act as `next` and `prev`. Ghostty with `macos-titlebar-style = hidden` has no tab groups either; its tabs are windows, tiled as such.
- **An app that doesn't answer slows `erwind` down** for a second, the first time `erwind` moves one of its windows. Its windows then stay where they are, and aren't focused, for 5 seconds (a command says so); the first switch or command after that tries again.
- **Option-drag in apps** (Finder's copy, block selection in terminals) is erwin's while `mouse.modifier` is Option.
- **Terminals and windows with a minimum size** don't fill their slot exactly.
- **Switching off or removing the Accessibility permission while `erwind` runs can freeze input** until a forced restart, a macOS bug that hits any app that takes over mouse presses. Run `erwin stop` first ([Troubleshooting](troubleshooting.md#nothing-is-tiled-or-commands-say-there-is-no-permission)).
- **Tried on macOS 26 on Apple silicon, with one and two displays.** Older macOS versions, Intel Macs, three displays and long sleeps where an external display drops off haven't been tried.

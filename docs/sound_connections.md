# Sound connections

A view of what plays and records sound and what is connected to what, for connecting them by dragging. The user asked for it ("what if people
just want to plug x game into discord etc"); the rest here was concluded by an LLM. Open questions are in [questions.md](questions.md).

"Sound connections" is in the search (`pdog do sound_connections`). Left, "Audio from": what gives sound. Right, "Audio to": what takes it. In the middle,
below both: a device that does both and has both sides shown (a made-up microphone that programs play into), once, with lines in on its left and out on its right. One line
per connection, no ports. A tile has the program's icon, its window's title (else what it says that it plays, never a path), small after that its name, and a level meter. Stripes in the meters' color run along a line while sound flows, wider and faster the louder it is; a
silent line is thin and still, and a line that the session manager made is fainter than one a person made.

- **Connect:** drag from a tile onto a tile of the other side. Tiles that can take it are outlined during the drag.
- **Disconnect:** select the line and press Delete, or drag one of its ends (the outer fifth) off. Dropped on another tile of the same side, the end is connected there instead.
- **Select** a tile or a line: everything that isn't on its path is dimmed.
- **Plugging a program into another** is one drag. PipeWire mixes everything linked to an input, so the other lines stay. With that line selected, the search also offers to
  disconnect the giver from output devices and input devices from the taker, each named ("Disconnect “Trial Game” from “Trial Speakers”").
- **Remembered:** a connection made in this view is remembered and made again whenever both its ends are there, with or without the view open; see below.
- **"Forget this connection"**, with a remembered line selected, ends that. Disconnect doesn't: the connection comes back when one of its programs starts its audio again.
- **Keys:** Up and Down go through the tiles of a column, or from line to line (by where their giver is, then their taker). Right and Left follow the sound: from a
  tile to its first line on that side, or to the nearest tile there if it has none; from a line to the tile at that end. Home and End: the first and the last tile.
  Moving selects. Delete disconnects the selected lines, Escape unselects.
- **Connecting with the keys:** Enter on a tile begins it. The tiles that can take it are outlined, the line that would be made is drawn, and in place of the two heads the view says
  "Connect “Trial Game” to “Trial Voice Chat · game capture”: Enter. Cancel: Escape." The arrows go through those tiles, beginning at the first that it isn't
  connected with; Enter connects and selects the new line; Escape gives up.
- **What the keys are on** has a band in the accent color around it, wider than any other outline (a tile), or a halo (a line), from the first key until the pointer is pressed or Escape unselects. The view itself has no focus ring.
- **Undo** (Ctrl+Z) and Redo take back and repeat a connect, a disconnect, a forget and a moved end, each as one step of the window's own undo
  ("Undone: connect “Trial Game” to “Trial Voice Chat · game capture”"). Undoing a connect also forgets it if it was remembered because of that connect; undoing a
  forget remembers it again. A step holds the keys of the things as they were: once a program has started its audio again, the step can't be undone and the window
  says so. Steps aren't kept across a restart of the app.
- **"Show idle audio" / "Hide idle audio"** shows everything, including monitors and apps' level meters. The choice is kept with the window.

## What a tile says

- **Icon:** `applications.icon_files`. The desktop entry named as the stream's application id or program file (also in lower case) in `applications/` of the XDG data
  folders gives `Icon`; that name, or the stream's own icon name, is looked for in `icons/hicolor/<size>/apps/` (the smallest of at least 64 pixels, scalable before
  smaller ones) and `pixmaps/`, as PNG or SVG. The desktop's own icon theme isn't asked. The entry's `Name` is what the program is called.
- **Window title:** sway (`GET_TREE`) and Hyprland (`j/clients`) tell every program of the session the windows of all programs with process numbers
  (`list_desktop_windows` of `linux.desktops`, parsed in `wayland.other_windows`, handed as `sys.list_desktop_windows`); asked again every 2 s while the view is drawn. A window of the stream's
  process, else the only window with its application id. On other compositors there is no title: the foreign-toplevel protocols weren't used, as the two
  compositors the app already speaks to tell more (process numbers) over the socket it already has.
- **A program that takes or gives sound in several places** (a voice chat's microphone input and its stream's sound) is one box with the program's icon and name, and a
  tile per place, called by what the place says of itself ("game capture"). What only a library named ("recStream", "Playback"…) counts as nothing said: such a place
  is "Microphone" if a device gives to it, else "Recording", or "Playback" on the left. Places of one program and side that say the same are one tile; a drag onto it
  connects to the first, its line stands for all. One program is one process number; without one, one application id, else one program file, else one name.

## Remembered connections

`audio_io.reconnecting_connection_store` keeps them, by what the two ends are and not by which stream it was: the kind, the direction, the program's application id (else its
name, else its program file; a device's name), and what the stream says that it is ("game capture") if the program had several of that direction then. One keeper is
made when the app starts (`startup/sound_connections.lua`), not when the view opens. It follows the sound server only while something is remembered, so an app with
nothing remembered doesn't connect to PipeWire for this. The list is `sound_connections.json` in the app's state folder, written at each change.

- **What is remembered:** a drag from tile to tile, and the end of a line dragged onto another tile (the connection it had before is forgotten). Not what other
  programs or the session manager connected.
- **Two instances of a program:** every giver that fits is connected, so both instances of a game are. Of the takers that fit, one per process: a program with
  several streams for one recording (Discord has a "game capture" per thing it shares) gets it once.
- **Disconnect** on a remembered line leaves it remembered: it stays disconnected while both ends live and comes back when one of them is new.
- **In the view:** a remembered line that is connected has a dot at each end. One that isn't connected now is a dashed, pale, still line; an end that isn't there
  is a pale tile with the icon and name that the same lookup as for other tiles finds, from what was remembered of it (application id, program file, icon name, what
  it said). An end of a program whose other streams are there is shown as one of that program's places. Nothing can be dragged onto a tile that isn't there.

## What is shown

`sound_connections.shown` (`lua/pdog/sound_connections.lua`) is the one place that decides it. Without "Show idle audio":

1. a program or device that is busy or has a busy line;
2. everything at a line that a person made;
3. what is at the other end of a busy line of one of those (a monitor that a recorder listens to);
4. what was disconnected in this view, while it's open: a recorder with nothing connected isn't busy and would vanish;
5. both ends of every remembered connection, there or not;
6. never an "internal" endpoint (level meters) or a line to one.

A line is shown if both its ends are.

## Parts

- `lua/audio_io/sound_graph.lua` (`SoundGraph`) and `lua/audio_io/connection_store.lua` (`ConnectionStore`: what is remembered, and its `graph`) are both carried to a view as they
  are (`lua/web/codecs_from_annotations`). The view's address has the ConnectionStore; the graph is its field, at `<address>/graph`. There is no adapter between them and the view.
- `lua/pdog/sound_connections.lua`: what is shown, where (columns; a tile keeps its row while the view is open), which things are one tile, the path of a selection, the curve of a line.
- `lua/pdog/viewers/sound_connections.lua`: the Way. A plane with a mark per tile, the lines and meters drawn over it, and the plane's Hand for the pointer. The
  selection is a `ui.choice` with a `ui.list`, as in the squares.
- `lua/pdog/sound_rows.lua`, `lua/pdog/sound_stream_list.lua`: the same things as a list, "Audio apps and devices" (lists.md, "As built: audio apps and devices"): a row per tile, found in the search; opening one opens this view with it selected.
- `lua/pdog/startup/sound_connections.lua`: the address, the action, `sys.sound_graph`, the keeper and its file, and what the Way gets of the computer: icons, desktop entries' names, windows. On a system without one the view says "Can't show sound connections: PipeWire is required."

## Levels

Only givers that are shown are followed, and only while the view is drawn: each drawing notes its time, the view asks to be drawn once a second while nothing moves, and
a following that wasn't drawn for 2.5 s is stopped. It starts again with the next drawing, and when the set of shown givers changes. A taker shows the loudest of what
comes in over busy lines. A meter is full at 0 dB and empty at -48 dB. A line's stripes use the same scale: 2.5 units wide and 14 units a second when just heard, 9 wide and 164 a second at
0 dB, so a still picture shows how loud by the width. How far the stripes of a line have moved is kept per line and advanced by the level at each drawing, so a
change of level changes their speed without a jump.

## Not built

Window titles on compositors other than sway and Hyprland; the desktop's icon theme; moving a line's end with the keys;
selecting several things with the keys (Shift and Ctrl with the arrows); what a screen reader is told while connecting; the page (questions.md, "Sound connections: not in the page"); stopping the following for a tab that is behind was written but not tried.

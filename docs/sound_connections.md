# Sound connections

A view of what plays and records sound and what is connected to what, for connecting them by dragging. The user's words are in everything.md ("Connecting sound"); everything
here was concluded by an LLM. Open questions are in [questions.md](questions.md).

"Sound connections" is in the search (`everything do sound_connections`). Left, "Audio from": what gives sound. Right, "Audio to": what takes it. In the middle,
below both: a device that does both and has both sides shown (a made-up microphone that programs play into), once, with lines in on its left and out on its right. One line
per connection, no ports. A tile has the program's icon, its window's title (else what it says that it plays, never a path), small after that its name, and a level meter. Stripes in the meters' color run along a line while sound flows, wider and faster the louder it is; a
silent line is thin and still, and a line that the session manager made is fainter than one a person made.

- **Connect:** drag from a tile onto a tile of the other side. Tiles that can take it are outlined during the drag.
- **Disconnect:** select the line and press Delete, or drag one of its ends (the outer fifth) off. Dropped on another tile of the same side, the end is connected there instead.
- **Select** a tile or a line: everything that isn't on its path is dimmed.
- **Plugging a program into another** is one drag. PipeWire mixes everything linked to an input, so the other lines stay. With that line selected, the search also offers to
  disconnect the giver from output devices and input devices from the taker, each named ("Disconnect “Trial Game” from “Trial Speakers”").
- **"Show idle audio" / "Hide idle audio"** shows everything, including monitors and apps' level meters. The choice is kept with the window.

## What a tile says

- **Icon:** `applications.icon_files`. The desktop entry named as the stream's application id or program file (also in lower case) in `applications/` of the XDG data
  folders gives `Icon`; that name, or the stream's own icon name, is looked for in `icons/hicolor/<size>/apps/` (the smallest of at least 64 pixels, scalable before
  smaller ones) and `pixmaps/`, as PNG or SVG. The desktop's own icon theme isn't asked. The entry's `Name` is what the program is called.
- **Window title:** sway (`GET_TREE`) and Hyprland (`j/clients`) tell every program of the session the windows of all programs with process numbers
  (`linux.desktops`' `windows`, parsed in `wayland.other_windows`, handed as `sys.windows`); asked again every 2 s while the view is drawn. A window of the stream's
  process, else the only window with its application id. On other compositors there is no title: the foreign-toplevel protocols weren't used, as the two
  compositors the app already speaks to tell more (process numbers) over the socket it already has.
- **A program that takes or gives sound in several places** (a voice chat's microphone input and its stream's sound) is one box with the program's icon and name, and a
  tile per place, called by what the place says of itself ("game capture"). What only a library named ("recStream", "Playback"…) counts as nothing said: such a place
  is "Microphone" if a device gives to it, else "Recording", or "Playback" on the left. Places of one program and side that say the same are one tile; a drag onto it
  connects to the first, its line stands for all. One program is one process number; without one, one application id, else one program file, else one name.

## What is shown

`sound_connections.shown` (`lua/everything/sound_connections.lua`) is the one place that decides it. Without "Show idle audio":

1. a program or device that is busy or has a busy line;
2. everything at a line that a person made;
3. what is at the other end of a busy line of one of those (a monitor that a recorder listens to);
4. what was disconnected in this view, while it's open: a recorder with nothing connected isn't busy and would vanish;
5. never a "made here" thing (level meters) or a line to one.

A line is shown if both its ends are.

## Parts

- `lua/everything/sound_views.lua`: `SoundGraph` in a shape that can be carried to a view (one value per call, kinds as texts, levels as a thing that is followed). It
  exists because `sounds.sound_graph` can't be carried as it is; it goes when that can.
- `lua/everything/sound_connections.lua`: what is shown, where (columns; a tile keeps its row while the view is open), which things are one tile, the path of a selection, the curve of a line.
- `lua/everything/ways/sound_connections.lua`: the Way. A plane with a mark per tile, the lines and meters drawn over it, and the plane's Hand for the pointer. The
  selection is a `ui.choice` with a `ui.list`, as in the squares.
- `lua/everything/starting/sound_connections.lua`: the address, the action, `sys.sound_graph`, and what the Way gets of the computer: icons, desktop entries' names, windows. On a system without one the view says "Can't show sound connections: PipeWire is required."

## Levels

Only givers that are shown are followed, and only while the view is drawn: each drawing notes its time, the view asks to be drawn once a second while nothing moves, and
a following that wasn't drawn for 2.5 s is stopped. It starts again with the next drawing, and when the set of shown givers changes. A taker shows the loudest of what
comes in over busy lines. A meter is full at 0 dB and empty at -48 dB. A line's stripes use the same scale: 2.5 units wide and 14 units a second when just heard, 9 wide and 164 a second at
0 dB, so a still picture shows how loud by the width. How far the stripes of a line have moved is kept per line and advanced by the level at each drawing, so a
change of level changes their speed without a jump.

## Not built

Window titles on compositors other than sway and Hyprland; the desktop's icon theme; the things as a list with rows in the search; Undo; choosing a line
by keyboard; the page; stopping the following for a tab that is behind was written but not tried.

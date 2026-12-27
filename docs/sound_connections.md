# Sound connections

A view of what plays and records sound and what is connected to what, for connecting them by dragging. The user's words are in everything.md ("Connecting sound"); everything
here was concluded by an LLM. Open questions are in [questions.md](questions.md).

"Sound connections" is in the search (`everything do sound_connections`). Left, "Audio from": what gives sound. Right, "Audio to": what takes it. One line per connection,
no ports. A tile says what the program plays, then its name, and has a level meter. Stripes run along a line while sound flows, faster and stronger with the level; a
silent line is still and faint, and a line that the session manager made is fainter than one a person made.

- **Connect:** drag from a tile onto a tile of the other side. Tiles that can take it are outlined during the drag.
- **Disconnect:** select the line and press Delete, or drag one of its ends (the outer fifth) off. Dropped on another tile of the same side, the end is connected there instead.
- **Select** a tile or a line: everything that isn't on its path is dimmed.
- **Plugging a program into another** is one drag. PipeWire mixes everything linked to an input, so the other lines stay. With that line selected, the search also offers to
  disconnect the giver from output devices and input devices from the taker, each named ("Disconnect “Trial Game” from “Trial Speakers”").
- **"Show idle audio" / "Hide idle audio"** shows everything, including monitors and apps' level meters. The choice is kept with the window.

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
- `lua/everything/sound_connections.lua`: what is shown, where (two columns; a tile keeps its row while the view is open), the path of a selection, the curve of a line.
- `lua/everything/ways/sound_connections.lua`: the Way. A plane with a mark per tile, the lines and meters drawn over it, and the plane's Hand for the pointer. The
  selection is a `ui.choice` with a `ui.list`, as in the squares.
- `lua/everything/starting/sound_connections.lua`: the address, the action, and `sys.sound_graph`. On a system without one the view says "Can't show sound connections: PipeWire is required."

## Levels

Only givers that are shown are followed, and only while the view is drawn: each drawing notes its time, the view asks to be drawn once a second while nothing moves, and
a following that wasn't drawn for 2.5 s is stopped. It starts again with the next drawing, and when the set of shown givers changes. A taker shows the loudest of what
comes in over busy lines. A meter is full at 0 dB and empty at -48 dB.

## Not built

Icons and window titles (the app has neither a lookup of desktop icons nor other apps' windows); the things as a list with rows in the search; Undo; choosing a line
by keyboard; the page; stopping the following for a tab that is behind was written but not tried.

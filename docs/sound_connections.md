# Sound connections

The view that shows what plays and records sound, and connects the two. The user asked for it: "what if people just want to plug x game into discord etc". The rest was
decided by an LLM; open questions are in [questions.md](questions.md). What the view does is described at the top of `lua/pdog/sound_connections.lua` and
`lua/pdog/viewers/sound_connections.lua`.

## Reasons

- **Plugging a program into another is an ordinary connection.** PipeWire mixes everything linked to an input, so no virtual device is needed.
- **Connections made in the view are remembered** because the sound server drops them when either end goes away, for example when a program restarts. They're made
  again only while the app runs.
- **One process gets one connection as a receiver:** a program can have several streams for one recording (Discord has a "game capture" stream per shared thing),
  and connecting all of them would make the sound louder.

## Limits that other software sets

- Connecting needs PipeWire. PulseAudio alone can't do it.
- Window titles are only known on sway and Hyprland, whose own sockets give them with process IDs. The foreign-toplevel protocols give no process ID, and GNOME and
  KDE don't offer them to ordinary programs.
- A connection that the session manager made and the user removed stays removed while both ends exist (seen with WirePlumber 0.5.18; other versions and
  pipewire-media-session weren't tried).
- A level meter is a recording stream of the app, so the desktop may show the app as recording while the view is open.

## Not built

- The desktop's icon theme isn't used, only the icons that programs install (`hicolor` and `pixmaps`).
- Moving a line's end or selecting several things with the keys, and telling a screen reader what happens while connecting.
- The view isn't in the web page, because sharing hands over only a folder ([questions.md](questions.md), "Sound connections: not in the page").
- Stopping the level meters of a browser tab in the background was written but not tried.

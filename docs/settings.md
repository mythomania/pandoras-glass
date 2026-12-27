# Settings

All settings are in one file, `$XDG_CONFIG_HOME/everything/settings.toml`.

```toml
graphics_card = "auto"

[appearance]
color_scheme = "dark"

[appearance.default]
text_scale = 1.1

[appearance.by_type.picture]
transparent_picture_background = "checkerboard"

[clipboard_history]
record_other_programs = false

[key_bindings]
undo = ["ctrl+z"]
```

| Table | |
|---|---|
| (top) | `graphics_card`, `color_notation`, `max_drag_preview_megabytes`, `edited_jpeg_quality` |
| `appearance` | `color_scheme`, and the same settings in five layers, where later ones override earlier ones: `default`, `light` or `dark`, `by_type`, `by_path` |
| `model_limits` | memory and time for 3D models |
| `default_view`, `json_schemas` | how files open, by format, and what is known of data files |
| `web_access` | what is loaded from the web without asking, and what never is: lists of conditions ([web_access.md](web_access.md)) |
| `clipboard_history`, `sharing`, `search_index`, `notebooks` | |
| `desktop` | global shortcuts for search and the shelf, running without windows, drops on the desktop |
| `key_bindings`, `pointer_bindings` | by action; they replace the default ones of that action, and an empty list removes them |

"Settings…" in the search window (Ctrl+K) opens the file like any other TOML file, with all settings, their defaults and what they mean, from `everything/settings_described.lua`.

## Settings and state

A **setting** is a choice that someone could want on another computer or in git. Everything else that the program keeps is **state**, in `$XDG_STATE_HOME/everything`: open windows, undo steps, what was used how often, connected devices, unsaved changes.

Changes in the browser stay in that browser ([web.md](web.md)). The page only gets the appearance and how data files are shown, without the paths in `by_path`.

## Reading and writing

- **`everything/settings.lua` is the only module that opens the file.** Each feature adds a function that gets the values, at the start and whenever they change.
- **What isn't set has its default,** and the program writes only what was changed. A change from the program edits that line, or adds one, also in a list; comments, order and everything else stay as they are.
- **The file is reloaded when it changes,** and everything in it applies at once.
- **Values that can't be used are ignored,** one by one, and named in a message beside the window. If the file isn't valid TOML, the previous settings stay, and the program doesn't write to it until it is.
- **Read-only files,** such as Home Manager's links, aren't replaced. A change still applies, also after a restart: the program keeps it in its state and says once that it isn't in the file. The settings window shows it as unsaved, so it can be copied to where the file is made. When that file changes, the kept change is applied to the new one.
- **TOML rather than JSON:** one setting per line gives small diffs, it has comments, and adding a line doesn't change the one before. The price is long table names for deep settings (`[appearance.by_type.text.text_editor]`).

## Schemas

A TOML file can name its JSON Schema as in VS Code with Even Better TOML (Taplo): `#:schema <path or URL>` as a comment at the beginning. Without that, `json_schemas.by_file_name` and SchemaStore's list decide by file name, as for JSON.

## As one program of a settings manager

`~/git/rhizone/settings` describes a program's settings in a manifest. This file fits one: a TOML store in the config folder with `live = { type = "watch" }`, a stable path for each key, a known default, and no value for what the user hasn't set. Collections are tables whose keys are the identity (`notebooks."/path"`, `search_index.folders."/path"`, `appearance.by_type.text`), not lists. The exceptions are `clipboard_history.rules`, where the order counts, and the conditions in `web_access`, which have no name. State isn't in the file, so nothing in it has to be left out. The manifest itself isn't written yet; its keys, types and defaults can come from `settings_described.lua`.

## Names

Each name is to be understood alone, with the standard term where there is one, and the unit at the end.

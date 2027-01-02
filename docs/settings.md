# Settings

All settings are in one file, `$XDG_CONFIG_HOME/pdog/settings.toml`. Each is declared once, in `lua/pdog/settings_schema.lua`, with its name, kind,
default and description. Types, reading, writing, the settings window and the JSON Schema come from there, so adding a setting is adding its line and
using it. "Settings…" in the search window shows them all. Code that has to act on a change uses `follow` of `lua/pdog/settings.lua`.

```toml
[appearance]
color_scheme = "dark"

[appearance.default]
opacity = { default = 0.9, menu = 1 }

[appearance.by_type.picture]
transparent_picture_background = "checkerboard"

[key_bindings]
undo = ["ctrl+z"]
```

## Rules

- **A setting** is a choice that someone could want on another computer or in git. Everything else that the program keeps is state, in
  `$XDG_STATE_HOME/pdog`.
- **Names** are each understood alone, with the standard term where there is one, and the unit at the end.
- **Only `lua/pdog/settings.lua` reads and writes the file.** Other code gets typed values.
- **The program writes only what was changed,** and keeps comments, order and everything else.
- **A file that is read-only,** such as one that Home Manager links, isn't replaced. The change still applies and is kept with the state.
- **TOML rather than JSON:** one setting per line gives small diffs, it has comments, and adding a line doesn't change the one before. The price is long
  table names for deep settings (`[appearance.by_type.text.text_editor]`).

## Layers of `appearance`

The layers, where a later one counts more: `default`, `light` or `dark`, `by_type`, `by_path`.

`default` as a line counts for every line of its table that isn't there, in tables whose lines are all the same kind of value: `opacity`,
`backdrop_effects`, `minimum_text_contrast`, `window_controls` and `typing_help` (also `json_schemas.enabled_by_format`). Colors, scales and fonts have
no `default`, as one value for all of them would mean nothing.

1. **Within one layer,** a line that isn't there is taken from the line that it follows, if it has one (`marking_menu` follows `menu`, `panel` follows
   `marking_menu`, `opacity.folder_item` follows `window`), and else from `default`.
2. **Then the layers are put over each other.** So `by_type.picture.opacity.default` counts more than `default.opacity.window`: what is said of pictures
   is more specific than what is said of windows.

The marking menu and panels are at least 0.9 opaque unless a line of their own says otherwise, as they have to be readable over anything.

## Windows in a state

Each layer has a table for each state of a window, with the same settings as the layer: `unfocused`, and `over_window` (some of it lies over another
window, of any program).

```toml
[appearance.default.unfocused.opacity]
window = 0.5
```

3. **The state tables are put over all ordinary layers,** in the same order among themselves: all `unfocused` tables, then all `over_window` tables.

A window is only in `over_window` where the desktop tells where windows are. To add a state, name it in `STATES` in the schema and make
`lua/pdog/window_states.lua` report it.

## Lists

Each kind of list has a table in every layer, `lists.<kind>`, with its sort order, filter and view. The kind's data declares what is valid
(`lua/pdog/list_sorting.lua` for folders, `lua/pdog/list_types.lua` for the others), and a kind in `list_kinds.every` gets its table without further
declaration. Lines mix across layers like everywhere else, so `filter_words = ""` or an empty filter group turns off a filter that a lower layer sets.

```toml
[appearance.default.lists.folder]
sort_by = "date"
direction = "descending"
```

## Other editors and tools

The program writes a JSON Schema for the file, with this computer's actions and graphics cards, to `$XDG_CACHE_HOME/pdog/settings.schema.json`. VS Code
with Even Better TOML (Taplo) uses it if the file begins with `#:schema file:///home/NAME/.cache/pdog/settings.schema.json`. The app reads the same
comment in any TOML file.

The file is meant to fit a manifest of `~/git/rhizone/settings`, which isn't written: a TOML store in the config folder that is watched, with a stable
path for each key, a known default, and no value for what the user hasn't set. So a collection is a table keyed by identity
(`appearance.by_type.text`, `search_index.folders."/path"`), not a list. The exceptions are `clipboard_history.rules`, where order counts, and the
conditions in `web_access`, which have no name.

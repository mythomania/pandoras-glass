# Settings

All settings are in one file, `$XDG_CONFIG_HOME/pdog/settings.toml`.

```toml
graphics_card = "auto"

[appearance]
color_scheme = "dark"

[appearance.default]
text_scale = 1.1
opacity = { default = 0.9, menu = 1 }

[appearance.by_type.picture]
transparent_picture_background = "checkerboard"

[clipboard_history]
record_other_programs = false

[key_bindings]
undo = ["ctrl+z"]
```

| Table | |
|---|---|
| (top) | `graphics_card`, `color_notation`, `notify_connected_drives`, `live_list_interval_seconds`, `most_files_read_to_sort`, `max_drag_preview_megabytes`, `max_thumbnails_megabytes`, `edited_jpeg_quality`, `most_conversions_at_once` (without effect so far: nothing in the app converts several images, [converting.md](converting.md)) |
| `appearance` | `color_scheme`, and the same settings in five layers, where later ones override earlier ones: `default`, `light` or `dark`, `by_type`, `by_path`; and in each of them the same settings again for windows in a state: `unfocused`, `over_window` |
| `model_limits` | memory and time for 3D models |
| `default_view`, `json_schemas` | how files open, by format, and what is known of data files |
| `web_access` | what is loaded from the web without asking, and what never is: lists of conditions ([web_access.md](web_access.md)) |
| `text_checking` | installed programs that check texts, such as ShellCheck: which for which language (`checkers`), whether they are shut in, limits |
| `code_help` | installed programs that know a programming language, such as clangd: a switch for all (`enabled`) and for each, and the memory limit ([documents.md](documents.md), "Help while writing") |
| `clipboard_history`, `sharing`, `search_index`, `notebooks` | |
| `saved_servers` | folders on servers that the search window offers by name: `[saved_servers."Name"] address = "sftp://user@host/path"`. No passwords ([program.md](program.md), "Folders on servers") |
| `tabs` | where a plain open of a folder or a file leads (same tab, new tab, new window), and where the tab strip is |
| `sound` | master volume, and the volume a video or sound starts with |
| `magnifier` | its magnification when opened, the largest, and per step |
| `desktop` | global shortcuts for search and the shelf, running without windows, the tray icon (`tray_icon`), drops on the desktop, and `controls_beside_windows`: whether the controls beside a window are popups or part of the window (`by_desktop`, `popups`, `part_of_window`; [screens.md](screens.md), "Part of the window") |
| `notifications` | where notifications are shown: whether the app shows those of other programs (`show_from_other_programs`), and a phone, through a topic of an [ntfy](https://ntfy.sh) server (`phone_server`, `phone_topic`, `phone_access_token_file`): which notifications also go there (`phone_sources`), and whether the app shows what others send there (`show_from_phone`) |
| `key_bindings`, `pointer_bindings` | by action; they replace the default ones of that action, and an empty list removes them. An action can have its arguments with it, as a binding of its own: `"set_property name=rating value=5" = ["ctrl+5"]` ([properties.md](properties.md)) |

"Settings…" in the search window (Ctrl+K) opens the file like any other TOML file, with all settings, their defaults and what they mean.

`button_content` in a layer of `appearance` says what a control with a sign shows: `icon` (the default; the name is shown under the pointer), `label` or `icon_and_label`.

## Said once, or by surface

**`default` in a table whose lines are all the same kind of value counts for every line of that table that isn't there.** So one line says it for everything, and others only say what differs:

```toml
[appearance.default.opacity]
default = 0.8
menu = 1
```

These tables have it: `opacity`, `backdrop_effects`, `minimum_text_contrast`, `window_controls`, `typing_help` in each layer of `appearance`, and `json_schemas.enabled_by_format`. The colors, scales and fonts don't, as one value for all of them would mean nothing.

Two things are put together:

1. **Within one layer,** a line counts as it's written there. If it isn't there, that of the surface that it follows does: `marking_menu` follows `menu`, `panel` follows `marking_menu`, and in `opacity`, `folder_item` follows `window`. Then `default`.
2. **The layers are put over each other,** each as worked out in step 1: `default`, `light` or `dark`, `by_type`, `by_path`. The last one that says something counts.

So `by_type.picture.opacity.default` counts more than `default.opacity.window`: what is said of pictures is more specific than what is said of windows. The marking menu is at least 90 % opaque unless a line of its own says otherwise, as it has to be readable over anything.

## Windows in a state

A window can be in states: `unfocused` (it doesn't have the keyboard) and `over_window` (some of it lies over another window, of any app). Every layer of `appearance` has a table for each state with the same settings as the layer itself, which count while the window is in that state:

```toml
[appearance.default.unfocused.opacity]
window = 0.5

[appearance.by_type.picture.over_window]
transparent_picture_background = "checkerboard"
```

3. **The tables of a state are put over all ordinary layers,** in the same order among themselves: `default.unfocused`, `light.unfocused` or `dark.unfocused`, `by_type.….unfocused`, `by_path.….unfocused`, then the same for `over_window`. So what is said for a state counts more than anything said without one, and for a window in both states `over_window` counts more than `unfocused`.

A state whose tables say nothing changes nothing, and costs nothing. The states are listed once, in `declared_settings.STATES`; another one (hovered, on another workspace) is a name there, a description, and whoever knows when a window is in it (`pdog/window_states.lua`).

Whether a window is over another one is only known where the desktop tells where windows are: on Hyprland and Sway. Elsewhere no window is ever in `over_window`. `unfocused` is known everywhere.

`stacking`, in every layer, is for what has to be read over another window:

| Line | |
|---|---|
| `needs_readable_background` | whether the window shows text that has to stay readable. Not set: the view says (folders, text, tables, documents: yes; images, videos, 3D models: no) |
| `opacity_gain` | how much more opaque such a window is while it's over another one: 0 nothing, 1 opaque, 0.5 (the default) halfway from its opacity to opaque |
| `fade_below` | how much another window of the app fades where such a window is over it: 0 nothing, 1 gone there, default 0.5 |

## Lists

Each kind of list has one table in every layer of `appearance`, `lists.<kind>`: `folder` for folders, `programs` for the running programs, `services` for the services, `sounds` for the audio apps and devices, `drives` for the drives, `history` for the history, `software` for the installed software. It holds the sort order, the filter and the view:

```toml
[appearance.default.lists.folder]
sort_by = "date"
direction = "descending"
view = "list"
columns = ["size", "date"]
filter_kinds = ["image", "video"]

[appearance.by_path."/home/NAME/Downloads".lists.folder]
filter_modified = ["week"]

[appearance.by_type.programs.lists.programs]
sort_by = "memory_bytes"
```

| Line | |
|---|---|
| `sort_by`, `direction`, `name_order` | what the list is sorted by: `name` or one of the kind's columns; `ascending` or `descending`; `natural` (2 before 10) or `plain` |
| `folder_position` | `mixed` or `first`; only for a kind whose items can be folders |
| `view`, `columns`, `tile_details` | `tiles`, `list`, or for folders `squares` (rectangles sized by what each item contains); the columns of the list view; the details below a tile's name |
| `hover_previews` | whether resting on an item in list view shows its preview |
| `side_preview`, `side_preview_width_pixels` | the preview of the selected item beside the list |
| `filter_words` | words that an item must contain: in its name for folders, in any property for other lists |
| `filter_<group>` | one line per filter group of the kind, with the choices that are on: `filter_kinds`, `filter_modified`, `filter_size`, `filter_length`, `filter_resolution` for folders; `filter_state`, `filter_memory` for programs; `filter_state`, `filter_scope` for services; `filter_direction`, `filter_kind` for audio apps and devices; `filter_kind`, `filter_state` for drives. `[]` lets everything through |

- **The kind's data decides what is valid:** its columns, filter groups and choices, and what counts where nothing is set (`arranging.FOLDER` in `lua/pdog/list_sorting.lua`, the others in `lua/pdog/list_types.lua`). A column or sort order that the kind doesn't have is reported like any other wrong value. A new kind gets its table by being in `list_kinds.every`; nothing is declared for it by hand.
- **Lines mix across layers** like everywhere else: a place that only says `direction` takes `sort_by` from the layers below. That is why a filter group can be `[]` and `filter_words` can be `""`: a place that opens without a filter says so over a layer below that has one.
- **What the app writes:** the sort, view and "Always open … with this filter" of a list go to its place (`by_path`, with the path of the folder, or the address of a list that isn't one, such as `programs`). "Use this order/view for all folders", and its counterpart for other lists, moves them to `by_type.<kind>` and removes those lines from every place. A filter that the app writes has a line for a group that is off only where a layer below says something for it.
- **Per window:** the filter that a window was closed with comes back with the window; it's state, not a setting.

## Declaration

**Everything that can be in the file is declared once, in `lua/pdog/settings_schema.lua`:** each table is a class whose `read` function has one line per setting, with its name, kind, default and description, made with `lua/data/declared.lua`. From that come

- **the types:** the checker infers them, so `settings.now().clipboard_history.enabled.value` is a Boolean, and a misspelled or renamed setting is an error at the place that uses it;
- **reading:** defaults, validation, layers, and the messages about what can't be used;
- **writing:** each setting has `to(value)`, a change for `settings.change`, so a write names the setting and not a path as text, and its value is checked, too;
- **the description** in the settings window, and **a JSON Schema** for other editors.

To add a setting, add its line there and use it. Names are only given as text where a person or a file gives them: in the window that shows the file, and in steps to undo that were kept from an earlier run.

What has to act on a change uses `settings.follow(f)`: `f(now)` is called at the start and after any change, and gives back what it can't use.

**For other editors,** the program keeps the schema in `$XDG_CACHE_HOME/pdog/settings.schema.json`, with the actions and graphics cards of this computer. VS Code with Even Better TOML takes it from the first line of the file: `#:schema file:///home/NAME/.cache/pdog/settings.schema.json`.

## Settings and state

A **setting** is a choice that someone could want on another computer or in git. Everything else that the program keeps is **state**, in `$XDG_STATE_HOME/pdog`: open windows, undo steps, what was used how often, connected devices, unsaved changes.

Changes in the browser stay in that browser ([web.md](web.md)). The page only gets the appearance and how data files are shown, without the paths in `by_path`.

## Reading and writing

- **`pdog/settings.lua` is the only module that opens the file.** It also reads it: everything else gets the typed values.
- **What isn't set has its default,** and the program writes only what was changed. A change from the program edits that line, or adds one, also in a list; comments, order and everything else stay as they are.
- **The file is reloaded when it changes,** and everything in it applies at once.
- **Values that can't be used are ignored,** one by one, and named in a message beside the window. Only `web_access` is stricter: a mistake in `block`, or a name in `web_access` that isn't known, blocks everything until it's corrected. If the file isn't valid TOML, the previous settings stay, and the program doesn't write to it until it is.
- **Read-only files,** such as Home Manager's links, aren't replaced. A change still applies, also after a restart: the program keeps it in its state and says once that it isn't in the file. The settings window shows it as unsaved, so it can be copied to where the file is made. When that file changes, the kept change is applied to the new one.
- **TOML rather than JSON:** one setting per line gives small diffs, it has comments, and adding a line doesn't change the one before. The price is long table names for deep settings (`[appearance.by_type.text.text_editor]`).

## Schemas

A TOML file can name its JSON Schema as in VS Code with Even Better TOML (Taplo): `#:schema <path or URL>` as a comment at the beginning. Without that, `json_schemas.by_file_name` and SchemaStore's list decide by file name, as for JSON.

## As one program of a settings manager

`~/git/rhizone/settings` describes a program's settings in a manifest. This file fits one: a TOML store in the config folder with `live = { type = "watch" }`, a stable path for each key, a known default, and no value for what the user hasn't set. Collections are tables whose keys are the identity (`notebooks."/path"`, `search_index.folders."/path"`, `appearance.by_type.text`), not lists. The exceptions are `clipboard_history.rules`, where the order counts, and the conditions in `web_access`, which have no name. State isn't in the file, so nothing in it has to be left out. The manifest itself isn't written yet; its keys, types and defaults can come from the declaration.

## Names

Each name is to be understood alone, with the standard term where there is one, and the unit at the end.

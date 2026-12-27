# Settings

All settings are in one file, `$XDG_CONFIG_HOME/everything/settings.toml`. Before, each feature had brought a file of its own (`look.json`, `clipboard.json`, `sharing.json`, `indexing.json`, `notebooks.json`), for no reason but that.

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

Five choices were on the wrong side, in `open.json`: the key and pointer bindings, "Keep running when all windows are closed", "Accept drops on the desktop" and the global search shortcut. They're settings now.

Changes in the browser stay in that browser ([web.md](web.md)). The page only gets the appearance and how data files are shown, without the paths in `by_path`.

## Reading and writing

- **`everything/settings.lua` is the only module that opens the file.** Each feature adds a function that gets the values, at the start and whenever they change.
- **What isn't set has its default,** and the program writes only what was changed. A change from the program edits that line, or adds one, also in a list; comments, order and everything else stay as they are.
- **The file is reloaded when it changes,** and everything in it applies at once.
- **Values that can't be used are ignored,** one by one, and named in a message beside the window. A name from before is reported with its new one. If the file isn't valid TOML, the previous settings stay, and the program doesn't write to it until it is.
- **Read-only files,** such as Home Manager's links, aren't replaced. A change still applies, also after a restart: the program keeps it in its state and says once that it isn't in the file. The settings window shows it as unsaved, so it can be copied to where the file is made. When that file changes, the kept change is applied to the new one.
- **TOML rather than JSON:** one setting per line gives small diffs, it has comments, and adding a line doesn't change the one before. The price is long table names for deep settings (`[appearance.by_type.text.text_editor]`).

## The files before

If `settings.toml` doesn't exist, it's made once from the five files and the choices in `open.json`. The files are left as they are and not read again. What can't be taken over is named, as is a file that can't be read. Values that are the default anyway aren't written for the clipboard history, sharing and the search index, as those files listed everything.

## Schemas

A TOML file can name its JSON Schema as in VS Code with Even Better TOML (Taplo): `#:schema <path or URL>` as a comment at the beginning. Without that, `json_schemas.by_file_name` and SchemaStore's list decide by file name, as for JSON.

## As one program of a settings manager

`~/git/rhizone/settings` describes a program's settings in a manifest. This file fits one: a TOML store in the config folder with `live = { type = "watch" }`, a stable path for each key, a known default, and no value for what the user hasn't set. Collections are tables whose keys are the identity (`notebooks."/path"`, `search_index.folders."/path"`, `appearance.by_type.text`), not lists. The exceptions are `clipboard_history.rules`, where the order counts, and the conditions in `web_access`, which have no name. State isn't in the file, so nothing in it has to be left out. The manifest itself isn't written yet; its keys, types and defaults can come from `settings_described.lua`.

## Names

Each name is to be understood alone, with the standard term where there is one, and the unit at the end. From before to now:

| Before | Now |
|---|---|
| **look.json** | |
| `as` | `appearance.color_scheme` |
| `all`, `light`, `dark` | `appearance.default`, `.light`, `.dark` |
| `types`, `things` | `appearance.by_type`, `.by_path` |
| `views` | `default_view` |
| `schemas`: `on`, `formats`, `files` | `json_schemas`: `enabled`, `enabled_by_format`, `by_file_name` |
| `schemas`: `sites` | `web_access.allow`, each as `{ host = "example.org", kind = "schema" }` |
| `preview_drops_mb`, `jpeg_quality` | `max_drag_preview_megabytes`, `edited_jpeg_quality` |
| **clipboard.json** | `clipboard_history` |
| `on`, `other_programs` | `enabled`, `record_other_programs` |
| `largest_format_mib`, `all_mib` | `max_format_mebibytes`, `max_total_mebibytes` |
| in `rules`: `format`, `encrypted`, `removable` | `mime_type`, `encrypted_disk`, `removable_disk` |
| **sharing.json** | `sharing` |
| `on`, `listen`, `addresses` | `enabled`, `listen_addresses`, `public_addresses` |
| `changes_without_encryption` | `allow_changes_without_encryption` |
| **indexing.json** | `search_index` |
| `after_first_search`, `never_index` | `index_after_first_search`, `excluded_file_names` |
| in `folders`: `copy_allowed` | `allow_readable_copy` |
| **notebooks.json** | `notebooks."/path"` |
| `kind` | `format` |
| `days`: `title`, `file`, `folder` | `journal_title_format`, `journal_file_name_format`, `journal_folder` |
| **open.json** | |
| `keys`, `pointer` | `key_bindings`, `pointer_bindings` |
| `key_anywhere`, `stays`, `drops` | `desktop.global_search_shortcut`, `.keep_running_without_windows`, `.accept_drops_on_desktop` |

Within a layer of the appearance (`everything/look_settings.lua` has them all, with what they mean):

| Before | Now | Names in it |
|---|---|---|
| `letters` | `text_scale` | |
| `space` | `spacing_scale` | |
| `round` | `corner_radius_scale` | |
| `outline` | `text_outline_scale` | |
| `blur` | `backdrop_blur` | |
| `through` | `click_through_empty_space` | |
| `behind` | `transparent_picture_background` | |
| `font` | `font` | `fallback` → `fallback_families`, `size` → `size_scale`, `features` → `opentype_features`, `axes` → `variation_axes` |
| `code_font` | `code_font` | `fallback` → `fallback_families`, `size` → `size_scale`, `features` → `opentype_features`, `axes` → `variation_axes` |
| `opacity` | `opacity` | `finder` → `search_window`, `marking` → `marking_menu`, `small` → `folder_item`, `line` → `border` |
| `backdrop` | `backdrop_effects` | as in `opacity` |
| `sort` | `folder_sort` | `by` → `sort_by`, `names` → `name_order`, `folders` → `folder_position` |
| `filter` | `folder_filter` | `text` → `name_contains`, `kinds` → `file_types`, `modified` → `date_modified`, `size` → `file_size` |
| `layout` | `folder_layout` | `as` → `view`, `tiles` → `tile_details`, `list` → `list_columns` |
| `help` | `typing_help` | `problems` → `problem_markers`, `completion` → `completion_suggestions`, `explanations` → `hover_explanations` |
| `editor` | `text_editor` | `wrap` → `wrap_lines`, `changed_lines` → `change_markers`, `whitespace` → `visible_whitespace`, `same_word` → `selection_match_highlights`, `position` → `cursor_position`, `position_always` → `cursor_position_always_visible` |
| `controls` | `window_controls` | `name` → `title`, `handle` → `move_handle`, `copy_path` → `copy_path_button`, `info` → `metadata_button`, `actions` → `action_buttons`, `more` → `menu_button`, `tools` → `editing_tools`, `changes` → `unsaved_changes_buttons`, `player` → `playback_controls`, `speed` → `playback_speed`, `sound_track` → `audio_track`, `filter` → `folder_filter`, `filter_rows` → `table_filter`, `sort` → `sort_order`, `layout` → `folder_layout` |
| `crop` | `crop_tool` | `outside` → `shade_opacity`, `outline` → `outline_scale` |
| `colors` | `colors` | `paper` → `background`, `ink` → `text`, `pale` → `secondary_text`, `line` → `border`, `mask` → `crop_shade` |
| `contrast` | `minimum_text_contrast` | `plain` → `unblurred_backdrop`, `blurred` → `blurred_backdrop` |

`opacity` as one number for everything is gone: each surface has its own line, so a value has one form. The names of the model settings are those of [models.md](models.md).

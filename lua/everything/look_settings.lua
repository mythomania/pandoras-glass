-- The appearance settings that everywhere, a theme, a type or a path can have, each with its name in settings.toml and where it is in a Partial (everything.look_layers).
-- Reading, writing, describing them and taking them over from look.json all go by this list, so another setting is another line here. Fonts and backdrop effects have a form of their own, which look_layers reads.
--
--   look_settings.all: List(Setting). look_settings.SECTIONS: what each section is about. look_settings.SURFACES: the names of what can have backdrop effects, by those of backdrop.effects
--   look_settings.FONT: the names of the settings of a font, by those in a Choice (text.font_choice)
--   look_settings.of(section, name) -> the Setting, or nil. section: "" for those that aren't in one
--   look_settings.now(section, name) -> what that was called in look.json is called now, or nil
local arranging = require("everything.arranging")
local filling = require("ui.filling")

local M = {}

-- section, name: in settings.toml. was: the same in look.json. into, key: the field of a Partial, and the name in it; "" for a field that is the value itself.
-- kind: "color": #1d2127. "number", "whole": from least to most. "switch": true or false; "bit": the same, 1 or 0 in the Partial. "choice": one of choices. "text". "words": a list, whose items are separated by spaces in the Partial. "edges": a list of four whole numbers: top, right, bottom, left.
--: Setting = { section = String, name = String, was_section = String, was = String, into = String, key = String, kind = String, least = Number, most = Number, choices = List(String), about = String }

-- The largest width of an edge of a nine-patch (pixels).
M.MOST_EDGE = 65535

M.SECTIONS = {
	{ name = "font", was = "font", about = "Font of text." },
	{ name = "code_font", was = "code_font", about = "Font of code. It doesn't have to be fixed-width." },
	{ name = "opacity", was = "opacity", about = "0: fully transparent, 1: opaque." },
	{ name = "backdrop_effects", was = "backdrop", about = "Effects on what is behind translucent windows and menus, such as blur, applied in order." },
	{ name = "folder_sort", was = "sort", about = "How folders are sorted." },
	{ name = "folder_filter", was = "filter", about = "What folders show at first." },
	{ name = "folder_layout", was = "layout", about = "How folders are laid out." },
	{ name = "typing_help", was = "help", about = "Help while editing text." },
	{ name = "text_editor", was = "editor", about = "Text and code." },
	{ name = "window_controls", was = "controls", about = "What is shown beside windows. What is hidden can still be done with the marking menu, by key and in the search window." },
	{ name = "picture", was = "picture", about = "Pictures in their own windows." },
	{ name = "background_picture", was = "background", about = "The picture behind transparent pictures, if transparent_picture_background is \"picture\"." },
	{ name = "crop_tool", was = "crop", about = "Cropping pictures." },
	{ name = "model", was = "model", about = "3D models." },
	{ name = "colors", was = "colors", about = "Colors such as #1d2127." },
	{ name = "minimum_text_contrast", was = "contrast", about = "Text with less contrast than this gets an outline to stay readable." },
} --: is(M.SECTIONS, List({ name = String, was = String, about = String }))

M.SURFACES = { window = "window", finder = "search_window", menu = "menu", marking = "marking_menu", panel = "panel" } --: is(M.SURFACES, Map(String, String))
M.FONT = { family = "family", fallback = "fallback_families", size = "size_scale", weight = "weight", features = "opentype_features", axes = "variation_axes" } --: is(M.FONT, Map(String, String))

local all = {} --: is(all, List(Setting))
M.all = all
-- In look.json a section had the name of the field it's read into, except for "sizes" and what isn't in a section.
local function add(section, into, name, key, kind, about)
	--: is(section, String); is(into, String); is(name, String); is(key, String); is(kind, String); is(about, String)
	local one = { section = section, name = name, was_section = section == "" and "" or into, was = key ~= "" and key or into, into = into, key = key, kind = kind, least = 0, most = 0, choices = {}, about = about } --: is(one, Setting)
	all[#all + 1] = one
	return one
end
--: is_function(add, { String, String, String, String, String, String }, { Setting })
local function number(section, into, name, key, least, most, about)
	--: is(section, String); is(into, String); is(name, String); is(key, String); is(least, Number); is(most, Number); is(about, String)
	local one = add(section, into, name, key, "number", about)
	one.least, one.most = least, most
	return one
end
--: is_function(number, { String, String, String, String, Number, Number, String }, { Setting })
local function choice(section, into, name, key, choices, about)
	--: is(section, String); is(into, String); is(name, String); is(key, String); is(choices, List(String)); is(about, String)
	add(section, into, name, key, "choice", about).choices = choices
end

local orders, parts = {}, {} --: is(orders, List(String)); is(parts, List(String))
for i, one in ipairs(arranging.orders) do orders[i] = one.id end
for i, one in ipairs(arranging.parts) do parts[i] = one.id end

number("", "sizes", "text_scale", "letters", 0.5, 4, "Text size, relative to normal.")
number("", "sizes", "spacing_scale", "space", 0, 4, "Spacing, relative to normal.")
number("", "sizes", "corner_radius_scale", "round", 0, 4, "Roundness of corners, relative to normal. 0: square.")
number("", "sizes", "text_outline_scale", "outline", 0, 4, "Width of the outline around text, relative to normal. 0: none.")
add("", "blur", "backdrop_blur", "", "switch", "Blur what is behind windows and menus. For more control, use backdrop_effects.")
add("", "through", "click_through_empty_space", "", "switch", "Clicks on empty space go to what is behind the window.")
choice("", "behind", "transparent_picture_background", "", { "nothing", "color", "checkerboard", "picture" }, "What is behind transparent pictures. picture: another one, which background_picture names.")

number("opacity", "opacity", "window", "window", 0, 1, "Opacity of windows.")
number("opacity", "opacity", "search_window", "finder", 0, 1, "Opacity of the search window.")
number("opacity", "opacity", "menu", "menu", 0, 1, "Opacity of menus.")
number("opacity", "opacity", "marking_menu", "marking", 0, 1, "Opacity of the marking menu. Not set: as menus, but at least 0.9, because it is over the text of the window.")
number("opacity", "opacity", "panel", "panel", 0, 1, "Opacity of panels, such as for sorting and filtering, and of suggestions while typing. Not set: as the marking menu.")
number("opacity", "opacity", "folder_item", "small", 0, 1, "Opacity of text previews in folders. Not set: as the window.")
number("opacity", "opacity", "border", "line", 0, 1, "Opacity of lines and borders.")

choice("folder_sort", "sort", "sort_by", "by", orders, "What folders are sorted by.")
choice("folder_sort", "sort", "direction", "direction", { "ascending", "descending" }, "")
choice("folder_sort", "sort", "name_order", "names", { "natural", "plain" }, "natural: 2 before 10. plain: 10 before 2.")
choice("folder_sort", "sort", "folder_position", "folders", { "mixed", "first" }, "Whether folders come before files.")

add("folder_filter", "filter", "name_contains", "text", "text", "Words in the name.")
add("folder_filter", "filter", "file_types", "kinds", "words", "Types of files, such as \"image\" and \"video\".")
choice("folder_filter", "filter", "date_modified", "modified", arranging.TIME_IDS, "Date modified.")
choice("folder_filter", "filter", "file_size", "size", arranging.SIZE_IDS, "File size.")

choice("folder_layout", "layout", "view", "as", { "tiles", "list" }, "Whether folders are shown as tiles or as a list.")
add("folder_layout", "layout", "tile_details", "tiles", "words", "What is below the names of the tiles.").choices = parts
add("folder_layout", "layout", "list_columns", "list", "words", "The columns of the list.").choices = parts

add("folder_layout", "layout", "side_preview", "preview", "switch", "Show a preview of the selected file beside the folder.")
number("folder_layout", "layout", "side_preview_width", "preview_wide", 80, 4000, "Width of that preview, in logical pixels.")

add("typing_help", "help", "problem_markers", "problems", "switch", "Mark errors in the text.")
add("typing_help", "help", "completion_suggestions", "completion", "switch", "Show suggestions while typing.")
add("typing_help", "help", "hover_explanations", "explanations", "switch", "Explain what is under the pointer.")

add("text_editor", "editor", "line_numbers", "line_numbers", "switch", "Not set: in code.")
add("text_editor", "editor", "wrap_lines", "wrap", "switch", "Wrap long lines at the edge of the window. Not set: yes.")
add("text_editor", "editor", "change_markers", "changed_lines", "switch", "Mark lines that changed since the last commit of the Git repository. Not set: yes.")
add("text_editor", "editor", "indent_guides", "indent_guides", "switch", "Lines that show the indentation. Not set: in code.")
add("text_editor", "editor", "visible_whitespace", "whitespace", "switch", "Show spaces and tabs. Not set: no.")
add("text_editor", "editor", "selection_match_highlights", "same_word", "switch", "Highlight other places with the selected text. Not set: yes.")
add("text_editor", "editor", "cursor_position", "position", "switch", "Show line, column and the size of the selection below the window, beside its name. Not set: in code.")
add("text_editor", "editor", "cursor_position_always_visible", "position_always", "switch", "Show them all the time, and not only while the pointer is over the window. Not set: no.")

add("window_controls", "controls", "title", "name", "switch", "The name. Messages and questions are always shown.")
add("window_controls", "controls", "move_handle", "handle", "switch", "The handle for moving the window.")
add("window_controls", "controls", "copy_path_button", "copy_path", "switch", "The button that copies the path.")
add("window_controls", "controls", "metadata_button", "info", "switch", "The button that shows the metadata.")
add("window_controls", "controls", "action_buttons", "actions", "switch", "Buttons for the most used actions.")
add("window_controls", "controls", "menu_button", "more", "switch", "The menu with all actions.")
add("window_controls", "controls", "editing_tools", "tools", "switch", "The tools while editing, and “Done editing”.")
add("window_controls", "controls", "unsaved_changes_buttons", "changes", "switch", "“Save”, “Save a copy” and “Discard changes” while there are unsaved changes.")
add("window_controls", "controls", "playback_controls", "player", "switch", "The controls for playing.")
add("window_controls", "controls", "playback_speed", "speed", "switch", "The playback speed.")
add("window_controls", "controls", "audio_track", "sound_track", "switch", "The audio track.")
add("window_controls", "controls", "subtitles", "subtitles", "switch", "The subtitles.")
add("window_controls", "controls", "folder_filter", "filter", "switch", "The filter of folders.")
add("window_controls", "controls", "table_filter", "filter_rows", "switch", "The filter of tables.")
add("window_controls", "controls", "sort_order", "sort", "switch", "The order of folders and tables.")
add("window_controls", "controls", "folder_layout", "layout", "switch", "Tiles or list.")

local MODES = "fit: all of it is visible. cover: no empty space, so the edges can be cut off. stretch: to the shape of the window. center: at its original size. tile: repeated. mirrored_tile: repeated, every second one mirrored. "
	.. "nine_patch: the corners keep their size, the rest is stretched. tiled_nine_patch: the rest is repeated."
local EDGES = "Width of the edges of a nine-patch, in pixels of the picture: top, right, bottom, left. Not set: as the marks in a .9.png file say, otherwise a third of its shorter side."
choice("picture", "picture", "scaling_mode", "mode", filling.MODES, MODES .. " Not set: fit.")
add("picture", "edges", "nine_patch_edges_pixels", "picture", "edges", EDGES)
add("background_picture", "background", "path", "path", "text", "Path of the picture, absolute or beginning with ~/.")
choice("background_picture", "background", "scaling_mode", "mode", filling.MODES, MODES .. " Not set: cover.")
number("background_picture", "sizes", "scale", "background_picture", 1 / 64, 32, "Size of the picture, relative to its original size, in the modes center, tile, mirrored_tile, nine_patch and tiled_nine_patch.")
add("background_picture", "edges", "nine_patch_edges_pixels", "background", "edges", EDGES)

number("crop_tool", "crop", "shade_opacity", "outside", 0, 1, "How much what is cropped off is covered with the color crop_shade. 0: not at all.")
number("crop_tool", "crop", "outline_scale", "outline", 0, 4, "Width of the line around what is kept, relative to normal. 0: none.")

number("model", "model", "directional_light_intensity", "directional_light_intensity", 0, 10, "How strong the light from one direction is. 1: as usual, 0: none.")
number("model", "model", "ambient_light_intensity", "ambient_light_intensity", 0, 10, "How strong the light from all around is. 1: as usual.")
number("model", "model", "directional_light_azimuth_degrees", "directional_light_azimuth_degrees", -180, 180, "Where the light comes from, seen from above. 0: from the front of the scene (its +z axis). Positive: from the right. Negative: from the left.")
number("model", "model", "directional_light_elevation_degrees", "directional_light_elevation_degrees", -90, 90, "How far above the ground the light comes from.")
number("model", "model", "camera_vertical_field_of_view_degrees", "camera_vertical_field_of_view_degrees", 1, 170, "Vertical field of view of the viewer's own camera.")
add("model", "model", "open_at_first_file_camera", "open_at_first_file_camera", "bit", "Open a model at the first camera of its file.")
number("model", "model", "supersampling_per_axis", "supersampling_per_axis", 1, 3, "How smooth edges are: the model is drawn this many times as large in each direction. 1: none. 2: as usual, 4 samples a pixel. 3: 9 samples, and slowest.").kind = "whole"

add("colors", "colors", "background", "paper", "color", "Background.")
add("colors", "colors", "text", "ink", "color", "Text.")
add("colors", "colors", "secondary_text", "pale", "color", "Less important text.")
add("colors", "colors", "border", "line", "color", "Lines and borders.")
add("colors", "colors", "accent", "accent", "color", "Selection and focus.")
add("colors", "colors", "crop_shade", "mask", "color", "What is cropped off.")

number("minimum_text_contrast", "contrast", "unblurred_backdrop", "plain", 1, 21, "Text gets an outline below this contrast.")
number("minimum_text_contrast", "contrast", "blurred_backdrop", "blurred", 1, 21, "The same, where the background is blurred.")

function M.of(section, name)
	--: is(section, String); is(name, String)
	for _, one in ipairs(M.all) do if one.section == section and one.name == name then return one end end
	return nil
end
--: is_function(M.of, { String, String }, { Optional(Setting) })

-- What the settings of 3D models were called in look.json before they got the usual terms.
local MODEL_BEFORE = { light = "directional_light_intensity", around = "ambient_light_intensity", light_side = "directional_light_azimuth_degrees", light_height = "directional_light_elevation_degrees", field = "camera_vertical_field_of_view_degrees", file_camera = "open_at_first_file_camera", smooth = "supersampling_per_axis" } --: is(MODEL_BEFORE, Map(String, String))

function M.now(section, name)
	--: is(section, String); is(name, String)
	if section == "" then for _, one in ipairs(M.SECTIONS) do if one.was == name then return one.name end end end
	if section == "model" then return MODEL_BEFORE[name] end
	if section == "font" or section == "code_font" then return M.FONT[name] end
	if section == "backdrop_effects" then return M.SURFACES[name] end
	for _, one in ipairs(M.all) do if one.section == section and one.was == name then return one.name end end
	return nil
end
--: is_function(M.now, { String, String }, { Optional(String) })

return M

-- What can be in settings.toml: each setting once, with its type, its usual value and what it means. The program reads the settings through this, and the settings window, the messages about the file and the schema for editors
-- are made from it (data.declared). docs/settings.md has the rules for names, and how layers and `default` work together.
--
--   read(at) -> Settings. read_layer(at) -> Layer: one table of `appearance`. NONE: the Settings of an empty file, to change settings with: NONE.desktop.keep_running_without_windows.to(true)
--   MOST_EDGE: the widest edge of a nine-patch, in pixels. READABLE: the least opacity of the marking menu and similar panels, unless it's set for them: they're over the text of the window
-- at.known has the names that only the running program knows: "commands", "types" (of files) and "graphics_cards".
local arranging = require("everything.arranging")
local cameras = require("model.camera")
local clipboard_rules = require("clipboard.rule_kind")
local declared = require("data.declared")
local effect_kinds = require("backdrop.kind")
local effects = require("backdrop.effects")
local filling = require("ui.filling")
local format_names = require("data.format_names")
local notations = require("colors.notation")
local web_rules = require("everything.web_rules")

local M = {}

--: local At = declared.At
--: local Known = declared.Known
local setting, optional, entries, section, whole_section, cascade, named = declared.setting, declared.optional, declared.entries, declared.section, declared.whole_section, declared.cascade, declared.named
local whole_table = declared.whole_table
local SWITCH, TEXT, COLOR, number, whole, choice, list = declared.SWITCH, declared.TEXT, declared.COLOR, declared.number, declared.whole, declared.choice, declared.list

M.MOST_EDGE = 65535
local TEXTS = list(TEXT) --: is(TEXTS, declared.Kind(List(String)))

-- Appearance -----------------------------------------------------------------------------------------------------

local Font = {}
Font.__index = Font
function Font.read(at, format)
	--: is(at, At); is(format, String)
	local face = declared.text({ is = "text", format = format }, function(text) return text ~= "" end, "the name of a font or the path of its file")
	local faces = list(face) --: is(faces, declared.Kind(List(String)))
	return setmetatable({
		family = optional(at, "family", face, "Name of an installed font, sans-serif, serif or monospace for the system's default, or the path of a font file."),
		fallback_families = optional(at, "fallback_families", faces, "Fonts for characters that the font doesn't have, in this order. The system's order comes after them."),
		size_scale = setting(at, "size_scale", number(0.5, 4), 1, "Size of this font, relative to normal, for fonts that look small or large."),
		weight = setting(at, "weight", number(1, 1000), 400, "400: regular, 700: bold."),
		-- What is said of another font doesn't fit this one.
		opentype_features = entries(at, "opentype_features", whole(0, 65535), {}, "OpenType features by their four letters, such as ss01 or liga. 1: on, 0: off.", { gone_with = "family" }),
		variation_axes = entries(at, "variation_axes", number(-32768, 32767), {}, "Axes of variable fonts by their four letters, such as opsz.", { gone_with = "family" }),
	}, Font)
end

local READABLE = 0.9
M.READABLE = READABLE
local function readable(value, from)
	--: is(value, Number); is(from, String)
	return from == "marking_menu" and value or math.max(value, READABLE)
end
--: is_function(readable, { Number, String }, { Number })
local PART = number(0, 1)

local Opacity = {}
Opacity.__index = Opacity
function Opacity.read(at)
	--: is(at, At)
	return setmetatable({
		default = optional(at, "default", PART, "Everything below that isn't set."),
		window = setting(at, "window", PART, 0.75, "Windows."),
		search_window = setting(at, "search_window", PART, 0.8, "The search window."),
		menu = setting(at, "menu", PART, 0.9, "Menus."),
		marking_menu = setting(at, "marking_menu", PART, READABLE, "The marking menu. Not set: as menus, but at least 0.9, because it is over the text of the window.", { follows = { "menu" }, adjusted = readable }),
		panel = setting(at, "panel", PART, READABLE, "Panels, such as for sorting and filtering, and suggestions while typing. Not set: as the marking menu.", { follows = { "marking_menu", "menu" }, adjusted = readable }),
		folder_item = setting(at, "folder_item", PART, 0.75, "Text previews in folders. Not set: as windows.", { follows = { "window" } }),
		border = setting(at, "border", PART, 1, "Lines and borders."),
	}, Opacity)
end

local EFFECTS = list(effects.KIND) --: is(EFFECTS, declared.Kind(List(effect_kinds.Effect)))
local BackdropEffects = {}
BackdropEffects.__index = BackdropEffects
function BackdropEffects.read(at)
	--: is(at, At)
	return setmetatable({
		default = optional(at, "default", EFFECTS, "Everything below that isn't set. [{ kind = \"blur\" }]: blurred. []: nothing."),
		window = optional(at, "window", EFFECTS, "Windows. Not set: blurred, unless they are fully transparent."),
		search_window = optional(at, "search_window", EFFECTS, "The search window. Not set: blurred, unless it is fully transparent."),
		menu = optional(at, "menu", EFFECTS, "Menus."),
		marking_menu = optional(at, "marking_menu", EFFECTS, "Not set: as menus.", { follows = { "menu" } }),
		panel = optional(at, "panel", EFFECTS, "Not set: as the marking menu.", { follows = { "marking_menu", "menu" } }),
	}, BackdropEffects)
end

local orders, parts = {}, {} --: is(orders, List(String)); is(parts, List(String))
for i, id in ipairs(arranging.orders(arranging.FOLDER)) do orders[i] = id end
for i, one in ipairs(arranging.parts) do parts[i] = one.id end
local ORDERS, PARTS = choice(orders), list(choice(parts)) --: is(PARTS, declared.Kind(List(String)))

local FolderSort = {}
FolderSort.__index = FolderSort
function FolderSort.read(at)
	--: is(at, At)
	return setmetatable({
		table = whole_table(at),
		sort_by = setting(at, "sort_by", ORDERS, "name", "What folders are sorted by."),
		direction = setting(at, "direction", choice({ "ascending", "descending" }), "ascending", ""),
		name_order = setting(at, "name_order", choice({ "natural", "plain" }), "natural", "natural: 2 before 10. plain: 10 before 2."),
		folder_position = setting(at, "folder_position", choice({ "mixed", "first" }), "mixed", "Whether folders come before files."),
	}, FolderSort)
end

local FolderFilter = {}
FolderFilter.__index = FolderFilter
function FolderFilter.read(at)
	--: is(at, At)
	return setmetatable({
		table = whole_table(at),
		name_contains = optional(at, "name_contains", TEXT, "Words in the name."),
		file_types = optional(at, "file_types", TEXTS, "Types of files, such as \"image\" and \"video\"."),
		date_modified = optional(at, "date_modified", choice(arranging.TIME_IDS), "Date modified."),
		file_size = optional(at, "file_size", choice(arranging.SIZE_IDS), "File size."),
	}, FolderFilter)
end

local FolderLayout = {}
FolderLayout.__index = FolderLayout
function FolderLayout.read(at)
	--: is(at, At)
	return setmetatable({
		table = whole_table(at),
		view = setting(at, "view", choice({ "tiles", "list" }), "tiles", "Whether folders are shown as tiles or as a list."),
		tile_details = setting(at, "tile_details", PARTS, { "size" }, "What is below the names of the tiles."),
		list_columns = setting(at, "list_columns", PARTS, { "size", "date", "type" }, "The columns of the list."),
		side_preview = setting(at, "side_preview", SWITCH, false, "Show a preview of the selected file beside the folder."),
		side_preview_width_pixels = setting(at, "side_preview_width_pixels", number(80, 4000), 320, "Width of that preview, in logical pixels."),
	}, FolderLayout)
end

local TypingHelp = {}
TypingHelp.__index = TypingHelp
function TypingHelp.read(at)
	--: is(at, At)
	return setmetatable({
		default = optional(at, "default", SWITCH, "Everything below that isn't set."),
		problem_markers = setting(at, "problem_markers", SWITCH, true, "Mark errors in the text."),
		completion_suggestions = setting(at, "completion_suggestions", SWITCH, true, "Show suggestions while typing."),
		hover_explanations = setting(at, "hover_explanations", SWITCH, true, "Explain what is under the pointer."),
	}, TypingHelp)
end

local TextEditor = {}
TextEditor.__index = TextEditor
function TextEditor.read(at)
	--: is(at, At)
	return setmetatable({
		line_numbers = optional(at, "line_numbers", SWITCH, "Not set: in code."),
		wrap_lines = setting(at, "wrap_lines", SWITCH, true, "Wrap long lines at the edge of the window."),
		change_markers = setting(at, "change_markers", SWITCH, true, "Mark lines that changed since the last commit of the Git repository."),
		indent_guides = optional(at, "indent_guides", SWITCH, "Lines that show the indentation. Not set: in code."),
		visible_whitespace = setting(at, "visible_whitespace", SWITCH, false, "Show spaces and tabs."),
		selection_match_highlights = setting(at, "selection_match_highlights", SWITCH, true, "Highlight other places with the selected text."),
		cursor_position = optional(at, "cursor_position", SWITCH, "Show line, column and the size of the selection below the window, beside its name. Not set: in code."),
		cursor_position_always_visible = setting(at, "cursor_position_always_visible", SWITCH, false, "Show them all the time, and not only while the pointer is over the window."),
	}, TextEditor)
end

local WindowControls = {}
WindowControls.__index = WindowControls
function WindowControls.read(at)
	--: is(at, At)
	return setmetatable({
		default = optional(at, "default", SWITCH, "Everything below that isn't set."),
		title = setting(at, "title", SWITCH, true, "The name. Messages and questions are always shown."),
		move_handle = setting(at, "move_handle", SWITCH, true, "The handle for moving the window."),
		copy_path_button = setting(at, "copy_path_button", SWITCH, true, "The button that copies the path."),
		metadata_button = setting(at, "metadata_button", SWITCH, true, "The button that shows the metadata."),
		action_buttons = setting(at, "action_buttons", SWITCH, true, "Buttons for the most used actions."),
		menu_button = setting(at, "menu_button", SWITCH, true, "The menu with all actions."),
		editing_tools = setting(at, "editing_tools", SWITCH, true, "The tools while editing, and “Done editing”."),
		unsaved_changes_buttons = setting(at, "unsaved_changes_buttons", SWITCH, true, "“Save”, “Save a copy” and “Discard changes” while there are unsaved changes."),
		playback_controls = setting(at, "playback_controls", SWITCH, true, "The controls for playing."),
		playback_speed = setting(at, "playback_speed", SWITCH, true, "The playback speed."),
		audio_track = setting(at, "audio_track", SWITCH, true, "The audio track."),
		subtitles = setting(at, "subtitles", SWITCH, true, "The subtitles."),
		folder_filter = setting(at, "folder_filter", SWITCH, true, "The filter of folders."),
		table_filter = setting(at, "table_filter", SWITCH, true, "The filter of tables."),
		sort_order = setting(at, "sort_order", SWITCH, true, "The order of folders and tables."),
		folder_layout = setting(at, "folder_layout", SWITCH, true, "Tiles or list."),
	}, WindowControls)
end

local MODES = "fit: all of it is visible. cover: no empty space, so the edges can be cut off. stretch: to the shape of the window. center: at its original size. tile: repeated. mirrored_tile: repeated, every second one mirrored. "
	.. "nine_patch: the corners keep their size, the rest is stretched. tiled_nine_patch: the rest is repeated."
local EDGES = "Width of the edges of a nine-patch, in pixels of the picture: top, right, bottom, left. Not set: as the marks in a .9.png file say, otherwise a third of its shorter side."
local MODE, FOUR_EDGES = choice(filling.MODES), list(whole(0, M.MOST_EDGE), 4, 4) --: is(FOUR_EDGES, declared.Kind(List(Number)))

local Picture = {}
Picture.__index = Picture
function Picture.read(at)
	--: is(at, At)
	return setmetatable({
		scaling_mode = setting(at, "scaling_mode", MODE, "fit", MODES),
		nine_patch_edges_pixels = optional(at, "nine_patch_edges_pixels", FOUR_EDGES, EDGES),
	}, Picture)
end

local BackgroundPicture = {}
BackgroundPicture.__index = BackgroundPicture
function BackgroundPicture.read(at)
	--: is(at, At)
	return setmetatable({
		path = optional(at, "path", TEXT, "Path of the picture, absolute or beginning with ~/."),
		scaling_mode = setting(at, "scaling_mode", MODE, "cover", MODES),
		scale = setting(at, "scale", number(1 / 64, 32), 1, "Size of the picture, relative to its original size, in the modes center, tile, mirrored_tile, nine_patch and tiled_nine_patch."),
		nine_patch_edges_pixels = optional(at, "nine_patch_edges_pixels", FOUR_EDGES, EDGES),
	}, BackgroundPicture)
end

local CropTool = {}
CropTool.__index = CropTool
function CropTool.read(at)
	--: is(at, At)
	return setmetatable({
		shade_opacity = setting(at, "shade_opacity", PART, 0.7, "How much what is cropped off is covered with the color crop_shade. 0: not at all."),
		outline_scale = setting(at, "outline_scale", number(0, 4), 0, "Width of the line around what is kept, relative to normal. 0: none."),
	}, CropTool)
end

-- The usual light comes from behind the left shoulder of someone who looks at the front of the scene.
local Model = {}
Model.__index = Model
function Model.read(at)
	--: is(at, At)
	return setmetatable({
		directional_light_intensity = setting(at, "directional_light_intensity", number(0, 10), 1, "How strong the light from one direction is. 0: none."),
		ambient_light_intensity = setting(at, "ambient_light_intensity", number(0, 10), 1, "How strong the light from all around is."),
		directional_light_azimuth_degrees = setting(at, "directional_light_azimuth_degrees", number(-180, 180), -33.7, "Where the light comes from, seen from above. 0: from the front of the scene (its +z axis). Positive: from the right. Negative: from the left."),
		directional_light_elevation_degrees = setting(at, "directional_light_elevation_degrees", number(-90, 90), 48, "How far above the ground the light comes from."),
		camera_vertical_field_of_view_degrees = setting(at, "camera_vertical_field_of_view_degrees", number(1, 170), math.floor(cameras.FIELD * 180 / math.pi * 1000 + 0.5) / 1000, "Vertical field of view of the viewer's own camera."),
		open_at_first_file_camera = setting(at, "open_at_first_file_camera", SWITCH, true, "Open a model at the first camera of its file."),
		supersampling_per_axis = setting(at, "supersampling_per_axis", whole(1, 3), 2, "How smooth edges are: the model is drawn this many times as large in each direction. 1: none. 2: 4 samples a pixel. 3: 9 samples, and slowest."),
	}, Model)
end

-- The usual ones are those of the light color scheme; everything.shipped has the dark ones.
local Colors = {}
Colors.__index = Colors
function Colors.read(at)
	--: is(at, At)
	return setmetatable({
		background = setting(at, "background", COLOR, 0xffffffff, "Background."),
		text = setting(at, "text", COLOR, 0xff1d2127, "Text."),
		secondary_text = setting(at, "secondary_text", COLOR, 0xff454c59, "Less important text."),
		border = setting(at, "border", COLOR, 0xffc3c9d4, "Lines and borders."),
		accent = setting(at, "accent", COLOR, 0xff2f6fde, "Selection and focus."),
		crop_shade = setting(at, "crop_shade", COLOR, 0xff000000, "What is cropped off."),
	}, Colors)
end

local CONTRAST = number(1, 21)
local MinimumTextContrast = {}
MinimumTextContrast.__index = MinimumTextContrast
function MinimumTextContrast.read(at)
	--: is(at, At)
	return setmetatable({
		default = optional(at, "default", CONTRAST, "Everything below that isn't set."),
		unblurred_backdrop = setting(at, "unblurred_backdrop", CONTRAST, 4.5, "Where the background isn't blurred."),
		blurred_backdrop = setting(at, "blurred_backdrop", CONTRAST, 3, "Where the background is blurred."),
	}, MinimumTextContrast)
end

local function read_font(at)
	--: is(at, At)
	return Font.read(at, "font")
end
local function read_code_font(at)
	--: is(at, At)
	return Font.read(at, "code font")
end

local Layer = {}
Layer.__index = Layer
function Layer.read(at)
	--: is(at, At)
	return setmetatable({
		font = read_font(section(at, "font", "Font of text.")),
		code_font = read_code_font(section(at, "code_font", "Font of code. It doesn't have to be fixed-width.")),
		text_scale = setting(at, "text_scale", number(0.5, 4), 1, "Text size, relative to normal."),
		spacing_scale = setting(at, "spacing_scale", number(0, 4), 1, "Spacing, relative to normal."),
		corner_radius_scale = setting(at, "corner_radius_scale", number(0, 4), 1, "Roundness of corners, relative to normal. 0: square."),
		text_outline_scale = optional(at, "text_outline_scale", number(0, 4), "Width of the outline around text, relative to normal. 0: none. Not set: 1 where the text would be hard to read."),
		click_through_empty_space = setting(at, "click_through_empty_space", SWITCH, false, "Clicks on empty space go to what is behind the window."),
		transparent_picture_background = setting(at, "transparent_picture_background", choice({ "nothing", "color", "checkerboard", "picture" }), "color", "What is behind transparent pictures. picture: another one, which background_picture names."),
		opacity = Opacity.read(cascade(at, "opacity", "0: fully transparent, 1: opaque.")),
		backdrop_effects = BackdropEffects.read(cascade(at, "backdrop_effects", "Effects on what is behind translucent windows and menus, such as blur, applied in order.")),
		folder_sort = FolderSort.read(whole_section(at, "folder_sort", "How folders are sorted.")),
		folder_filter = FolderFilter.read(whole_section(at, "folder_filter", "What folders show at first.")),
		folder_layout = FolderLayout.read(whole_section(at, "folder_layout", "How folders are laid out.")),
		typing_help = TypingHelp.read(cascade(at, "typing_help", "Help while editing text.")),
		text_editor = TextEditor.read(section(at, "text_editor", "Text and code.")),
		window_controls = WindowControls.read(cascade(at, "window_controls", "What is shown beside windows. What is hidden can still be done with the marking menu, by key and in the search window.")),
		picture = Picture.read(section(at, "picture", "Pictures in their own windows.")),
		background_picture = BackgroundPicture.read(section(at, "background_picture", "The picture behind transparent pictures, if transparent_picture_background is \"picture\".")),
		crop_tool = CropTool.read(section(at, "crop_tool", "Cropping pictures.")),
		model = Model.read(section(at, "model", "3D models.")),
		colors = Colors.read(section(at, "colors", "Colors such as #1d2127.")),
		minimum_text_contrast = MinimumTextContrast.read(cascade(at, "minimum_text_contrast", "Text with less contrast than this gets an outline to stay readable.")),
	}, Layer)
end
M.read_layer = Layer.read

local INTERFACE = { name = "interface", about = "Search, menus and dialogs. Toolbars only take the fonts." } --: is(INTERFACE, Known)

local Appearance = {}
Appearance.__index = Appearance
function Appearance.read(at)
	--: is(at, At)
	local kinds = {} --: is(kinds, List(Known))
	for i, one in ipairs(at.known.types or {}) do kinds[i] = one end
	kinds[#kinds + 1] = INTERFACE
	return setmetatable({
		color_scheme = setting(at, "color_scheme", choice({ "system", "dark", "light" }), "system", ""),
		default = Layer.read(section(at, "default", "Everywhere.")),
		light = Layer.read(section(at, "light", "Only with the light color scheme.")),
		dark = Layer.read(section(at, "dark", "Only with the dark color scheme.")),
		by_type = named(at, "by_type", Layer.read, kinds, "By type of file."),
		by_path = named(at, "by_path", Layer.read, {}, "By file or folder, with its path as the name."),
	}, Appearance)
end

-- The rest -------------------------------------------------------------------------------------------------------

local MEBIBYTES = number(1, 16384)
local ModelLimits = {}
ModelLimits.__index = ModelLimits
function ModelLimits.read(at)
	--: is(at, At)
	return setmetatable({
		max_reader_memory_mebibytes = setting(at, "max_reader_memory_mebibytes", number(16, 16384), 512, "Memory that the process may take that reads a 3D model."),
		max_read_seconds = setting(at, "max_read_seconds", number(1, 3600), 20, "How long reading a 3D model may take, by the clock."),
		max_geometry_mebibytes = setting(at, "max_geometry_mebibytes", MEBIBYTES, 256, "The most geometry of a 3D model that is drawn."),
		max_draw_seconds_per_frame = setting(at, "max_draw_seconds_per_frame", number(1, 600), 10, "How long one picture of a 3D model may take before it's given up."),
		max_texture_size_pixels = setting(at, "max_texture_size_pixels", whole(1, 8192), 2048, "The longer side of a texture of a 3D model. A larger one is shown less sharp."),
		max_texture_memory_mebibytes = setting(at, "max_texture_memory_mebibytes", MEBIBYTES, 256, "The most that all textures of a 3D model take. Above it the largest are shown less sharp."),
		max_web_page_geometry_mebibytes = setting(at, "max_web_page_geometry_mebibytes", MEBIBYTES, 64, "The most geometry of a 3D model that a web page loads by itself. Above it the page shows a picture of the model and offers to load it anyway."),
		max_web_page_texture_memory_mebibytes = setting(at, "max_web_page_texture_memory_mebibytes", MEBIBYTES, 64, "The most that all textures of a 3D model take in a web page. Above it the largest are shown less sharp."),
	}, ModelLimits)
end

-- By the id of a format: a Setting whose value is nil where the size of the file decides.
--: Views = Map(String, declared.Setting(Optional(String)))
local function read_views(at)
	--: is(at, At)
	local out = {} --: is(out, Views)
	for _, one in ipairs(format_names.all) do out[one.id] = optional(at, one.id, choice({ "tree", "text" }), one.label .. " files. Not set: as a tree, or as text if the file is so large that the tree is slow.", { unset = "by size" }) end
	for _, one in ipairs({ { id = "markdown", label = "Markdown" }, { id = "html", label = "HTML" }, { id = "org", label = "Org" } }) do
		out[one.id] = optional(at, one.id, choice({ "formatted", "text" }), one.label .. " files. Not set: formatted, or as text if the file is very large.", { unset = "by size" })
	end
	out.board = optional(at, "board", choice({ "board", "text" }), "Drawings of Excalidraw and JSON Canvas files. Not set: as a board.", { unset = "board" })
	for _, one in ipairs({ { id = "csv", label = "CSV" }, { id = "tsv", label = "TSV" } }) do out[one.id] = optional(at, one.id, choice({ "table", "text" }), one.label .. " files. Not set: as a table.", { unset = "table" }) end
	return out
end
--: is_function(read_views, { At }, { Views })

--: Switches = Map(String, declared.Setting(Boolean))
local function read_formats(at)
	--: is(at, At)
	optional(at, "default", SWITCH, "Every format below that isn't set.")
	local out = {} --: is(out, Switches)
	for _, one in ipairs(format_names.all) do out[one.id] = setting(at, one.id, SWITCH, true, one.label .. " files.") end
	return out
end
--: is_function(read_formats, { At }, { Switches })

local JsonSchemas = {}
JsonSchemas.__index = JsonSchemas
function JsonSchemas.read(at)
	--: is(at, At)
	return setmetatable({
		enabled_by_format = read_formats(cascade(at, "enabled_by_format", "Whether schemas are used, which say what can be in a data file.")),
		by_file_name = entries(at, "by_file_name", TEXT, {}, "Name or pattern such as *.app.json, and the address or path of its schema, or none."),
	}, JsonSchemas)
end

local WebAccess = {}
WebAccess.__index = WebAccess
function WebAccess.read(at)
	--: is(at, At)
	local block = setting(at, "block", web_rules.BLOCKED, {}, "What is never loaded, even if “allow” has it. A mistake in it blocks everything until it's corrected.")
	local allow = setting(at, "allow", web_rules.ALLOWED, {}, "What is loaded from the web without asking, such as pictures in a document. An entry with nothing in it, {}: everything.")
	-- What isn't known may be a misspelled `block`.
	if declared.has_mistake(at, "everything is blocked until this is corrected") then block.value = { {} } end
	return setmetatable({ allow = allow, block = block }, WebAccess)
end

local ClipboardHistory = {}
ClipboardHistory.__index = ClipboardHistory
function ClipboardHistory.read(at)
	--: is(at, At)
	return setmetatable({
		enabled = setting(at, "enabled", SWITCH, true, "Remember what is copied."),
		record_other_programs = setting(at, "record_other_programs", SWITCH, true, "Also what is copied in other programs."),
		excluded_programs = setting(at, "excluded_programs", TEXTS, {}, "IDs of programs whose copies are never remembered, such as org.keepassxc.KeePassXC."),
		max_format_mebibytes = setting(at, "max_format_mebibytes", number(0, 65536), 64, "Larger copies aren't remembered."),
		max_total_mebibytes = setting(at, "max_total_mebibytes", number(0, 1048576), 2048, "When there is more, the oldest copies are removed."),
		rules = setting(at, "rules", list(clipboard_rules.KIND), clipboard_rules.USUAL, "What is remembered, and for how long. The first rule that matches counts. They replace the usual rules."),
	}, ClipboardHistory)
end

local Sharing = {}
Sharing.__index = Sharing
function Sharing.read(at)
	--: is(at, At)
	return setmetatable({
		enabled = setting(at, "enabled", SWITCH, false, "Share files and folders with browsers on other devices."),
		listen_addresses = setting(at, "listen_addresses", TEXTS, { "localhost" }, "Where others can connect: localhost, 0.0.0.0 for all networks, an IP address, or the path of a socket."),
		-- One that no known service has, and always the same, so that a link stays good after a new start. Browsers keep what they are connected by for each port.
		port = setting(at, "port", whole(0, 65535), 8427, ""),
		public_addresses = setting(at, "public_addresses", TEXTS, {}, "Addresses under which a proxy makes this computer reachable, such as https://example.org."),
		allow_changes_without_encryption = setting(at, "allow_changes_without_encryption", SWITCH, false, "Let devices change files although others in the network could read along."),
		keep_previous_versions = setting(at, "keep_previous_versions", SWITCH, true, "Move the previous version to the trash when a device changes a file."),
	}, Sharing)
end

local IndexedFolder = {}
IndexedFolder.__index = IndexedFolder
function IndexedFolder.read(at)
	--: is(at, At)
	return setmetatable({
		allow_readable_copy = setting(at, "allow_readable_copy", SWITCH, false, "Index it although it's encrypted, removable or on another computer. The index has a readable copy of its texts."),
		paused = setting(at, "paused", SWITCH, false, ""),
	}, IndexedFolder)
end

-- Files that usually have passwords or keys.
local PRIVATE = { "id_rsa", "id_dsa", "id_ecdsa", "id_ed25519", "*.pem", "*.key", "*.ppk", "*.p12", "*.pfx", "*.jks", "*.keystore", "*.kdbx", "*.env", ".env*", "secrets.{json,yaml,yml,toml,ini,txt}", "credentials", "credentials.{json,yaml,yml,toml,ini}", "*.tfstate", ".netrc", ".pgpass", ".htpasswd" }

local SearchIndex = {}
SearchIndex.__index = SearchIndex
function SearchIndex.read(at)
	--: is(at, At)
	return setmetatable({
		index_after_first_search = setting(at, "index_after_first_search", SWITCH, false, "Index a folder after the first search in it, unless it's encrypted, removable or on another computer."),
		excluded_file_names = setting(at, "excluded_file_names", TEXTS, PRIVATE, "Names and patterns of files that are never indexed. Not set: those that usually have passwords or keys."),
		folders = named(at, "folders", IndexedFolder.read, {}, "Indexed folders, with the path as the name."),
	}, SearchIndex)
end

local Notebook = {}
Notebook.__index = Notebook
function Notebook.read(at)
	--: is(at, At)
	return setmetatable({
		format = setting(at, "format", choice({ "obsidian", "logseq", "org" }), "obsidian", "obsidian: Markdown files."),
		journal_title_format = optional(at, "journal_title_format", TEXT, "Logseq: how the title of a day is written."),
		journal_file_name_format = optional(at, "journal_file_name_format", TEXT, "Logseq: how the file of a day is called."),
		journal_folder = optional(at, "journal_folder", TEXT, "Logseq: the folder with the days."),
	}, Notebook)
end

local Desktop = {}
Desktop.__index = Desktop
function Desktop.read(at)
	--: is(at, At)
	return setmetatable({
		keep_running_without_windows = setting(at, "keep_running_without_windows", SWITCH, false, "Keep running after the last window is closed."),
		accept_drops_on_desktop = setting(at, "accept_drops_on_desktop", SWITCH, false, "Open what is dropped on empty space of the desktop. Clicks there don't reach other programs then."),
		global_search_shortcut = setting(at, "global_search_shortcut", SWITCH, false, "Ask the desktop for a shortcut that opens the search window from anywhere."),

		global_shortcuts = setting(at, "global_shortcuts", TEXTS, {}, "Actions that the desktop is asked for a shortcut from anywhere for, such as [\"shelf\", \"capture_screen\"]. Where the desktop has no such shortcuts, bind a key to a command such as: everything do shelf"),
	}, Desktop)
end

local NOTATIONS, SHOWN = {}, {} --: is(NOTATIONS, List(String)); is(SHOWN, List(String))
for i, one in ipairs(notations.all) do NOTATIONS[i], SHOWN[i] = one.id, one.id .. ": " .. one.label end

local Settings = {}
Settings.__index = Settings
function Settings.read(at)
	--: is(at, At)
	local cards = { "none", "auto" } --: is(cards, List(String))
	for _, one in ipairs(at.known.graphics_cards or {}) do cards[#cards + 1] = one.name end
	local card = declared.text({ is = "text", choices = cards }, function(text) return text == "none" or text == "auto" or text:find("^%x%x%x%x:%x%x%x%x$") ~= nil end, "\"none\", \"auto\" or a PCI ID such as \"1002:744c\"")
	local commands = at.known.commands or {}
	return setmetatable({
		graphics_card = setting(at, "graphics_card", card, "none", "Graphics card that draws windows. none: the processor draws them. auto: the card that the desktop uses. Or the PCI ID of a card."),
		color_notation = setting(at, "color_notation", choice(NOTATIONS), notations.by_id(nil).id, "How picked colors are written: " .. table.concat(SHOWN, ", ") .. "."),
		model_limits = ModelLimits.read(section(at, "model_limits", "Limits for 3D models.")),
		live_list_interval_seconds = setting(at, "live_list_interval_seconds", number(0.5, 60), 2, "How often a list that measures, such as the running programs, looks again while it's open, in seconds."),
		max_drag_preview_megabytes = setting(at, "max_drag_preview_megabytes", number(0, 512), 16, "Largest picture, in MB, that is previewed in a folder while it's dragged from another application. 0: never."),
		edited_jpeg_quality = optional(at, "edited_jpeg_quality", whole(1, 100), "Quality of an edited JPEG picture that has to be encoded again as a whole, as when its left or top edge was cropped. 100: best, and largest.", { unset = "as the file" }),
		appearance = Appearance.read(section(at, "appearance", "Colors, fonts, transparency, and how things are shown. What is said of a type counts more than the default, and of a path more than of its type.")),
		default_view = read_views(section(at, "default_view", "How files open, by format.")),
		json_schemas = JsonSchemas.read(section(at, "json_schemas", "JSON Schemas of data files (JSON, YAML, TOML and similar).")),
		web_access = WebAccess.read(section(at, "web_access", "Loading from the web. A server that is asked learns when a file is opened and the network address of this computer.")),
		clipboard_history = ClipboardHistory.read(section(at, "clipboard_history", "Clipboard history.")),
		sharing = Sharing.read(section(at, "sharing", "Sharing with other devices.")),
		search_index = SearchIndex.read(section(at, "search_index", "Search in the contents of files.")),
		notebooks = named(at, "notebooks", Notebook.read, {}, "Folders with notes, with the path as the name."),
		desktop = Desktop.read(section(at, "desktop", "The desktop around the windows.")),
		key_bindings = entries(at, "key_bindings", TEXTS, commands, "Keys by command, such as [\"ctrl+shift+z\"]. An empty list removes them. Not set: the usual ones."),
		pointer_bindings = entries(at, "pointer_bindings", TEXTS, commands, "The same for pointer inputs, such as [\"right:down\"]."),
	}, Settings)
end
M.read = Settings.read
M.NONE = declared.read(Settings.read, {}, {}, nil, nil) --: is(M.NONE, Settings)

return M

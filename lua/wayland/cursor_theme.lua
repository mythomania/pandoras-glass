-- Loads pointer images from the desktop's cursor theme in the same way as libXcursor and libwayland-cursor, for compositors without
-- cursor-shape-v1.
local path = require("path")

-- pixels: width × height premultiplied ARGB values of 32 bits, little-endian, rows from top to bottom.
--: CursorImage = { width = Number, height = Number, hotspot_x = Number, hotspot_y = Number, pixels = String }
-- read_file, in all functions: Receives a path. Returns nil if the file can't be read.

local M = {}

-- The file names of each shape in themes: the CSS name first, then the X11 core cursor names and other legacy names that themes still use,
-- as in the fallbacks of GTK's backends.
local THEME_FILE_NAMES = {
	default = { "default", "left_ptr", "arrow", "top_left_arrow" },
	context_menu = { "context-menu", "left_ptr" },
	help = { "help", "question_arrow", "whats_this", "left_ptr_help" },
	pointer = { "pointer", "hand2", "pointing_hand", "hand1", "hand" },
	progress = { "progress", "left_ptr_watch", "half-busy" },
	wait = { "wait", "watch" },
	cell = { "cell", "plus" },
	crosshair = { "crosshair", "cross", "tcross" },
	text = { "text", "xterm", "ibeam" },
	vertical_text = { "vertical-text", "xterm" },
	alias = { "alias", "dnd-link", "link" },
	copy = { "copy", "dnd-copy" },
	move = { "move", "dnd-move", "fleur" },
	no_drop = { "no-drop", "dnd-none", "dnd-no-drop" },
	not_allowed = { "not-allowed", "crossed_circle", "forbidden", "circle" },
	grab = { "grab", "openhand", "hand1" },
	grabbing = { "grabbing", "closedhand", "fleur" },
	all_scroll = { "all-scroll", "fleur" },
	col_resize = { "col-resize", "sb_h_double_arrow", "split_h", "h_double_arrow" },
	row_resize = { "row-resize", "sb_v_double_arrow", "split_v", "v_double_arrow" },
	n_resize = { "n-resize", "top_side" },
	e_resize = { "e-resize", "right_side" },
	s_resize = { "s-resize", "bottom_side" },
	w_resize = { "w-resize", "left_side" },
	ne_resize = { "ne-resize", "top_right_corner" },
	nw_resize = { "nw-resize", "top_left_corner" },
	se_resize = { "se-resize", "bottom_right_corner" },
	sw_resize = { "sw-resize", "bottom_left_corner" },
	ew_resize = { "ew-resize", "sb_h_double_arrow", "h_double_arrow", "size_hor" },
	ns_resize = { "ns-resize", "sb_v_double_arrow", "v_double_arrow", "size_ver" },
	nesw_resize = { "nesw-resize", "fd_double_arrow", "size_bdiag" },
	nwse_resize = { "nwse-resize", "bd_double_arrow", "size_fdiag" },
	zoom_in = { "zoom-in", "zoom_in" },
	zoom_out = { "zoom-out", "zoom_out" },
}
--: is(THEME_FILE_NAMES, Map(String, List(String)))

-- Returns the theme's name and the size of cursors in logical pixels.
local function read_settings(get_environment_variable)
	--: is(get_environment_variable, Function({ String }, { Optional(String) }))
	--: returns(String, Number)
	local theme_name = get_environment_variable("XCURSOR_THEME")
	local size = tonumber(get_environment_variable("XCURSOR_SIZE") or "")
	if not theme_name or theme_name == "" then theme_name = "default" end
	if not size or size <= 0 then size = 24 end
	return theme_name, size
end

local function split_at_colons(text)
	--: is(text, String)
	--: returns(List(String))
	local parts = {}
	for part in text:gmatch("[^:]+") do parts[#parts + 1] = part end
	return parts
end

-- Returns the directories to search for themes: $XCURSOR_PATH, otherwise the icon directories of the XDG Base Directory Specification.
local function list_theme_directories(get_environment_variable)
	--: is(get_environment_variable, Function({ String }, { Optional(String) }))
	--: returns(List(String))
	local cursor_path = get_environment_variable("XCURSOR_PATH")
	if cursor_path and cursor_path ~= "" then return split_at_colons(cursor_path) end
	local home = get_environment_variable("HOME") or ""
	local directories = {} --: is(directories, List(String))
	local data_home = get_environment_variable("XDG_DATA_HOME")
	if not data_home or data_home == "" then data_home = home ~= "" and path.join(home, ".local/share") or nil end
	if data_home then directories[#directories + 1] = path.join(data_home, "icons") end
	if home ~= "" then directories[#directories + 1] = path.join(home, ".icons") end
	local data_directories = get_environment_variable("XDG_DATA_DIRS")
	if not data_directories or data_directories == "" then data_directories = "/usr/local/share:/usr/share" end
	for _, directory in ipairs(split_at_colons(data_directories)) do directories[#directories + 1] = path.join(directory, "icons") end
	directories[#directories + 1] = "/usr/share/pixmaps"
	return directories
end

-- Returns nil if the bytes end too early.
local function read_u32(bytes, offset)
	--: is(bytes, String); is(offset, Number)
	--: returns(Optional(Number))
	local a, b, c, d = bytes:byte(offset + 1, offset + 4)
	return a and b and c and d and a + b * 256 + c * 65536 + d * 16777216
end

-- The magic number of Xcursor files ("Xcur"), and the type of chunks with images.
local FILE_MAGIC, IMAGE_TYPE = 0x72756358, 0xfffd0002

-- Returns the image of a chunk, or nil if the chunk isn't valid.
local function read_image_chunk(bytes, offset)
	--: is(bytes, String); is(offset, Number)
	--: returns(Optional(CursorImage))
	local header_size, chunk_type = read_u32(bytes, offset), read_u32(bytes, offset + 4)
	local width, height = read_u32(bytes, offset + 16), read_u32(bytes, offset + 20)
	local hotspot_x, hotspot_y, delay_ms = read_u32(bytes, offset + 24), read_u32(bytes, offset + 28), read_u32(bytes, offset + 32)
	if not (header_size and width and height and hotspot_x and hotspot_y and delay_ms) or chunk_type ~= IMAGE_TYPE then return nil end
	local pixels_offset = offset + header_size
	if width == 0 or height == 0 or width > 0x7fff or height > 0x7fff or #bytes < pixels_offset + width * height * 4 then return nil end
	return { width = width, height = height, hotspot_x = math.min(hotspot_x, width - 1), hotspot_y = math.min(hotspot_y, height - 1),
		pixels = bytes:sub(pixels_offset + 1, pixels_offset + width * height * 4) }
end

-- Returns the first image with the nominal size closest to nominal_size, or nil if the file isn't valid.
function M.parse_xcursor_file(bytes, nominal_size)
	--: is(bytes, String); is(nominal_size, Number)
	--: returns(Optional(CursorImage))
	local header_size, entry_count = read_u32(bytes, 4), read_u32(bytes, 12)
	if not header_size or not entry_count or read_u32(bytes, 0) ~= FILE_MAGIC or #bytes < header_size + entry_count * 12 then return nil end
	local best_size, best_offset = nil, nil --: is(best_size, Optional(Number)); is(best_offset, Optional(Number))
	for i = 0, entry_count - 1 do
		local entry_offset = header_size + i * 12
		local chunk_type, size, chunk_offset = read_u32(bytes, entry_offset), read_u32(bytes, entry_offset + 4), read_u32(bytes, entry_offset + 8)
		if chunk_type == IMAGE_TYPE and size and (not best_size or math.abs(size - nominal_size) < math.abs(best_size - nominal_size)) then
			best_size, best_offset = size, chunk_offset
		end
	end
	return best_offset and read_image_chunk(bytes, best_offset)
end

-- Returns the themes of the Inherits key in the theme's index.theme. The first directory that has one counts.
local function read_inherited_themes(read_file, theme_name, directories)
	--: is(read_file, Function({ String }, { Optional(String) })); is(theme_name, String); is(directories, List(String))
	--: returns(List(String))
	for _, directory in ipairs(directories) do
		local text = read_file(path.join(directory, theme_name, "index.theme"))
		if text then
			local names = text:match("\n%s*Inherits%s*=%s*([^\r\n]*)") or text:match("^%s*Inherits%s*=%s*([^\r\n]*)")
			local theme_names = {} --: is(theme_names, List(String))
			for name in (names or ""):gmatch("[^,; \t]+") do theme_names[#theme_names + 1] = name end
			return theme_names
		end
	end
	return {}
end

-- Searches the theme and the themes it inherits from, depth first. Adds them to visited_themes.
local function find_cursor_image(read_file, theme_name, file_names, nominal_size, directories, visited_themes)
	--: is(read_file, Function({ String }, { Optional(String) })); is(theme_name, String); is(file_names, List(String)); is(nominal_size, Number)
	--: is(directories, List(String)); is(visited_themes, Map(String, Boolean))
	--: returns(Optional(CursorImage))
	if visited_themes[theme_name] then return nil end
	visited_themes[theme_name] = true
	for _, file_name in ipairs(file_names) do
		for _, directory in ipairs(directories) do
			local bytes = read_file(path.join(directory, theme_name, "cursors", file_name))
			local image = bytes and M.parse_xcursor_file(bytes, nominal_size)
			if image then return image end
		end
	end
	for _, inherited_theme in ipairs(read_inherited_themes(read_file, theme_name, directories)) do
		local image = find_cursor_image(read_file, inherited_theme, file_names, nominal_size, directories, visited_themes)
		if image then return image end
	end
	return nil
end

-- Returns the image of a shape from the theme, a theme it inherits from, or the default theme. The first of the shape's names that exists
-- counts. Of animated cursors, returns the first frame. Returns nil if there is none.
function M.load_cursor_image(read_file, shape, theme_name, nominal_size, directories)
	--: is(read_file, Function({ String }, { Optional(String) })); is(shape, String); is(theme_name, String); is(nominal_size, Number)
	--: is(directories, List(String))
	--: returns(Optional(CursorImage))
	local file_names = THEME_FILE_NAMES[shape]
	if not file_names then return nil end
	local visited_themes = {} --: is(visited_themes, Map(String, Boolean))
	return find_cursor_image(read_file, theme_name, file_names, nominal_size, directories, visited_themes)
		or find_cursor_image(read_file, "default", file_names, nominal_size, directories, visited_themes)
end

-- Returns a function that loads the image of a shape from the desktop's theme at the desktop's cursor size times an integer scale. It
-- returns the default shape if the theme doesn't have the shape, and nil if it has neither.
function M.create_cursor_loader(get_environment_variable, read_file)
	--: is(get_environment_variable, Function({ String }, { Optional(String) })); is(read_file, Function({ String }, { Optional(String) }))
	--: returns(Function({ String, Number }, { Optional(CursorImage) }))
	return function(shape, scale)
		--: is(shape, String); is(scale, Number)
		--: returns(Optional(CursorImage))
		local theme_name, size = read_settings(get_environment_variable)
		local directories = list_theme_directories(get_environment_variable)
		return M.load_cursor_image(read_file, shape, theme_name, size * scale, directories)
			or M.load_cursor_image(read_file, "default", theme_name, size * scale, directories)
	end
end

return M

-- Pointer images from the desktop's cursor theme, found and read in the same way as in
-- libXcursor and libwayland-cursor, for compositors without
-- cursor-shape-v1.
--
--   new(getenv, read_file) -> image(shape, scale) -> image or nil: the shape from
--     the desktop's theme, or its default shape, at scale times the
--     desktop's cursor size. read_file(path) -> bytes or nil
--   settings(getenv) -> theme name, size (logical pixels): XCURSOR_THEME
--     and XCURSOR_SIZE, otherwise "default" and 24.
--   search_path(getenv) -> the directories to search for themes, in this
--     order: XCURSOR_PATH (colon-separated), otherwise
--     $XDG_DATA_HOME/icons, ~/.icons, each of $XDG_DATA_DIRS/icons and
--     /usr/share/pixmaps.
--   load(read_file, shape, theme, size, dirs) -> image or nil: the image whose
--     nominal size is closest to size, for the first of the shape's names (see NAMES)
--     that is found in the theme, the themes it inherits from (Inherits
--     in its index.theme, depth first), or the default theme. image: {
--     width, height, xhot, yhot, pixels (width × height 32-bit
--     premultiplied ARGB, little-endian, rows from top to bottom) }. For animated
--     cursors, the first frame.
--   parse(bytes, size) -> image or nil: the image from an Xcursor file.
local path = require("path")

--: Image = { width = Number, height = Number, xhot = Number, yhot = Number, pixels = String }

local M = {}

-- The file names of each shape in themes: the CSS name first, then
-- the X11 core cursor names and other legacy names that themes still use, as
-- in the fallbacks of GTK's backends.
M.NAMES = {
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
--: is(M.NAMES, Map(String, List(String)))

function M.settings(getenv)
	--: is(getenv, Function({ String }, { Optional(String) }))
	--: returns(String, Number)
	local theme = getenv("XCURSOR_THEME")
	local size = tonumber(getenv("XCURSOR_SIZE") or "")
	if not theme or theme == "" then theme = "default" end
	if not size or size <= 0 then size = 24 end
	return theme, size
end

-- Splits s at colons.
local function split(s)
	--: is(s, String)
	--: returns(List(String))
	local out = {}
	for part in s:gmatch("[^:]+") do out[#out + 1] = part end
	return out
end

function M.search_path(getenv)
	--: is(getenv, Function({ String }, { Optional(String) }))
	--: returns(List(String))
	local listed = getenv("XCURSOR_PATH")
	if listed and listed ~= "" then return split(listed) end
	local home = getenv("HOME") or ""
	local dirs = {}
	local data_home = getenv("XDG_DATA_HOME")
	if not data_home or data_home == "" then data_home = home ~= "" and path.join(home, ".local/share") or nil end
	if data_home then dirs[#dirs + 1] = path.join(data_home, "icons") end
	if home ~= "" then dirs[#dirs + 1] = path.join(home, ".icons") end
	local data_dirs = getenv("XDG_DATA_DIRS")
	if not data_dirs or data_dirs == "" then data_dirs = "/usr/local/share:/usr/share" end
	for _, d in ipairs(split(data_dirs)) do dirs[#dirs + 1] = path.join(d, "icons") end
	dirs[#dirs + 1] = "/usr/share/pixmaps"
	return dirs
end

-- The number at byte o, or nil if s ends before it.
local function u32(s, o)
	--: is(s, String)
	--: returns(Optional(Number))
	local a, b, c, d = s:byte(o + 1, o + 4)
	return a and b and c and d and a + b * 256 + c * 65536 + d * 16777216
end

local MAGIC, IMAGE = 0x72756358, 0xfffd0002

-- The image whose chunk begins at byte `at`, or nil.
local function image_at(bytes, at)
	--: is(bytes, String); is(at, Number)
	--: returns(Optional(Image))
	local header, type = u32(bytes, at), u32(bytes, at + 4)
	local w, h = u32(bytes, at + 16), u32(bytes, at + 20)
	local xhot, yhot, delay = u32(bytes, at + 24), u32(bytes, at + 28), u32(bytes, at + 32)
	if not (header and w and h and xhot and yhot and delay) or type ~= IMAGE then return nil end
	local start = at + header
	if w == 0 or h == 0 or w > 0x7fff or h > 0x7fff or #bytes < start + w * h * 4 then return nil end
	return { width = w, height = h, xhot = math.min(xhot, w - 1), yhot = math.min(yhot, h - 1),
		pixels = bytes:sub(start + 1, start + w * h * 4) }
end

function M.parse(bytes, size)
	--: is(bytes, String)
	--: returns(Optional(Image))
	local header, ntoc = u32(bytes, 4), u32(bytes, 12)
	if not header or not ntoc or u32(bytes, 0) ~= MAGIC or #bytes < header + ntoc * 12 then return nil end
	-- The first image with the closest nominal size, and its position.
	local best, best_at = nil, nil
	for i = 0, ntoc - 1 do
		local o = header + i * 12
		local type, nominal, at = u32(bytes, o), u32(bytes, o + 4), u32(bytes, o + 8)
		if type == IMAGE and nominal and (not best or math.abs(nominal - size) < math.abs(best - size)) then
			best, best_at = nominal, at
		end
	end
	return best_at and image_at(bytes, best_at)
end

-- The themes that a theme inherits from, by its index.theme in the first
-- directory that has one.
local function inherits(read_file, theme, dirs)
	--: is(read_file, Function({ String }, { Optional(String) }))
	for _, d in ipairs(dirs) do
		local text = read_file(path.join(d, theme, "index.theme"))
		if text then
			local list = text:match("\n%s*Inherits%s*=%s*([^\r\n]*)") or text:match("^%s*Inherits%s*=%s*([^\r\n]*)")
			local themes = {}
			for name in (list or ""):gmatch("[^,; \t]+") do themes[#themes + 1] = name end
			return themes
		end
	end
	return {}
end

local function find(read_file, theme, names, size, dirs, seen)
	--: is(read_file, Function({ String }, { Optional(String) }))
	--: returns(Optional(Image))
	if seen[theme] then return nil end
	seen[theme] = true
	for _, name in ipairs(names) do
		for _, d in ipairs(dirs) do
			local bytes = read_file(path.join(d, theme, "cursors", name))
			local image = bytes and M.parse(bytes, size)
			if image then return image end
		end
	end
	for _, parent in ipairs(inherits(read_file, theme, dirs)) do
		local image = find(read_file, parent, names, size, dirs, seen)
		if image then return image end
	end
	return nil
end

function M.load(read_file, shape, theme, size, dirs)
	local names = M.NAMES[shape]
	if not names then return nil end
	local seen = {}
	return find(read_file, theme, names, size, dirs, seen) or find(read_file, "default", names, size, dirs, seen)
end

function M.new(getenv, read_file)
	return function(shape, scale)
		local theme, size = M.settings(getenv)
		local dirs = M.search_path(getenv)
		return M.load(read_file, shape, theme, size * scale, dirs) or M.load(read_file, "default", theme, size * scale, dirs)
	end
end

return M

-- Cursor themes, read as libXcursor reads them (window.cursor_theme).
local path = require("system.path")
local xcursor = require("window.cursor_theme")

local T = {}

local function u32(v)
	return string.char(v % 256, math.floor(v / 256) % 256, math.floor(v / 65536) % 256, math.floor(v / 16777216) % 256)
end

-- An Xcursor file of square images, each { size, hot, pixel (a 32-bit
-- value every pixel has) }, an extra frame of the first size after them.
local function xcursor_file(images)
	local all = {}
	for _, im in ipairs(images) do all[#all + 1] = im end
	all[#all + 1] = { size = images[1].size, hot = 0, pixel = 0xdeadbeef }
	local header, toc = 16, {}
	local at = header + 12 * #all
	local chunks = {}
	for _, im in ipairs(all) do
		toc[#toc + 1] = u32(0xfffd0002) .. u32(im.size) .. u32(at)
		local c = u32(36) .. u32(0xfffd0002) .. u32(im.size) .. u32(1) .. u32(im.size) .. u32(im.size) .. u32(im.hot)
			.. u32(im.hot) .. u32(50) .. string.rep(u32(im.pixel), im.size * im.size)
		chunks[#chunks + 1] = c
		at = at + #c
	end
	return "Xcur" .. u32(header) .. u32(0x10000) .. u32(#all) .. table.concat(toc) .. table.concat(chunks)
end

function T.parses_the_nearest_size_and_first_frame()
	local bytes = xcursor_file({ { size = 24, hot = 3, pixel = 0xff112233 }, { size = 48, hot = 6, pixel = 0xff445566 } })
	local a = assert(xcursor.parse(bytes, 22))
	assert(a.width == 24 and a.height == 24 and a.xhot == 3 and a.yhot == 3, a.width .. " " .. a.xhot)
	assert(a.pixels == string.rep(u32(0xff112233), 24 * 24), "first frame of size 24")
	local b = assert(xcursor.parse(bytes, 40))
	assert(b.width == 48 and b.xhot == 6 and b.pixels:sub(1, 4) == u32(0xff445566))
	assert(xcursor.parse("not a cursor", 24) == nil)
	assert(xcursor.parse(bytes:sub(1, 200), 24) == nil, "a truncated file has no image")
end

function T.finds_shapes_through_names_inheritance_and_the_default_theme()
	local root, other = "/icons", "/icons2"
	local files = {}
	local function read_file(p) return files[p] end
	local function write(dir, name, contents) files[dir .. "/" .. name] = contents end
	local function cursor(dir, theme_name, name, pixel)
		write(dir, theme_name .. "/cursors/" .. name, xcursor_file({ { size = 24, hot = 1, pixel = pixel } }))
	end
	write(root, "child/index.theme", "[Icon Theme]\nName=Child\nInherits=middle\n")
	write(other, "middle/index.theme", "[Icon Theme]\nInherits = parent, unused\n")
	cursor(root, "child", "xterm", 1)
	cursor(other, "parent", "hand2", 2)
	cursor(root, "default", "left_ptr", 3)
	cursor(root, "default", "not-allowed", 4)
	local dirs = { root, other }
	local function pixel(im) return im and im.pixels:sub(1, 4) end
	assert(pixel(xcursor.load(read_file, "text", "child", 24, dirs)) == u32(1), "a legacy name in the theme itself")
	assert(pixel(xcursor.load(read_file, "pointer", "child", 24, dirs)) == u32(2), "inherited, from another directory")
	assert(pixel(xcursor.load(read_file, "not_allowed", "child", 24, dirs)) == u32(4), "the default theme last")
	assert(pixel(xcursor.load(read_file, "default", "nowhere", 24, dirs)) == u32(3), "a missing theme falls back to default")
	assert(xcursor.load(read_file, "wait", "child", 24, dirs) == nil, "no theme has it")
	assert(xcursor.load(read_file, "no_such_shape", "child", 24, dirs) == nil)
end

function T.every_shape_has_names()
	for _, shape in ipairs({ "default", "context_menu", "help", "pointer", "progress", "wait", "cell", "crosshair", "text",
		"vertical_text", "alias", "copy", "move", "no_drop", "not_allowed", "grab", "grabbing", "all_scroll", "col_resize",
		"row_resize", "n_resize", "e_resize", "s_resize", "w_resize", "ne_resize", "nw_resize", "se_resize", "sw_resize",
		"ew_resize", "ns_resize", "nesw_resize", "nwse_resize", "zoom_in", "zoom_out" }) do
		local names = assert(xcursor.NAMES[shape], shape)
		assert(names[1] == shape:gsub("_", "-"), "the CSS name first: " .. shape)
	end
end

function T.settings_and_search_path()
	local function env(t) return function(name) return t[name] end end
	local theme_name, size = xcursor.settings(env({}))
	assert(theme_name == "default" and size == 24)
	theme_name, size = xcursor.settings(env({ XCURSOR_THEME = "Adwaita", XCURSOR_SIZE = "48" }))
	assert(theme_name == "Adwaita" and size == 48)
	local dirs = xcursor.search_path(env({ XCURSOR_PATH = "/a:/b" }))
	assert(#dirs == 2 and dirs[1] == "/a" and dirs[2] == "/b")
	dirs = xcursor.search_path(env({ HOME = "/h", XDG_DATA_DIRS = "/x:/y" }))
	assert(table.concat(dirs, ":") == "/h/.local/share/icons:/h/.icons:/x/icons:/y/icons:/usr/share/pixmaps",
		table.concat(dirs, ":"))
	dirs = xcursor.search_path(env({ HOME = "/h", XDG_DATA_HOME = "/d" }))
	assert(dirs[1] == path.join("/d", "icons") and dirs[3] == "/usr/local/share/icons", table.concat(dirs, ":"))
end

function T.the_shape_or_the_default_at_the_scale()
	local files = {
		["/i/t/cursors/text"] = xcursor_file({ { size = 24, hot = 1, pixel = 1 }, { size = 48, hot = 2, pixel = 2 } }),
		["/i/t/cursors/default"] = xcursor_file({ { size = 24, hot = 1, pixel = 3 } }),
	}
	local vars = { XCURSOR_PATH = "/i", XCURSOR_THEME = "t" }
	local image = xcursor.new(function(name) return vars[name] end, function(p) return files[p] end)
	assert(image("text", 1).width == 24 and image("text", 2).width == 48)
	assert(image("wait", 1).pixels:sub(1, 4) == u32(3), "a shape the theme lacks shows as the default")
end

return T

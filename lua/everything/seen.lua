-- How things, and what stands beside them, look. It is data.
local looks = require("ui.looks")

local M = {}

local color = looks.color
local ink, pale, line, accent = color("ink", 0xff1d2127), color("pale", 0xff626a78), color("line", 0xffc3c9d4), color("accent", 0xff2f6fde)
local white, soft, over = color("white", 0xffffffff), color("soft", 0xffdbe7ff), color("over", 0xffeef1f6)

-- The same for what is drawn without a look: the marking menu and the controls.
M.colors = { fill = 0xffffffff, line = 0xff9aa3b2, ink = 0xff1d2127, pale = 0xff626a78, active = 0xffbdd4ff }

-- A picture is only itself. "cut": what goes when it's cropped.
M.picture = looks.sheet({ page = { color = ink, fill = white }, plane = { when = { { active = true, ring = looks.NONE } } }, mark = { fill = color("cut", 0xb0000000) } })

M.unknown = looks.sheet({ page = { fill = white, color = ink, across = 1, down = 1 }, text = {} })

local texts, folders = {}, {}
--: is(texts, Map(Number, looks.Sheet)); is(folders, Map(Number, looks.Sheet))

function M.text(size)
	--: is(size, Number)
	local known = texts[size] or looks.sheet({ page = { fill = white, color = ink, across = 1.25, down = 1 }, top = { down = 0.5 }, trouble = { size = 0.875 }, choice = { fill = over, across = 0.625, down = 0.25, round = 0.375, when = { { hovered = true, fill = soft } } }, field = { size = size, when = { { active = true, ring = looks.NONE } } } })
	texts[size] = known
	return known
end
--: is_function(M.text, { Number }, { looks.Sheet })

-- How large a thing in a folder is, in heights of the text.
M.SIDE = 8

function M.folder(size)
	--: is(size, Number)
	local side = M.SIDE * size
	local known = folders[size] or looks.sheet({
		page = { fill = white, color = ink, across = 0.5, down = 0.5 },
		table = { lay = { kind = "tiles", gap = 0.5, least = side + 1 }, down = 0.25, when = { { active = true, ring = looks.NONE }, { state = "over", fill = soft } } },
		row = { lay = { kind = "down", gap = 0.375 }, across = 0.5, down = 0.5, round = 0.5, when = { { hovered = true, fill = over }, { chosen = true, fill = soft }, { state = "over", ring = accent, fill = soft }, { active = true, ring = accent } } },
		small = { least_h = side, most_h = side },
		middle = { lay = { kind = "places", columns = { { kind = "share", of = 1 }, { kind = "fit" }, { kind = "share", of = 1 } }, lines = { { ".", "seen", "." } } } },
		seen = { most_h = side, most_w = side },
		words = { fill = white, line = line, across = 0.5, down = 0.375, size = 0.75, least_h = side, most_h = side },
		-- Something that others are in: as a sheet with a fold.
		place = { fill = color("place", 0xffc9d8f0), line = color("place-line", 0xff8fa8cf), round = 0.375, across = 0.5, down = 0.375, size = 0.75, least_h = side, most_h = side },
		other = { fill = over, line = line, color = pale, align = "center", down = side / 2 - 0.75, least_h = side, most_h = side },
		title = { align = "center", size = 0.875 },
		nothing = { color = pale, across = 1, down = 1 },
	})
	folders[size] = known
	return known
end
--: is_function(M.folder, { Number }, { looks.Sheet })

M.palette = looks.sheet({
	page = { fill = white, color = ink },
	top = { across = 0.75, down = 0.75 },
	words = { size = 1.25, across = 0.25, down = 0.25, when = { { active = true, ring = looks.NONE } } },
	table = { across = 0.5, bottom = 0.5, when = { { active = true, ring = looks.NONE } } },
	row = { lay = { kind = "places", gap = 0.75, columns = { { kind = "fixed", size = 2.25 }, { kind = "fit" }, { kind = "share", of = 1 }, { kind = "fit" } }, lines = { { "small", "label", "note", "hint" } } }, across = 0.5, down = 0.25, round = 0.375,
		when = { { hovered = true, fill = over }, { chosen = true, fill = soft } } },
	small = { least_h = 1.75, most_h = 1.75 }, seen = { most_h = 1.75, most_w = 2.25 },
	label = { down = 0.125 }, note = { down = 0.125, color = pale }, hint = { down = 0.125, color = pale },
	nothing = { color = pale, across = 1, down = 0.5 },
	help = { color = pale, size = 0.875, across = 0.3 },
})

return M

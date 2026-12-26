-- How the program looks. It is data. The colors are those that lua/ui's looks have in common; what it should be is settled with the user on the first version.
local lays = require("ui.lays")
local looks = require("ui.looks")
local sizes = require("ui.lays.types")

local color = looks.color

local M = {}

local ink, pale, line, accent = color("ink", 0xff1d2127), color("pale", 0xff5b6370), color("line", 0xffc3c9d4), color("accent", 0xff2f6fde)
local paper, white, soft, over, held, wrong = color("paper", 0xfff4f5f8), color("white", 0xffffffff), color("soft", 0xffdbe7ff), color("over", 0xffeef1f6), color("held", 0xffd3d9e4), color("wrong", 0xffa3261b)

-- As many columns as a table shows at most.
M.COLUMNS = 6

local all = {
	page = { fill = white, color = ink },
	top = { fill = paper, lay = { kind = "down", gap = 0.625 }, across = 1, down = 0.75 },
	bar = { lay = { kind = "places", gap = 0.75, columns = { { kind = "fit" }, { kind = "share", of = 1 } }, lines = { { "steps", "way" } } } },
	steps = { lay = { kind = "across", gap = 0.25 } },
	way = { lay = { kind = "across", gap = 0.25 } },
	crumb = { color = accent, fill = looks.NONE, line = looks.NONE, across = 0.375, down = 0.25, round = 0.375, when = { { hovered = true, fill = over }, { pressed = true, fill = held }, { active = true, ring = accent } } },
	between = { color = pale },
	here = { size = 1.375 },
	actions = { lay = { kind = "across", gap = 0.5 } },
	button = { fill = white, line = line, round = 0.5, across = 0.75, down = 0.375, when = { { hovered = true, fill = over }, { pressed = true, fill = held }, { off = true, color = pale }, { active = true, ring = accent } } },
	first = { fill = accent, line = accent, color = white, when = { { hovered = true, fill = color("accent-over", 0xff2560c4) }, { pressed = true, fill = color("accent-held", 0xff1d50a8) }, { active = true, ring = ink } } },
	one_of = { fill = white, line = line, round = 0.5, across = 0.75, down = 0.375, when = { { hovered = true, fill = over }, { active = true, ring = accent } } },
	box = { fill = white, line = line, round = 0.1875, when = { { active = true, ring = accent } } },
	field = { fill = white, line = line, round = 0.5, across = 0.625, down = 0.375, when = { { active = true, ring = accent } } },
	short = { least_w = 24 },
	long = { least_w = 36, least_h = 8, most_h = 16 },
	headline = { lay = { kind = "across", gap = 0.5 }, least_h = 2.4 },
	beside = { lay = { kind = "across", gap = 0.5 }, before = 1 },
	doing = { lay = { kind = "across", gap = 0.5 }, fill = over, round = 0.5, across = 0.75, down = 0.375 },
	went_wrong = { lay = { kind = "across", gap = 0.5 }, fill = color("wrong-soft", 0xfffbe9e7), color = wrong, round = 0.5, across = 0.75, down = 0.375 },
	main = { lay = { kind = "down", gap = 1 }, across = 1, down = 1 },
	part = { lay = { kind = "down", gap = 0.5 } },
	name = { size = 1.125, color = pale },
	field_line = { lay = { kind = "places", gap = 1, columns = { { kind = "fixed", size = 12 }, { kind = "share", of = 1 } }, lines = { { "label", "value" } } } },
	label = { color = pale },
	value = {},
	written = { fill = paper, line = line, round = 0.5, across = 1, down = 0.75 },
	note = { color = pale },
	trouble = { color = wrong },
	table = {},
	asked = { lay = { kind = "down", gap = 0.25 } },
	several = { lay = { kind = "down", gap = 0.5 }, line = line, round = 0.5, across = 0.75, down = 0.75 },
	dialog = { fill = white, line = line, round = 0.5, across = 1.25, down = 1, lay = { kind = "down", gap = 0.75 }, least_w = 32, most_w = 44 },
	title = { size = 1.25 },
	answers = { lay = { kind = "across", gap = 0.5 } },
	menu = { fill = white, line = line, down = 0.3125 },
	item = { across = 0.875, down = 0.375, when = { { open = true, fill = soft }, { active = true, fill = soft }, { off = true, color = pale } } },
	separator = { fill = line, least_h = 0.0625 },
} --: is(all, Map(String, looks.Rule))

-- For each number of columns a line and the line above that names them: the first is what a thing is found by, and gets the most room.
for count = 1, M.COLUMNS do
	local columns, names = {}, {}
	--: is(columns, List(sizes.Size))
	--: is(names, List(String))
	for i = 1, count do
		columns[i] = { kind = "share", of = i == 1 and 2 or 1 }
		names[i] = "cell" .. i
	end
	local lay = { kind = "places", gap = 1, columns = columns, lines = { names } } --: is(lay, lays.Lay)
	all["row" .. count] = { lay = lay, across = 1, down = 0.375, when = { { hovered = true, fill = over }, { chosen = true, fill = soft }, { active = true, ring = accent } } }
	-- As wide as the lines, beside which there is a scroll bar.
	all["columns" .. count] = { lay = lay, after = 0.875, color = pale }
	all["cell" .. count] = count > 1 and { color = pale } or {}
end

M.sheet = looks.sheet(all)

-- The rule of that name.
function M.of(name)
	--: is(name, String)
	return M.sheet[name] or error("there is no look " .. name, 0)
end
--: is_function(M.of, { String }, { looks.Rule })

return M

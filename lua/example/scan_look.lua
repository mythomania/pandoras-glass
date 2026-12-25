-- How examples/scans.lua looks. It is data.
local looks = require("ui.looks")

local color = looks.color

local ink, pale, line, accent = color("ink", 0xff20242b), color("pale", 0xff5f6673), color("line", 0xffc3c9d4), color("accent", 0xff2f6fde)
local paper, white, soft = color("paper", 0xffeceff4), color("white", 0xffffffff), color("soft", 0xffdbe7ff)
local over, held, wrong = color("over", 0xffeef1f6), color("held", 0xffd3d9e4), color("wrong", 0xffb3261e)
local who, said = color("who", 0xffd9480f), color("said", 0xff2f6fde)
-- So that a mark can be told from the picture under it, however dark that is.
local around = { { x = 0, y = 0, blur = 0, spread = 0.0625, color = white } }
--: is(around, List(looks.Shadow))

return looks.sheet({
	page = { fill = paper, color = ink, size = 0.875 },
	top = { fill = white, lay = { kind = "down", gap = 0.5 }, across = 1, down = 0.625 },
	name = { size = 1 },
	actions = { lay = { kind = "across", gap = 0.5 } },
	button = { fill = white, line = line, round = 0.375, across = 0.625, down = 0.3125, when = {
		{ hovered = true, fill = over }, { pressed = true, fill = held }, { off = true, color = pale }, { active = true, ring = accent } } },
	check = { when = { { active = true, ring = accent } } },
	box = { fill = white, line = line, round = 0.1875, when = { { active = true, ring = accent } } },
	one_of = { fill = white, line = line, round = 0.375, across = 0.625, down = 0.3125, when = { { active = true, ring = accent } } },
	field = { fill = white, line = line, round = 0.375, across = 0.5, down = 0.3125, when = { { active = true, ring = accent } } },
	link = { color = accent, when = { { active = true, ring = accent } } },
	menu = { fill = white, line = line, down = 0.3125 },
	item = { across = 0.875, down = 0.375, when = { { active = true, fill = soft } } },
	trouble = { color = wrong },
	beside = { across = 0.75, down = 0.75, lay = { kind = "down", gap = 0.625 } },
	-- All that is beside the picture scrolls as one.
	parts = { fill = white, line = line, round = 0.375, most_h = 10000, when = { { active = true, ring = accent } } },
	part = { across = 0.75, down = 0.4375, lay = { kind = "down", gap = 0.3125 }, when = {
		{ hovered = true, fill = over }, { chosen = true, fill = soft }, { active = true, ring = accent } } },
	kind = { color = pale, size = 0.8125 },
	what = {},
	more = {},
	open = { lay = { kind = "down", gap = 0.5 }, down = 0.25 },
	plane = { when = { { active = true, ring = accent } } },
	who_mark = { of = "mark", line = who, round = 0.25, shadows = around, when = { { hovered = true, fill = color("who-over", 0x30d9480f) }, { chosen = true, fill = color("who-chosen", 0x50d9480f), ring = who } } },
	line_mark = { of = "mark", line = said, round = 0.25, shadows = around, when = { { hovered = true, fill = color("said-over", 0x302f6fde) }, { chosen = true, fill = color("said-chosen", 0x502f6fde), ring = said } } },
	dialog = { fill = white, line = line, round = 0.5, across = 1.25, down = 1, least_w = 26, lay = { kind = "down", gap = 0.75 } },
	found = { line = line, round = 0.375, most_h = 16, when = { { active = true, ring = accent } } },
	entry = { across = 0.625, down = 0.3125, when = { { hovered = true, fill = over }, { chosen = true, fill = soft }, { active = true, ring = accent } } },
	title = {},
	text = {},
})

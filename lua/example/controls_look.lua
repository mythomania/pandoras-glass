-- How examples/controls.lua looks. It is data.
local looks = require("ui.looks")

local color = looks.color

local ink, pale, line, accent = color("ink", 0xff20242b), color("pale", 0xff6b7280), color("line", 0xffc3c9d4), color("accent", 0xff2f6fde)
local paper, white, soft, ground = color("paper", 0xfff4f5f8), color("white", 0xffffffff), color("soft", 0xffdbe7ff), color("ground", 0xffe4e8ef)
local over, held = color("over", 0xffeef1f6), color("held", 0xffd3d9e4)

return looks.sheet({
	page = { fill = paper, color = ink },
	top = { lay = { kind = "down", gap = 0.75 }, across = 1, down = 0.75 },
	last = {},
	actions = { lay = { kind = "across", gap = 0.75 } },
	button = { fill = white, line = line, round = 0.5, across = 0.75, down = 0.375, when = {
		{ hovered = true, fill = over }, { pressed = true, fill = held }, { active = true, ring = accent },
	} },
	one_of = { fill = white, line = line, round = 0.5, across = 0.75, down = 0.375, when = { { hovered = true, fill = over }, { active = true, ring = accent } } },
	box = { fill = white, line = line, round = 0.1875, when = { { active = true, ring = accent } } },
	field = { fill = white, line = line, round = 0.5, across = 0.625, down = 0.375, when = { { active = true, ring = accent } } },
	place = { fill = ground, round = 0.5, across = 0.5, down = 0.375, when = { { active = true, ring = accent } } },
	menu = { fill = white, line = line, down = 0.3125 },
	item = { across = 0.875, down = 0.375, when = { { open = true, fill = soft }, { active = true, fill = soft }, { off = true, color = pale } } },
	separator = { fill = line, least_h = 0.0625 },
	dialog = { fill = white, line = line, round = 0.5, across = 1.25, down = 1, lay = { kind = "down", gap = 0.75 } },
	answers = { lay = { kind = "across", gap = 0.75 } },
})

-- How the window with the link looks that examples/run.lua opens (web.connecting). It is data.
local looks = require("ui.looks")

local color = looks.color

local ink, pale, line, accent = color("ink", 0xff20242b), color("pale", 0xff6b7280), color("line", 0xffc3c9d4), color("accent", 0xff2f6fde)
local paper, white, over, held = color("paper", 0xfff4f5f8), color("white", 0xffffffff), color("over", 0xffeef1f6), color("held", 0xffd3d9e4)

return looks.sheet({
	page = { fill = paper, color = ink },
	everything = { lay = { kind = "down", gap = 0.75 }, across = 1, down = 1 },
	heading = { size = 1.125 },
	button = { fill = white, line = line, round = 0.5, across = 0.75, down = 0.375, when = {
		{ hovered = true, fill = over }, { pressed = true, fill = held }, { active = true, ring = accent },
	} },
	scan = { lay = { kind = "down", gap = 0.5 } },
	address = { color = pale },
	actions = { lay = { kind = "across", gap = 0.75 } },
	device = { lay = { kind = "across", gap = 0.75 } },
	about = { color = pale },
})

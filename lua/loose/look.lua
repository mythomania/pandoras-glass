-- How things look by themselves, and in the list of all of them. It is data.
local looks = require("ui.looks")

local color = looks.color

local ink, pale, line, accent = color("ink", 0xff1d2127), color("pale", 0xff666e7c), color("line", 0xffc3c9d4), color("accent", 0xff2f6fde)
local paper, white, soft, over, held = color("paper", 0xfff4f5f8), color("white", 0xffffffff), color("soft", 0xffdbe7ff), color("over", 0xffeef1f6), color("held", 0xffd3d9e4)
local note, tag, card = color("note", 0xfffff8dc), color("tag", 0xff34343c), color("card", 0xffe3e9f4)

local MENU = { fill = white, line = line, down = 0.3125 }
--: is(MENU, looks.Rule)
local ITEM = { across = 0.875, down = 0.375, when = { { open = true, fill = soft }, { active = true, fill = soft }, { off = true, color = pale } } }
--: is(ITEM, looks.Rule)
local BUTTON = { fill = white, line = line, round = 0.5, across = 0.75, down = 0.375, when = {
	{ hovered = true, fill = over }, { pressed = true, fill = held }, { off = true, color = pale }, { active = true, ring = accent } } }
--: is(BUTTON, looks.Rule)

local M = {}

-- A picture is only itself.
M.picture = looks.sheet({
	page = { color = ink },
	plane = { when = { { active = true, ring = looks.NONE } } },
	trouble = { fill = paper, across = 1, down = 1 },
	menu = MENU, item = ITEM, separator = { fill = line, least_h = 0.0625 },
})

-- Its edge is what it's held by, as its text can be selected.
M.text = looks.sheet({
	page = { fill = note, color = ink, across = 1, down = 1 },
	field = { when = { { active = true, ring = looks.NONE } } },
	menu = MENU, item = ITEM, separator = { fill = line, least_h = 0.0625 },
})

M.sound = looks.sheet({
	page = { fill = card, color = ink },
	all = { lay = { kind = "down", gap = 0.5 }, across = 0.875, down = 0.75, when = { { state = "over", fill = soft } } },
	line = { lay = { kind = "places", gap = 0.625, columns = { { kind = "fit" }, { kind = "share", of = 1 } }, lines = { { "play", "words" } } } },
	words = { lay = { kind = "down", gap = 0.125 } },
	title = {},
	when = { color = pale, size = 0.875 },
	after = { color = accent, size = 0.875 },
	done = { color = pale, size = 0.875 },
	button = BUTTON, play = { least_w = 4 },
	menu = MENU, item = ITEM, separator = { fill = line, least_h = 0.0625 },
})

M.file = looks.sheet({
	page = { fill = card, color = ink },
	all = { lay = { kind = "down", gap = 0.25 }, across = 1, down = 0.75 },
	title = {},
	when = { color = pale, size = 0.875 },
	menu = MENU, item = ITEM, separator = { fill = line, least_h = 0.0625 },
})

M.tool = looks.sheet({
	page = { fill = tag, color = white },
	all = { lay = { kind = "down", gap = 0.125 }, across = 1, down = 0.625 },
	title = {},
	when = { size = 0.8125 },
	menu = { fill = white, line = line, down = 0.3125, color = ink }, item = ITEM, separator = { fill = line, least_h = 0.0625 },
})

-- How large something is in the list, in heights of the text.
M.SIDE = 9

M.finding = looks.sheet({
	page = { fill = paper, color = ink },
	top = { lay = { kind = "down", gap = 0.5 }, across = 0.75, down = 0.625 },
	line = { lay = { kind = "places", gap = 0.5, columns = { { kind = "share", of = 1 }, { kind = "fit" } }, lines = { { "search", "actions" } } }, when = { { below = 48, lay = { kind = "down", gap = 0.5 } } } },
	actions = { lay = { kind = "across", gap = 0.5 } },
	search = {},
	said = { color = pale, size = 0.875 },
	button = BUTTON,
	field = { fill = white, line = line, round = 0.5, across = 0.625, down = 0.375, when = { { active = true, ring = accent } } },
	table = { lay = { kind = "tiles", gap = 0.5, least = 10 }, across = 0.75, down = 0.25, when = { { state = "over", fill = soft } } },
	row = { lay = { kind = "down", gap = 0.25 }, across = 0.5, down = 0.5, round = 0.375, when = { { hovered = true, fill = over }, { chosen = true, fill = soft }, { active = true, ring = accent } } },
	small = { least_h = M.SIDE, most_h = M.SIDE },
	middle = { lay = { kind = "places", columns = { { kind = "share", of = 1 }, { kind = "fit" }, { kind = "share", of = 1 } }, lines = { { ".", "seen", "." } } } },
	seen = { most_h = M.SIDE, most_w = M.SIDE },
	words = { fill = note, across = 0.5, down = 0.375, least_h = M.SIDE, most_h = M.SIDE },
	card = { fill = white, line = line, across = 0.5, down = 0.5, least_h = M.SIDE, most_h = M.SIDE },
	tool = { fill = tag, color = white, across = 0.5, down = 0.5, least_h = M.SIDE, most_h = M.SIDE },
	title = { align = "center", color = pale, size = 0.875 },
	menu = MENU, item = ITEM, separator = { fill = line, least_h = 0.0625 },
})

return M

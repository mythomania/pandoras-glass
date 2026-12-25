-- Two looks of the songs, one below the other and as tiles. They are data, and neither knows of the other.
local looks = require("ui.looks")
local song_page = require("example.song_page")

local color = looks.color

local ink, pale, line, accent = color("ink", 0xff20242b), color("pale", 0xff6b7280), color("line", 0xffc3c9d4), color("accent", 0xff2f6fde)
local paper, white, soft = color("paper", 0xfff4f5f8), color("white", 0xffffffff), color("soft", 0xffdbe7ff)
local over, held = color("over", 0xffeef1f6), color("held", 0xffd3d9e4)

local list = {
	page = { fill = paper, color = ink },
	top = { lay = { kind = "down", gap = 0.75 }, across = 1, down = 0.75 },
	heading = { size = 1.375 },
	field = { fill = white, line = line, round = 0.5, across = 0.625, down = 0.375, when = { { active = true, ring = accent } } },
	actions = { lay = { kind = "across", gap = 0.75 } },
	button = { fill = white, line = line, round = 0.5, across = 0.625, down = 0.375, size = 0.8125, when = {
		{ hovered = true, fill = over }, { pressed = true, fill = held }, { off = true, fill = paper, color = pale }, { active = true, ring = accent },
	} },
	menu = { fill = white, line = line, round = 0.375, down = 0.3125 },
	item = { across = 0.875, down = 0.375, size = 0.875, when = { { open = true, fill = soft }, { active = true, fill = soft }, { off = true, color = pale } } },
	songs = { across = 1 },
	song = {
		lay = { kind = "places", gap = 0.75, columns = { { kind = "share", of = 1 }, { kind = "fixed", size = 7 }, { kind = "fixed", size = 3 } },
			lines = { { "title", "artist", "time" } } },
		across = 0.75, down = 0.375, when = {
			{ chosen = true, fill = soft }, { active = true, ring = accent },
			{ below = 32, lay = { kind = "places", columns = { { kind = "share", of = 1 }, { kind = "fixed", size = 3 } },
				lines = { { "title", "time" }, { "artist", "time" } } } },
		},
	},
	title = {},
	artist = { size = 0.8125, color = pale },
	time = { size = 0.8125, color = pale },
	status = { size = 0.8125, color = pale },
	alert = { of = "text", size = 0.8125, color = color("wrong", 0xffb3261e) },
}
--: is(list, song_page.Look)

local black, light, gray, dark, brown = color("black", 0xff000000), color("light", 0xffffffff), color("gray", 0xff9a9a9a),
	color("dark", 0xff303030), color("brown", 0xff704a00)

local tiles = {
	page = { fill = black, color = light, size = 0.875 },
	top = { lay = { kind = "down", gap = 0.5 }, across = 0.5, down = 0.5 },
	heading = { size = 0.875 },
	field = { fill = dark, across = 0.5, down = 0.5, when = { { active = true, ring = light } } },
	actions = { lay = { kind = "across", gap = 0.5 } },
	button = { across = 0.5, down = 0.5, when = {
		{ hovered = true, fill = dark }, { pressed = true, fill = brown }, { off = true, color = gray }, { active = true, ring = light },
	} },
	menu = { fill = dark, line = gray },
	item = { across = 0.75, down = 0.5, when = { { open = true, fill = brown }, { active = true, fill = brown }, { off = true, color = gray } } },
	songs = { lay = { kind = "tiles", gap = 0.25, least = 11 }, across = 0.5 },
	song = { fill = dark, lay = { kind = "places", gap = 0.125, columns = { { kind = "share", of = 1 }, { kind = "fixed", size = 3 } },
		lines = { { "title", "title" }, { "artist", "time" } } }, across = 0.5, down = 0.5,
		when = { { chosen = true, fill = brown }, { active = true, ring = light } } },
	title = {},
	artist = { color = gray },
	time = { color = gray },
	status = { color = gray },
	alert = { of = "text", color = color("wrong", 0xffff8a80) },
}
--: is(tiles, song_page.Look)

return { list = list, tiles = tiles }

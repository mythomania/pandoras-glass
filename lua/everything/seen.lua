-- What a look (everything.look) means for each thing that is drawn: its sheets and colors.
--
--   seen.new(look, is_blurred) -> Seen. is_blurred: the desktop blurs what is behind the program's own windows, so less is needed to read what is on them
--     Seen: folder(size), text(size), data(size): sheets for things, or letters, of that size. unknown, palette: sheets. picture(behind): "nothing", "color" or "checkerboard"; behind: which of them the look says
--       colors: of what is drawn without a sheet: the marking menu and the controls. line: of the edge of a window. round: how round, in logical pixels: window, control. least: with the least opaque window that letters can still be read on; window: how opaque it is
--       seen_in(size): the rule for a small picture without a shape of its own, in a folder with things of that size. checkers: the colors of M.CHECKERS
--
-- Letters stay readable over whatever is behind: the background is never less opaque than that takes, and what is pale gets nearer to the letters. How much contrast that is, the look says.
local looks = require("ui.looks")
local markings = require("ui.marking")

local M = {}

local color = looks.color
local floor, max, min = math.floor, math.max, math.min

--: Look = { colors = Map(String, Number), opacity = Map(String, Number), contrast = Map(String, Number), sizes = Map(String, Number), behind = String }
--: Seen = { folder = Function({ Number }, { looks.Sheet }), data = Function({ Number }, { looks.Sheet }), text = Function({ Number }, { looks.Sheet }), unknown = looks.Sheet, palette = looks.Sheet, picture = Function({ String }, { looks.Sheet }), behind = String, colors = markings.Colors, line = Number, round = { window = Number, control = Number }, window = Number, least = Number, seen_in = Function({ Number }, { looks.Rule }), checkers = { one = Number, other = Number } }

-- How large a thing in a folder is, in heights of the text.
M.SIDE = 8
-- The picture of a sheet that has two by two squares of a checkerboard; how wide one is, in heights of the text.
M.CHECKERS = "checkers"
local SQUARE = 0.5
-- Logical pixels, and heights of the text for what is in a list; times the look's own.
local WINDOW, CONTROL, ITEM, INNER = 9, 6, 0.5, 0.25

-- Colors -----------------------------------------------------------------------------------------------------

local function parts(value)
	--: is(value, Number)
	return floor(value / 2 ^ 16) % 256, floor(value / 2 ^ 8) % 256, value % 256
end
--: is_function(parts, { Number }, { Number, Number, Number })
-- That part of one, and the rest of the other.
local function mixed(one, other, part)
	--: is(one, Number); is(other, Number); is(part, Number)
	local r, g, b = parts(one)
	local x, y, z = parts(other)
	local function mix(p, q) return floor(p * part + q * (1 - part) + 0.5) end
	--: is_function(mix, { Number, Number }, { Number })
	return 0xff000000 + mix(r, x) * 2 ^ 16 + mix(g, y) * 2 ^ 8 + mix(b, z)
end
--: is_function(mixed, { Number, Number, Number }, { Number })
local function thin(value, part)
	--: is(value, Number); is(part, Number)
	return floor(255 * part + 0.5) * 2 ^ 24 + value % 2 ^ 24
end
--: is_function(thin, { Number, Number }, { Number })
-- WCAG 2.2, relative luminance and contrast ratio.
local function linear(c)
	--: is(c, Number)
	c = c / 255
	return c <= 0.04045 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4
end
--: is_function(linear, { Number }, { Number })
local function light(value)
	--: is(value, Number)
	local r, g, b = parts(value)
	return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
end
--: is_function(light, { Number }, { Number })
local function contrast(one, other)
	--: is(one, Number); is(other, Number)
	local a, b = light(one), light(other)
	return (max(a, b) + 0.05) / (min(a, b) + 0.05)
end
--: is_function(contrast, { Number, Number }, { Number })

-- The darkest and the lightest that can be behind.
local BEHIND = { 0xff000000, 0xffffffff } --: is(BEHIND, List(Number))
-- What is marked has this much of another color over it: under the pointer, and chosen.
local OVER, SOFT = 0.07, 0.24

-- The least contrast of ink with paper of that opacity, also where it's marked.
local function worst(ink, paper, opacity, mark)
	--: is(ink, Number); is(paper, Number); is(opacity, Number); is(mark, Number)
	local least = 21
	for _, behind in ipairs(BEHIND) do
		local ground = mixed(paper, behind, opacity)
		least = min(least, contrast(ink, ground), contrast(ink, mixed(mark, ground, SOFT)))
	end
	return least
end
--: is_function(worst, { Number, Number, Number, Number }, { Number })

-- How opaque the paper is, and what is pale on it, so that both can be read.
local function readable(ink, pale, paper, opacity, wanted, mark)
	--: is(ink, Number); is(pale, Number); is(paper, Number); is(opacity, Number); is(wanted, Number); is(mark, Number)
	while opacity < 1 and worst(ink, paper, opacity, mark) < wanted do opacity = min(1, opacity + 0.01) end
	local part = 0
	while part < 1 and worst(mixed(ink, pale, part), paper, opacity, mark) < wanted do part = min(1, part + 0.05) end
	return opacity, mixed(ink, pale, part)
end
--: is_function(readable, { Number, Number, Number, Number, Number, Number }, { Number, Number })

-- Sheets -------------------------------------------------------------------------------------------------------

function M.new(look, is_blurred)
	--: is(look, Look); is(is_blurred, Boolean)
	local c = look.colors
	local paper, ink, pale, line, accent = c.paper or 0xffffffff, c.ink or 0xff000000, c.pale or 0xff000000, c.line or 0xff000000, c.accent or 0xff000000
	local letters, round, space = look.sizes.letters or 1, look.sizes.round or 1, look.sizes.space or 1
	local plain = look.contrast.plain or 4.5
	local sure = is_blurred and look.contrast.blurred or plain
	local window, window_pale = readable(ink, pale, paper, look.opacity.window or 1, sure, accent)
	local finder, finder_pale = readable(ink, pale, paper, look.opacity.finder or 1, sure, accent)
	-- Those lie over other things, too, and nobody blurs what is behind them.
	local least = readable(ink, pale, paper, 0, sure, accent)
	local menu, menu_pale = readable(ink, pale, paper, look.opacity.menu or 1, plain, accent)

	local inked, lined, accented = color("ink", ink), color("line", thin(line, 0.8)), color("accent", accent)
	local soft, over = color("soft", thin(accent, SOFT)), color("over", thin(ink, OVER))
	local ground, palest, found_pale = color("ground", thin(paper, window)), color("pale", window_pale), color("pale", finder_pale)

	-- Sheets are kept, as a rule that is another table is another rule.
	local texts, datas, folders, pictures = {}, {}, {}, {}
	--: is(datas, Map(Number, looks.Sheet)); is(texts, Map(Number, looks.Sheet)); is(folders, Map(Number, looks.Sheet)); is(pictures, Map(String, looks.Sheet))
	local function text(size)
		--: is(size, Number)
		local known = texts[size] or looks.sheet({ page = { fill = ground, color = inked, size = letters, across = 1.25 * space, down = space }, trouble = { size = 0.875 },
			choice = { fill = over, across = 0.625, down = 0.25, round = 0.375 * round, when = { { hovered = true, fill = soft } } }, field = { size = size, when = { { active = true, ring = looks.NONE } } } })
		texts[size] = known
		return known
	end
	--: is_function(text, { Number }, { looks.Sheet })
	-- What is in a file with data: a line for each entry, whose name is further in for each level.
	local function data(size)
		--: is(size, Number)
		local known = datas[size] or looks.sheet({
			page = { fill = ground, color = inked, size = letters * size, across = 0.5 * space, down = 0.5 * space },
			top = { across = 0.5, bottom = 0.375 },
			path = { size = 0.875, color = palest }, trouble = { size = 0.875 }, field = { across = 0.25 },
			choice = { fill = over, across = 0.625, down = 0.25, round = 0.375 * round, when = { { hovered = true, fill = soft } } },
			table = { when = { { active = true, ring = looks.NONE } } },
			row = { lay = { kind = "places", columns = { { kind = "share", of = 2 }, { kind = "share", of = 3 } }, lines = { { "name", "value" }, { "comment", "comment" }, { ".", "note" } } }, across = 0.5, down = 0.1875, round = 0.375 * round,
				when = { { hovered = true, fill = over }, { chosen = true, fill = soft }, { active = true, ring = accented } } },
			["in"] = { lay = { kind = "places", gap = 0.375, columns = { { kind = "fixed", size = 0.625 }, { kind = "share", of = 1 } }, lines = { { "mark", "said" } } } },
			-- Triangles, as only what the row says of itself is read to those who can't see it.
			closed = { least_h = 0.625, most_h = 0.625, fill = color("pale", window_pale), cut = { kind = "points", points = { { 0.2, 0 }, { 0.9, 0.5 }, { 0.2, 1 } } } },
			open = { least_h = 0.625, most_h = 0.625, fill = color("pale", window_pale), cut = { kind = "points", points = { { 0, 0.2 }, { 1, 0.2 }, { 0.5, 0.9 } } } },
			said = {}, number = { color = palest }, value = { before = 0.75 }, comment = { color = palest }, note = { before = 0.75, color = palest, size = 0.875 }, much = { before = 0.75, color = palest }, wrong = { before = 0.75, size = 0.875 },
		})
		datas[size] = known
		return known
	end
	--: is_function(data, { Number }, { looks.Sheet })
	local function folder(size)
		--: is(size, Number)
		local side = M.SIDE * size
		local known = folders[size] or looks.sheet({
			page = { fill = ground, color = inked, size = letters, across = 0.5 * space, down = 0.5 * space },
			table = { lay = { kind = "tiles", gap = 0.5 * space, least = side + 1 }, down = 0.25, when = { { active = true, ring = looks.NONE }, { state = "over", fill = soft } } },
			row = { lay = { kind = "down", gap = 0.375 }, across = 0.5, down = 0.5, round = ITEM * round, when = { { hovered = true, fill = over }, { chosen = true, fill = soft }, { state = "over", ring = accented, fill = soft }, { active = true, ring = accented } } },
			small = { least_h = side, most_h = side },
			middle = { lay = { kind = "places", columns = { { kind = "share", of = 1 }, { kind = "fit" }, { kind = "share", of = 1 } }, lines = { { ".", "seen", "." } } } },
			seen = { most_h = side, most_w = side },
			words = { fill = ground, line = lined, round = INNER * round, across = 0.5, down = 0.375, size = 0.75, least_h = side, most_h = side },
			-- Something that others are in.
			place = { fill = color("place", thin(accent, 0.2)), line = color("place-line", thin(accent, 0.5)), round = INNER * round, across = 0.5, down = 0.375, size = 0.75, least_h = side, most_h = side },
			other = { fill = over, line = lined, round = INNER * round, color = palest, align = "center", down = side / 2 - 0.75, least_h = side, most_h = side },
			title = { align = "center", size = 0.875 },
			nothing = { color = palest, across = 1, down = 1 },
		})
		folders[size] = known
		return known
	end
	--: is_function(folder, { Number }, { looks.Sheet })
	local small = {} --: is(small, Map(Number, looks.Rule))
	local function seen_in(size)
		--: is(size, Number)
		local side = M.SIDE * size
		local known = small[size]
		if known then return known end
		local new = { name = "seen", most_h = side, most_w = side, cut = round > 0 and { kind = "round", round = INNER * round } or nil } --: is(new, looks.Rule)
		small[size] = new
		return new
	end
	--: is_function(seen_in, { Number }, { looks.Rule })
	-- “mark”: what goes when it's cropped.
	local function picture(behind)
		--: is(behind, String)
		local page = { color = inked, size = letters } --: is(page, looks.Rule)
		if behind == "color" then page.fill = color("paper", paper)
		elseif behind == "checkerboard" then page.behind = { { kind = "tiled", picture = M.CHECKERS, size = SQUARE * 2 } } end
		local known = pictures[behind] or looks.sheet({ page = page, plane = { when = { { active = true, ring = looks.NONE } } }, mark = { fill = color("cut", 0xb0000000) } })
		pictures[behind] = known
		return known
	end
	--: is_function(picture, { String }, { looks.Sheet })
	return {
		folder = folder, data = data, seen_in = seen_in, text = text, picture = picture, behind = look.behind,
		unknown = looks.sheet({ page = { fill = ground, color = inked, size = letters, across = 1, down = 1 }, text = {} }),
		palette = looks.sheet({
			page = { fill = color("ground", thin(paper, finder)), color = inked, size = letters },
			top = { across = 0.75, down = 0.75 },
			words = { size = 1.25, across = 0.25, down = 0.25, when = { { active = true, ring = looks.NONE } } },
			table = { across = 0.5, bottom = 0.5, when = { { active = true, ring = looks.NONE } } },
			row = { lay = { kind = "places", gap = 0.75, columns = { { kind = "fixed", size = 2.25 }, { kind = "fit" }, { kind = "share", of = 1 }, { kind = "fit" } }, lines = { { "small", "label", "note", "hint" } } }, across = 0.5, down = 0.25, round = 0.375 * round,
				when = { { hovered = true, fill = over }, { chosen = true, fill = soft } } },
			small = { least_h = 1.75, most_h = 1.75 }, seen = { most_h = 1.75, most_w = 2.25 },
			label = { down = 0.125 }, note = { down = 0.125, color = found_pale }, hint = { down = 0.125, color = found_pale },
			nothing = { color = found_pale, across = 1, down = 0.5 },
			help = { color = found_pale, size = 0.875, across = 0.3 },
		}),
		colors = { fill = thin(paper, menu), line = mixed(line, ink, 0.75), ink = ink, pale = menu_pale, active = thin(mixed(accent, paper, SOFT), menu), marked = thin(accent, 0.25), round = CONTROL * round },
		line = mixed(line, ink, 0.75), round = { window = WINDOW * round, control = CONTROL * round }, window = window, least = least, checkers = { one = mixed(paper, ink, 0.92), other = mixed(paper, ink, 0.75) },
	}
end
--: is_function(M.new, { Look, Boolean }, { Seen })

return M

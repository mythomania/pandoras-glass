-- What the view "Sound connections" shows of what gives and takes sound (everything.sound_views), and where: two columns that nobody arranges, what gives on the left, what takes on
-- the right, and one line per connection. It draws nothing (everything.ways.sound_connections does).
--
--   sound_connections.shown(graph, shows_everything, keeps) -> the things and lines that are shown: the one place that decides it
--     Without shows_everything: a program or device through which sound goes now (is_busy, or a busy line at it), everything at a line that a person made, what is at
--     the other end of such a thing's busy lines, so that a path is never shown half, and the things with the keys in `keeps`: what a person just disconnected here,
--     which may get no sound any more. Never what an app put there for its own use ("made here"), such as its level meters, nor a line to it.
--     A line is shown if both its ends are
--   sound_connections.words(thing, windows) -> what a tile says first, and what it says small after that or nil. First the title of the program's window, if `windows`
--     (wayland.other_windows') has one of its process, or exactly one of its application id; else what it says that it plays or records; else its name. Small: its
--     name, if that isn't first. Never a path first: of a path, the file's name is said small. A monitor is called as its device, and "Monitor"
--   sound_connections.lay(shown, before, windows) -> a Laid: tiles with places in units of the plane (a logical pixel at 100 %), and its size
--     before: the row that each tile had the last time, by key: those keep their order, so that nothing changes places under the hand; what is new comes after them
--   sound_connections.line_key(line) -> the key of a line among the tiles' keys, which are the things' own
--   sound_connections.on_path(laid, chosen) -> the keys of the tiles and lines that are on the path of what is chosen; nil if nothing of it is shown
--   sound_connections.others(laid, line) -> what else its giver is heard through and what else its taker hears, for a line that plugs a program into another
--   sound_connections.curve(from, to, count) -> the points of the line between two tiles, x and y in turn, and how long it is
--   sound_connections.near(points, x, y) -> how far a place is from that line, and how far along it the nearest point is, from 0 to 1
local other_windows = require("wayland.other_windows")
local sound_views = require("everything.sound_views")

local M = {}

local abs, max, min, sqrt = math.abs, math.max, math.min, math.sqrt

--: local Thing = sound_views.Thing
--: local Line = sound_views.Line
--: Shown = {
--:   things = List(Thing),
--:   lines = List(Line),
--: }
--: Tile = {
--:   key = String,
--:   thing = Thing,
--:   title = String,
--:   small = Optional(String),
--:   x = Number,
--:   y = Number,
--:   w = Number,
--:   h = Number,
--: }
--: Laid = {
--:   tiles = List(Tile),
--:   by_key = Map(String, Tile),
--:   lines = List(Line),
--:   line_by_key = Map(String, Line),
--:   w = Number,
--:   h = Number,
--: }
-- hears: lines from other things to the line's taker. heard_by: lines from the line's giver to other things.
--: Others = {
--:   hears = List(Line),
--:   heard_by = List(Line),
--: }

-- Units of the plane. WIDE, HIGH: a tile. BETWEEN: the columns, where the lines are. GAP: two tiles of a column. EDGE: around all of it. HEAD: above the columns, for what they're called.
M.WIDE, M.HIGH, M.BETWEEN, M.GAP, M.EDGE, M.HEAD = 250, 52, 200, 10, 20, 26
local KINDS = { program = 1, device = 2, monitor = 3, ["made here"] = 4 } --: is(KINDS, Map(String, Number))

function M.line_key(line)
	--: is(line, Line)
	return "line\n" .. line.from .. "\n" .. line.to
end
--: is_function(M.line_key, { Line }, { String })

local function is_path(text)
	--: is(text, String)
	return text:find("^[/~]") ~= nil or text:find("^%a:[/\\]") ~= nil or text:find("^%a+://") ~= nil
end
--: is_function(is_path, { String }, { Boolean })

-- The title of the window that a thing's sound belongs to: of its process, or the only one of its application.
local function window_of(thing, windows)
	--: is(thing, Thing); is(windows, List(other_windows.Window))
	local id, file, only, count = (thing.application_id or ""):lower(), (thing.program_file or ""):lower(), nil, 0 --: is(only, Optional(String))
	for _, one in ipairs(windows) do
		if one.title ~= "" then
			if thing.process_number and one.process_number == thing.process_number then return one.title end
			local theirs = (one.application_id or ""):lower()
			if theirs ~= "" and (theirs == id or theirs == file) then only, count = one.title, count + 1 end
		end
	end
	return count == 1 and only or nil
end
--: is_function(window_of, { Thing, List(other_windows.Window) }, { Optional(String) })

function M.words(thing, windows)
	--: is(thing, Thing); is(windows, List(other_windows.Window))
	local name, about = thing.name, thing.about
	if thing.kind == "monitor" then return name, "Monitor" end
	local window = thing.kind == "program" and window_of(thing, windows) or nil
	if window and window ~= name then return window, name end
	if about and about ~= "" and about ~= name then
		if not is_path(about) then return about, name end
		return name, about:match("[^/\\]+$")
	end
	return name, nil
end
--: is_function(M.words, { Thing, List(other_windows.Window) }, { String, Optional(String) })

function M.shown(graph, shows_everything, keeps)
	--: is(graph, sound_views.Graph); is(shows_everything, Boolean); is(keeps, Set(String))
	if shows_everything then
		local all = { things = graph.things, lines = graph.lines } --: is(all, Shown)
		return all
	end
	local by_key, wanted = {}, {} --: is(by_key, Map(String, Thing)); is(wanted, Set(String))
	for _, one in ipairs(graph.things) do
		if one.kind ~= "made here" then by_key[one.key] = one end
		if (one.is_busy or keeps[one.key]) and (one.kind == "program" or one.kind == "device") then wanted[one.key] = true end
	end
	for _, line in ipairs(graph.lines) do
		for _, key in ipairs({ line.from, line.to }) do
			local one = by_key[key]
			if one and by_key[line.from] and by_key[line.to] and (line.made_by == "person" or line.is_busy and (one.kind == "program" or one.kind == "device")) then wanted[key] = true end
		end
	end
	local shown = {} --: is(shown, Set(String))
	for key in pairs(wanted) do shown[key] = true end
	for _, line in ipairs(graph.lines) do
		if line.is_busy then
			local from, to = by_key[line.from], by_key[line.to]
			if from and to and wanted[line.from] then shown[line.to] = true end
			if from and to and wanted[line.to] then shown[line.from] = true end
		end
	end
	local out = { things = {}, lines = {} } --: is(out, Shown)
	for _, one in ipairs(graph.things) do if shown[one.key] then out.things[#out.things + 1] = one end end
	for _, line in ipairs(graph.lines) do if shown[line.from] and shown[line.to] then out.lines[#out.lines + 1] = line end end
	return out
end
--: is_function(M.shown, { sound_views.Graph, Boolean, Set(String) }, { Shown })

function M.lay(shown, before, windows)
	--: is(shown, Shown); is(before, Map(String, Number)); is(windows, List(other_windows.Window))
	local sorted = {} --: is(sorted, List(Tile))
	for i, one in ipairs(shown.things) do
		local title, small = M.words(one, windows)
		sorted[i] = { key = one.key, thing = one, title = title, small = small, x = 0, y = 0, w = M.WIDE, h = M.HIGH }
	end
	-- Programs before devices, then by what they're called: a place that doesn't depend on what sounds now, so that tiles don't jump while one looks.
	table.sort(sorted, function(a, b)
		local ka, kb = KINDS[a.thing.kind] or 9, KINDS[b.thing.kind] or 9
		if ka ~= kb then return ka < kb end
		local ta, tb = a.thing.name:lower(), b.thing.name:lower()
		if ta ~= tb then return ta < tb end
		return a.key < b.key
	end)
	-- What takes is then ordered by where its givers are on average, so that fewer lines cross.
	local row, sum, count = {}, {}, {} --: is(row, Map(String, Number)); is(sum, Map(String, Number)); is(count, Map(String, Number))
	local givers = 0
	for i, tile in ipairs(sorted) do
		if tile.thing.gives then
			givers = givers + 1
			row[tile.key] = givers
		else row[tile.key] = 1e6 + i end
	end
	for _, line in ipairs(shown.lines) do
		local from = row[line.from]
		if from and from < 1e6 and row[line.to] then sum[line.to], count[line.to] = (sum[line.to] or 0) + from, (count[line.to] or 0) + 1 end
	end
	for key, n in pairs(count) do row[key] = (sum[key] or 0) / n + (row[key] or 0) / 1e9 end
	table.sort(sorted, function(a, b)
		local was_a, was_b = before[a.key], before[b.key]
		if was_a and was_b then return was_a < was_b end
		if was_a or was_b then return was_a ~= nil end
		return (row[a.key] or 0) < (row[b.key] or 0)
	end)
	local laid = { tiles = sorted, by_key = {}, lines = {}, line_by_key = {}, w = 2 * M.EDGE + 2 * M.WIDE + M.BETWEEN, h = 0 } --: is(laid, Laid)
	local left, right = M.EDGE + M.HEAD, M.EDGE + M.HEAD
	for _, tile in ipairs(sorted) do
		laid.by_key[tile.key] = tile
		if tile.thing.gives then tile.x, tile.y, left = M.EDGE, left, left + M.HIGH + M.GAP else tile.x, tile.y, right = M.EDGE + M.WIDE + M.BETWEEN, right, right + M.HIGH + M.GAP end
	end
	laid.h = max(left, right, M.EDGE + M.HEAD + M.HIGH + M.GAP) - M.GAP + M.EDGE
	for _, line in ipairs(shown.lines) do
		local from, to = laid.by_key[line.from], laid.by_key[line.to]
		if from and to and from.thing.gives and not to.thing.gives then laid.lines[#laid.lines + 1], laid.line_by_key[M.line_key(line)] = line, line end
	end
	return laid
end
--: is_function(M.lay, { Shown, Map(String, Number), List(other_windows.Window) }, { Laid })

function M.on_path(laid, chosen)
	--: is(laid, Laid); is(chosen, Set(String))
	local on, is_any = {}, false --: is(on, Set(String))
	for key in pairs(chosen) do
		local line = laid.line_by_key[key]
		if line then on[key], on[line.from], on[line.to], is_any = true, true, true, true end
		if laid.by_key[key] then
			on[key], is_any = true, true
			for _, one in ipairs(laid.lines) do if one.from == key or one.to == key then on[M.line_key(one)], on[one.from], on[one.to] = true, true, true end end
		end
	end
	return is_any and on or nil
end
--: is_function(M.on_path, { Laid, Set(String) }, { Optional(Set(String)) })

function M.others(laid, line)
	--: is(laid, Laid); is(line, Line)
	local out = { hears = {}, heard_by = {} } --: is(out, Others)
	for _, one in ipairs(laid.lines) do
		if one.to == line.to and one.from ~= line.from then out.hears[#out.hears + 1] = one end
		if one.from == line.from and one.to ~= line.to then out.heard_by[#out.heard_by + 1] = one end
	end
	return out
end
--: is_function(M.others, { Laid, Line }, { Others })

-- From the middle of the right side of one to the middle of the left side of the other, leaving and arriving level: a cubic Bézier curve.
function M.curve(from_x, from_y, to_x, to_y, count)
	--: is(from_x, Number); is(from_y, Number); is(to_x, Number); is(to_y, Number); is(count, Number)
	local points, long = {}, 0 --: is(points, List(Number))
	local reach = max(40, abs(to_x - from_x) / 2)
	local ax, bx = from_x + reach, to_x - reach
	local last_x, last_y = from_x, from_y
	for i = 0, count do
		local t = i / count
		local s = 1 - t
		local x = s * s * s * from_x + 3 * s * s * t * ax + 3 * s * t * t * bx + t * t * t * to_x
		local y = s * s * s * from_y + 3 * s * s * t * from_y + 3 * s * t * t * to_y + t * t * t * to_y
		points[#points + 1], points[#points + 2] = x, y
		long, last_x, last_y = long + sqrt((x - last_x) ^ 2 + (y - last_y) ^ 2), x, y
	end
	return points, long
end
--: is_function(M.curve, { Number, Number, Number, Number, Number }, { List(Number), Number })

function M.near(points, x, y)
	--: is(points, List(Number)); is(x, Number); is(y, Number)
	local best, along, parts = math.huge, 0, #points / 2 - 1
	for i = 1, parts do
		local ax, ay, bx, by = points[2 * i - 1] or 0, points[2 * i] or 0, points[2 * i + 1] or 0, points[2 * i + 2] or 0
		local dx, dy = bx - ax, by - ay
		local t = max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / max(dx * dx + dy * dy, 1e-9)))
		local far = sqrt((x - ax - t * dx) ^ 2 + (y - ay - t * dy) ^ 2)
		if far < best then best, along = far, (i - 1 + t) / parts end
	end
	return best, along
end
--: is_function(M.near, { List(Number), Number, Number }, { Number, Number })

return M

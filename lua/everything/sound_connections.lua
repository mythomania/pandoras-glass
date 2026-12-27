-- What the view "Sound connections" shows of what gives and takes sound (a sounds.connection_keeper.Keeper and its graph, as the view read them), and where: columns that nobody arranges, what gives on the left, what takes on
-- the right, what does both in the middle, and one line per connection. It draws nothing (everything.ways.sound_connections does).
--
--   sound_connections.graph_of(looked) -> what a sounds.sound_graph's look gave, as the Graph that everything here takes, with nothing remembered
--   sound_connections.with_absent(graph) -> the graph with a thing for each end of a remembered connection that isn't there (is_absent(its key)), called by what
--     was remembered of it; of a program that has other things there, with their process, so that it's shown as one of its places
--   sound_connections.shown(graph, shows_everything, keeps) -> the things and lines that are shown: the one place that decides it
--     Without shows_everything: a program or device through which sound goes now (is_busy, or a busy line at it), everything at a line that a person made, what is at
--     the other end of such a thing's busy lines, so that a path is never shown half, and the things with the keys in `keeps`: what a person just disconnected here,
--     which may get no sound any more. Never what an app put there for its own use ("made here"), such as its level meters, nor a line to it.
--     A line is shown if both its ends are. Both ends of a remembered connection are shown, connected or not (Shown.kept): between the takers of one process only
--     where it's connected, or else at the first, as sounds.remembered_connections connects one of them
--   sound_connections.words(thing, windows) -> what a tile says first, and what it says small after that or nil. First the title of the program's window, if `windows`
--     (wayland.other_windows') has one of its process, or exactly one of its application id; else what it says that it plays or records; else its name. Small: its
--     name, if that isn't first. Never a path first: of a path, the file's name is said small. A monitor is called as its device, and "Monitor".
--     What a sound library calls a stream when the program says nothing (SILENT) counts as nothing said
--   sound_connections.icon_names(thing) -> what a thing says of itself that leads to its desktop entry and icon (applications.icon_files' Names), and that as one text
--   sound_connections.called(graph, called) -> the graph with each program called as called(its icon names) says, where that says something: what its desktop
--     entry calls it. What a program calls its connection to the sound server needn't be its name
--   sound_connections.full_title(laid, tile) -> what a tile is called where its program isn't beside it: a place of a program with the program's title before it
--   sound_connections.lay(shown, before, windows) -> a Laid: tiles with places in units of the plane (a logical pixel at 100 %), and its size
--     before: the row that each tile had the last time, by key: those keep their order, so that nothing changes places under the hand; what is new comes after them
--     A tile is one or more things:
--       A device that gives and takes (other_side), with both sides shown, is one tile in the middle column: lines come in on its left and go out on its right. It's
--         below the rows of the outer columns, so that no line between those runs behind it.
--       What one program plays or records in several places is a tile for each place, under the program as a Group: the places are told apart by what they say
--         of themselves; one that says nothing is "Microphone" if a device gives to it, else "Recording", and "Playback" on the giving side. Things of one program
--         and side that say the same are one tile, but never one that is there with one that isn't. One program is what has one process; where no process is known, one application id, else one program file, else one name. It's called by the title of its
--         window, else by its name if all its places have the same, else by its program file.
--     A line is between two tiles and stands for every connection between their things (pairs); without pairs it's remembered and not connected now
--   sound_connections.on_path(laid, chosen) -> the keys of the tiles and lines that are on the path of what is chosen; nil if nothing of it is shown
--   sound_connections.can_connect(from, to) -> whether sound can go from one tile to the other: the first gives, the second takes, it's further right, and both are there
--   sound_connections.others(laid, line) -> what else its giver is heard through and what else its taker hears, for a line that plugs a program into another
--   sound_connections.curve(from_x, from_y, to_x, to_y, count) -> the points of the line between two tiles, x and y in turn, and how long it is
--   sound_connections.near(points, x, y) -> how far a place is from that line, and how far along it the nearest point is, from 0 to 1
local icon_files = require("applications.icon_files")
local other_windows = require("wayland.other_windows")
local connection_keeper = require("sounds.connection_keeper")
local sound_graph = require("sounds.sound_graph")

local M = {}

local abs, max, min, sqrt = math.abs, math.max, math.min, math.sqrt

-- What the view read of a sounds.sound_graph's Thing and Line, and of what the keeper remembers. kind and made_by are whatever text was read: the view also makes
-- things for ends that aren't there, of the kind that was remembered.
--: Thing = {
--:   key = String,
--:   gives = Boolean,
--:   kind = String,
--:   name = String,
--:   about = Optional(String),
--:   icon_name = Optional(String),
--:   process_number = Optional(Number),
--:   application_id = Optional(String),
--:   program_file = Optional(String),
--:   other_side = Optional(String),
--:   is_busy = Boolean,
--: }
--: Connection = {
--:   from = String,
--:   to = String,
--:   is_busy = Boolean,
--:   made_by = String,
--: }
--: Graph = {
--:   things = List(Thing),
--:   lines = List(Connection),
--:   remembered = List(connection_keeper.Fitting),
--: }
-- from, to: keys of things that a remembered connection is between.
--: KeptLine = {
--:   from = String,
--:   to = String,
--:   remembered = connection_keeper.Remembered,
--: }
--: Shown = {
--:   things = List(Thing),
--:   lines = List(Connection),
--:   kept = List(KeptLine),
--: }
-- key: of its first thing. thing: that one. members: the keys of all its things. gives_key, takes_key: the thing that a new line from it or to it is connected at.
-- column: 1 gives, 2 both, 3 takes. group: the key of the Group that it's a place of.
--: Tile = {
--:   key = String,
--:   thing = Thing,
--:   members = List(String),
--:   gives_key = Optional(String),
--:   takes_key = Optional(String),
--:   column = Number,
--:   title = String,
--:   small = Optional(String),
--:   group = Optional(String),
--:   x = Number,
--:   y = Number,
--:   w = Number,
--:   h = Number,
--: }
--: Pair = {
--:   from = String,
--:   to = String,
--: }
-- from, to: keys of tiles. is_busy: sound goes through one of its connections. made_by: "person" if somebody made one of them. remembered: what is remembered
-- that it stands for.
--: Line = {
--:   key = String,
--:   from = String,
--:   to = String,
--:   is_busy = Boolean,
--:   made_by = String,
--:   pairs = List(Pair),
--:   remembered = List(connection_keeper.Remembered),
--: }
-- A program with several places: its name above them, and the box around all of it.
--: Group = {
--:   key = String,
--:   thing = Thing,
--:   title = String,
--:   x = Number,
--:   y = Number,
--:   w = Number,
--:   h = Number,
--: }
--: Laid = {
--:   tiles = List(Tile),
--:   by_key = Map(String, Tile),
--:   of_thing = Map(String, String),
--:   lines = List(Line),
--:   line_by_key = Map(String, Line),
--:   groups = List(Group),
--:   w = Number,
--:   h = Number,
--: }
-- hears: lines from other things to the line's taker. heard_by: lines from the line's giver to other things.
--: Others = {
--:   hears = List(Line),
--:   heard_by = List(Line),
--: }
-- What is placed as one: a tile, or the tiles of a program. was: the row that it had before, if it was there.
--: Unit = {
--:   tiles = List(Tile),
--:   group = Optional(Group),
--:   row = Number,
--:   was = Optional(Number),
--: }

-- Units of the plane. WIDE, HIGH: a tile. BETWEEN: the outer columns, where the lines are. MIDDLE: how wide a tile of the middle column is. GAP: two tiles of a column.
-- EDGE: around all of it. HEAD: above the columns, for what they're called. PLACE: how high a tile under a program is. NAMED: the room for the program's name above
-- them. AROUND: the group's box beyond its tiles.
M.WIDE, M.HIGH, M.BETWEEN, M.MIDDLE, M.GAP, M.EDGE, M.HEAD, M.PLACE, M.NAMED, M.AROUND = 250, 52, 300, 190, 10, 20, 26, 38, 26, 5
local KINDS = { program = 1, device = 2, monitor = 3, ["made here"] = 4 } --: is(KINDS, Map(String, Number))
-- What libraries call a stream of a program that names none: PulseAudio's API examples and Chromium's WebRTC ("recStream", "playStream"), SDL ("Playback", "Record"),
-- PipeWire's pulse server ("RecordStream"). Compared in lower case.
local SILENT = { recstream = true, recordstream = true, playstream = true, playbackstream = true, playback = true, record = true, ["audio stream"] = true } --: is(SILENT, Set(String))

local function is_path(text)
	--: is(text, String)
	return text:find("^[/~]") ~= nil or text:find("^%a:[/\\]") ~= nil or text:find("^%a+://") ~= nil
end
--: is_function(is_path, { String }, { Boolean })

-- What a thing says that it plays or records, if that says something.
local function said(thing)
	--: is(thing, Thing)
	local about = thing.about
	if not about or about == "" or about == thing.name or SILENT[about:lower()] then return nil end
	return about
end
--: is_function(said, { Thing }, { Optional(String) })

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
	local name, about = thing.name, said(thing)
	if thing.kind == "monitor" then return name, "Monitor" end
	local window = thing.kind == "program" and window_of(thing, windows) or nil
	if window and window ~= name then return window, name end
	if about then
		if not is_path(about) then return about, name end
		return name, about:match("[^/\\]+$")
	end
	return name, nil
end
--: is_function(M.words, { Thing, List(other_windows.Window) }, { String, Optional(String) })

local ABSENT = "absent\n"

function M.is_absent(key)
	--: is(key, String)
	return key:sub(1, #ABSENT) == ABSENT
end
--: is_function(M.is_absent, { String }, { Boolean })

function M.graph_of(looked)
	--: is(looked, sound_graph.Graph)
	local out = { things = {}, lines = {}, remembered = {} } --: is(out, Graph)
	for i, one in ipairs(looked.things) do
		out.things[i] = { key = one.key, gives = one.gives, kind = one.kind, name = one.name, about = one.about, icon_name = one.icon_name, process_number = one.process_number, application_id = one.application_id, program_file = one.program_file, other_side = one.other_side, is_busy = one.is_busy }
	end
	for i, one in ipairs(looked.lines) do out.lines[i] = { from = one.from, to = one.to, is_busy = one.is_busy, made_by = one.made_by } end
	return out
end
--: is_function(M.graph_of, { sound_graph.Graph }, { Graph })

function M.with_absent(graph)
	--: is(graph, Graph)
	local out = { things = {}, lines = graph.lines, remembered = {} } --: is(out, Graph)
	for i, one in ipairs(graph.things) do out.things[i] = one end
	local made = {} --: is(made, Set(String))
	local function stand_in(identity)
		--: is(identity, connection_keeper.Identity)
		local key = ABSENT .. (identity.gives and "gives" or "takes") .. "\n" .. identity.kind .. "\n" .. identity.application .. "\n" .. (identity.about or "")
		if made[key] then return key end
		made[key] = true
		local is_program = identity.kind == "program"
		-- The process of the program's things that are there on this side, if it's one.
		local process, is_one = nil, true --: is(process, Optional(Number))
		for _, other in ipairs(graph.things) do
			local theirs = other.process_number
			if is_program and theirs and other.gives == identity.gives and other.kind == "program" and (other.application_id == identity.application or identity.program_file ~= nil and other.program_file == identity.program_file) then
				if process and process ~= theirs then is_one = false end
				process = theirs
			end
		end
		out.things[#out.things + 1] = { key = key, gives = identity.gives, kind = identity.kind, name = identity.application, about = identity.about or identity.said, icon_name = identity.icon_name, process_number = is_one and process or nil, application_id = is_program and identity.application or nil, program_file = identity.program_file, other_side = nil, is_busy = false }
		return key
	end
	--: is_function(stand_in, { connection_keeper.Identity }, { String })
	for i, one in ipairs(graph.remembered) do
		out.remembered[i] = { from = one.from, to = one.to, from_keys = #one.from_keys > 0 and one.from_keys or { stand_in(one.from) }, to_keys = #one.to_keys > 0 and one.to_keys or { stand_in(one.to) } }
	end
	return out
end
--: is_function(M.with_absent, { Graph }, { Graph })

function M.icon_names(thing)
	--: is(thing, Thing)
	local ids = {} --: is(ids, List(String))
	for _, id in ipairs({ thing.application_id or "", thing.program_file or "", (thing.application_id or ""):lower(), (thing.program_file or ""):lower() }) do if id ~= "" then ids[#ids + 1] = id end end
	local names = { icon = thing.icon_name, ids = ids } --: is(names, icon_files.Names)
	return names, (thing.icon_name or "") .. "\n" .. table.concat(ids, "\n")
end
--: is_function(M.icon_names, { Thing }, { icon_files.Names, String })

function M.called(graph, called)
	--: is(graph, Graph); is(called, Function({ icon_files.Names }, { Optional(String) }))
	local out = { things = {}, lines = graph.lines, remembered = graph.remembered } --: is(out, Graph)
	for i, one in ipairs(graph.things) do
		local copy = { key = one.key, gives = one.gives, kind = one.kind, name = one.name, about = one.about, icon_name = one.icon_name, process_number = one.process_number, application_id = one.application_id, program_file = one.program_file, other_side = one.other_side, is_busy = one.is_busy } --: is(copy, Thing)
		if one.kind == "program" then copy.name = called((M.icon_names(copy))) or one.name end
		out.things[i] = copy
	end
	return out
end
--: is_function(M.called, { Graph, Function({ icon_files.Names }, { Optional(String) }) }, { Graph })

-- Between which things the remembered connections are shown.
local function kept_of(graph)
	--: is(graph, Graph)
	local kept, connected, things = {}, {}, {} --: is(kept, List(KeptLine)); is(connected, Set(String)); is(things, Map(String, Thing))
	for _, line in ipairs(graph.lines) do connected[line.from .. ">" .. line.to] = true end
	for _, one in ipairs(graph.things) do things[one.key] = one end
	for _, one in ipairs(graph.remembered) do
		local remembered = { from = one.from, to = one.to } --: is(remembered, connection_keeper.Remembered)
		for _, from in ipairs(one.from_keys) do
			-- By the taker's process, or all as one where none is known: whether one of them has this giver, and the first.
			local is_served, first = {}, {} --: is(is_served, Map(Number, Boolean)); is(first, Map(Number, String))
			for _, to in ipairs(one.to_keys) do
				local taker = things[to]
				local process = taker and taker.process_number or 0
				local before = first[process]
				is_served[process] = is_served[process] or connected[from .. ">" .. to] == true
				if not before or to < before then first[process] = to end
			end
			for _, to in ipairs(one.to_keys) do
				local taker = things[to]
				local process = taker and taker.process_number or 0
				if things[from] and taker and (connected[from .. ">" .. to] or not is_served[process] and first[process] == to) then kept[#kept + 1] = { from = from, to = to, remembered = remembered } end
			end
		end
	end
	return kept
end
--: is_function(kept_of, { Graph }, { List(KeptLine) })

function M.shown(graph, shows_everything, keeps)
	--: is(graph, Graph); is(shows_everything, Boolean); is(keeps, Set(String))
	local kept = kept_of(graph)
	if shows_everything then
		local all = { things = graph.things, lines = graph.lines, kept = kept } --: is(all, Shown)
		return all
	end
	local by_key, wanted = {}, {} --: is(by_key, Map(String, Thing)); is(wanted, Set(String))
	for _, one in ipairs(graph.things) do
		if one.kind ~= "made here" then by_key[one.key] = one end
		if (one.is_busy or keeps[one.key]) and (one.kind == "program" or one.kind == "device") then wanted[one.key] = true end
	end
	for _, one in ipairs(kept) do if by_key[one.from] and by_key[one.to] then wanted[one.from], wanted[one.to] = true, true end end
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
	local out = { things = {}, lines = {}, kept = {} } --: is(out, Shown)
	for _, one in ipairs(graph.things) do if shown[one.key] then out.things[#out.things + 1] = one end end
	for _, line in ipairs(graph.lines) do if shown[line.from] and shown[line.to] then out.lines[#out.lines + 1] = line end end
	for _, one in ipairs(kept) do if shown[one.from] and shown[one.to] then out.kept[#out.kept + 1] = one end end
	return out
end
--: is_function(M.shown, { Graph, Boolean, Set(String) }, { Shown })

-- By what a program is the same one in all that it plays and records.
local function program_of(thing)
	--: is(thing, Thing)
	local file, id, process = thing.program_file, thing.application_id, thing.process_number
	if process then return ("process %d"):format(process) end
	if id and id ~= "" then return "id " .. id end
	if file and file ~= "" then return "file " .. file end
	return "name " .. thing.name
end
--: is_function(program_of, { Thing }, { String })

-- Programs before devices, then by what they're called: a place that doesn't depend on what sounds now.
local function comes_first(a, b)
	--: is(a, Thing); is(b, Thing)
	local ka, kb = KINDS[a.kind] or 9, KINDS[b.kind] or 9
	if ka ~= kb then return ka < kb end
	local ta, tb = a.name:lower(), b.name:lower()
	if ta ~= tb then return ta < tb end
	return a.key < b.key
end
--: is_function(comes_first, { Thing, Thing }, { Boolean })

function M.can_connect(from, to)
	--: is(from, Tile); is(to, Tile)
	return from.gives_key ~= nil and to.takes_key ~= nil and from.column < to.column and not M.is_absent(from.key) and not M.is_absent(to.key)
end
--: is_function(M.can_connect, { Tile, Tile }, { Boolean })

-- Whether what had the row `a` before, or else would get `row_a`, comes before the other: what was there keeps its order, what is new comes after it.
local function is_above(a, b, row_a, row_b)
	--: is(a, Optional(Number)); is(b, Optional(Number)); is(row_a, Number); is(row_b, Number)
	if a and b then return a < b end
	if a or b then return a ~= nil end
	return row_a < row_b
end
--: is_function(is_above, { Optional(Number), Optional(Number), Number, Number }, { Boolean })

local function tile_of(one, column, wide, windows)
	--: is(one, Thing); is(column, Number); is(wide, Number); is(windows, List(other_windows.Window))
	local title, small = M.words(one, windows)
	local tile = { key = one.key, thing = one, members = { one.key }, gives_key = one.gives and one.key or nil, takes_key = not one.gives and one.key or nil, column = column, title = title, small = small, group = nil, x = 0, y = 0, w = wide, h = M.HIGH } --: is(tile, Tile)
	return tile
end
--: is_function(tile_of, { Thing, Number, Number, List(other_windows.Window) }, { Tile })

function M.lay(shown, before, windows)
	--: is(shown, Shown); is(before, Map(String, Number)); is(windows, List(other_windows.Window))
	local laid = { tiles = {}, by_key = {}, of_thing = {}, lines = {}, line_by_key = {}, groups = {}, w = 2 * M.EDGE + 2 * M.WIDE + M.BETWEEN, h = 0 } --: is(laid, Laid)
	local things = {} --: is(things, Map(String, Thing))
	for _, one in ipairs(shown.things) do things[one.key] = one end
	local sorted = {} --: is(sorted, List(Thing))
	for i, one in ipairs(shown.things) do sorted[i] = one end
	table.sort(sorted, comes_first)

	-- The tiles, each with its things; the places of a program together.
	local units, by_program, placed = {}, {}, {} --: is(units, List(Unit)); is(by_program, Map(String, Unit)); is(placed, Map(String, Tile))
	for _, one in ipairs(sorted) do
		local other = one.other_side and things[one.other_side] or nil
		if laid.of_thing[one.key] then
		elseif other and one.kind == "device" then
			local giver, taker = one.gives and one or other, one.gives and other or one
			local tile = tile_of(giver, 2, M.MIDDLE, windows)
			tile.members, tile.takes_key = { giver.key, taker.key }, taker.key
			laid.of_thing[giver.key], laid.of_thing[taker.key] = tile.key, tile.key
			units[#units + 1] = { tiles = { tile }, group = nil, row = 0, was = nil }
		elseif one.kind == "program" then
			local program = (one.gives and "gives " or "takes ") .. program_of(one)
			local unit = by_program[program]
			if not unit then
				local new = { tiles = {}, group = nil, row = 0, was = nil } --: is(new, Unit)
				unit, by_program[program], units[#units + 1] = new, new, new
			end
			local place = program .. "\n" .. (said(one) or "") .. (M.is_absent(one.key) and "\n" .. ABSENT or "")
			local tile = placed[place]
			if tile then tile.members[#tile.members + 1] = one.key else
				tile = tile_of(one, one.gives and 1 or 3, M.WIDE, windows)
				placed[place], unit.tiles[#unit.tiles + 1] = tile, tile
			end
			laid.of_thing[one.key] = tile.key
		else
			local tile = tile_of(one, one.gives and 1 or 3, M.WIDE, windows)
			laid.of_thing[one.key] = tile.key
			units[#units + 1] = { tiles = { tile }, group = nil, row = 0, was = nil }
		end
	end
	for _, unit in ipairs(units) do for _, tile in ipairs(unit.tiles) do laid.by_key[tile.key] = tile end end

	for _, line in ipairs(shown.lines) do
		local from, to = laid.by_key[laid.of_thing[line.from] or ""], laid.by_key[laid.of_thing[line.to] or ""]
		local giver, taker = things[line.from], things[line.to]
		if from and to and giver and taker and giver.gives and not taker.gives and from.column < to.column then
			local key = "line\n" .. from.key .. "\n" .. to.key
			local known = laid.line_by_key[key]
			if not known then
				local new = { key = key, from = from.key, to = to.key, is_busy = false, made_by = "system", pairs = {}, remembered = {} } --: is(new, Line)
				known, laid.line_by_key[key], laid.lines[#laid.lines + 1] = new, new, new
			end
			local pair = { from = line.from, to = line.to } --: is(pair, Pair)
			known.pairs[#known.pairs + 1] = pair
			known.is_busy = known.is_busy or line.is_busy
			if line.made_by == "person" then known.made_by = "person" end
		end
	end
	for _, one in ipairs(shown.kept) do
		local from, to = laid.by_key[laid.of_thing[one.from] or ""], laid.by_key[laid.of_thing[one.to] or ""]
		if from and to and from.gives_key and to.takes_key and from.column < to.column then
			local key = "line\n" .. from.key .. "\n" .. to.key
			local known = laid.line_by_key[key]
			if not known then
				local new = { key = key, from = from.key, to = to.key, is_busy = false, made_by = "person", pairs = {}, remembered = {} } --: is(new, Line)
				known, laid.line_by_key[key], laid.lines[#laid.lines + 1] = new, new, new
			end
			local is_there = false
			for _, other in ipairs(known.remembered) do is_there = is_there or other == one.remembered end
			if not is_there then known.remembered[#known.remembered + 1] = one.remembered end
		end
	end

	for _, unit in ipairs(units) do
		local first = unit.tiles[1]
		if #unit.tiles > 1 and first then
			local name = first.thing.name --: is(name, Optional(String))
			for _, tile in ipairs(unit.tiles) do if tile.thing.name ~= first.thing.name then name = nil end end
			local group = { key = "group\n" .. first.key, thing = first.thing, title = window_of(first.thing, windows) or name or first.thing.program_file or first.thing.name, x = 0, y = 0, w = M.WIDE + 2 * M.AROUND, h = 0 } --: is(group, Group)
			unit.group, laid.groups[#laid.groups + 1] = group, group
			for _, tile in ipairs(unit.tiles) do
				local about = said(tile.thing)
				local word = tile.column == 1 and "Playback" or "Recording"
				for _, line in ipairs(laid.lines) do
					local from = laid.by_key[line.from]
					if line.to == tile.key and from and from.thing.kind == "device" then word = "Microphone" end
				end
				tile.title, tile.small, tile.group, tile.h = about and (is_path(about) and about:match("[^/\\]+$") or about) or word, nil, group.key, M.PLACE
			end
		end
	end

	-- What takes is ordered by where its givers are on average, so that fewer lines cross.
	local row, sum, count = {}, {}, {} --: is(row, Map(String, Number)); is(sum, Map(String, Number)); is(count, Map(String, Number))
	local givers = 0
	for i, unit in ipairs(units) do
		for _, tile in ipairs(unit.tiles) do
			if tile.column == 1 then
				givers = givers + 1
				row[tile.key] = givers
			else row[tile.key] = 1e6 + i end
		end
	end
	for _, line in ipairs(laid.lines) do
		local from = row[line.from]
		if from and from < 1e6 then sum[line.to], count[line.to] = (sum[line.to] or 0) + from, (count[line.to] or 0) + 1 end
	end
	for key, n in pairs(count) do row[key] = (sum[key] or 0) / n + (row[key] or 0) / 1e9 end
	for _, unit in ipairs(units) do
		table.sort(unit.tiles, function(a, b) return is_above(before[a.key], before[b.key], row[a.key] or 0, row[b.key] or 0) end)
		local first = unit.tiles[1]
		unit.row = first and row[first.key] or 0
		for _, tile in ipairs(unit.tiles) do
			local had = before[tile.key]
			if had then unit.was = min(unit.was or had, had) end
		end
	end
	table.sort(units, function(a, b) return is_above(a.was, b.was, a.row, b.row) end)

	-- The outer columns from the top, the middle one below both.
	local tops = { M.EDGE + M.HEAD, 0, M.EDGE + M.HEAD } --: is(tops, List(Number))
	local lefts = { M.EDGE, M.EDGE + M.WIDE + (M.BETWEEN - M.MIDDLE) / 2, M.EDGE + M.WIDE + M.BETWEEN } --: is(lefts, List(Number))
	local function place(column)
		--: is(column, Number)
		local top, left = tops[column] or 0, lefts[column] or 0
		for _, unit in ipairs(units) do
			local first, group = unit.tiles[1], unit.group
			if first and first.column == column then
				if group then
					group.x, group.y = left - M.AROUND, top
					top = top + M.NAMED
				end
				for _, tile in ipairs(unit.tiles) do
					tile.x, tile.y = left, top
					top = top + tile.h + (group and M.GAP / 2 or M.GAP)
					laid.tiles[#laid.tiles + 1] = tile
				end
				if group then
					top = top - M.GAP / 2 + M.AROUND
					group.h = top - group.y
					top = top + M.GAP
				end
			end
		end
		tops[column] = top
	end
	--: is_function(place, { Number }, {})
	place(1)
	place(3)
	tops[2] = max(tops[1] or 0, tops[3] or 0, M.EDGE + M.HEAD + M.HIGH + M.GAP)
	place(2)
	laid.h = max(tops[1] or 0, tops[2] or 0, tops[3] or 0) - M.GAP + M.EDGE
	return laid
end
--: is_function(M.lay, { Shown, Map(String, Number), List(other_windows.Window) }, { Laid })

function M.full_title(laid, tile)
	--: is(laid, Laid); is(tile, Tile)
	for _, group in ipairs(laid.groups) do if group.key == tile.group then return group.title .. " · " .. tile.title end end
	return tile.title
end
--: is_function(M.full_title, { Laid, Tile }, { String })

function M.on_path(laid, chosen)
	--: is(laid, Laid); is(chosen, Set(String))
	local on, is_any = {}, false --: is(on, Set(String))
	for key in pairs(chosen) do
		local line = laid.line_by_key[key]
		if line then on[key], on[line.from], on[line.to], is_any = true, true, true, true end
		if laid.by_key[key] then
			on[key], is_any = true, true
			for _, one in ipairs(laid.lines) do if one.from == key or one.to == key then on[one.key], on[one.from], on[one.to] = true, true, true end end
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
	local reach = max(30, abs(to_x - from_x) / 2)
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

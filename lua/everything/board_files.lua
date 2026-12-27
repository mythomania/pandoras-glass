-- The files that lie on a board: finds them, and makes new previews when they change. In windows and in pages. Where the window can nest things (way.Around's nest), a text file is shown live instead,
-- by its own Way, so it's the same text as in a window of the file, with the same unsaved changes and the same history.
--
--   board_files.new(around, above, told) -> BoardFiles. above(at): the address of the folder that a file or a folder is in, or nil. told(): something about one of them is new. Paths are those of JSON Canvas: they begin at the vault, the closest folder above the board with M.VAULT in it; without one, at the folder of the board
--     file(path) -> boards.painting's There, the same one until something about it is new. Looks for the file when it's asked for the first time
--     look() -> whether something about one of them is new. Asks for the previews of those that were found. While something is drawn or described, so that whoever does it is told of new ones
--     open(path): opens the file in a window of its own. close()
--     held(wanted, scale) -> ui.plane's Held: the files that are shown live, for the plane of the board. wanted: the file items that aren't turned (Wanted). scale: logical pixels for a unit of the board
--       Opens those that are seen and large enough, and closes those that aren't on the board any more. Call it before look(), which leaves out the preview of what is live
--     enter(id) -> whether the item is live, and has the focus from now on. is_entered(): whether the focus is in one of them
--     path_on(path, told): told(the path of JSON Canvas for the file with this path on the disk, or nil if it isn't in the vault or nobody knows where the board is; and whether there is a vault: without one, paths begin at the board's folder)
local links = require("everything.links")
local kinds = require("files.kinds")
local painting = require("boards.painting")
local planes = require("ui.plane")
local percent = require("web.percent")
local reaching = require("everything.reach")
local results = require("results")
local texts = require("unicode.texts")
local thing = require("everything.thing")
local way = require("everything.way")

local M = {}

M.VAULT = ".obsidian"
-- How many folders above a board are looked at for a vault.
local HIGHEST = 32
-- How large an item has to be in the window for its file to be live there. Logical pixels. Starting values.
local LIVE_WIDE, LIVE_HIGH = 96, 64

--: One = { there = painting.There, thing = Optional(thing.Thing) }
-- An item with a file. x, y, w, h: its place, in units of the plane. is_seen: some of it is in the visible part.
--: Wanted = {
--:   id = String,
--:   path = String,
--:   x = Number,
--:   y = Number,
--:   w = Number,
--:   h = Number,
--:   is_seen = Boolean,
--: }
-- What is nested for an item. nest: nil until it was asked for. is_failed: it can't be shown that way, so its preview stays.
--: Live = { path = String, nest = Optional(way.Nest), is_failed = Boolean }
--: BoardFiles = { held = Function({ List(Wanted), Number }, { List(planes.Held) }), enter = Function({ String }, { Boolean }), is_entered = Function({}, { Boolean }), file = Function({ String }, { painting.There }), look = Function({}, { Boolean }), open = Function({ String }, {}), close = Function({}, {}), path_on = Function({ String, Function({ Optional(String), Boolean }, {}) }, {}) }

-- The names on the way to it. None can lead out of the vault.
local function names_of(path)
	--: is(path, String)
	local out = {} --: is(out, List(String))
	for one in path:gmatch("[^/]+") do
		if one == ".." then return nil end
		if one ~= "." then out[#out + 1] = one end
	end
	return #out > 0 and out or nil
end
--: is_function(names_of, { String }, { Optional(List(String)) })

function M.new(around, above, told)
	--: is(around, way.Around); is(above, Function({ String }, { Optional(String) })); is(told, Function({}, {}))
	local reach, all, is_closed = around.reach, {}, false --: is(all, Map(String, One))
	-- root: the vault. up: how many folders it's above that of the board. waiting: who wants to know it.
	local root, up, waiting = nil, 0, {} --: is(root, Optional(String)); is(waiting, List(Function({ String }, {}))); is(up, Number)
	local is_vault = false
	local function found_root(at, count, has_vault)
		--: is(at, String); is(count, Number); is(has_vault, Boolean)
		root, up, is_vault = at, count, has_vault
		for _, one in ipairs(waiting) do one(at) end
		waiting = {}
	end
	--: is_function(found_root, { String, Number, Boolean }, {})
	local function look_above(folder, count, first)
		--: is(folder, String); is(count, Number); is(first, String)
		reach.find(thing.in_folder(reach, folder, M.VAULT), function(there)
			--: is(there, results.Result(reaching.Found))
			if is_closed then return end
			if there.is == "done" then return found_root(folder, count, true) end
			local outer = above(folder)
			if not outer or count >= HIGHEST then return found_root(first, 0, false) end
			look_above(outer, count + 1, first)
		end)
	end
	--: is_function(look_above, { String, Number, String }, {})
	local function with_root(hear)
		--: is(hear, Function({ String }, {}))
		if root then return hear(root) end
		waiting[#waiting + 1] = hear
		if #waiting > 1 then return end
		local own = above(around.at())
		if own then look_above(own, 0, own) end
	end
	--: is_function(with_root, { Function({ String }, {}) }, {})

	local function put(one, new)
		--: is(one, One); is(new, painting.There)
		one.there = new
		told()
	end
	local function find(path, one)
		--: is(path, String); is(one, One)
		local name, names = one.there.name, names_of(path)
		local function fail(why)
			--: is(why, String)
			one.thing = nil
			put(one, { name = name, image = nil, text = nil, why = why })
		end
		--: is_function(fail, { String }, {})
		if not names then return fail("Can't open this path: " .. path) end
		with_root(function(at)
			for _, each in ipairs(names) do at = thing.in_folder(reach, at, each) end
			local is_followed = false
			local function look()
				reach.find(at, function(there)
					--: is(there, results.Result(reaching.Found))
					if is_closed then return end
					if not is_followed then
						is_followed = true
						local folder, own_name = thing.place_of(at)
						if folder then around.follow(folder, own_name, look) end
					end
					if there.is ~= "done" then return fail("The file doesn't exist.") end
					local new = thing.read(around.types, there.value.type, there.value.value)
					if not new then return fail("Can't read this file.") end
					one.thing = new
					if one.there.why then put(one, { name = name, image = nil, text = nil, why = nil }) else told() end
				end)
			end
			--: is_function(look, {}, {})
			look()
		end)
	end
	--: is_function(find, { String, One }, {})

	-- lives: by the id of the item. shown: the paths of those whose live view is in the window now.
	local lives, shown = {}, {} --: is(lives, Map(String, Live)); is(shown, Set(String))
	local function let_go(live)
		--: is(live, Live)
		local nest = live.nest
		live.nest, live.is_failed = nil, true
		if nest then nest.close() end
	end
	--: is_function(let_go, { Live }, {})
	local function begin(id, live, own)
		--: is(id, String); is(live, Live); is(own, thing.Thing)
		local nest = around.nest
		if is_closed or lives[id] ~= live or not nest then return end
		live.nest = nest(own, function(is_open)
			if is_open then return end
			let_go(live)
			told()
		end)
		-- It was refused before there was anything to close.
		if live.is_failed then let_go(live) end
		told()
	end
	--: is_function(begin, { String, Live, thing.Thing }, {})

	return { held = function(wanted, scale)
		local out, still, now = {}, {}, {} --: is(out, List(planes.Held)); is(still, Set(String)); is(now, Set(String))
		if not around.nest then return out end
		for _, each in ipairs(wanted) do
			local id, live, one = each.id, lives[each.id], all[each.path]
			if live and live.path ~= each.path then
				let_go(live)
				live = nil
			end
			still[id] = true
			local is_large, own = each.w * scale >= LIVE_WIDE and each.h * scale >= LIVE_HIGH, one and one.thing
			if not live and is_large and each.is_seen and own and kinds.of(own.name) == "text" then
				local new = { path = each.path, nest = nil, is_failed = false } --: is(new, Live)
				lives[id], live = new, new
				-- Not while the page is described.
				around.timers:after(0, function() begin(id, new, own) end)
			end
			local nest = live and live.nest
			local element = nest and nest.element()
			if nest and element and is_large then
				local room = painting.file_room({ x = each.x, y = each.y, w = each.w, h = each.h })
				out[#out + 1] = { key = id, x = room.x, y = room.y, w = room.w, h = room.h, element = element, takes_pointer = nest.has_focus() }
				now[each.path] = true
			end
		end
		for id, live in pairs(lives) do
			if not still[id] then
				let_go(live)
				lives[id] = nil
			end
		end
		shown = now
		return out
	end, enter = function(id)
		local live = lives[id]
		local nest = live and live.nest
		if not live or not nest or not shown[live.path] then return false end
		nest.enter()
		return true
	end, is_entered = function()
		for _, live in pairs(lives) do
			local nest = live.nest
			if nest and nest.has_focus() then return true end
		end
		return false
	end, file = function(path)
		local known = all[path]
		if known then return known.there end
		local one = { there = { name = path:match("[^/]+$") or path, image = nil, text = nil, why = nil }, thing = nil } --: is(one, One)
		all[path] = one
		-- Not while it's drawn.
		around.timers:after(0, function() if not is_closed then find(path, one) end end)
		return one.there
	end, look = function()
		local is_new = false
		for path, one in pairs(all) do
			local own, before = one.thing, one.there
			local small = own and around.small(own)
			-- What is live is seen itself, on the card with its name.
			local is_live = own ~= nil and shown[path] == true
			local picture, text = not is_live and small and small.picture or nil, not is_live and small and small.text or nil
			if (small or is_live) and (picture ~= before.image or text ~= before.text or before.why) then
				one.there = { name = before.name, image = picture, text = text, why = nil }
				is_new = true
			end
		end
		return is_new
	end, open = function(path)
		local follow, names = around.follow_link, names_of(path)
		if not follow or not names then return end
		with_root(function()
			local to = "" --: is(to, String)
			for _ = 1, up do to = to .. "../" end
			for i, one in ipairs(names) do to = to .. (i > 1 and "/" or "") .. percent.key(one):gsub("%?", "%%3F") end
			-- Otherwise a name with a colon would be read as a scheme.
			follow(links.is_followed(to) and to or "./" .. to)
		end)
	end, path_on = function(path, told)
		local files = around.files
		if not files or not above(around.at()) then return told(nil, false) end
		with_root(function()
			local vault = files.path:match("^(.*)/[^/]*$") or ""
			for _ = 1, up do vault = vault:match("^(.*)/[^/]*$") or "" end
			local inside = texts.after(path, vault .. "/")
			told(inside ~= "" and inside or nil, is_vault)
		end)
	end, close = function()
		is_closed, waiting = true, {}
		for _, live in pairs(lives) do let_go(live) end
		lives = {}
	end }
end
--: is_function(M.new, { way.Around, Function({ String }, { Optional(String) }), Function({}, {}) }, { BoardFiles })

return M

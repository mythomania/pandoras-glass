-- The files that lie on a board, as previews: finds them, and makes new previews when they change. In windows and in pages.
--
--   board_files.new(around, above, told) -> BoardFiles. above(at): the address of the folder that a file or a folder is in, or nil. told(): something about one of them is new. Paths are those of JSON Canvas: they begin at the vault, the closest folder above the board with M.VAULT in it; without one, at the folder of the board
--     file(path) -> boards.painting's There, the same one until something about it is new. Looks for the file when it's asked for the first time
--     look() -> whether something about one of them is new. Asks for the previews of those that were found. While something is drawn or described, so that whoever does it is told of new ones
--     open(path): opens the file in a window of its own. close()
--     path_on(path, told): told(the path of JSON Canvas for the file with this path on the disk, or nil if it isn't in the vault or nobody knows where the board is; and whether there is a vault: without one, paths begin at the board's folder)
local links = require("everything.links")
local painting = require("boards.painting")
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

--: One = { there = painting.There, thing = Optional(thing.Thing) }
--: BoardFiles = { file = Function({ String }, { painting.There }), look = Function({}, { Boolean }), open = Function({ String }, {}), close = Function({}, {}), path_on = Function({ String, Function({ Optional(String), Boolean }, {}) }, {}) }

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

	return { file = function(path)
		local known = all[path]
		if known then return known.there end
		local one = { there = { name = path:match("[^/]+$") or path, image = nil, text = nil, why = nil }, thing = nil } --: is(one, One)
		all[path] = one
		-- Not while it's drawn.
		around.timers:after(0, function() if not is_closed then find(path, one) end end)
		return one.there
	end, look = function()
		local is_new = false
		for _, one in pairs(all) do
			local own, before = one.thing, one.there
			local small = own and around.small(own)
			if small and (small.picture ~= before.image or small.text ~= before.text or before.why) then
				one.there = { name = before.name, image = small.picture, text = small.text, why = nil }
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
	end, close = function() is_closed, waiting = true, {} end }
end
--: is_function(M.new, { way.Around, Function({ String }, { Optional(String) }), Function({}, {}) }, { BoardFiles })

return M

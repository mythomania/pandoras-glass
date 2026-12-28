-- The files and folders on this computer's disks that something keeps beyond a run (a window, the shelf, a property, a text that isn't saved), each under an identifier
-- that the program makes, so that it's found again after another program renamed, moved or replaced it. docs/kept.md has the rules and why they are so.
--
--   kept_on_disk.new(options) -> Kept; options:
--     status(path), volume(path), list(path): files.on_disk's, which block. read() -> what write(text) was given last, or nil. random(n): n random bytes
--     follow(folder, name, hear) -> stop(): hear() whenever what has that name in the folder at that path may be another thing; nil: nothing is seen while it happens
--     is_in_trash(path): names there are given again and nothing is saved there, so only the token says that it's the same; nil: there's no trash
--     now_ms, wake, unix_time, log
--   Kept:
--     key_for(path) -> the key of what is at this path, which is kept from now on. key_at(path) -> the same, or nil if nothing keeps it
--     path_of(key) -> where it is, as far as is known, or nil: it isn't known here, or something else has its path by now. name_of(key) -> what it was called last, or nil
--     now_at(path) -> where what was kept at this path is by now, for who has only a path from before: the path itself if something is kept there, the new path of what
--       was moved from there if nothing is there any more, else nil
--     is_missing(key): it's known and nothing is known to be at its path
--     look(key): looks whether it's still there, and for it where it was if not; what is found is told before this returns
--     moved(from, to): this program gave what was at `from`, with all that is in it, the path `to`, which was free: what was kept there before has lost its path. Who follows isn't told of these, only of what lost its path by it
--     met(path, device, number, born): a listing shows this item there (files.on_disk's Status). Costs one lookup, and only while something is missing
--     follow(hear) -> stop(). hear(moves): each a Move: key; from: where it was, to: where it is now; to nil: something else has its path now, so it has none
--     hold(keys): these are kept by something that lasts. sweep(): all others are forgotten if nothing has asked for them for KEEP_DAYS; to be called once all who hold have said so
--     count() -> how many are kept, and in how many folders they're followed. settle(): writes what isn't written yet
--   kept_on_disk.PREFIX: what every key begins with, and no address does
--
-- An identifier is who made it and an item of that maker: the maker's identifier (16 random bytes, of one line of writing and not of the hardware) is in the file once, and each
-- record has a short reference to it (REF digits of it) and 8 random bytes that no other record of this maker has. So two tables whose makers never met have no two equal ones, a
-- record says nothing about the others or about how many there were, and the file's order means nothing. docs/kept.md says why the item isn't a count.
local following = require("everything.following")
local json = require("web.json")
local on_disk = require("files.on_disk")
local paths = require("path")
local sorted_texts = require("finding.sorted_texts")
local values = require("web.values")

local M = {}

--: local Json = json.Json
-- state: "there": at its path when it was last looked at. "gone": seen missing for longer than GONE_MS, so what has that path later is only the same with the same token.
--   "lost": something else has its path, so it has none, and `path` is where it was last
-- token: what tells it apart on its file system: volume, inode number, time of birth; "": never seen. used: the last day somebody asked for it, in days since 1970
-- was: the paths that it had before, the last one first, MOST_WAS at most: who still has one of them is led to where it is now
--: Record = { id = String, path = String, token = String, state = String, used = Number, was = List(String) }
--: Move = { key = String, from = String, to = Optional(String) }
--: Options = {
--:   status = Function({ String }, { Optional(on_disk.Status), Optional(String) }),
--:   volume = Optional(Function({ String }, { Optional(String) })),
--:   list = Function({ String }, { Optional(List(paths.Entry)), Optional(String) }),
--:   read = Function({}, { Optional(String) }),
--:   write = Function({ String }, {}),
--:   random = Function({ Number }, { String }),
--:   follow = Optional(Function({ String, String, following.Hear }, { Function({}, {}) })),
--:   is_in_trash = Optional(Function({ String }, { Boolean })),
--:   now_ms = Function({}, { Number }),
--:   wake = Function({ Function({}, {}), Optional(Number) }, {}),
--:   unix_time = Function({}, { Number }),
--:   log = Function({ String }, {}),
--: }
--: Kept = {
--:   key_for = Function({ String }, { String }),
--:   key_at = Function({ String }, { Optional(String) }),
--:   path_of = Function({ String }, { Optional(String) }),
--:   now_at = Function({ String }, { Optional(String) }),
--:   name_of = Function({ String }, { Optional(String) }),
--:   is_missing = Function({ String }, { Boolean }),
--:   look = Function({ String }, {}),
--:   moved = Function({ String, String }, {}),
--:   met = Function({ String, Number, Number, String }, {}),
--:   follow = Function({ Function({ List(Move) }, {}) }, { Function({}, {}) }),
--:   hold = Function({ List(String) }, {}),
--:   sweep = Function({}, {}),
--:   count = Function({}, { Number, Number }),
--:   settle = Function({}, {}),
--: }

M.PREFIX = "kept/"
-- A file that is replaced in several steps, by a program or a sync service, is away for less than this; a person who deletes one and makes another takes longer. (ms)
M.GONE_MS = 5000
-- Unused and unheld for so long, a record goes: longer than anything that isn't held lasts (a closed window: 60 days).
local KEEP_DAYS = 400
-- So many folders are followed at most. Measured with 3000 kept files in 3000 folders (docs/kept.md): one watch of the kernel each, of which a user has 8192 by default
-- on old kernels, and about 10 kB here for each folder, 27 kB with what the program takes from the system for it. What is in a folder beyond that is looked at when it's
-- asked for, so whether it was gone meanwhile isn't known there.
local MOST_FOLLOWED = 1024
-- A folder with more entries than this isn't looked through for what left its path: each entry costs one look at the disk, while the program waits.
local MOST_LOOKED = 5000
-- After so many looks through one folder for the same missing name that found nothing, it isn't looked through again for AGAIN_MS: a folder full of kept things was deleted.
local MOST_FAILED, AGAIN_MS = 3, 60000
local WRITE_MS = 300
local REF, MOST_WAS = 6, 4
-- At a start, so many are looked at before others have their turn.
local TURN = 64

function M.new(o)
	--: is(o, Options)
	local by_id, by_path, by_token, sorted = {}, {}, {}, sorted_texts.new()
	--: is(by_id, Map(String, Record)); is(by_path, Map(String, Record)); is(by_token, Map(String, Map(String, Record)))
	-- in_folder: how many of the followed ones each folder has. followed: how many folders that is.
	local volumes, hearers, stops, followed, in_folder = {}, {}, {}, 0, {} --: is(in_folder, Map(String, Number))
	--: is(volumes, Map(Number, String)); is(hearers, Map(Function({ List(Move) }, {}), Boolean)); is(stops, Map(String, Function({}, {})))
	-- since: when each that is "there" was first seen missing, by id. astray: how many are missing in any way, which is when `met` has something to do.
	local since, astray, is_due = {}, 0, false --: is(since, Map(String, Number))
	-- Who makes the identifiers here.
	local maker = ""
	local held, earlier = {}, {} --: is(held, Set(String)); is(earlier, Map(String, Record))
	local fails, hints = {}, {} --: is(fails, Map(String, { count = Number, until_ms = Number })); is(hints, Map(String, String))
	local look = function(_) end --: is(look, Function({ Record }, {}))

	local function write()
		is_due = false
		local items = {} --: is(items, List(Json))
		for _, one in pairs(by_id) do
			local was = {} --: is(was, List(Json))
			for i, path in ipairs(one.was) do was[i] = path end
			items[#items + 1] = { is = "object", fields = { id = one.id, path = one.path, token = one.token, state = one.state, used = one.used, was = { is = "list", items = was } } }
		end
		local all = { is = "object", fields = { version = 1, maker = maker, records = { is = "list", items = items } } } --: is(all, Json)
		o.write(json.write_any(all))
	end
	local function changed()
		if is_due then return end
		is_due = true
		o.wake(function() if is_due then write() end end, o.now_ms() + WRITE_MS)
	end
	local function is_in_trash(path)
		--: is(path, String)
		local ask = o.is_in_trash
		return ask ~= nil and ask(path)
	end
	--: is_function(is_in_trash, { String }, { Boolean })
	local function today() return math.floor(o.unix_time() / 86400) end
	--: is_function(today, {}, { Number })

	local function token_of(path, status)
		--: is(path, String); is(status, on_disk.Status)
		local volume = volumes[status.device]
		if not volume then
			local ask = o.volume
			volume = ask and ask(path) or ("device %.0f"):format(status.device)
			volumes[status.device] = volume
		end
		return ("%s %.0f %s"):format(volume, status.number, status.born)
	end
	--: is_function(token_of, { String, on_disk.Status }, { String })
	-- nil: nothing is there.
	local function token_at(path)
		--: is(path, String)
		local status = o.status(path)
		return status and token_of(path, status) or nil
	end
	--: is_function(token_at, { String }, { Optional(String) })
	-- Without a time of birth, another file that got the inode number later has the same token.
	local function is_sure(token)
		--: is(token, String)
		return token ~= "" and token:sub(-1) ~= " "
	end
	--: is_function(is_sure, { String }, { Boolean })

	local function tell(moves)
		--: is(moves, List(Move))
		local all = {} --: is(all, List(Function({ List(Move) }, {})))
		for hear in pairs(hearers) do all[#all + 1] = hear end
		for _, hear in ipairs(all) do hear(moves) end
	end
	--: is_function(tell, { List(Move) }, {})

	local function watch(one)
		--: is(one, Record)
		local follow = o.follow
		local folder, name = one.path:match("^(.*)/([^/]+)$")
		if not follow or not folder or not name or stops[one.id] then return end
		local kept_there = in_folder[folder] or 0
		if kept_there == 0 then
			if followed >= MOST_FOLLOWED then return end
			followed = followed + 1
		end
		in_folder[folder] = kept_there + 1
		local hear = function() look(one) end --: is(hear, following.Hear)
		local stop = follow(folder == "" and "/" or folder, name, hear)
		stops[one.id] = function()
			local left = (in_folder[folder] or 1) - 1
			in_folder[folder] = left > 0 and left or nil
			if left == 0 then followed = followed - 1 end
			stop()
		end
	end
	--: is_function(watch, { Record }, {})
	local function unwatch(one)
		--: is(one, Record)
		local stop = stops[one.id]
		if not stop then return end
		stops[one.id] = nil
		stop()
	end
	--: is_function(unwatch, { Record }, {})
	local function set_token(one, token)
		--: is(one, Record); is(token, String)
		local before = by_token[one.token]
		if before then
			before[one.id] = nil
			if next(before) == nil then by_token[one.token] = nil end
		end
		one.token = token
		if token == "" then return end
		local same = by_token[token] or {}
		by_token[token], same[one.id] = same, one
	end
	--: is_function(set_token, { Record, String }, {})
	local function set_state(one, state)
		--: is(one, Record); is(state, String)
		if (one.state == "there") ~= (state == "there") then astray = astray + (state == "there" and -1 or 1) end
		one.state = state
	end
	--: is_function(set_state, { Record, String }, {})
	-- Takes it from its path, which then leads to nothing that is kept.
	local function leave(one)
		--: is(one, Record)
		if by_path[one.path] ~= one then return end
		by_path[one.path] = nil
		sorted.take(one.path)
		unwatch(one)
	end
	--: is_function(leave, { Record }, {})
	-- Something else has its path: from now on only its token says where it is.
	local function lose(one, moves)
		--: is(one, Record); is(moves, List(Move))
		leave(one)
		set_state(one, "lost")
		since[one.id] = nil
		moves[#moves + 1] = { key = M.PREFIX .. one.id, from = one.path, to = nil }
	end
	--: is_function(lose, { Record, List(Move) }, {})
	-- What was kept at `to` isn't there any more, as this one is.
	local function put(one, to, moves)
		--: is(one, Record); is(to, String); is(moves, List(Move))
		local there = by_path[to]
		if there and there ~= one then lose(there, moves) end
		leave(one)
		if one.path ~= to then
			for i = #one.was, 1, -1 do if one.was[i] == to or one.was[i] == one.path or i >= MOST_WAS then table.remove(one.was, i) end end
			table.insert(one.was, 1, one.path)
			earlier[one.path], earlier[to] = one, nil
		end
		one.path, by_path[to] = to, one
		sorted.put(to)
		set_state(one, "there")
		since[one.id] = nil
		watch(one)
	end
	--: is_function(put, { Record, String, List(Move) }, {})
	local function learn(one, to)
		--: is(one, Record); is(to, String)
		local moves, from = {}, one.path --: is(moves, List(Move))
		local below = sorted.from(from, from .. "/")
		put(one, to, moves)
		set_token(one, token_at(to) or one.token)
		moves[#moves + 1] = { key = M.PREFIX .. one.id, from = from, to = to }
		-- What is kept in a folder that is elsewhere went with it, as far as is known; each is looked at when it's asked for.
		for _, path in ipairs(below) do
			local inside = path ~= from and by_path[path]
			if inside then
				local now = to .. path:sub(#from + 1)
				put(inside, now, moves)
				moves[#moves + 1] = { key = M.PREFIX .. inside.id, from = path, to = now }
			end
		end
		changed()
		tell(moves)
	end
	--: is_function(learn, { Record, String }, {})

	-- Where the thing with its token is, looking only where it was: at the deepest folder of its path that is still there, each entry is tried in place of the name that is
	-- missing there, with the rest of the path as it was. That finds it after it was renamed, or a folder above it was.
	local function search(one)
		--: is(one, Record)
		local names = {} --: is(names, List(String))
		for name in one.path:gmatch("[^/]+") do names[#names + 1] = name end
		local depth = #names - 1
		local function above(count)
			--: is(count, Number)
			return "/" .. table.concat(names, "/", 1, count)
		end
		--: is_function(above, { Number }, { String })
		while depth > 0 do
			local status = o.status(above(depth))
			if status and status.kind == "dir" then break end
			depth = depth - 1
		end
		local folder, missing, rest = above(depth), names[depth + 1] or "", table.concat(names, "/", depth + 2)
		local function candidate(name)
			--: is(name, String)
			return (folder == "/" and "" or folder) .. "/" .. name .. (rest ~= "" and "/" .. rest or "")
		end
		--: is_function(candidate, { String }, { String })
		local spot = candidate(missing)
		local hint, failed, now = hints[spot], fails[spot], o.now_ms()
		if hint and token_at(candidate(hint)) == one.token then return candidate(hint) end
		if failed and failed.count >= MOST_FAILED and now < failed.until_ms then return nil end
		local entries = o.list(folder)
		if not entries or #entries > MOST_LOOKED then return nil end
		for _, entry in ipairs(entries) do
			if entry.name ~= missing and (rest == "" or entry.kind == "dir") and token_at(candidate(entry.name)) == one.token then
				hints[spot], fails[spot] = entry.name, nil
				return candidate(entry.name)
			end
		end
		local count = failed and now < failed.until_ms and failed.count + 1 or 1
		fails[spot] = { count = count, until_ms = now + AGAIN_MS }
		return nil
	end
	--: is_function(search, { Record }, { Optional(String) })

	look = function(one)
		if one.state == "lost" or by_id[one.id] ~= one then return end
		local token = token_at(one.path)
		if token then
			since[one.id] = nil
			if token == one.token then
				if one.state ~= "there" then
					set_state(one, "there")
					changed()
				end
			elseif one.token ~= "" and (one.state == "gone" or is_in_trash(one.path)) then
				local moves = {} --: is(moves, List(Move))
				lose(one, moves)
				changed()
				tell(moves)
			else
				-- Its path says that it's the same: a program that saves by writing a new file and giving it the old name makes another token each time.
				set_token(one, token)
				set_state(one, "there")
				changed()
			end
			return
		end
		local found = one.token ~= "" and search(one)
		if found then return learn(one, found) end
		if one.state ~= "there" then return end
		local first, now = since[one.id], o.now_ms()
		if first and now - first >= M.GONE_MS then
			since[one.id] = nil
			set_state(one, "gone")
			return changed()
		end
		if first then return end
		since[one.id], astray = now, astray + 1
		o.wake(function()
			astray = astray - 1
			if since[one.id] == now then look(one) end
		end, now + M.GONE_MS)
	end

	local function add(id, path, token, state, used, was)
		--: is(id, String); is(path, String); is(token, String); is(state, String); is(used, Number); is(was, List(String))
		local one = { id = id, path = path, token = "", state = "there", used = used, was = was } --: is(one, Record)
		for _, before in ipairs(was) do earlier[before] = one end
		by_id[id] = one
		set_token(one, token)
		set_state(one, state)
		if state ~= "lost" and not by_path[path] then
			by_path[path] = one
			sorted.put(path)
		elseif state ~= "lost" then set_state(one, "lost") end
		return one
	end
	--: is_function(add, { String, String, String, String, Number, List(String) }, { Record })

	local text = o.read()
	local read = text and json.read_any(text)
	if text and not attempt(function()
		maker = values.text(values.fields(read).maker)
		for _, item in ipairs(values.items(values.fields(read).records)) do
			local f = values.fields(item)
			local id, state = values.text(f.id), values.text(f.state)
			local was = {} --: is(was, List(String))
			for i, path in ipairs(f.was ~= nil and values.items(f.was) or {}) do was[i] = values.text(path) end
			if not by_id[id] and (state == "there" or state == "gone" or state == "lost") then add(id, values.text(f.path), values.text(f.token), state, values.number(f.used), was) end
		end
		return true
	end) then o.log("What is kept of files can't be read; they're known by their paths from here on.") end
	local function hex(bytes)
		--: is(bytes, String)
		return (bytes:gsub(".", function(c) return ("%02x"):format(c:byte() or 0) end))
	end
	--: is_function(hex, { String }, { String })
	-- A table that can't be read gets another maker, so that no key from before means another thing now.
	if #maker < REF then
		by_id, by_path, by_token, sorted, astray, earlier = {}, {}, {}, sorted_texts.new(), 0, {}
		maker = hex(o.random(16))
	end
	-- Each is looked at once, a few at a time, which also finds what was moved while the program didn't run.
	do
		local waiting = {} --: is(waiting, List(Record))
		for _, one in pairs(by_id) do waiting[#waiting + 1] = one end
		local at = 0
		local function go_on()
			for _ = 1, TURN do
				at = at + 1
				local one = waiting[at]
				if not one then return end
				if by_id[one.id] == one and one.state ~= "lost" then
					watch(one)
					look(one)
				end
			end
			o.wake(go_on, o.now_ms())
		end
		--: is_function(go_on, {}, {})
		if #waiting > 0 then o.wake(go_on, o.now_ms()) end
	end

	local function of(key)
		--: is(key, String)
		if key:sub(1, #M.PREFIX) ~= M.PREFIX then return nil end
		local one = by_id[key:sub(#M.PREFIX + 1)]
		if one and one.used ~= today() then
			one.used = today()
			changed()
		end
		return one
	end
	--: is_function(of, { String }, { Optional(Record) })
	-- The one with this token that isn't where it was: it's here now.
	local function strayed(token, path)
		--: is(token, String); is(path, String)
		for _, one in pairs(by_token[token] or {}) do
			if one.path ~= path or one.state == "lost" then
				if one.state == "lost" or token_at(one.path) ~= token then return one end
			end
		end
		return nil
	end
	--: is_function(strayed, { String, String }, { Optional(Record) })

	-- What is kept at this path. In the trash another item can have the name by now, also without anything having been heard of it.
	local function known_at(path)
		--: is(path, String)
		local known = by_path[path]
		if known and is_in_trash(path) then
			look(known)
			known = by_path[path]
		end
		return known
	end
	--: is_function(known_at, { String }, { Optional(Record) })

	local own = { key_for = function(path)
		local known = known_at(path)
		if known then return M.PREFIX .. known.id end
		local token = token_at(path) or ""
		local moved = is_sure(token) and strayed(token, path) or nil
		if moved then
			learn(moved, path)
			return M.PREFIX .. moved.id
		end
		local id = nil --: is(id, Optional(String))
		while not id or by_id[id] do id = maker:sub(1, REF) .. "." .. hex(o.random(8)) end
		local one = add(id, path, token, "there", today(), {})
		watch(one)
		changed()
		return M.PREFIX .. id
	end, key_at = function(path)
		local known = known_at(path)
		return known and M.PREFIX .. known.id or nil
	end, path_of = function(key)
		local one = of(key)
		return one and one.state ~= "lost" and one.path or nil
	end, now_at = function(path)
		if by_path[path] then return path end
		local one = earlier[path]
		if one and by_id[one.id] == one and one.state ~= "lost" and not o.status(path) then return one.path end
		return nil
	end, name_of = function(key)
		local one = of(key)
		return one and one.path:match("([^/]+)/*$") or nil
	end, is_missing = function(key)
		local one = of(key)
		return one ~= nil and (one.state ~= "there" or since[one.id] ~= nil)
	end, look = function(key)
		local one = of(key)
		if one then look(one) end
	end, moved = function(from, to)
		local moves = {} --: is(moves, List(Move))
		-- Nothing was at `to` a moment ago, so what is still recorded there is gone, unless it's the moved thing itself, which was already found there.
		for _, path in ipairs(sorted.from(to, to .. "/")) do
			local one = by_path[path]
			if one and one.token ~= "" and token_at(path) ~= one.token then lose(one, moves) end
		end
		for _, path in ipairs(sorted.from(from, from .. "/")) do
			local one = by_path[path]
			if one then put(one, to .. path:sub(#from + 1), moves) end
		end
		if #moves > 0 then tell(moves) end
		changed()
	end, met = function(path, device, number, born)
		if astray == 0 or born == "" then return end
		local volume = volumes[device]
		if not volume then
			local status = o.status(path)
			if not status or status.device ~= device then return end
			token_of(path, status)
			volume = volumes[device] or ""
		end
		local token = ("%s %.0f %s"):format(volume, number, born)
		if not by_token[token] then return end
		-- Later, as whoever is listing isn't ready for what follows from it.
		o.wake(function()
			local one = strayed(token, path)
			if one then learn(one, path) end
		end, o.now_ms())
	end, follow = function(hear)
		hearers[hear] = true
		return function() hearers[hear] = nil end
	end, hold = function(keys) for _, key in ipairs(keys) do held[key] = true end end, sweep = function()
		local day, old = today(), {} --: is(old, List(Record))
		for _, one in pairs(by_id) do if not held[M.PREFIX .. one.id] and day - one.used > KEEP_DAYS then old[#old + 1] = one end end
		for _, one in ipairs(old) do
			leave(one)
			set_token(one, "")
			set_state(one, "there")
			for _, before in ipairs(one.was) do if earlier[before] == one then earlier[before] = nil end end
			by_id[one.id], since[one.id] = nil, nil
		end
		if #old > 0 then changed() end
	end, count = function()
		local count = 0
		for _ in pairs(by_id) do count = count + 1 end
		return count, followed
	end, settle = function() if is_due then write() end end } --: is(own, Kept)
	return own
end
--: is_function(M.new, { Options }, { Kept })

return M

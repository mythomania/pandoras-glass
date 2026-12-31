-- Songs that are there once for all pages, with one function of each kind in things.lua, for tests of the line.
--
-- new(now_ms) -> { songs, titles, done, count, turn, own }. songs: what is handed out. titles: { [id] = Song }. done: all that was ever done.
--   count() -> how many moves. turn() answers what was asked and takes 3 s, and has "slow" there after 20 s. own(id, title): somebody else renames one, or
--   deletes it without a title. "boom…" as a title raises an error, and "late" is never told its end.
local changes = require("object_store.change_tracking")

return function(now_ms)
	local later, moved, is_slow = {}, 0, true
	local done = {}
	local songs = { a = { id = "a", title = "A" }, b = { id = "b", title = "B", seconds = 12 }, c = { id = "c", title = "C" } }
	local noted = changes.create_change_log()

	local function ids()
		local list = {}
		for id in pairs(songs) do list[#list + 1] = id end
		table.sort(list)
		return list
	end

	local its = { titles = {} }
	function its.get(id)
		noted:record_read(id)
		if id == "bad" then error("/home/secret can't be read") end
		if id == "slow" and is_slow then return { discriminator = "waiting" } end
		return songs[id] and { discriminator = "here", song = songs[id] } or { discriminator = "gone" }
	end
	function its.ids()
		noted:record_read("*")
		return { discriminator = "here", ids = ids() }
	end
	function its.find(set, from)
		noted:record_read("*")
		local by, first = {}, nil
		for i, id in ipairs(ids()) do
			if set[id] then by[i + (from or 0)], first = songs[id], first or id end
		end
		return { discriminator = "found", by = by, first = first, who = from and "me" or "you" }
	end
	function its.rename(id, to, ended)
		if to == "" then return ended({ discriminator = "refused", why = "A title can't be empty." }) end
		-- One that forgets to say how it ended
		if to == "late" then return end
		if not songs[id] then return ended({ discriminator = "refused", why = "It's gone." }) end
		done[#done + 1] = to
		if to:find("^boom") then error("/home/secret is full") end
		songs[id] = { id = id, title = to, seconds = songs[id].seconds }
		noted:record_change(id)
		ended({ discriminator = "done" })
	end
	function its.move(map, place)
		local keys, parts = {}, {}
		for key in pairs(map) do keys[#keys + 1] = key end
		table.sort(keys)
		for i, key in ipairs(keys) do parts[i] = key .. "=" .. map[key] end
		local where = type(place) ~= "table" and tostring(place) or place.discriminator == "tree" and "tree " .. #place.tree.inside or "song " .. place.song.title
		moved, done[#done + 1] = moved + 1, "move " .. table.concat(parts, ",") .. " " .. where
		noted:record_change("moved")
	end
	function its.all(now, go_on)
		local function answer()
			local set = {}
			for id in pairs(songs) do set[id] = true end
			go_on(set)
		end
		if now then answer() else later[#later + 1] = { at = now_ms() + 3000, act = answer } end
	end
	function its.titles.count()
		noted:record_read("moved")
		return moved == 0 and { discriminator = "waiting" } or moved
	end

	return { songs = its, titles = songs, done = done, count = function() return moved end, turn = function()
		if is_slow and now_ms() >= 20000 then
			is_slow = false
			noted:record_change("slow")
		end
		for i = #later, 1, -1 do
			if later[i].at <= now_ms() then table.remove(later, i).act() end
		end
	end, own = function(id, title)
		songs[id] = title and { id = id, title = title } or nil
		noted:record_change(id)
	end }
end

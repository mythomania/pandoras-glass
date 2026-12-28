-- The shelf as a folder that is only read: what the person put there (clipboard.history), each under a name. A file or folder is what is at its path now. docs/shelf.md
--
--   shelf_folder.new({ history, folder_at, path_of, find, tools }) -> ShelfFolder
--     folder_at(path): the folder of the disk there. path_of(address) -> the path, or nil. now(path) -> where what was at this path is by now (everything.kept_on_disk's
--       now_at), or nil if nothing is known of it; without it, everything is where its entry says. tools: results.Tools
--     find(address, told): everything.things_at's: what is at an address that has no path
--   ShelfFolder:
--     folder: a folders.Folder. What isn't at its path anymore is a link that leads nowhere. What is kept by an address without a path, such as a row of a list or a
--       web address, is a link to that address: looked for each time the shelf is listed, not followed
--     items() -> what is on it, newest first, as far as known; item(name) -> the one with this name, or nil
--     read(told): told(items), when they're read again. follow(hear) -> stop: hear() once they have been read after a change
--   Item: path: of a file or folder, where it is now. written: the path that its entry has, which is the one that it had when it was put there. at: the address of anything else that is kept by its address. Neither: the copy itself is what is there.
--     name: stays the same while the program runs
local files = require("files.file")
local folders = require("folders.folder")
local handed = require("everything.handed")
local histories = require("clipboard.history")
local history_folder = require("clipboard.history_folder")
local results = require("results")
local shelves = require("clipboard.shelf")
local things_at = require("everything.things_at")
local thing = require("everything.thing")

local M = {}

--: Item = { copy = shelves.Copy, name = String, path = Optional(String), at = Optional(String), written = Optional(String) }
--: Options = { history = histories.History, folder_at = Function({ String }, { folders.Folder }), path_of = Function({ String }, { Optional(String) }), now = Optional(Function({ String }, { Optional(String) })), find = Function({ String, Function({ things_at.Found }, {}) }, {}), tools = results.Tools }
--: ShelfFolder = { folder = folders.Folder, items = Function({}, { List(Item) }), item = Function({ String }, { Optional(Item) }), read = Function({ Function({ List(Item) }, {}) }, {}), follow = Function({ Function({}, {}) }, { Function({}, {}) }) }

function M.new(o)
	--: is(o, Options)
	local tools = o.tools
	local items, by_name, names, hearing, count = {}, {}, {}, {}, 0
	--: is(items, List(Item)); is(by_name, Map(String, Item)); is(names, Map(String, String)); is(hearing, Map(Number, Function({}, {}))); is(count, Number)

	local function path_of(copy)
		--: is(copy, shelves.Copy)
		local first = copy.formats[1]
		if not first or first.type ~= handed.OWN then return nil, nil end
		local _, addresses = handed.read((first.read(0, first.size)) or "")
		local at = #addresses == 1 and addresses[1] or nil
		local written, now = at and o.path_of(at), o.now
		return written and now and now(written) or written, not written and at and thing.place(at) or nil, written
	end
	--: is_function(path_of, { shelves.Copy }, { Optional(String), Optional(String), Optional(String) })
	local function name_for(copy, path, is_taken)
		--: is(copy, shelves.Copy); is(path, Optional(String)); is(is_taken, Set(String))
		local before = names[copy.id]
		if before then return before end
		local wanted, number = path and path:match("([^/]+)/*$") or copy.name, 1
		while is_taken[shelves.numbered(wanted, number)] do number = number + 1 end
		return shelves.numbered(wanted, number)
	end
	--: is_function(name_for, { shelves.Copy, Optional(String), Set(String) }, { String })
	local function read(told)
		--: is(told, Function({ List(Item) }, {}))
		o.history.on_shelf(function(all)
			local is_taken, now, new, new_names = {}, {}, {}, {}
			--: is(is_taken, Set(String)); is(now, List(Item)); is(new, Map(String, Item)); is(new_names, Map(String, String))
			for _, one in ipairs(all) do
				local before = names[one.id]
				if before then is_taken[before] = true end
			end
			for i, one in ipairs(all) do
				local path, at, written = path_of(one)
				local name = name_for(one, path, is_taken)
				is_taken[name], new_names[one.id] = true, name
				now[i] = { copy = one, name = name, path = path, at = at, written = written }
				new[name] = now[i]
			end
			items, by_name, names = now, new, new_names
			told(now)
		end)
	end

	local function link_to(item, path)
		--: is(item, Item); is(path, String)
		return { is = "link", told_by = item.copy.id, name = item.name, leads_to = path }
	end
	--: is_function(link_to, { Item, String }, { folders.Link })
	local function find(item, told)
		--: is(item, Item); is(told, Function({ folders.Entry }, {}))
		local path, at = item.path, item.at
		local function is_same_place(other)
			--: is(other, folders.PlacedFile)
			return other.name == item.name
		end
		-- Looked for, so that whoever shows the link knows whether it leads somewhere (things_at's is_gone).
		if at then return o.find(at, function() told(link_to(item, at)) end) end
		if not path then
			local copy = item.copy
			return told({ is = "file", told_by = copy.id .. " " .. ("%.0f"):format(copy.copied), name = item.name, file = history_folder.file(copy, tools), is_same_place = is_same_place })
		end
		local place, name = path:match("^(.*)/([^/]+)/*$")
		if not place or not name then return told(link_to(item, path)) end
		o.folder_at(place == "" and "/" or place).find_one(name, function(found)
			local one = found.is == "done" and found.value or nil
			if not one then return told(link_to(item, path)) end
			-- Without the functions that rename or move it: those go by its own address (everything.shelf).
			if one.is == "file" then return told({ is = "file", told_by = one.told_by, name = item.name, file = one.file, is_same_place = is_same_place }) end
			if one.is == "folder" then
				local folder = one
				return told(folders.subfolder(item.name, folder, { changed_at_unix_seconds = folder.changed_at_unix_seconds, told_by = folder.told_by, is_same_as = folder.is_same_as, is_same_place = function(other) return other.name == item.name end }))
			end
			if one.is == "link" then return told({ is = "link", told_by = one.told_by, name = item.name, leads_to = one.leads_to:sub(1, 1) == "/" and one.leads_to or place .. "/" .. one.leads_to }) end
			told({ is = "other", told_by = one.told_by, name = item.name })
		end)
	end
	--: is_function(find, { Item, Function({ folders.Entry }, {}) }, {})

	-- told once, and never before this has returned.
	local function answer(ask, told)
		--: is(ask, Function({ results.Told(T) }, {})); is(told, results.Told(T))
		local is_over = false
		local function once(result)
			--: is(result, results.Result(T))
			if is_over then return end
			is_over = true
			results.later(tools, told, result)
		end
		--: is(once, results.Told(T))
		ask(once)
		return { stop = function() once({ is = "stopped" }) end }
	end
	--: is_function(answer, { Function({ results.Told(T) }, {}), results.Told(T) }, { results.Running })

	local function follow(hear)
		--: is(hear, Function({}, {}))
		count = count + 1
		local mine = count
		hearing[mine] = hear
		return function() hearing[mine] = nil end
	end
	o.history.follow(function()
		read(function()
			local all = {} --: is(all, List(Function({}, {})))
			for _, one in pairs(hearing) do all[#all + 1] = one end
			for _, one in ipairs(all) do one() end
		end)
	end)
	read(function() end)

	local folder = { list = function(told)
		return answer(function(tell)
			read(function(all)
				local out = {} --: is(out, List(folders.Entry))
				local function go_on(i)
					--: is(i, Number)
					local item = all[i]
					if not item then return tell(results.part(out)) end
					find(item, function(entry)
						out[i] = entry
						go_on(i + 1)
					end)
				end
				--: is_function(go_on, { Number }, {})
				go_on(1)
			end)
		end, told)
	end, find_one = function(name, told)
		return answer(function(tell)
			local function look()
				local item = by_name[name]
				if not item then return tell(results.done(nil)) end
				find(item, function(entry) tell(results.done(entry)) end)
			end
			if by_name[name] then look() else read(look) end
		end, told)
	end, follow_changes = function(follower)
		local is_over = false
		-- The folders that the files are in, by path.
		local running = {} --: is(running, Map(String, results.Running))
		local function watch()
			local wanted = {} --: is(wanted, Set(String))
			for _, item in ipairs(items) do
				local place = item.path and item.path:match("^(.*)/[^/]+/*$")
				if place then wanted[place] = true end
			end
			for place, one in pairs(running) do
				if not wanted[place] then
					running[place] = nil
					one.stop()
				end
			end
			for place in pairs(wanted) do
				if running[place] then continue end
				local ask = o.folder_at(place == "" and "/" or place).follow_changes
				running[place] = ask and ask({ started = function() end, interrupted = function() end, heard = function(name)
					for _, item in ipairs(items) do if not is_over and item.path == place .. "/" .. name then follower.heard(item.name) end end
				end }) or nil
			end
		end
		local stop = follow(function()
			if is_over then return end
			watch()
			follower.interrupted("what is on the shelf has changed")
			follower.started({ can_have_missed_some = true })
		end)
		read(function()
			if is_over then return end
			watch()
			tools.wake(function() if not is_over then follower.started({ can_have_missed_some = false }) end end, tools.now_ms())
		end)
		return { stop = function()
			is_over = true
			stop()
			for _, one in pairs(running) do one.stop() end
		end }
	end } --: is(folder, folders.Folder)
	return { folder = folder, items = function() return items end, item = function(name) return by_name[name] end, read = read, follow = follow }
end
--: is_function(M.new, { Options }, { ShelfFolder })

return M

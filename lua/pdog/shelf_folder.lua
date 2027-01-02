-- The shelf as a folder that is only read: what the person put there (clipboard.history), each under a name. A file or folder is what is at its path now. docs/shelf.md
--
--   shelf_folder.new({ history, folder_at, path_of, find, tools }) -> ShelfFolder
--     folder_at(path): the folder of the disk there. path_of(address) -> the path, or nil. now(path) -> where what was at this path is by now (pdog.disk_references's
--       now_at), or nil if nothing is known of it; without it, everything is where its entry says. tools: results.Tools
--     find(address, told): pdog.address_resolution's: what is at an address that has no path
--   ShelfFolder:
--     folder: a folders.Folder. What isn't at its path anymore is a link that leads nowhere. What is kept by an address without a path, such as a row of a list or a
--       web address, is a link to that address: looked for each time the shelf is listed, not followed
--     items() -> what is on it, newest first, as far as known; item(name) -> the one with this name, or nil
--     read(told): told(items), when they're read again. follow(hear) -> stop: hear() once they have been read after a change
--   Item: path: of a file or folder, where it is now. written: the path that its entry has, which is the one that it had when it was put there. at: the address of anything else that is kept by its address. Neither: the copy itself is what is there.
--     name: stays the same while the program runs
local files = require("files.file")
local folders = require("folders.folder")
local handed = require("pdog.item_transfer")
local histories = require("clipboard.history")
local history_folder = require("clipboard.history_folder")
local results = require("results")
local shelves = require("clipboard.clipboard_history_store")
local things_at = require("pdog.address_resolution")
local thing = require("pdog.resource")

local M = {}

--: Item = { copy = shelves.Copy, name = String, path = Optional(String), at = Optional(String), written = Optional(String) }
--: Options = { history = histories.History, folder_at = Function({ String }, { folders.Folder }), path_of = Function({ String }, { Optional(String) }), now = Optional(Function({ String }, { Optional(String) })), find = Function({ String, Function({ things_at.Found }, {}) }, {}), tools = results.EventLoop }
--: is_data_type(Options)
--: ShelfFolder = { folder = folders.Folder, items = Function({}, { List(Item) }), item = Function({ String }, { Optional(Item) }), read = Function({ Function({ List(Item) }, {}) }, {}), follow = Function({ Function({}, {}) }, { Function({}, {}) }) }

function M.new(o)
	--: is(o, Options)
	--: returns(ShelfFolder)
	local tools = o.tools
	local items, by_name, names, hearing, count = {}, {}, {}, {}, 0
	--: is(items, List(Item)); is(by_name, Map(String, Item)); is(names, Map(String, String)); is(hearing, Map(Number, Function({}, {}))); is(count, Number)

	local function path_of(copy)
		--: is(copy, shelves.Copy)
		--: returns(Optional(String), Optional(String), Optional(String))
		local first = copy.formats[1]
		if not first or first.media_type ~= handed.OWN then return nil, nil end
		local _, addresses = handed.read((first.read(0, first.size)) or "")
		local at = #addresses == 1 and addresses[1] or nil
		local written, now = at and o.path_of(at), o.now
		return written and now and now(written) or written, not written and at and thing.strip_version(at) or nil, written
	end
	local function name_for(copy, path, is_taken)
		--: is(copy, shelves.Copy); is(path, Optional(String)); is(is_taken, Set(String))
		--: returns(String)
		local before = names[copy.id]
		if before then return before end
		local wanted, number = path and path:match("([^/]+)/*$") or copy.name, 1
		while is_taken[shelves.numbered(wanted, number)] do number = number + 1 end
		return shelves.numbered(wanted, number)
	end
	local function read(told)
		--: is(told, Function({ List(Item) }, {}))
		--: returns()
		o.history.list_shelf_copies(function(all)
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
		--: returns(folders.Link)
		return { discriminator = "link", entity_tag = item.copy.id, name = item.name, link_target = path }
	end
	local function find(item, told)
		--: is(item, Item); is(told, Function({ folders.Entry }, {}))
		--: returns()
		local path, at = item.path, item.at
		local function has_same_path(other)
			--: is(other, folders.FileEntry)
			--: returns(Boolean)
			return other.name == item.name
		end
		-- Looked for, so that whoever shows the link knows whether it leads somewhere (things_at's is_gone).
		if at then return o.find(at, function() told(link_to(item, at)) end) end
		if not path then
			local copy = item.copy
			return told({ discriminator = "file", entity_tag = copy.id .. " " .. ("%.0f"):format(copy.copied_at_unix_seconds), name = item.name, file = history_folder.file(copy, tools), has_same_path = has_same_path })
		end
		local place, name = path:match("^(.*)/([^/]+)/*$")
		if not place or not name then return told(link_to(item, path)) end
		o.folder_at(place == "" and "/" or place).find_entry_by_name(name, function(found)
			local one = found.discriminator == "done" and found.value or nil
			if not one then return told(link_to(item, path)) end
			-- Without the functions that rename or move it: those go by its own address (pdog.shelf).
			if one.discriminator == "file" then return told({ discriminator = "file", entity_tag = one.entity_tag, name = item.name, file = one.file, has_same_path = has_same_path }) end
			if one.discriminator == "folder" then
				local folder = one
				return told(folders.subfolder_from_folder(item.name, folder, { changed_at_unix_seconds = folder.changed_at_unix_seconds, entity_tag = folder.entity_tag, is_same_as = folder.is_same_as, has_same_path = function(other) return other.name == item.name end }))
			end
			if one.discriminator == "link" then return told({ discriminator = "link", entity_tag = one.entity_tag, name = item.name, link_target = one.link_target:sub(1, 1) == "/" and one.link_target or place .. "/" .. one.link_target }) end
			told({ discriminator = "other", entity_tag = one.entity_tag, name = item.name })
		end)
	end

	-- told once, and never before this has returned.
	local function answer(ask, told)
		--: is(ask, Function({ results.ResultCallback(T) }, {})); is(told, results.ResultCallback(T))
		--: returns(results.Operation)
		local is_over = false
		local function once(result)
			--: is(result, results.Result(T))
			if is_over then return end
			is_over = true
			results.deliver_later(tools, told, result)
		end
		--: is(once, results.ResultCallback(T))
		ask(once)
		return { cancel = function() once({ discriminator = "stopped" }) end }
	end

	local function follow(hear)
		--: is(hear, Function({}, {}))
		--: returns(Function({}, {}))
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
					--: returns()
					local item = all[i]
					if not item then return tell(results.success_with_list_page(out)) end
					find(item, function(entry)
						out[i] = entry
						go_on(i + 1)
					end)
				end
				go_on(1)
			end)
		end, told)
	end, find_entry_by_name = function(name, told)
		return answer(function(tell)
			local function look()
				local item = by_name[name]
				if not item then return tell(results.success(nil)) end
				find(item, function(entry) tell(results.success(entry)) end)
			end
			if by_name[name] then look() else read(look) end
		end, told)
	end, subscribe_to_changes = function(follower)
		local is_over = false
		-- The folders that the files are in, by path.
		local running = {} --: is(running, Map(String, results.Operation))
		local function watch()
			local wanted = {} --: is(wanted, Set(String))
			for _, item in ipairs(items) do
				local place = item.path and item.path:match("^(.*)/[^/]+/*$")
				if place then wanted[place] = true end
			end
			for place, one in pairs(running) do
				if not wanted[place] then
					running[place] = nil
					one.cancel()
				end
			end
			for place in pairs(wanted) do
				if running[place] then continue end
				local ask = o.folder_at(place == "" and "/" or place).subscribe_to_changes
				running[place] = ask and ask({ on_started = function() end, on_interrupted = function() end, on_event = function(name)
					for _, item in ipairs(items) do if not is_over and item.path == place .. "/" .. name then follower.on_event(item.name) end end
				end }) or nil
			end
		end
		local stop = follow(function()
			if is_over then return end
			watch()
			follower.on_interrupted("what is on the shelf has changed")
			follower.on_started({ can_have_missed_events = true })
		end)
		read(function()
			if is_over then return end
			watch()
			tools.schedule(function() if not is_over then follower.on_started({ can_have_missed_events = false }) end end, tools.now_ms())
		end)
		return { cancel = function()
			is_over = true
			stop()
			for _, one in pairs(running) do one.cancel() end
		end }
	end } --: is(folder, folders.Folder)
	return { folder = folder, items = function() return items end, item = function(name) return by_name[name] end, read = read, follow = follow }
end

return M

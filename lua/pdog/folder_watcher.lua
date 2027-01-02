-- Reports changes in folders, whether they were made by this program, another one, or a sync service.
--
--   following.new({ reach, path_of, at_path, now_ms, wake }) -> follow. path_of: pdog.disk's. at_path(path), optional: the address of the folder that is at the path at any time. The address of an entry in its parent
--     folder means one certain folder, so another one that takes its place wouldn't be followed
--   follow(folder_at, name, hear, began) -> stop(). began(), optional: the folder is followed from now on. hear(): the item with that name was changed, replaced or removed; name nil: any item. It's called shortly after a change, once for all changes until then, and also if changes could have been
--     missed. If the folder doesn't support it, hear is never called
--
-- Each folder is only watched once. Notifying the listeners for a name doesn't depend on the number of other listeners.
local carried = require("web.codec")
local json = require("web.json")
local reaching = require("pdog.resource_client")
local results = require("results")

local M = {}

--: Hear = Function({}, {})
--: Follow = Function({ String, Optional(String), Hear, Optional(Hear) }, { Function({}, {}) })
--: local disk = require("pdog.disk")
--: Options = { resource_client = reaching.ResourceClient, path_from_address = Function({ String }, { Optional(String) }), at_path = Optional(Function({ String }, { String })), now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}) }
--: extends(Options, disk.DiskPathFromAddressNeed)
--: is_data_type(Options)
-- by_name: the listeners; ANY: those for all names. names: the changes that haven't been reported yet. count: the number of listeners.
--: Folder = { by_name = Map(String, Map(Number, Hear)), names = Set(String), is_due = Boolean, is_begun = Boolean, waiting = Map(Number, Hear), count = Number, running = Optional(results.Operation) }

-- Programs often write a file in several steps.
local GATHER_MS = 120
-- Can't be a file name.
local ANY = "/"

function M.new(o)
	--: is(o, Options)
	--: returns(Follow)
	local folders, last = {}, 0
	--: is(folders, Map(String, Folder)); is(last, Number)
	local function add(key)
		--: is(key, String)
		--: returns(Folder)
		local folder = { by_name = {}, names = {}, is_due = false, is_begun = false, waiting = {}, count = 0, running = nil } --: is(folder, Folder)
		folders[key] = folder
		return folder
	end
	local function follow(folder_at, name, hear, began)
		--: is(folder_at, String); is(name, Optional(String)); is(hear, Hear); is(began, Optional(Hear))
		local path, at_path = o.path_from_address(folder_at), o.at_path
		local key, wanted = path or folder_at, name or ANY
		local known = folders[key]
		local folder, is_new = known or add(key), known == nil
		last = last + 1
		local mine, by_number = last, folder.by_name[wanted] or {} --: is(by_number, Map(Number, Hear))
		folder.by_name[wanted], by_number[mine], folder.count = by_number, hear, folder.count + 1
		if began and folder.is_begun then o.schedule(began, o.now_ms()) elseif began then folder.waiting[mine] = began end
		local function tell()
			folder.is_due = false
			local names, all = folder.names, {}
			--: is(all, List(Hear))
			folder.names = {}
			local function add(one)
				--: is(one, String)
				--: returns()
				local hearing = folder.by_name[one]
				if hearing then for _, each in pairs(hearing) do all[#all + 1] = each end end
			end
			if names[ANY] then for one in pairs(folder.by_name) do add(one) end
			else
				for one in pairs(names) do add(one) end
				add(ANY)
			end
			for _, each in ipairs(all) do each() end
		end
		local function changed(one)
			--: is(one, String)
			--: returns()
			folder.names[one] = true
			if folder.is_due then return end
			folder.is_due = true
			o.schedule(tell, o.now_ms() + GATHER_MS)
		end
		if is_new then
			folder.running = o.resource_client.follow(path and at_path and at_path(path) or folder_at, "subscribe_to_changes", function(heard)
				if heard.discriminator == "started" then
					local waiting = folder.waiting
					folder.is_begun, folder.waiting = true, {}
					for _, each in pairs(waiting) do each() end
					if heard.can_have_missed_events then changed(ANY) end
				elseif heard.discriminator == "interrupted" then
					folder.is_begun = false
					changed(ANY)
				else
					local one = json.parse_surrogateescape(heard.value)
					changed(type(one) == "string" and one or ANY)
				end
			end)
		end
		local is_over = false
		return function()
			if is_over then return end
			is_over, by_number[mine], folder.waiting[mine], folder.count = true, nil, nil, folder.count - 1
			if next(by_number) == nil then folder.by_name[wanted] = nil end
			if folder.count > 0 then return end
			local running = folder.running
			if running then running.cancel() end
			folders[key] = nil
		end
	end
	--: is(follow, Follow)
	return follow
end

return M

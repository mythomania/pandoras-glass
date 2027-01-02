-- The pdog.neighbor_navigation of a folder, or of anything else that is listed like one, such as what is in an archive: through its items in the order and with the filter
-- that it was shown with when the thing was opened from it. It lists the folder itself, anew at each step, so it goes on after the folder's window is closed.
--
--   folder_steps.new(o, how) -> a Stepping
--     o: list(folder_at, before, told): as thing_window's Program has it. clock(): as arranging's. follow(folder_at, name, hear) -> what ends it: as pdog.folder_watcher's
--       read(folder_at, listed): what is known from inside its files (arranging's Read); nil: nothing, so an order or filter by that has those files last, or not at all
--     how: at: the folder. sort, filter: as pdog.list_sorting has them
--   folder_steps.read(o, saved) -> the Stepping that out() of one wrote, or nil if it isn't one
--   folder_steps.places(o) -> what a program hands along with what is opened without a folder's window: o as above, and at_of(path): the address of a folder on the disk.
--     seen(id, path): what the settings say of that folder, as pdog.appearance's
--     in_folder(at, sort, filter): new. read(saved): read. named(path): through the folder that a file's path names, sorted and filtered as the settings have that folder
local arranged = require("pdog.sorted_filtered_list")
local arranging = require("pdog.list_sorting")
local following = require("pdog.folder_watcher")
local json = require("web.json")
local listed = require("pdog.folder_snapshot")
local seens = require("pdog.theme")
local stepping = require("pdog.neighbor_navigation")

local M = {}

--: local Json = json.Json
--: How = { at = String, sort = Map(String, String), filter = Map(String, String) }
--: Options = {
--:   list = Function({ String, Optional(listed.Listed), Function({ Optional(listed.Listed), String }, {}) }, {}),
--:   clock = Function({}, { arranging.Clock }),
--:   follow = following.Follow,
--:   read = Optional(Function({ String, listed.Listed }, { Optional(arranging.Read) })),
--: }
--: is_data_type(Options)
--: PlaceOptions = {
--:   list = Function({ String, Optional(listed.Listed), Function({ Optional(listed.Listed), String }, {}) }, {}),
--:   clock = Function({}, { arranging.Clock }),
--:   follow = following.Follow,
--:   read = Optional(Function({ String, listed.Listed }, { Optional(arranging.Read) })),
--:   at_of = Function({ String }, { String }),
--:   seen = Function({ String, String }, { seens.Theme }),
--: }
--: is_data_type(PlaceOptions)
--: extends(PlaceOptions, Options)
--: Places = {
--:   in_folder = Function({ String, Map(String, String), Map(String, String) }, { stepping.Stepping }),
--:   read = stepping.Make,
--:   named = Function({ String }, { stepping.Stepping }),
--: }

local KIND = "folder"

local function written(map)
	--: is(map, Map(String, String))
	--: returns(Json)
	local fields = {} --: is(fields, Map(String, Json))
	for key, one in pairs(map) do fields[key] = one end
	return { discriminator = "object", fields = fields }
end

local function read(saved)
	--: is(saved, Optional(Json))
	--: returns(Map(String, String))
	local out = {} --: is(out, Map(String, String))
	local fields = type(saved) == "table" and saved.discriminator == "object" and saved.fields or {}
	for key, one in pairs(fields) do if type(one) == "string" then out[key] = one end end
	return out
end

function M.new(o, how)
	--: is(o, Options); is(how, How)
	--: returns(stepping.Stepping)
	-- all: what was listed last; nil: nothing yet, or the folder can't be listed.
	local all, order, is_shown = nil, arranged.new(), false --: is(all, Optional(listed.Listed))
	local supply = arranging.supply(listed.snapshot_from_items({}), nil)
	local hearers, stop_following = {}, nil --: is(hearers, List(Function({}, {}))); is(stop_following, Optional(Function({}, {})))
	local function look(done)
		--: is(done, Function({}, {}))
		--: returns()
		o.list(how.at, all, function(now)
			all = now
			local there = now or listed.snapshot_from_items({})
			supply = arranging.supply(there, o.read and o.read(how.at, there) or nil)
			if is_shown then order.came(supply) else order.show(supply, arranging.filing(arranging.FOLDER, function() return supply end, how.sort, how.filter, o.clock())) end
			is_shown = true
			done()
			for _, hear in ipairs(hearers) do hear() end
		end)
	end
	local function known_at(index)
		--: is(index, Number)
		--: returns(Optional(stepping.Known))
		local key = order.key_at(index)
		local one = key and all and all.thing(key)
		return one and { at = one.address, name = one.name } or nil
	end
	local own = { step = function(from, by, told)
		look(function()
			local index, is_there = order.index_of(from.name)
			-- Of one that is gone, the index is that of the one after it.
			told(known_at(is_there and index + by or by > 0 and index or index - 1))
		end)
	end, position = function(from)
		if not is_shown then return nil end
		local index, is_there = order.index_of(from.name)
		return is_there and index or nil
	end, count = function()
		if not is_shown then return nil, false end
		return order.count(), false
	end, go = function(position, told) look(function() told(known_at(position)) end) end, glance = function(position) return is_shown and order.key_at(position) or nil end, follow = function(changed)
		hearers[#hearers + 1] = changed
		if not stop_following then
			stop_following = o.follow(how.at, nil, function() look(function() end) end)
			look(function() end)
		end
		return function()
			for i, one in ipairs(hearers) do if one == changed then table.remove(hearers, i) break end end
			local stop = stop_following
			if #hearers == 0 and stop then
				stop_following = nil
				stop()
			end
		end
	end, out = function() return { discriminator = "object", fields = { kind = KIND, at = how.at, sort = written(how.sort), filter = written(how.filter) } } end } --: is(own, stepping.Stepping)
	return own
end

function M.read(o, saved)
	--: is(o, Options); is(saved, Json)
	--: returns(Optional(stepping.Stepping))
	if type(saved) ~= "table" or saved.discriminator ~= "object" then return nil end
	local fields = saved.fields
	local at = fields.at
	if fields.kind ~= KIND or type(at) ~= "string" then return nil end
	return M.new(o, { at = at, sort = read(fields.sort), filter = read(fields.filter) })
end

function M.create_neighbor_navigation_factory(o)
	--: is(o, PlaceOptions)
	--: returns(Places)
	local kind = arranging.FOLDER
	local own = { in_folder = function(at, sort, filter) return M.new(o, { at = at, sort = sort, filter = filter }) end, read = function(saved) return M.read(o, saved) end, named = function(path)
		local folder = path:match("^(.+)/[^/]+/*$") or "/"
		local said = o.seen(kind.id, folder).lists[kind.id]
		return M.new(o, { at = o.at_of(folder), sort = said and said.sort or kind.sort, filter = said and said.filter or {} })
	end } --: is(own, Places)
	return own
end

return M

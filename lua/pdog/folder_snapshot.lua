-- What is in a folder at one time, with little kept about each, so that a window can show very many.
--
--   Listed, by number, in no order:
--     names. index: the number of a name. is_folder(i), size(i) in bytes, changed_at(i) in Unix seconds; nil: unknown
--     status(i): for folders.disk_folder's move_all; nil: this folder isn't on a disk of this computer
--     mark(i): another text once anything about it is different
--     thing(name) -> the Thing, or nil. It's made when it's asked for, and only a limited number is kept, so ask again rather than keep many
-- Without what is hidden, unless with_hidden is true.
--   listed.of(things, with_hidden) -> a Listed that has all of them already, for any folder
--   listed.new({ names, is_folder, sizes, times, hidden, marks }, make, before, with_hidden) -> a Listed. make(i) -> the Thing. before: the Listed from before, whose things are used if they haven't changed
--   listed.list(reach, types, folder_at, told, with_hidden): told(a Listed), or told(nil, why). It's thing.list; pdog.local_folder_snapshot has one that takes less
local described = require("web.type_descriptions")
local reaching = require("pdog.resource_client")
local thing = require("pdog.resource")

local M = {}

--: local Thing = thing.Resource
-- How many things are in a folder, and the first names.
--: Glance = { count = Number, names = List(String) }
--: Known = { names = List(String), is_folder_by_index = Map(Number, Boolean), size_bytes_by_index = Map(Number, Number), changed_at_unix_seconds_by_index = Map(Number, Number), is_hidden_by_index = Map(Number, Boolean), version_tags = List(String) }
--: Listed = { status = Optional(Function({ Number }, { String })), names = List(String), index = Map(String, Number), is_folder = Function({ Number }, { Boolean }), size = Function({ Number }, { Optional(Number) }), changed_at = Function({ Number }, { Optional(Number) }),
--:     mark = Function({ Number }, { String }), thing = Function({ String }, { Optional(Thing) }), had = Function({ String, String }, { Optional(Thing) }) }

-- So many things are kept since they were last asked for, and up to twice that. More than a screen shows.
local KEPT = 1000

-- A number that a thing has itself, or its file.
local function number_of(one, name)
	--: is(one, Thing); is(name, String)
	--: returns(Optional(Number))
	local own, file = one.value[name], one.value.file
	if own == nil and type(file) == "table" then
		if file.discriminator == "object" then own = file.fields[name] else own = nil end
	end
	return type(own) == "number" and own or nil
end

function M.new(known, make, before, with_hidden)
	--: is(with_hidden, Optional(Boolean))
	--: is(known, Known); is(make, Function({ Number }, { Optional(Thing) })); is(before, Optional(Listed))
	--: returns(Listed)
	local names, marks, is_folder, sizes, times, index = {}, {}, {}, {}, {}, {}
	--: is(names, List(String)); is(marks, List(String)); is(is_folder, Map(Number, Boolean)); is(sizes, Map(Number, Number)); is(times, Map(Number, Number)); is(index, Map(String, Number))
	-- The numbers that make knows, when they are different.
	local numbers = {} --: is(numbers, List(Number))
	for i, name in ipairs(known.names) do
		if not with_hidden and (known.is_hidden_by_index[i] or thing.is_hidden_name(name)) then continue end
		local n = #names + 1
		names[#names + 1], marks[#marks + 1], numbers[#numbers + 1], index[name] = name, known.version_tags[i] or "", i, n
		if known.is_folder_by_index[i] then is_folder[n] = true end
		sizes[n], times[n] = known.size_bytes_by_index[i], known.changed_at_unix_seconds_by_index[i]
	end
	local new, old, count = {}, {}, 0 --: is(new, Map(String, Thing)); is(old, Map(String, Thing)); is(count, Number)
	local had = before and before.had
	local function kept(name)
		--: is(name, String)
		--: returns(Optional(Thing))
		return new[name] or old[name]
	end
	local listed = { status = function(i) return marks[i] or "" end, names = names, index = index, is_folder = function(i) return is_folder[i] == true end, size = function(i) return sizes[i] end, changed_at = function(i) return times[i] end,
		mark = function(i) return marks[i] or "" end, had = function(name, mark)
			local i = index[name]
			return i and marks[i] == mark and kept(name) or nil
		end, thing = function(name)
			local there = new[name]
			if there then return there end
			local i = index[name]
			local number = i and numbers[i]
			if not i or not number then return nil end
			local own = old[name] or had and had(name, marks[i] or "") or make(number)
			if not own then return nil end
			if count >= KEPT then
				old, new, count = new, {}, 0
				-- The one from before would keep the one before it, and so on.
				had = nil
			end
			new[name], count = own, count + 1
			return own
		end } --: is(listed, Listed)
	return listed
end

function M.snapshot_from_items(all, with_hidden)
	--: is(all, List(Thing)); is(with_hidden, Optional(Boolean))
	--: returns(Listed)
	local names, marks, is_folder, sizes, times, index, seen = {}, {}, {}, {}, {}, {}, {}
	--: is(names, List(String)); is(marks, List(String)); is(is_folder, Map(Number, Boolean)); is(sizes, Map(Number, Number)); is(times, Map(Number, Number)); is(index, Map(String, Number)); is(seen, List(Thing))
	for _, one in ipairs(all) do
		if not with_hidden and thing.is_hidden(one) then continue end
		local n = #names + 1
		names[#names + 1], marks[#marks + 1], seen[#seen + 1], index[one.name] = one.name, one.versioned_address, one, n
		if one.value.discriminator == "folder" then is_folder[n] = true end
		sizes[n], times[n] = number_of(one, "size_bytes"), number_of(one, "changed_at_unix_seconds")
	end
	local function own(name)
		--: is(name, String)
		--: returns(Optional(Thing))
		return seen[index[name] or 0]
	end
	local listed = { names = names, index = index, is_folder = function(i) return is_folder[i] == true end, size = function(i) return sizes[i] end, changed_at = function(i) return times[i] end,
		mark = function(i) return marks[i] or "" end, thing = own, had = function(name, mark)
			local one = own(name)
			return one and one.versioned_address == mark and one or nil
		end } --: is(listed, Listed)
	return listed
end

function M.list(reach, types, folder_at, told, with_hidden)
	--: is(with_hidden, Optional(Boolean))
	--: is(reach, reaching.ResourceClient); is(types, described.TypeDescriptions); is(folder_at, String); is(told, Function({ Optional(Listed), String }, {}))
	--: returns()
	thing.list(reach, types, folder_at, function(all, why) told(all and M.snapshot_from_items(all, with_hidden) or nil, why) end)
end

return M

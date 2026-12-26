-- What stays of a file once it is checked: the types that other files can reach, written as one flat list of numbers and
-- texts, from which new tables are made when another file requires it. So nothing keeps the syntax tree and the variables
-- of the file alive, and what other files see is the same whether the file was checked now or in an earlier run.
--
-- interface(state, types, library) -> { pack, unpack }
--   library: the types of the global names, as in checker.lua
--   pack(path, type, names) -> packed. type: of what the file returns. names: { name, type, is_listed }[]: the types that
--     other files can name. Takes back what the file has added to the types of others, see state.extended in types.lua
--   unpack(packed, path) -> type, names. Afterwards the types of the file are known by their numbers in `packed`. All of
--     packed.files have to be unpacked before
--   packed = { list, places, files }
--     list: strings, numbers and booleans. Two versions of a file with the same list, and the same for all of `files`, are
--       the same for the files that require them: an error depends on nothing else
--     places: the first and the last byte of each node, in the order of the nodes in the list. They only appear in messages
--     files: the paths of those whose types are in it
--
-- Each object that is shared, or that something is known of by its identity, has a number: 1, 2, ... in the order in which
-- they are found; those of other files have a negative one. A field that isn't listed in FIELDS is one that nothing needs
-- after the file is checked.
local in_order = require("in_order")

local EMPTY = {}

-- { key, how }[] for each kind of object. how: see `write`. What is only sometimes there costs nothing where it isn't, so a
-- field may have at most 52 before it.
local FIELDS = {
	node = { { "type", "value" }, { "value", "value" }, { "key", "node" }, { "object", "node" }, { "items", "texts" } },
	site = { { "kind", "value" }, { "file", "file" }, { "node", "node" }, { "whole", "node" }, { "target_node", "node" },
		{ "pattern", "node" }, { "since", "node" }, { "is_method", "value" }, { "is_missing", "value" },
		{ "by_library", "value" }, { "path", "path" }, { "wanted", "whole" }, { "instances", "type" }, { "entry", "entry" } },
	of = { { "table", "type" }, { "key", "value" }, { "node", "node" }, { "name", "value" }, { "within", "of" } },
	entry = { { "tag", "value" }, { "is_method", "value" }, { "is_fixed", "value" }, { "get", "type" }, { "set", "type" },
		{ "call", "type" }, { "value", "type" }, { "stated", "type" }, { "own", "type" }, { "set_at", "site" },
		{ "captures", "site" } },
	-- A table that instances are made of, of a class that can still get fields.
	made = { { "file", "file" }, { "node", "node" }, { "fields", "keys" } },

	var = { { "level", "value" }, { "is_wrong", "value" }, { "lower", "bounds" }, { "upper", "bounds" }, { "packs", "packs" },
		{ "items", "types by key" }, { "ends", "ends" }, { "closed", "value" }, { "file", "file" }, { "of", "of" },
		{ "found_in", "of" }, { "origin", "site" }, { "is_settled", "value" } },
	["function"] = { { "params", "pack" }, { "results", "pack" }, { "site", "site" }, { "made_for", "type" },
		{ "is_argument", "value" }, { "is_library", "value" }, { "facts", "values" }, { "forms", "forms" },
		{ "present_together", "value" }, { "name", "value" }, { "declared", "value" }, { "file", "file" },
		{ "constructor", "type" }, { "args", "pack" }, { "parents", "types" }, { "direct", "site" },
		{ "sites", "sites" }, { "is_counted", "value" }, { "first", "type" } },
	union = { { "members", "types" }, { "name", "value" }, { "of", "value" }, { "base", "type" }, { "file", "file" },
		{ "constructor", "type" }, { "args", "pack" } },
	table = { { "level", "value" }, { "open", "value" }, { "closed", "value" }, { "fields", "entries" }, { "index", "index" },
		{ "shape", "value" }, { "is_map", "value" }, { "declared", "value" }, { "name", "value" }, { "label", "value" },
		{ "file", "file" }, { "node", "node" }, { "order", "list" }, { "completed", "completed" }, { "may_lack", "value" },
		{ "bound", "type" }, { "instances", "type" }, { "class", "type" }, { "class_name", "value" },
		{ "literals", "literals" }, { "later", "later" }, { "returned_by", "value" }, { "found_in", "of" },
		{ "parents", "types" } },
	poly = { { "level", "value" }, { "body", "type" } },
	param = { { "name", "value" }, { "level", "value" }, { "of", "type" }, { "present", "type" }, { "goes", "goes" } },
	split = { { "test", "values" }, { "yes", "type" }, { "no", "type" } },
	ordered = { { "level", "value" }, { "base", "type" }, { "closed", "value" }, { "file", "file" }, { "found_in", "of" } },
	handled = { { "key", "value" }, { "is_impossible", "value" } },
	constructor = { { "name", "value" }, { "file", "file" }, { "is_table", "value" }, { "is_record", "value" },
		{ "is_wrong", "value" }, { "params", "types" }, { "body", "type" }, { "parents", "types" } },
}
-- What a variable that isn't of a finished file is only asked for while its own file is checked.
local ONLY_CLOSED = { file = true, of = true, found_in = true, origin = true, is_settled = true }

return function(state, types, library)
	-- numbers[path], paths[number]; objects[number] = { [id] = object }; home[object] = number * MANY + id
	local MANY = 2 ^ 26
	local numbers, paths, objects, home = {}, {}, {}, {}
	-- made_again: { [id] = true }: those that anybody makes who needs them, such as `Optional(T)`. They belong to no file.
	local function add_file(path, list, made_again)
		local number = #paths + 1
		numbers[path], paths[number], objects[number] = number, path, list
		for id = 1, #list do
			if not made_again[id] then
				home[list[id]] = home[list[id]] or number * MANY + id
			end
		end
	end

	-- Whether nobody will ever copy it for a scheme either, which would be a table that isn't finished.
	local function is_final(type)
		return type.closed and type.level == 0
	end

	-- Those that exist once, whatever is checked. They count as a file without a name.
	local once = { unpack(types.ONCE) }
	once[#once + 1], once[#once + 2], once[#once + 3] = state.iteration, state.format, state.string_library
	local function add_library(type)
		once[#once + 1] = type
		once[#once + 1] = type.forms
	end
	for _, type in in_order(library) do
		add_library(type)
		for _, entry in in_order(type.fields or EMPTY) do
			add_library(entry.get)
		end
	end
	add_file("", once, EMPTY)

	local function pack(path, root, names)
		local list, places, files = {}, {}, {}
		local size = 0
		local function put(value)
			size = size + 1
			list[size] = value
		end
		-- ids[object]: negative for one of another file, which others = { index in files, id }[] has. kinds[id]: as in FIELDS
		local ids, count, own, kinds, others, other_count, file_ids = {}, 0, {}, {}, {}, 0, {}
		-- Those that have to exist before the rest is read, each after those that it is made of: see `read_special`.
		local special = {}
		-- Sites that say the same are one.
		local plain_sites = {}

		local ref
		local function add_special(...)
			for index = 1, select("#", ...) do
				special[#special + 1] = select(index, ...)
			end
		end
		local function is_plain(site)
			for key in pairs(site) do
				if key ~= "kind" and key ~= "node" and (key ~= "file" or site.file ~= path) then
					return false
				end
			end
			return site.node ~= nil
		end
		function ref(object, kind)
			if not object then
				return 0
			elseif ids[object] then
				return ids[object]
			end
			local at = home[object]
			if at then
				local file = math.floor(at / MANY)
				if not file_ids[file] then
					files[#files + 1] = paths[file]
					file_ids[file] = #files
				end
				other_count = other_count + 1
				others[2 * other_count - 1], others[2 * other_count] = file_ids[file], at % MANY
				ids[object] = -other_count
				return -other_count
			end
			local same
			if kind == "site" and is_plain(object) then
				same = ref(object.node, "node") .. " " .. object.kind
				if plain_sites[same] then
					ids[object] = plain_sites[same]
					return ids[object]
				end
			end
			count = count + 1
			local id = count
			ids[object], own[id] = id, object
			if same then
				plain_sites[same] = id
			end
			if kind ~= "type" then
				kinds[id] = kind
				return id
			end
			kind = object.kind
			if kind == "literal" then
				add_special("literal", id, object.value)
				return id
			elseif kind == "table" and object.args then
				local constructor, args = ref(object.constructor, "type"), {}
				for index, one in ipairs(object.args) do
					args[index] = ref(one, "type")
				end
				add_special("applied", id, constructor, #args, unpack(args))
				return id
			elseif kind == "constructor" then
				add_special("constructor", id, object.name, object.file or false, object.is_table or false)
			elseif kind == "union" and object.base and object.base.optional == object then
				add_special("optional", id, ref(object.base, "type"))
			end
			kinds[id] = kind
			return id
		end

		local write = {}
		-- values: { [key] = value } of any keys. how: of each value
		local function write_map(map, how)
			local at, length = size + 1, 0
			put(0)
			for key, value in in_order(map) do
				length = length + 1
				put(key)
				how(value)
			end
			list[at] = length
		end
		local function write_list(values, how)
			put(#values)
			for index = 1, #values do
				how(values[index])
			end
		end
		for _, kind in ipairs({ "type", "node", "site", "of", "entry" }) do
			write[kind] = function(value)
				put(ref(value, kind))
			end
		end
		write.value = put
		write.file = put
		function write.types(value)
			write_list(value, write.type)
		end
		function write.list(value)
			write_list(value, put)
		end
		function write.pack(value)
			write_list(value, write.type)
			put(ref(value.rest, "type"))
			put(value.sure or false)
			put((value.is_stated and 1 or 0) + (value.is_partial and 2 or 0) + (value.is_exact and 4 or 0)
				+ (value.is_never and 8 or 0))
		end
		function write.bounds(value, object, key)
			local from = object[key == "lower" and "lower_from" or "upper_from"]
			put(#value)
			for index = 1, #value do
				put(ref(value[index], "type"))
				put(ref(from[index], "site"))
			end
		end
		function write.packs(value)
			write_list(value, function(one)
				write.pack(one.pack)
				put(one.count)
				write.site(one.from)
				write.site(one.site)
			end)
		end
		write["types by key"] = function(value)
			write_map(value, write.type)
		end
		function write.ends(value)
			put(value.place)
			write.site(value.to)
		end
		function write.values(value)
			write_map(value, put)
		end
		-- Those of a library function, which are always the same list.
		function write.forms(value)
			put(ref(value, "forms"))
		end
		function write.sites(value)
			write_map(value, write.site)
		end
		function write.keys(value)
			write_map(value, function() put(true) end)
		end
		function write.entries(value)
			write_map(value, write.entry)
		end
		function write.index(value)
			write.entry(value.key)
			write.entry(value.value)
		end
		function write.completed(value, object)
			put(is_final(object) and true or ref(value, "site"))
		end
		function write.literals(value, object)
			if is_final(object) then
				return put(0)
			end
			write_list(value, function(one)
				put(ref(one, "made"))
			end)
		end
		-- Functions that are defined in a table, and that are missing in it all the same.
		function write.later(value, object)
			local missing = {}
			for key, node in pairs(value) do
				missing[key] = not object.fields[key] and node or nil
			end
			write_map(missing, write.node)
		end
		function write.goes(value)
			local mine = {}
			for _, one in ipairs(value) do
				mine[#mine + 1] = not one.from and one or nil
			end
			write_list(mine, function(one)
				write.type(one.to)
				write.type(one.use)
				put(one.grows)
			end)
		end
		-- What messages say of a place that was tested.
		function write.path(value)
			local name = value.key or value.root.name
			put(type(name) == "table" or name or false)
		end
		-- Which fields of a Table are texts.
		function write.texts(value)
			local at, length = size + 1, 0
			put(0)
			for _, item in ipairs(value) do
				if item.key and item.key.value ~= nil and item.value.type == "String" then
					length = length + 1
					put(item.key.value)
				end
			end
			list[at] = length
		end
		-- The type of a list or a map, if a message can be about one of its items.
		function write.whole(value)
			put(value.kind == "table" and value.index and ref(value, "type") or 0)
		end

		local polys = {}
		-- What others see of this file. The rest follows from it.
		put(ref(root, "type"))
		write_list(names, function(one)
			put(one.name)
			put(ref(one.type, "type"))
			put(one.is_listed)
		end)
		write_list(state.extended, function(one)
			put(ref(one.type or one.param, "type"))
			if one.type then
				put(ref(one.parent, "type"))
			else
				put(0)
				write.goes({ { to = one.goes.to, use = one.goes.use, grows = one.goes.grows } })
			end
		end)
		local id = 0
		while id < count do
			id = id + 1
			local kind, object = kinds[id], own[id]
			-- A special one can be complete already.
			if kind then
				put(id)
				put(kind)
				local at, mask = size + 1, 0
				put(0)
				local is_open = kind == "var" and not object.closed
				for index, field in ipairs(FIELDS[kind]) do
					local key = field[1]
					local value = object[key]
					if value and not (is_open and ONLY_CLOSED[key]) and not (key == "own" and value == (object.value or object.get))
						and not (key == "file" and value == path) then
						mask = mask + 2 ^ (index - 1)
						write[field[2]](value, object, key)
					end
				end
				-- Most have the file that they are in.
				list[at] = object.file == path and -mask - 1 or mask
				if kind == "poly" then
					polys[#polys + 1] = object
				elseif kind == "node" then
					places[#places + 1], places[#places + 2] = object.from, object.to
				end
			end
		end
		put(0)
		-- What is generic in a scheme only counts where something leads to it.
		write_list(polys, function(poly)
			put(ids[poly])
			local found = {}
			for part in pairs(poly.generic) do
				found[#found + 1] = ids[part]
			end
			table.sort(found)
			write_list(found, put)
		end)

		for _, one in ipairs(state.extended) do
			types.take_back(one, path)
		end
		local whole = { count, #special, other_count }
		for _, part in ipairs({ others, special, list }) do
			for index = 1, #part do
				whole[#whole + 1] = part[index]
			end
		end
		return { list = whole, places = places, files = files }
	end

	local function unpack_file(packed, path)
		local list, places, position, place = packed.list, packed.places, 0, 0
		local function get()
			position = position + 1
			return list[position]
		end
		local count, special_count, other_count = get(), get(), get()
		local others, own = {}, {}
		for index = 1, other_count do
			local file, id = get(), get()
			others[index] = objects[numbers[packed.files[file]]][id]
		end
		local function object()
			local id = get()
			if id > 0 then
				own[id] = own[id] or {}
				return own[id]
			end
			return others[-id]
		end

		local filled, made_again = {}, {}
		local last_special = position + special_count
		while position < last_special do
			local what, id = get(), get()
			made_again[id] = what ~= "constructor" or nil
			if what == "literal" then
				own[id] = types.literal(get())
			elseif what == "applied" then
				local constructor, args = object(), {}
				for index = 1, get() do
					args[index] = object()
				end
				own[id] = types.applied(constructor, args)
			elseif what == "constructor" then
				own[id] = own[id] or {}
				types.begin_constructor(own[id], get(), get(), get())
			else
				local base = object()
				-- The type can have one already, which is the same.
				filled[id] = base.optional
				base.optional = base.optional or own[id] or {}
				own[id] = base.optional
			end
		end

		local read = {}
		local function read_map(how)
			local map = {}
			for _ = 1, get() do
				local key = get()
				map[key] = how()
			end
			return map
		end
		local function read_list(how)
			local result = {}
			for index = 1, get() do
				result[index] = how()
			end
			return result
		end
		for _, kind in ipairs({ "type", "node", "site", "of", "entry", "forms", "whole" }) do
			read[kind] = object
		end
		read.value, read.file = get, get
		function read.types()
			return read_list(object)
		end
		function read.list()
			return read_list(get)
		end
		function read.pack()
			local result = read_list(object)
			result.rest, result.sure = object(), get() or nil
			local flags = get()
			result.is_stated, result.is_partial = flags % 2 >= 1 or nil, flags % 4 >= 2 or nil
			result.is_exact, result.is_never = flags % 8 >= 4 or nil, flags >= 8 or nil
			return result
		end
		function read.bounds(into, key)
			local bounds, from = {}, {}
			for index = 1, get() do
				bounds[index], from[index] = object(), object()
			end
			into[key == "lower" and "lower_from" or "upper_from"] = from
			return bounds
		end
		function read.packs()
			return read_list(function()
				return { pack = read.pack(), count = get(), from = object(), site = object() }
			end)
		end
		read["types by key"] = function()
			return read_map(object)
		end
		function read.ends()
			return { place = get(), to = object() }
		end
		function read.values()
			return read_map(get)
		end
		function read.sites()
			return read_map(object)
		end
		read.keys, read.entries, read.later = read.values, read.sites, read.sites
		function read.index()
			return { key = object(), value = object() }
		end
		function read.completed(into)
			return is_final(into) and get() or object()
		end
		function read.literals()
			return read_list(object)
		end
		function read.goes()
			return read_list(function()
				return { to = object(), use = object(), grows = get() }
			end)
		end
		function read.path()
			return { key = get() or nil, root = EMPTY }
		end
		function read.texts()
			return read_list(function()
				return { key = { value = get() }, value = { type = "String" } }
			end)
		end

		local root = object()
		local names = read_list(function()
			return { name = get(), type = object(), is_listed = get() }
		end)
		local extended = read_list(function()
			local type, parent = object(), object()
			return parent and { type = type, parent = parent } or { param = type, goes = read.goes()[1] }
		end)
		while true do
			local id = get()
			if id == 0 then
				break
			end
			local kind, mask = get(), get()
			local into = own[id] or {}
			own[id] = into
			if filled[id] then
				into = {}
			end
			if mask < 0 then
				into.file, mask = path, -mask - 1
			end
			if not (kind == "node" or kind == "site" or kind == "of" or kind == "entry" or kind == "made") then
				into.kind = kind
			end
			for _, field in ipairs(FIELDS[kind]) do
				if mask % 2 == 1 then
					local key = field[1]
					into[key] = read[field[2]](into, key)
				end
				mask = math.floor(mask / 2)
			end
			if kind == "node" then
				into.from, into.to, place = places[place + 1], places[place + 2], place + 2
			elseif kind == "var" then
				-- Nothing is added to those of a finished file.
				into.level = into.level or 0
				into.lower, into.lower_from = into.lower or EMPTY, into.lower_from or EMPTY
				into.upper, into.upper_from = into.upper or EMPTY, into.upper_from or EMPTY
			elseif kind == "table" then
				into.fields = into.fields or {}
				into.later = into.later or into.open and EMPTY or nil
			end
			if into.parents then
				into.parents_from = {}
				for index = 1, #into.parents do
					into.parents_from[index] = path
				end
			end
			if kind == "function" or kind == "poly" then
				into.is_finished = true
			end
		end
		for _ = 1, get() do
			local poly = object()
			poly.generic = {}
			for _ = 1, get() do
				poly.generic[object()] = true
			end
		end
		add_file(path, own, made_again)
		for _, one in ipairs(extended) do
			types.add_again(one, path)
		end
		return root, names
	end

	return { pack = pack, unpack = unpack_file }
end

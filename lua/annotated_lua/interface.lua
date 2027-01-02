-- What stays of a file once it is checked: the types that other files can reach, written as one flat list of numbers and
-- texts, from which new tables are made when another file requires it. So nothing keeps the syntax tree and the variables
-- of the file alive, and what other files see is the same whether the file was checked now or in an earlier run.
--
-- interface(state, types, library) -> { pack, unpack, file_of }
--   library: the types of the global names, as in checker.lua
--   pack(path, type, names) -> packed. type: of what the file returns. names: { name, type, is_listed }[]: the types that
--     other files can name. Takes back what the file has added to the types of others, see state.extended in types.lua
--   unpack(packed, path) -> type, names. Afterwards the types of the file are known by their names in `packed`. All of
--     packed.files have to be unpacked before
--   file_of(object) -> the path of the file that a type or a node was unpacked for, or nil for one that wasn't, such as those of the file being checked
--   packed = { list, places, files, unit_keys, firsts, root, units? }
--     list: strings, numbers and booleans
--     places: the first and the last byte of each node, in the order of the nodes in the list. They only appear in messages
--     files: the paths of those whose types are in it
--     unit_keys, firsts: the units that own objects, and for each the number before that of its first object: those of a
--       unit follow each other
--     root: the number of the table that the file returns, if its fields are units of their own, or false
--     units: { key, hash, edges }[], only after `pack`; hash: of its stream, if the interface was given `hashes`, which
--     are `stream`, `add`, `text_of` and `key_of` of cache.lua. kept.lua makes of them what a file that requires this one
--       depends on; docs/types.md, "Checking only what changed", says why that is enough
--
-- Each object that is shared, or that something is known of by its identity, has a number: 1, 2, ... in the order in which
-- they are found; those of other files have a negative one. A field that isn't listed in FIELDS is one that nothing needs
-- after the file is checked.
--
-- Units. The objects of a list are divided among units, so that a file can depend on a part of another one:
--   ":" .. name: a type that other files can name. "." .. key: a field of the table that the file returns, if that is a
--   table of its own whose keys are all strings. "=": what it returns, without those fields. "+": what it adds to the types
--   of others. "=*": the keys of all those fields. "*": the names of all types.
-- A unit owns its root, and what is reached from there and has no owner yet, with the units taken in a fixed order. An
-- object is named by its unit and its number in it, in this list and in those of other files, so its name stays when
-- other units change. The stream of a unit is all that the list says of the objects it owns, in the order of their
-- numbers, with each object named that way. edges: the units that the stream names, as { file or "" for this one, key },
-- flat. If a set of units that has all its edges has the same streams in two states of the repository, it has the same
-- objects in both, with the same contents: the names say which object is which, also where two units lead to one.
local in_order = require("annotated_lua.in_order")
local readonly = require("annotated_lua.readonly")

local EMPTY = {}

-- { key, how }[] for each kind of object. how: see `write`. What is only sometimes there costs nothing where it isn't, so a
-- field may have at most 52 before it.
local FIELDS = {
	node = { { "type", "value" }, { "value", "value" }, { "key", "node" }, { "object", "node" }, { "items", "texts" } },
	site = { { "kind", "value" }, { "file", "file" }, { "node", "node" }, { "whole", "node" }, { "target_node", "node" },
		{ "pattern", "value" }, { "since", "node" }, { "is_method", "value" }, { "is_missing", "value" },
		{ "by_library", "value" }, { "path", "path" }, { "wanted", "whole" }, { "instances", "type" }, { "entry", "entry" }, { "of", "value" } },
	-- table: a table of the same file is kept as a `shown`, see there. set_at: of its field `key`, for the same reason
	of = { { "table", "type" }, { "key", "value" }, { "node", "node" }, { "name", "value" }, { "within", "of" },
		{ "set_at", "site" } },
	-- What messages say of the table that a variable was found in: all that errors.lua reads through `of.table`, and
	-- nothing that leads to the table. So a file that reaches a variable below a field of a table can't reach the other
	-- fields through it, and doesn't depend on them. is_list: 1 if it has an index with one kind of key, 0 if another index
	shown = { { "label", "value" }, { "name", "value" }, { "node", "node" }, { "found_in", "of" }, { "is_list", "value" } },
	entry = { { "tag", "value" }, { "is_method", "value" }, { "is_fixed", "value" }, { "get", "type" }, { "set", "type" },
		{ "call", "type" }, { "value", "type" }, { "stated", "type" }, { "own", "type" }, { "set_at", "site" },
		{ "captures", "site" }, { "self_label", "label" } },
	-- A table that instances are made of, of a class that can still get fields.
	made = { { "file", "file" }, { "node", "node" }, { "fields", "keys" } },

	var = { { "level", "value" }, { "is_wrong", "value" }, { "lower", "bounds" }, { "upper", "bounds" }, { "packs", "packs" },
		{ "items", "types by key" }, { "ends", "ends" }, { "closed", "value" }, { "file", "file" }, { "of", "of" },
		{ "found_in", "of" }, { "origin", "site" }, { "is_settled", "value" }, { "lower_if", "labels" }, { "upper_if", "labels" } },
	prim = { { "name", "value" }, { "plain", "value" }, { "declared", "value" }, { "file", "file" }, { "parents", "types" } },
	stored = { { "of", "type" } },
	changed = { { "readonly_by", "label" } },
	["function"] = { { "params", "pack" }, { "results", "pack" }, { "site", "site" }, { "made_for", "type" },
		{ "is_argument", "value" }, { "is_library", "value" }, { "facts", "values" }, { "forms", "forms" },
		{ "name", "value" }, { "declared", "value" }, { "file", "file" },
		{ "constructor", "type" }, { "args", "pack" }, { "parents", "types" }, { "direct", "site" },
		{ "sites", "sites" }, { "is_counted", "value" }, { "first", "type" } },
	union = { { "members", "types" }, { "name", "value" }, { "of", "value" }, { "base", "type" }, { "file", "file" },
		{ "constructor", "type" }, { "args", "pack" }, { "viewed", "type" }, { "readonly_by", "label" } },
	table = { { "level", "value" }, { "open", "value" }, { "closed", "value" }, { "fields", "entries" }, { "index", "index" },
		{ "shape", "value" }, { "is_map", "value" }, { "declared", "value" }, { "name", "value" }, { "label", "value" },
		{ "file", "file" }, { "node", "node" }, { "order", "list" }, { "completed", "completed" }, { "may_lack", "value" },
		{ "bound", "type" }, { "instances", "type" }, { "class", "type" }, { "class_name", "value" },
		{ "literals", "literals" }, { "later", "later" }, { "returned_by", "value" }, { "found_in", "of" },
		{ "parents", "types" }, { "is_interface", "value" }, { "is_data", "value" } },
	poly = { { "level", "value" }, { "body", "type" } },
	param = { { "name", "value" }, { "level", "value" }, { "of", "type" }, { "present", "type" }, { "goes", "goes" } },
	split = { { "test", "values" }, { "yes", "type" }, { "no", "type" } },
	ordered = { { "level", "value" }, { "base", "type" }, { "closed", "value" }, { "file", "file" }, { "found_in", "of" } },
	handled = { { "key", "value" }, { "is_impossible", "value" } },
	constructor = { { "name", "value" }, { "file", "file" }, { "is_table", "value" }, { "is_record", "value" },
		{ "is_wrong", "value" }, { "params", "types" }, { "body", "type" }, { "parents", "types" }, { "is_interface", "value" }, { "is_data", "value" } },
}
-- What a variable that isn't of a finished file is only asked for while its own file is checked.
local ONLY_CLOSED = { file = true, of = true, found_in = true, origin = true, is_settled = true }

return function(state, types, library, hashes)
	-- Without `hashes`, nothing is kept, and no unit needs a hash.
	local add = hashes and hashes.add or function() end
	-- numbers[path], paths[number]; home[object] = number * MANY + id
	-- objects[number] = { [id] = object }
	-- addresses[number] = { unit_keys, firsts, root, before = { [unit key] = the id before its first } }. The library is
	--   one unit, ""
	local MANY = 2 ^ 26
	local numbers, paths, objects, home, addresses = {}, {}, {}, {}, {}
	-- made_again: { [id] = true }: those that anybody makes who needs them, such as `Optional(T)`. They belong to no file.
	-- packed?: of the file, or nil for the library
	local function add_file(path, list, made_again, packed)
		local number = #paths + 1
		numbers[path], paths[number], objects[number] = number, path, list
		for id = 1, #list do
			if not made_again[id] then
				home[list[id]] = home[list[id]] or number * MANY + id
			end
		end
		local before = { [""] = 0 }
		for index, key in ipairs(packed and packed.unit_keys or {}) do
			before[key] = packed.firsts[index]
		end
		if packed and packed.root then
			before["=*"] = packed.root - 1
		end
		addresses[number] = { unit_keys = packed and packed.unit_keys or { "" }, firsts = packed and packed.firsts or { 0 },
			root = packed and packed.root, before = before }
	end
	-- The unit of an object of a file, and its number in it.
	local function address_of(address, id)
		local firsts = address.firsts
		-- The last unit that begins before it: one that owns nothing begins where the next one does.
		local low, high = 1, #firsts
		while low < high do
			local middle = math.ceil((low + high) / 2)
			if firsts[middle] < id then
				low = middle
			else
				high = middle - 1
			end
		end
		return address.unit_keys[low], id - firsts[low]
	end

	-- Whether nobody will ever copy it for a scheme either, which would be a table that isn't finished.
	local function is_final(type)
		return type.closed and type.level == 0
	end

	-- Those that exist once, whatever is checked. They count as a file without a name.
	local once = { unpack(types.ONCE) }
	once[#once + 1], once[#once + 2], once[#once + 3] = state.iteration, state.written, state.string_library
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
	for _, type in in_order(types.provided) do
		add_library(type)
	end
	add_file("", once, EMPTY, nil)

	-- The units of a list that `pack` has made, from what it knows of it: -> { unit_keys, firsts, root, units }, and
	-- the number that each object gets, so that those of a unit follow each other.
	local function divide(found)
		local list, marks, special, others, files = found.list, found.marks, found.special, found.others, found.files
		local root_id = list[1]
		local fields_at = found.fields_at
		local is_split = root_id > 0 and fields_at ~= nil
		for at = fields_at and fields_at[1] + 1 or 1, fields_at and fields_at[2] or 0, 2 do
			is_split = is_split and type(list[at]) == "string"
		end

		-- units[index] = { key, stream, edges, has = { [file] = { [key] = true } }, queue, count }
		local units, by_key, owner, number = {}, {}, {}, {}
		local function add_unit(key)
			local unit = { key = key, stream = hashes and hashes.stream(), edges = {}, has = {}, queue = {}, count = 0,
				index = #units + 1 }
			units[#units + 1], by_key[key] = unit, unit
			return unit
		end
		local function own(unit, id)
			unit.count = unit.count + 1
			owner[id], number[id], unit.queue[unit.count] = unit, unit.count, id
		end
		local function add_edge(unit, file, key)
			local has = unit.has[file]
			if not has then
				has = {}
				unit.has[file] = has
			end
			if not has[key] and not (file == "" and key == unit.key) then
				has[key] = true
				unit.edges[#unit.edges + 1], unit.edges[#unit.edges + 2] = file, key
			end
		end
		-- How a stream names an object: 0 none; 1 one of its unit; 2 one of another unit of this file; 3 one of another
		-- file; 4 one of the library. What follows each is of a fixed length, so two streams are only equal if their names are.
		local function name(unit, out, id)
			if id == 0 then
				add(out, 0)
			elseif id < 0 then
				local file, key, index = files[others[-3 * id - 2]], others[-3 * id - 1], others[-3 * id]
				if file == "" then
					add(out, 4)
					add(out, index)
				else
					add(out, 3)
					add(out, file)
					add(out, key)
					add(out, index)
					add_edge(unit, file, key)
				end
			elseif is_split and id == root_id then
				add(out, 2)
				add(out, "=*")
				add(out, 1)
				add_edge(unit, "", "=*")
			else
				if not owner[id] then
					own(unit, id)
				end
				if owner[id] == unit then
					add(out, 1)
					add(out, number[id])
				else
					add(out, 2)
					add(out, owner[id].key)
					add(out, number[id])
					add_edge(unit, "", owner[id].key)
				end
			end
		end
		-- Values of the list from..to, each as itself or as the name of the object that it stands for.
		local function copy(unit, values, value_marks, from, to, skip)
			local out = unit.stream
			for at = from, to do
				if skip and at >= skip[1] and at <= skip[2] then
				elseif value_marks[at] then
					name(unit, out, values[at])
				else
					add(out, values[at])
				end
			end
		end

		-- Roots first, so that a unit owns its own whatever leads there before. The table goes to "=" also where a type is it.
		local returned = add_unit("=")
		if root_id > 0 then
			own(returned, root_id)
		end
		if found.root_shown then
			-- Or the first field that leads to it would own it, and the others would depend on that field.
			own(returned, found.root_shown)
		end
		local roots = { [returned] = 1 }
		local at, seen = found.names_at + 1, {}
		for _ = 1, list[found.names_at] do
			local key = ":" .. list[at]
			-- The first of a name is the one that is found by it.
			if not seen[key] then
				seen[key] = true
				roots[add_unit(key)] = at + 1
			end
			at = at + 3
		end
		for at = is_split and fields_at[1] + 1 or 1, is_split and fields_at[2] or 0, 2 do
			roots[add_unit("." .. list[at])] = at + 1
		end
		for index = 2, #units do
			local id = list[roots[units[index]]]
			if id > 0 and not owner[id] then
				own(units[index], id)
			end
		end
		local adds, all = add_unit("+"), add_unit("*")

		for _, unit in ipairs(units) do
			local out = unit.stream
			if unit == adds then
				copy(unit, list, marks, found.extended_at, found.extended_to)
			elseif unit == all then
				-- All names, also a second one of the same name, which nothing finds by it.
				add(out, is_split)
				copy(unit, list, marks, found.names_at, found.extended_at - 1)
			elseif unit == returned and is_split then
				add(out, 1)
				add(out, 1)
			else
				name(unit, out, list[roots[unit]])
				if unit ~= returned and unit.key:sub(1, 1) == ":" then
					-- is_listed
					add(out, list[roots[unit] + 1])
				end
			end
			local done, schemes, schemes_done = 0, {}, 0
			repeat
				while done < unit.count do
					done = done + 1
					local id = unit.queue[done]
					local in_special = found.special_at[id]
					if in_special then
						add(out, special[in_special[1]])
						copy(unit, special, found.special_marks, in_special[1] + 2, in_special[2])
					end
					if found.starts[id] then
						copy(unit, list, marks, found.starts[id] + 1, found.stops[id], is_split and id == root_id and fields_at)
					end
					schemes[#schemes + 1] = found.generic[id] and id or nil
				end
				-- A scheme says what is generic in it once all that it leads to has a name, so that the names don't follow
				-- from the numbers in the list.
				while schemes_done < #schemes do
					schemes_done = schemes_done + 1
					local parts = {}
					for index, part in ipairs(found.generic[schemes[schemes_done]]) do
						local one = hashes and hashes.stream()
						name(unit, one, part)
						parts[index] = one and hashes.text_of(one) or ""
					end
					table.sort(parts)
					add(out, "generic")
					add(out, number[schemes[schemes_done]])
					add(out, #parts)
					for _, part in ipairs(parts) do
						add(out, part)
					end
				end
			until done == unit.count and schemes_done == #schemes
		end

		local unit_keys, firsts, renamed, first = {}, {}, {}, 0
		for index, unit in ipairs(units) do
			unit_keys[index], firsts[index], unit.first = unit.key, first, first
			first = first + unit.count
		end
		for id = 1, found.count do
			if not owner[id] then
				error("an object of the list is in no unit: " .. id)
			end
			renamed[id] = owner[id].first + number[id]
		end
		if is_split then
			local all_fields = add_unit("=*")
			for at = fields_at[1] + 1, fields_at[2], 2 do
				add(all_fields.stream, list[at])
				add_edge(all_fields, "", "." .. list[at])
			end
			add_edge(all_fields, "", "=")
		end
		for index, unit in ipairs(units) do
			add_edge(all, "", unit.key)
			units[index] = { key = unit.key, hash = hashes and hashes.key_of(unit.stream), edges = unit.edges }
		end
		return { unit_keys = unit_keys, firsts = firsts, root = is_split and renamed[root_id], units = units }, renamed
	end

	local function pack(path, root, names)
		local list, places, files = {}, {}, {}
		local size = 0
		local function put(value)
			size = size + 1
			list[size] = value
		end
		-- marks[position in list]: true where the number there stands for an object
		local marks = {}
		-- ids[object]: negative for one of another file, which others = { index in files, unit key, number in the unit }[]
		-- has. kinds[id]: as in FIELDS. shown_of[table]: its `shown`
		local ids, count, own, kinds, others, other_count, file_ids, shown_of = {}, 0, {}, {}, {}, 0, {}, {}
		-- Those that have to exist before the rest is read, each after those that it is made of: see `read_special`.
		-- special_at[id] = { first, last } in it. special_marks: as `marks`
		local special, special_at, special_marks = {}, {}, {}
		-- Sites that say the same are one.
		local plain_sites = {}

		local ref
		-- refs: how many of the last values stand for objects
		local function add_special(refs, what, id, ...)
			local from, more = #special + 1, select("#", ...)
			special[from], special[from + 1] = what, id
			for index = 1, more do
				special[from + 1 + index] = select(index, ...)
				special_marks[from + 1 + index] = index > more - refs and 1 or nil
			end
			special_at[id] = { from, from + 1 + more }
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
			if object and (object.view_of or object.viewed) and not readonly.settled(object.readonly_by) then
				object = object.view_of or object.viewed
			end
			if not object then
				return 0
			elseif ids[object] then
				return ids[object]
			end
			local at = home[object]
			if at then
				local file, id = math.floor(at / MANY), at % MANY
				local address = addresses[file]
				if not file_ids[file] then
					files[#files + 1] = paths[file]
					file_ids[file] = #files
				end
				other_count = other_count + 1
				local unit, index
				if address.root == id then
					unit, index = "=*", 1
				else
					unit, index = address_of(address, id)
				end
				others[3 * other_count - 2], others[3 * other_count - 1], others[3 * other_count] = file_ids[file], unit, index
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
				add_special(0, "literal", id, object.value)
				return id
			elseif object.view_of then
				add_special(1, "view", id, readonly.settled(object.readonly_by), ref(object.view_of, "type"))
				return id
			elseif kind == "table" and object.args then
				local constructor, args = ref(object.constructor, "type"), {}
				for index, one in ipairs(object.args) do
					args[index] = ref(one, "type")
				end
				-- The constructor is named behind its arguments, so that the count is the only number among them that isn't one.
				args[#args + 1] = constructor
				add_special(#args, "applied", id, #args - 1, unpack(args))
				return id
			elseif kind == "constructor" then
				add_special(0, "constructor", id, object.name, object.file or false, object.is_table or false)
			elseif kind == "union" and object.base and object.base.optional == object then
				add_special(1, "optional", id, ref(object.base, "type"))
			end
			kinds[id] = kind
			return id
		end

		local function put_ref(object, kind)
			local id = ref(object, kind)
			size = size + 1
			list[size], marks[size] = id, true
		end
		-- What is kept of a field of an `of`.
		local function of_field(of, key)
			local table = of.table
			if not table or home[table] or key ~= "table" and key ~= "set_at" then
				-- A table of another file is one that this file has asked for a key that isn't written, so it depends on all of it.
				return key ~= "set_at" and of[key] or nil
			elseif key == "set_at" then
				local entry = of.key ~= nil and table.fields and table.fields[of.key]
				return entry and entry.set_at
			end
			local keys = table.index and table.index.key.get
			shown_of[table] = shown_of[table] or { label = table.label, name = table.name, node = table.node,
				found_in = table.found_in, is_list = table.index and (keys and keys.lower and #keys.lower == 1 and 1 or 0) }
			return shown_of[table]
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
				put_ref(value, kind)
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
			put_ref(value.rest, "type")
			put(value.sure or false)
			put((value.is_stated and 1 or 0) + (value.is_partial and 2 or 0) + (value.is_exact and 4 or 0)
				+ (value.is_never and 8 or 0) + (value.present and 16 or 0) + (value.are_together and 32 or 0) + (value.lines and 64 or 0))
			if value.present then
				write.pack(value.present)
			end
			if value.lines then
				write_list(value.lines, write.pack)
			end
		end
		function write.bounds(value, object, key)
			local from = object[key == "lower" and "lower_from" or "upper_from"]
			put(#value)
			for index = 1, #value do
				put_ref(value[index], "type")
				put_ref(from[index], "site")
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
		-- A label only means something in the run that made it.
		function write.label(value) put(readonly.settled(value) or false) end
		function write.labels(value)
			local settled = {}
			for key, label in pairs(value) do
				settled[key] = readonly.settled(label)
			end
			write_map(settled, put)
		end
		-- Those of a library function, which are always the same list.
		function write.forms(value)
			put_ref(value, "forms")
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
			if is_final(object) then
				put(true)
			else
				put_ref(value, "site")
			end
		end
		function write.literals(value, object)
			if is_final(object) then
				return put(0)
			end
			write_list(value, function(one)
				put_ref(one, "made")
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
			if value.kind == "table" and value.index then
				put_ref(value, "type")
			else
				put(0)
			end
		end

		local polys = {}
		-- What others see of this file. The rest follows from it.
		put_ref(root, "type")
		local names_at = size + 1
		write_list(names, function(one)
			put(one.name)
			put_ref(one.type, "type")
			put(one.is_listed)
		end)
		local extended_at = size + 1
		write_list(state.extended, function(one)
			put_ref(one.type or one.param, "type")
			if one.type then
				put_ref(one.parent, "type")
			else
				put(0)
				write.goes({ { to = one.goes.to, use = one.goes.use, grows = one.goes.grows } })
			end
		end)
		-- starts[id], stops[id]: where an object is in the list. fields_at = { first, last }: where the fields of `root` are
		local starts, stops, fields_at, generic = {}, {}, nil, {}
		local extended_to = size
		local id = 0
		while id < count do
			id = id + 1
			local kind, object = kinds[id], own[id]
			-- A special one can be complete already.
			if kind then
				starts[id] = size + 1
				put(id)
				put(kind)
				local at, mask = size + 1, 0
				put(0)
				local is_open = kind == "var" and not object.closed
				for index, field in ipairs(FIELDS[kind]) do
					local key = field[1]
					local value = object[key]
					if kind == "of" then
						value = of_field(object, key)
					end
					if value and not (is_open and ONLY_CLOSED[key]) and not (key == "own" and value == (object.value or object.get))
						and not (key == "file" and value == path)
						-- The value of an Item is a node, which a list can't hold and nothing asks for.
						and not (kind == "node" and key == "value" and type(value) == "table") then
						mask = mask + 2 ^ (index - 1)
						local before = size
						if shown_of[object.table] == value and kind == "of" and key == "table" then
							put_ref(value, "shown")
						else
							write[field[2]](value, object, key)
						end
						if object == root and kind == "table" and key == "fields" then
							fields_at = { before + 1, size }
						end
					end
				end
				-- Most have the file that they are in.
				list[at] = object.file == path and -mask - 1 or mask
				stops[id] = size
				if kind == "poly" then
					polys[#polys + 1] = object
				elseif kind == "node" then
					places[#places + 1], places[#places + 2] = object.from, object.to
				end
			end
		end
		put(0)
		-- What is generic in a scheme only counts where something leads to it.
		for _, poly in ipairs(polys) do
			local found = {}
			for part in pairs(poly.generic) do
				found[#found + 1] = ids[part]
			end
			-- In an order that is the same in each run: `divide` gives a number to what nothing has led to before.
			table.sort(found)
			generic[ids[poly]] = found
		end

		for _, one in ipairs(state.extended) do
			types.take_back(one, path)
		end
		local packed, renamed = divide({ list = list, marks = marks, special = special, special_at = special_at,
			special_marks = special_marks, others = others, files = files, count = count, starts = starts, stops = stops,
			fields_at = fields_at, generic = generic, names_at = names_at, extended_at = extended_at, extended_to = extended_to,
			root_shown = ids[shown_of[root] or false] })
		-- Each object gets the number that its unit gives it.
		for _, part in ipairs({ { list, marks, starts, 0 }, { special, special_marks, special_at, 1 } }) do
			local values, value_marks = part[1], part[2]
			for at in pairs(value_marks) do
				values[at] = values[at] > 0 and renamed[values[at]] or values[at]
			end
			for id, at in pairs(part[3]) do
				at = type(at) == "table" and at[1] or at
				values[at + part[4]] = renamed[id]
			end
		end
		write_list(polys, function(poly)
			put(renamed[ids[poly]])
			local found = generic[ids[poly]]
			for index, part in ipairs(found) do
				found[index] = part > 0 and renamed[part] or part
			end
			table.sort(found)
			write_list(found, put)
		end)
		local whole = { count, #special, other_count }
		for _, part in ipairs({ others, special, list }) do
			for index = 1, #part do
				whole[#whole + 1] = part[index]
			end
		end
		packed.list, packed.places, packed.files = whole, places, files
		return packed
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
			local file, unit, id = get(), get(), get()
			local number = numbers[packed.files[file]]
			local before = addresses[number].before[unit]
			others[index] = before and objects[number][before + id]
				or error(("the kept types of %s name what %s doesn't have: %s %d"):format(path, packed.files[file], unit, id))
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
				local args = {}
				for index = 1, get() do
					args[index] = object()
				end
				own[id] = types.applied(object(), args)
			elseif what == "view" then
				local label = get()
				own[id] = types.make_view(object(), label)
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
		read.value, read.file, read.label = get, get, get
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
			result.is_exact, result.is_never = flags % 8 >= 4 or nil, flags % 16 >= 8 or nil
			result.present, result.are_together = flags % 32 >= 16 and read.pack() or nil, flags % 64 >= 32 or nil
			result.lines = flags >= 64 and read_list(read.pack) or nil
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
		read.keys, read.labels, read.entries, read.later = read.values, read.values, read.sites, read.sites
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
			if not (kind == "node" or kind == "site" or kind == "of" or kind == "entry" or kind == "made" or kind == "shown") then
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
		add_file(path, own, made_again, packed)
		for _, one in ipairs(extended) do
			types.add_again(one, path)
		end
		return root, names
	end

	local function file_of(object)
		local at = home[object]
		return at and paths[math.floor(at / MANY)]
	end

	return { pack = pack, unpack = unpack_file, file_of = file_of }
end

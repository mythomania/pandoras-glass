-- The type of a definition table as a value, or of the instances of a class, while its file is learned.
--
-- parts(tools) -> { watch, refresh, stop }. tools, from translate.lua:
--   unknown: the type for what nothing is known about
--   known(owner, key): what is known of an entry or a field. ask(role, node, message?, key): see find.lua
--   definition_type(definition) -> its type, its type parameters
--   method_type(definition): that of a method, without its instance
--   given(definition): see core.lua, `given`. It only depends on the text of the function.
local core = require("core")
local learned = require("learned")

return function(tools)
	local parts = {}
	local known, ask, definition_type = tools.known, tools.ask, tools.definition_type
	local UNKNOWN = tools.unknown

	-- What a definition table has under a key as a value, as far as it is known.
	local function entry_part(made, key)
		local entry, found, generic, given = made.entries[key], nil, nil, nil
		if entry.kind == "function" then
			found, generic = definition_type(entry)
			given = tools.given(entry)
		else
			found = known(made, key)
		end
		return found and not generic and { how = "entry", type = found, given = given } or nil
	end

	-- What a class gets from its parents: { [key] = a type or a part }, and which fields are its own, in order.
	local function inherit(made)
		local inherited, order, seen = {}, {}, {}
		for index, key in ipairs(made.fields) do
			order[index], seen[key] = key, true
		end
		for _, parent in ipairs(made.parents) do
			for _, key in ipairs(parent.keys) do
				local part = parent.parts[key]
				if part.how == "field" and not inherited[key] then
					inherited[key] = part.type
					if not seen[key] and part.type.kind == "Optional" then
						seen[key] = true
						order[#order + 1] = key
					end
				elseif part.how == "tag" and seen[key] then
					inherited[key] = part
				end
			end
		end
		return inherited, order
	end

	-- The same for the instances of a class. inherited: that of the key
	local function class_part(made, key, is_field, inherited)
		local entry = made.entries[key]
		if not is_field then
			if entry and entry.kind == "function" and entry.method then
				return { how = "method", type = tools.method_type(entry), given = tools.given(entry) }
			end
			return nil
		end
		local found = inherited or known(made, key) or ask("kept", made, nil, key) or UNKNOWN
		if found.how then
			return found
		elseif made.literals_with[key] ~= #made.literals and found ~= UNKNOWN and found.kind ~= "Optional" and not inherited then
			found = core.optional(found)
		end
		return { how = "field", type = found, inherited = inherited ~= nil }
	end

	local function same_parts(a, b)
		return a == b or a ~= nil and b ~= nil and a.how == b.how and a.inherited == b.inherited and a.value == b.value
			and learned.identical(a.type, b.type)
	end

	-- The parts of the type of a definition table as a value, or of the instances of a class, are cells while its file is
	-- learned: made.parts. They get what is known by then when `refresh` is called. It is for those keys that something
	-- was learned about since the last time, made.stale, or for all: made.stale = nil.
	local function part_cell(made, key)
		local cell = made.parts[key]
		if not cell then
			cell = { same = same_parts }
			made.parts[key] = cell
		end
		return cell
	end

	-- Whoever reads the type while it is learned goes through this, core.lua too.
	-- parents: by `extends`
	function parts.watch(made, parents)
		made.parents = parents
		local named, file = made.type, made.file
		local own_parts = setmetatable({}, { __index = function(_, key)
			return file.learned.read(part_cell(made, key))
		end })
		made.parts, made.stale = {}, nil
		made.keys = { same = learned.same_items, build = function()
			local keys = {}
			for _, key in ipairs(made.candidates) do
				keys[#keys + 1] = part_cell(made, key).value and key or nil
			end
			return keys
		end }
		named.keys, named.parts = nil, nil
		setmetatable(named, { __index = function(_, field)
			return field == "parts" and own_parts or field == "keys" and file.learned.read(made.keys) or nil
		end })
	end
	function parts.stop(made)
		local named = made.type
		local keys, own_parts = named.keys, {}
		for _, key in ipairs(keys) do
			own_parts[key] = made.parts[key].value
		end
		setmetatable(named, nil)
		named.keys, named.parts = keys, own_parts
		made.parts, made.keys, made.parents = nil, nil, nil
	end

	-- candidates: the keys that it can have, in order. is_field, inherited: see class_part
	local function find_candidates(made)
		if not made.class then
			made.candidates = made.order
			return
		end
		local inherited, candidates = inherit(made)
		local is_field = {}
		for _, key in ipairs(candidates) do
			is_field[key] = true
		end
		for _, key in ipairs(made.order) do
			candidates[#candidates + 1] = not is_field[key] and key or nil
		end
		made.candidates, made.inherited, made.is_field = candidates, inherited, is_field
	end

	function parts.refresh(made)
		if not made.candidates or made.has_own_parents then
			-- What comes from parents can change with every part of theirs, but not if they are in another file.
			local before = made.candidates
			find_candidates(made)
			if not learned.same_items(before, made.candidates) then
				made.file.learned.write(made.keys, nil)
			end
			made.stale = nil
		end
		local function refresh_part(key)
			local cell, part = part_cell(made, key), nil
			local was_there = cell.value ~= nil
			if made.class then
				part = class_part(made, key, made.is_field[key], made.inherited[key])
			else
				part = entry_part(made, key)
			end
			made.file.learned.write(cell, part)
			if was_there ~= (part ~= nil) then
				made.file.learned.write(made.keys, nil)
			end
		end
		if made.stale then
			for key in pairs(made.stale) do
				refresh_part(key)
			end
		else
			for _, key in ipairs(made.candidates) do
				refresh_part(key)
			end
		end
		made.stale = {}
	end

	return parts
end

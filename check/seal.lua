-- What other files see of a file that is done.
--
-- What is checked about a file depends on the files that it requires only by what it reads of them. So it has to be known
-- when that is still the same:
--   What a file gives to others is plain data, all of which `same` compares, whatever is in it.
--   All else that can be reached from there, such as the code, the reasons for types, or places, is behind a gate. It can
--     be read, but then it is noted that the reader has looked inside: `has_looked`. That is needed for messages.
-- What isn't listed here is behind a gate. So nothing can be read that is neither compared nor noted, and something that
-- is missing in the lists only leads to files being checked again without need.
--
-- seal.file(file, give): seals it. give(one): solver.give for its unknowns
-- seal.same(a, b): whether what two sealed files give to others is the same, apart from which objects it is made of
-- seal.reading(file, body, ...): calls body(...), and notes in file.has_looked whether that has looked into another file
-- seal.has_looked(): whether it has so far

local seal = {}

local function set(names)
	local made = {}
	for name in names:gmatch("%S+") do
		made[name] = true
	end
	return made
end

local PUBLIC = {
	-- named: { name, type? }[], the types that it declares. extending: { from, to }[], by `extends`, also those of files that
	-- it requires. wrapped, compared, handed_on: see same_object.lua. offer: what it returns, as in find.lua. export: the
	-- same, as in translate.lua. ended: whether nothing comes after it, because it fails
	file = set("path named extending wrapped compared handed_on offer export ended"),
	-- Those of locals.lua, with what find.lua and translate.lua found out about them: found, field_types: given unknowns.
	-- whole, type_params: the type of a function, and what it is generic in. file: only its path, see origin_of
	thing = set("kind name key method table file found whole type_params var binding vararg in_group"),
	table = set("kind name class fields order entries type file id_var field_types found"),
	binding = set("thing atom type"),
	named = set("kind name keys parts made cases partial is_any how stands_for"),
	-- given: which parameters and results are lists that only the receiver has: { params, results }, each { [index] = true }
	part = set("how type value inherited given"),
	-- Behind the gate: `places`, where a generic function wraps or compares such values
	parameter = set("kind name needs is_compared partial is_any made"),
	-- One of `wrapped`, `compared` and `handed_on`. Behind the gate: where that is
	mention = set("type"),
	slot = set("optional fixed same"),
	-- As in solve.lua. is_counted, is_widened, has_place: whether there is a node for messages behind the gate
	unknown = set("label name class shape silent is_nil is_written is_constant is_param same"),
	shape = set("kind key value params results param_slots result_slots silent is_written is_exported parameter is_any is_table "
		.. "nparams nresults is_defined any_number endless want is_counted is_widened has_place same takes_rest"),
}

local reader  -- the file that is being checked
local is_sealed = setmetatable({}, { __mode = "k" })

local function look_inside()
	if reader then
		reader.has_looked = true
	end
end

local function refuse_change(_, key)
	error("'" .. tostring(key) .. "' of a file that is done can't change", 2)
end

local function gate(object, what)
	local public, hidden = PUBLIC[what], {}
	for key, value in pairs(object) do
		if not public[key] then
			hidden[key] = value
		end
	end
	for key in pairs(hidden) do
		object[key] = nil
	end
	is_sealed[object] = true
	setmetatable(object, {
		__index = function(_, key)
			if not public[key] then
				look_inside()
				return hidden[key]
			end
		end,
		__newindex = refuse_change,
	})
end

-- Stands for a file in what is of it. Otherwise all that a file exports would belong to each of its types, also for a
-- file that only knows one of these by an `extends`.
local function origin_of(file)
	local origin = { path = file.path }
	is_sealed[origin] = true
	return setmetatable(origin, {
		__index = function(_, key)
			look_inside()
			return file[key]
		end,
		__newindex = refuse_change,
	})
end

function seal.reading(file, body, ...)
	local outer = reader
	reader = file
	body(...)
	reader = outer
end

function seal.has_looked()
	return reader and reader.has_looked
end

local function root(slot)
	while slot.same do
		slot = slot.same
	end
	return slot
end

function seal.file(file, give)
	local seal_thing, seal_type
	local seen, origin = {}, origin_of(file)

	local function is_new(object)
		if not object or seen[object] or is_sealed[object] then
			return false
		end
		seen[object] = true
		return true
	end

	local function seal_slots(list)
		if is_new(list) then
			for index, slot in ipairs(list) do
				slot = root(slot)
				list[index] = slot
				if not is_sealed[slot] then
					gate(slot, "slot")
				end
			end
		end
	end

	function seal_type(found)
		if not is_new(found) then
			return
		end
		local kind = found.kind
		if kind == "Optional" then
			seal_type(found.of)
		elseif kind == "Map" then
			seal_type(found.key)
			seal_type(found.value)
		elseif kind == "Function" then
			for _, list in ipairs({ found.params, found.results }) do
				for _, inner in ipairs(list) do
					seal_type(inner)
				end
			end
			if found.slots then
				seal_slots(found.slots.params)
				seal_slots(found.slots.results)
			end
		elseif kind == "Parameter" then
			gate(found, "parameter")
		elseif kind == "Named" or kind == "OneOf" then
			if found.stands_for then
				setmetatable(found, nil)
				found.keys, found.parts = found.stands_for.keys, found.stands_for.parts
				seal_type(found.stands_for)
			end
			gate(found, "named")
			for _, case in ipairs(found.cases or {}) do
				seal_type(case)
			end
			for _, part in pairs(found.parts or {}) do
				if not is_sealed[part] then
					seal_type(part.type)
					gate(part, "part")
				end
			end
			seal_thing(found.made)
		end
	end

	local function seal_unknown(one)
		if not one or is_sealed[one] then
			return
		end
		gate(one, "unknown")
		seal_type(one.name)
		local shape = one.shape
		if not is_sealed[shape] then
			gate(shape, "shape")
			seal_unknown(shape.key)
			seal_unknown(shape.value)
			for _, list in ipairs({ shape.params or {}, shape.results or {} }) do
				for _, part in ipairs(list) do
					seal_unknown(part)
				end
			end
			seal_slots(shape.param_slots)
			seal_slots(shape.result_slots)
		end
	end

	local function seal_state(state)
		if state then
			seal_unknown(state.one)
			seal_unknown(state.bound)
			seal_thing(state.thing)
		end
	end

	local function seal_atom(atom)
		if atom and is_new(atom) then
			seal_type(atom.type)
			seal_type(atom.none)
		end
	end

	-- A definition, an entry or a table of locals.lua.
	function seal_thing(thing)
		if not thing or thing.kind == "library" or is_sealed[thing] then
			return
		elseif thing.kind == "table" then
			local field_types = {}
			for _, key in ipairs(thing.class and thing.fields or {}) do
				field_types[key] = give.field(thing, key)
			end
			thing.field_types, thing.file = field_types, origin
			gate(thing, "table")
			for _, key in ipairs(thing.order) do
				seal_thing(thing.entries[key])
			end
			for _, one in pairs(field_types) do
				seal_unknown(one)
			end
			seal_atom(thing.id_var)
			seal_type(thing.type)
			return
		end
		thing.found, thing.file = give.state(thing), thing.file and origin
		gate(thing, "thing")
		seal_state(thing.found)
		seal_type(thing.whole)
		for _, param in ipairs(thing.type_params or {}) do
			seal_type(param)
		end
		seal_atom(thing.var)
		seal_thing(thing.table)
		local binding = thing.binding
		if binding then
			gate(binding, "binding")
			seal_thing(binding.thing)
			seal_atom(binding.atom)
			seal_type(binding.type)
		end
	end

	file.offer = give.offer()
	gate(file, "file")
	for _, one in ipairs(file.named) do
		seal_type(one.type)
	end
	for _, one in ipairs(file.extending) do
		seal_type(one.from)
		seal_type(one.to)
	end
	for _, list in ipairs({ file.wrapped, file.compared, file.handed_on }) do
		for _, one in ipairs(list) do
			seal_type(one.type)
			if not is_sealed[one] then
				gate(one, "mention")
			end
		end
	end
	seal_thing(file.offer.thing)
	seal_unknown(file.offer.one)
	seal_thing(file.export.thing)
	seal_atom(file.export.atom)
	seal_type(file.export.type)
end

function seal.same(a, b)
	local other, back = {}, {}
	local waiting = { { a, b } }
	while #waiting > 0 do
		local pair = table.remove(waiting)
		a, b = pair[1], pair[2]
		other[a], back[b] = b, a
		local function is_same(one, two)
			if type(one) ~= "table" or type(two) ~= "table" then
				return one == two
			elseif other[one] or back[two] then
				return other[one] == two and back[two] == one
			end
			other[one], back[two] = two, one
			if one ~= two then
				waiting[#waiting + 1] = { one, two }
			end
			return true
		end
		for key, value in pairs(a) do
			if not is_same(value, rawget(b, key)) then
				return false
			end
		end
		for key in pairs(b) do
			if rawget(a, key) == nil then
				return false
			end
		end
	end
	return true
end

return seal

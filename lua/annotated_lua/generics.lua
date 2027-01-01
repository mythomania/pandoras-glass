-- Declared types with parameters: `function Signal(T) return { get = Function({}, { T }) } end` is a constructor, and
-- `Signal(Number)` what it gives for a type.
--
-- constructor { kind = "constructor", name, file, params: a param each, body?: what it returns, made of them; is_table,
--   parents, parents_from: as a declared table has them, made of its params, ... }
-- A table that it gives stays `Signal(Number)`: a declared type, with `constructor` and `args`, whose fields are only made
-- when something asks for them. Everything else that it gives is spelled out, as a function is. A function and a OneOf still
-- have `constructor` and `args`, so that they can be written as they were in errors.
--
-- What a program can reach of a type is finite: a type may contain itself, but only with parameters that don't grow (no
-- expansive cycles, ECMA-335 II.9.2; Kennedy and Pierce 2007 on why comparing them ends then).
--
-- generics(state, types) adds to types:
--   constructor(name, params, is_table), param(name, level); not_nil(param): it, once it was tested for nil
--   finish(constructor, body) -> false if it contains itself with parameters that grow, and what it contains
--   apply(constructor, args) -> the type
--   uses(constructor) -> { out?, in?, way... }[]: for each parameter, whether values of it come out of the type or go into it, and in which ways, see there
--   with_params(type, params): with others in place of its params, { [param] = type }. wrong(): after an error
--   add_parent(constructor, parent, path) -> as finish. parent_at(type, index) -> that of `Signal(Number)`
--   For interface.lua: applied(constructor, args): apply, for a table. begin_constructor(into, name, file, is_table): makes
--     that one of the table. lead(param, goes): see note
local deep = require("annotated_lua.deep")
local in_order = require("annotated_lua.in_order")
local readonly = require("annotated_lua.readonly")

-- How many types one can be made of, all in all.
local MOST_PARTS = 1000

return function(state, types)
	function types.param(name, level)
		return { kind = "param", name = name, level = level or 0 }
	end
	function types.not_nil(param)
		param.present = param.present or { kind = "param", name = param.name, level = param.level, of = param }
		return param.present
	end

	-- made: { [the args as text] = type }, so that the same args give the same type. waiting: the types that were asked for
	-- before there was a body
	function types.constructor(name, params, is_table)
		return { kind = "constructor", name = name, params = params, is_table = is_table, waiting = {},
			made = setmetatable({}, { __mode = "v" }) }
	end
	function types.begin_constructor(into, name, file, is_table)
		into.kind, into.name, into.file, into.is_table = "constructor", name, file or nil, is_table or nil
		into.made = setmetatable({}, { __mode = "v" })
	end

	local ids, last_id = setmetatable({}, { __mode = "k" }), 0
	local function id_of(type)
		if not ids[type] then
			last_id = last_id + 1
			ids[type] = last_id
		end
		return ids[type]
	end

	-- What a type that is made of the params of a constructor is for these args.
	local function substitute(type, constructor, args)
		local copies = {}
		for index, param in ipairs(constructor.params) do
			copies[param] = args[index]
		end
		return types.instantiate({ kind = "poly", level = math.huge, body = type }, copies)
	end

	function types.with_params(type, params)
		return types.instantiate({ kind = "poly", level = math.huge, body = type }, params)
	end
	function types.wrong()
		local type = types.var()
		types.give_up(type)
		return type
	end

	local LAZY = { __index = function(type, key)
		if key == "order" then
			return type.constructor.body.order
		elseif key ~= "fields" then
			return nil
		end
		local fields = {}
		for name, entry in in_order(type.constructor.body.fields) do
			local one = { tag = entry.tag, is_method = entry.is_method, self_label = entry.self_label }
			one.get = substitute(entry.get, type.constructor, type.args)
			one.set = entry.set and one.get
			fields[name] = one
		end
		type.fields = fields
		return fields
	end }

	-- Gives a OneOf or a function the name that it is written with.
	local function with_name(type, constructor, args)
		local kind = constructor.body.kind
		if kind == "function" and not constructor.body.declared then
			local result = {}
			for key, value in pairs(type) do
				result[key] = not types.NOT_COPIED[key] and value or nil
			end
			result.declared = true
			type = result
		elseif kind == "union" and type.kind == "union" then
			local union = types.new_union(constructor.name, constructor.name)
			types.finish_union(union, type)
			type = union
		else
			return type
		end
		type.name, type.constructor, type.args, type.file = constructor.name, constructor, args, constructor.file
		return type
	end

	local depth, parts = 0, 0
	-- placeholder: a union that stands for it where it contains itself
	local spell_out = deep(function(constructor, args, placeholder)
		depth, parts = depth + 1, depth == 0 and 1 or parts + 1
		local result
		if parts > MOST_PARTS then
			state.is_too_large = true
			result = types.var()
		else
			result = with_name(substitute(constructor.body, constructor, args), constructor, args)
		end
		types.finish_union(placeholder, result)
		depth = depth - 1
		return result
	end)

	local function key_of(args)
		local names = {}
		for index, one in ipairs(args) do
			names[index] = id_of(one)
		end
		return table.concat(names, " ")
	end
	function types.applied(constructor, args)
		local key = key_of(args)
		local found = constructor.made[key] or setmetatable({ kind = "table", declared = true, name = constructor.name,
			file = constructor.file, constructor = constructor, args = args }, LAZY)
		constructor.made[key] = found
		return found
	end
	function types.apply(constructor, args)
		if constructor.is_wrong then
			return types.wrong()
		elseif constructor.is_table then
			return types.applied(constructor, args)
		end
		local key = key_of(args)
		local found = constructor.made[key]
		if found then
			return found
		end
		found = types.new_union(constructor.name, constructor.name)
		found.constructor, found.args, found.file = constructor, args, constructor.file
		constructor.made[key] = found
		if constructor.body then
			found = spell_out(constructor, args, found)
		else
			constructor.waiting[#constructor.waiting + 1] = { union = found, key = key }
		end
		constructor.made[key] = found
		return found
	end

	-- Calls visit(type) for each `Signal(...)` in a type, also in the parameters of another.
	local function each_use(type, visit)
		local seen, walk = {}, nil
		walk = deep(function(one)
			if seen[one] then
				return
			end
			seen[one] = true
			if one.args then
				visit(one)
				for _, arg in ipairs(one.args) do
					walk(arg)
				end
			else
				types.each_part(one, walk)
			end
		end)
		walk(type)
	end
	local function each_field(constructor, visit)
		local body = constructor.body
		if constructor.is_table then
			for _, entry in in_order(body.fields) do
				visit(entry.get, false)
				if entry.set then
					visit(entry.set, true)
				end
			end
		else
			visit(body, false)
		end
	end
	local function params_in(type, visit)
		local seen, walk = {}, nil
		walk = deep(function(one)
			if seen[one] then
				return
			elseif one.kind == "param" then
				visit(one)
			end
			seen[one] = true
			for _, arg in ipairs(one.args or {}) do
				walk(arg)
			end
			if not one.args then
				types.each_part(one, walk)
			end
		end)
		walk(type)
	end

	-- param.goes = { { to = the param that it is given for, use, grows, from? } }: where a param goes when a type is spelled out.
	-- grows: only as a part of what is given. from: the file that says so, if it isn't that of the param
	local has_growth = false
	function types.lead(param, goes)
		param.goes, has_growth = param.goes or {}, has_growth or goes.grows
		table.insert(param.goes, goes)
	end
	local function note(type, from)
		each_use(type, function(use)
			for index, arg in ipairs(use.args) do
				params_in(arg, function(param)
					local goes = { to = use.constructor.params[index], use = use, grows = arg ~= param, from = from }
					types.lead(param, goes)
					if from then
						state.extended[#state.extended + 1] = { param = param, goes = goes }
					end
				end)
			end
		end)
	end
	-- Where a param goes by what this file knows of.
	local function goes_of(param)
		local list = {}
		for _, one in ipairs(param.goes or {}) do
			list[#list + 1] = (not one.from or state.known_files[one.from]) and one or nil
		end
		return list
	end
	local function leads_to(from, to, seen)
		if from == to then
			return true
		end
		seen[from] = true
		for _, one in ipairs(goes_of(from)) do
			if not seen[one.to] and leads_to(one.to, to, seen) then
				return true
			end
		end
		return false
	end
	-- The first use on a circle of params on which one grows, or nil. Each circle is found by its last constructor.
	local function growing(constructor)
		local waiting, seen = has_growth and { unpack(constructor.params) } or {}, {}
		for _, param in ipairs(waiting) do
			for _, one in ipairs(not seen[param] and goes_of(param) or {}) do
				if one.grows and leads_to(one.to, param, {}) then
					return one.use
				end
				waiting[#waiting + 1] = one.to
			end
			seen[param] = true
		end
	end

	function types.finish(constructor, body)
		constructor.body = body
		each_field(constructor, function(type) note(type) end)
		local use = growing(constructor)
		constructor.is_wrong = use ~= nil
		for _, one in ipairs(constructor.waiting) do
			if use then
				types.finish_union(one.union, types.apply(constructor, one.union.args))
			else
				constructor.made[one.key] = spell_out(constructor, one.union.args, one.union)
			end
		end
		constructor.waiting = nil
		return use == nil, use
	end

	-- For each parameter, all ways in which values of it come out of the type or go into it, each once:
	--   { is_in?, is_data?, is_set?, by?, only_if? }
	--   is_in: they go in. is_data: they are reached without calling a function, so that they are readonly if the whole is. A T that a function gives is what it always is.
	--   by: a label that they are readonly by. is_set: only if the whole can be changed. only_if: only if this label gets changeable
	function types.uses(constructor)
		if constructor.uses then
			return constructor.uses
		end
		-- All that it is made of, as they can be made of each other.
		local all, found, has_changed = {}, {}, false
		local function add_way(uses, is_in, is_data, is_set, by, only_if)
			local id = (is_in and "i" or "") .. (is_data and "d" or "") .. (is_set and "s" or "") .. "/" .. (by or "") .. "/" .. (only_if or "")
			if not uses.known[id] then
				uses.known[id], has_changed = true, true
				uses[#uses + 1] = { is_in = is_in, is_data = is_data, is_set = is_set, by = by, only_if = only_if }
			end
		end
		local function uses_of(one)
			if one.uses then
				return one.uses
			elseif not found[one] then
				found[one], all[#all + 1] = {}, one
				for index = 1, #one.params do
					found[one][index] = { known = {} }
				end
			end
			return found[one]
		end
		local function look(one)
			local seen, place, walk = {}, {}, nil
			for index, param in ipairs(one.params) do
				place[param] = found[one][index]
			end
			walk = deep(function(type, is_in, is_data, is_set, by, only_if)
				local id = (is_in and "i" or "") .. (is_data and "d" or "") .. (is_set and "s" or "") .. "/" .. (by or "") .. "/" .. (only_if or "")
				seen[id] = seen[id] or {}
				if only_if == readonly.ALWAYS or seen[id][type] then
					return
				end
				seen[id][type] = true
				if place[type] then
					add_way(place[type], is_in, is_data, is_set, by, only_if)
				elseif type.view_of or type.viewed then
					walk(type.view_of or type.viewed, is_in, is_data, is_set, readonly.join(by, not readonly.is_changeable(type.readonly_by) and type.readonly_by or nil), only_if)
				elseif type.args then
					for index, uses in ipairs(uses_of(type.constructor)) do
						-- It grows while it is read, if this is a part of itself.
						for position = 1, #uses do
							local way = uses[position]
							walk(type.args[index], is_in ~= way.is_in, is_data and way.is_data, is_set or is_data and way.is_set, readonly.join(way.is_data and by or nil, way.by),
								readonly.join(only_if, readonly.join(way.only_if, way.is_set and by or nil)))
						end
					end
				elseif type.kind == "table" then
					types.each_part(type, function(part, flips)
						if flips then
							walk(part, not is_in, false, is_set or is_data, nil, readonly.join(only_if, by))
						else
							walk(part, is_in, is_data, is_set, by, only_if)
						end
					end)
				elseif type.kind == "function" then
					types.each_part(type, function(part, flips)
						walk(part, is_in ~= flips, false, is_set, nil, only_if)
					end)
				else
					types.each_part(type, function(part, flips)
						walk(part, is_in ~= flips, is_data, is_set, by, only_if)
					end)
				end
			end)
			if not one.is_table then
				return walk(one.body, false, true, false, nil, nil)
			end
			for _, entry in in_order(one.body.fields) do
				walk(entry.get, false, true, false, nil, nil)
				if entry.set then
					walk(entry.set, true, false, true, nil, nil)
				end
			end
		end
		-- One that isn't used, as in `function Id(T) return { number = Number } end`, only tells types apart. It is as if it came out. Known first, as what contains it depends on it.
		local function add_unused(one)
			local is_used = {}
			each_field(one, function(type)
				params_in(type, function(param) is_used[param] = true end)
			end)
			for index, param in ipairs(one.params) do
				if not is_used[param] then
					add_way(found[one][index], false, true, false, nil, nil)
				end
			end
		end
		uses_of(constructor)
		local is_first = true
		repeat
			has_changed = false
			-- What the others are made of comes later in the list.
			local index = 1
			while all[index] do
				if not all[index].body then
					-- It is still being read, so nothing is compared yet.
					local either = {}
					for position = 1, #constructor.params do
						either[position] = { { is_in = false, is_data = true }, { is_in = true }, out = true, ["in"] = true }
					end
					return either
				end
				if is_first then
					add_unused(all[index])
				end
				look(all[index])
				index = index + 1
			end
			is_first = false
			for position = #all, 1, -1 do
				look(all[position])
			end
		until not has_changed
		for _, one in ipairs(all) do
			for _, uses in ipairs(found[one]) do
				if #uses == 0 then
					-- One that is only handed around in a circle isn't used either.
					uses[1] = { is_in = false, is_data = true }
				end
				uses.known = nil
				-- What comes out first: an error is about that, if both are wrong.
				table.sort(uses, function(first, second) return not first.is_in and second.is_in end)
				for _, way in ipairs(uses) do
					uses[way.is_in and "in" or "out"] = true
				end
			end
			one.uses = found[one]
		end
		return constructor.uses
	end

	function types.add_parent(constructor, parent, path)
		note(parent, constructor.file ~= path and path or nil)
		local use = growing(constructor)
		if use then
			return false, use
		end
		types.extend(constructor, parent, path)
		return true
	end
	function types.parent_at(type, index)
		return substitute(type.constructor.parents[index], type.constructor, type.args)
	end
end

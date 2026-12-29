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
--   uses(constructor) -> { out?, in? }[]: for each parameter, whether values of it come out of the type or go into it
--   with_params(type, params): with others in place of its params, { [param] = type }. wrong(): after an error
--   add_parent(constructor, parent, path) -> as finish. parent_at(type, index) -> that of `Signal(Number)`
--   For interface.lua: applied(constructor, args): apply, for a table. begin_constructor(into, name, file, is_table): makes
--     that one of the table. lead(param, goes): see note
local deep = require("annotated_lua.deep")
local in_order = require("annotated_lua.in_order")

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
			local one = { tag = entry.tag, is_method = entry.is_method }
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

	function types.uses(constructor)
		if constructor.uses then
			return constructor.uses
		end
		-- All that it is made of, as they can be made of each other.
		local all, found = { constructor }, { [constructor] = {} }
		for _, one in ipairs(all) do
			if not one.body then
				-- It is still being read, so nothing is compared yet.
				local either = {}
				for index = 1, #constructor.params do
					either[index] = { out = true, ["in"] = true }
				end
				return either
			end
			-- One that isn't used, as in `function Id(T) return { number = Number } end`, only tells types apart. It is as if it
			-- came out.
			local is_used = {}
			each_field(one, function(type)
				params_in(type, function(param)
					is_used[param] = true
				end)
			end)
			for index, param in ipairs(one.params) do
				found[one][index] = { out = not is_used[param] or nil }
			end
			each_field(one, function(type)
				each_use(type, function(use)
					if not found[use.constructor] then
						found[use.constructor] = {}
						all[#all + 1] = use.constructor
					end
				end)
			end)
		end
		local has_changed
		local function look(one)
			local seen, walk = { [true] = {}, [false] = {} }, nil
			local place = {}
			for index, param in ipairs(one.params) do
				place[param] = found[one][index]
			end
			walk = deep(function(type, is_in)
				if seen[is_in][type] then
					return
				end
				seen[is_in][type] = true
				local way = is_in and "in" or "out"
				if place[type] and not place[type][way] then
					place[type][way], has_changed = true, true
				end
				for index, uses in ipairs(found[type.constructor] or {}) do
					if uses.out then
						walk(type.args[index], is_in)
					end
					if uses["in"] then
						walk(type.args[index], not is_in)
					end
				end
				if not type.args then
					types.each_part(type, function(part, flips)
						walk(part, is_in ~= flips)
					end)
				end
			end)
			each_field(one, walk)
		end
		repeat
			has_changed = false
			-- What the others are made of comes later in the list.
			for index = #all, 1, -1 do
				look(all[index])
			end
		until not has_changed
		for one, all_uses in pairs(found) do
			-- One that is only handed around in a circle isn't used either.
			for _, uses in ipairs(all_uses) do
				uses.out = uses.out or not uses["in"]
			end
			one.uses = all_uses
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

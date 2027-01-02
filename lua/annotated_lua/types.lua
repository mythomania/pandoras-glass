-- The types and the constraints between them: `constrain`, levels and instantiation of Parreaux's Simple-sub ("The Simple
-- Essence of Algebraic Subtyping", ICFP 2020), with what Lua needs besides. What isn't in the paper has its source here:
--
--   level adjustment instead of extrusion (Rémy 1992): a table has an identity, so it can't be copied to a lower level
--   fields and entries that are read as one type and written as another (Reynolds 1988; for MLsub, Dolan's thesis)
--   unions in a demand, of types that are told apart by their kind or name, as datatypes are in MLsub
--   "split", a conditional constraint (Aiken, Wimmers, Lakshman 1994; Pottier 2000): what a test makes of a type
--   types that are equal by name, with declared subtyping, as in most languages with classes; those with parameters are
--     compared by the variance of each one (Emir, Kennedy, Russo and Yu, ECOOP 2006), see generics.lua
--   "ordered", the overloading of `<`, as `Ord` in Haskell or the equality types of SML
--
-- A type is a table with a `kind`:
--   var       { level, lower, upper, lower_from, upper_from }: as in the paper. lower_from[i], upper_from[i]: the site
--             that lower[i], upper[i] comes from. origin?: the site that all in it comes from, whatever was before.
--             Bounds are added to what `types.grow` gives, see NONE
--             is_settled: nothing more can arrive in it
--             closed: of a finished file, see closing.lua. A table has it, too. Its level only counts for the schemes of its
--             own file: anywhere else there is one of it. of: { table, key } if it is the type of
--             a field, or of any item without a key; or { node, name } of a parameter
--             packs, items: of one that is the `rest` of a pack, see types.tail. items[i]: what is at the place i of it
--   prim      { name, plain? }: Number, String or Boolean. plain: which of them it is at runtime; one of the library that only has
--             a name has none. declared, file, parents, parents_from: of a named one such as `SongName = String`, as those of a table
--   literal   { value, base }: one string or boolean
--   stored    { of }: in a demand. What `is` makes a named prim of: one already, or what is the same at runtime
--   nil, top                                              some     in a demand: anything but nil
--   none      in a demand: nil, or what a function gives whose type states no results
--   function  { params = pack, results = pack, ... }. direct, sites: of a call, its site and those of the arguments. is_loop:
--             it is that of a `for`, which ends when the first result is nil. site:
--             of a function, where it is. forms, facts, is_library: of a library function, see library.lua
--             name, declared, parents, parents_from: as those of a table, of a declared one. made_for: the declared type that
--             an annotation or the place gives to one that is written there. is_argument: it is written as one, so it is of the first
--             declared type that it is used as
--   union     { members, name? }. name: of one from an annotation, which can contain itself
--   table     see below
--   poly      { level, body }: the scheme of the paper; variables above `level` are generic
--   param     { name, level }: the T of an annotation, a type that nothing is known of. It may not get into a variable of a
--             lower level, which lives longer than one call: a skolem constant. of?: the param that this is without nil
--   split     { test, yes, no }: in a demand. What passes the test has to fit `yes`, what doesn't `no`
--   ordered   { level, base? }: in a demand. Numbers only or strings only
--   handled   { key, is_impossible? }: in a demand. No case of a OneOf, told apart by `key`, may arrive, or nothing at all
-- constructor, args: of a declared table, a named union or a function, if it is `Signal(Number)`: see generics.lua
-- pack: a list of types, and `rest`?: the type of any number of further ones. sure?: so many of the values are there; the
--   others may be missing, rather than be nil. is_stated: it is from an annotation. is_partial: as parameters, there can be
--   more that it doesn't tell of. is_exact: as results, there are none but these and those of `rest`. is_never: the
--   function doesn't return. As results, for a loop, which ends when the first is nil: present: the pack that they are unless
--   it is, so with those a union of tuples. are_together: unless it is, none is nil. lines: packs, of a function that states several ways to return: it gives
--   what one of them says, see lines.lua
--
-- table { fields = { [key] = entry }, index?, ... }. An entry has `get`, the type that is read, and `set`, what may be
-- written, or no `set` if nothing may. A value has both, a demand usually one, or `call`: a
-- function that is called as a method, without its `self`; captures: the site that patterns.lua wants, if it is one of
-- String. index = { key = entry, value = entry }:
-- what can be read and written with any key. What is read by `index` may always be missing, so its `get` leaves out nil.
--   declared: a type with a `name` from an annotation. parents: the types it extends, parents_from: the
--     files that say so. is_interface: it is declared as code, see declared_interfaces.lua. is_data: `is_data_type` says that it isn't one
--   open: made by a table literal, or the instances of a class. It has an identity and gets fields as they are used.
--     level: of the place where it is made. frame, branch: the function and the branch that make it, for walk.lua;
--     frame.is_left: that is done
--     bound: the declared type that an annotation or the place of the literal gives it
--     A field that is set after the literal has a `value`, its type where it surely is set (assigned.lua). set_at: the
--     site that sets it. definition: of a function, see definitions.lua. declared_as:
--     the type that an `is` further down gives the field. completed: the site where the table is first used
--     for more than its fields. From there on it has all of them, as `self` in an initializer of Swift; later: the
--     functions that are defined in it further down, by name. is_unread: surely nothing else has the type of an entry
--   library: of the tables of Lua's library, as "string", and of what the methods of strings are read of
--   shape: "list", "map" or "set", if it is a List, Map or Set of an annotation. file: that declares it or makes it
--   copy_of: what it was instantiated from, for javascript/proof.lua. One that a declared type is made of has none.
--   instances: on a class, the type of its instances; class: on that one, the class. literals: what instances are made of
-- optional: of any type, its Optional
-- is_finished: of a function or a poly of a finished file, see closing.lua
--
-- What `state` has for the file that is being checked. Nothing of it outlives that file, so no file changes what is found in
-- one that doesn't require it:
--   compared: { [lhs] = { [rhs] = true, or the site of an error } }, see compare_once. passed: { [lhs] = { [rhs] = true } }, see is_passed
--   lent: { [function] = type }: what `made_for` of functions of other files is in this one
--   extended: { type, parent }[] and { param, goes }[]: what it has added to types of other files
--   created_types: { [type] = true }: the declared types and classes that it creates objects of
--   known_files: { [path] = true }: this file, and those that it requires, also through others, that add something to types of
--     other files
local deep = require("annotated_lua.deep")
local in_order = require("annotated_lua.in_order")
local new_generics = require("annotated_lua.generics")
local new_lines = require("annotated_lua.lines")
local readonly = require("annotated_lua.readonly")

-- The bounds of every variable that has none yet, and what it has seen: most never get any. `types.grow` gives a
-- variable its own before one is added; whoever adds one without it fails here.
local NONE = setmetatable({}, { __newindex = function()
	error("a bound was added to a variable without types.grow")
end })

-- MMDEF in lj_obj.h of LuaJIT, and what its library looks up by name.
local METAMETHODS = {}
for name in ([[index newindex gc mode eq len lt le concat call add sub mul div mod pow unm metatable tostring new
	pairs ipairs]]):gmatch("%a+") do
	METAMETHODS["__" .. name] = true
end

return function(state)
	local types, lines = {}, nil

	types.NUMBER = { kind = "prim", name = "Number", plain = "Number" }
	types.STRING = { kind = "prim", name = "String", plain = "String" }
	types.BOOLEAN = { kind = "prim", name = "Boolean", plain = "Boolean" }
	types.NIL = { kind = "nil" }
	types.TOP = { kind = "top" }
	-- What a function gives whose type states no results, and what it gets after the parameters that its type states.
	types.UNKNOWN = { kind = "top", unstated = "result" }
	local UNKNOWN_ARGUMENT = { kind = "top", unstated = "argument" }
	-- In a demand: nothing may arrive.
	local NOTHING = { kind = "nothing" }
	types.SOME = { kind = "some" }
	types.NONE = { kind = "none" }
	-- In a demand: whoever has the value may change it. What a method gets that changes what it is called on. readonly_by?: only if that gets changeable
	types.CHANGED = { kind = "changed" }
	types.ONCE = { types.CHANGED, types.NUMBER, types.STRING, types.BOOLEAN, types.NIL, types.TOP, types.UNKNOWN, UNKNOWN_ARGUMENT, NOTHING,
		types.SOME, types.NONE }
	local NUMBER, STRING, BOOLEAN, NIL = types.NUMBER, types.STRING, types.BOOLEAN, types.NIL
	local IS_NIL = { kind = "nil" }
	local PLAIN = { Number = NUMBER, String = STRING, Boolean = BOOLEAN }

	-- { [name] = type }: those that lua_library.lua declares, which every file can name
	types.provided = {}

	local literals = {}
	function types.literal(value)
		if type(value) == "number" then
			return NUMBER
		end
		if not literals[value] then
			literals[value] = { kind = "literal", value = value, base = type(value) == "string" and STRING or BOOLEAN }
		end
		return literals[value]
	end
	local literal = types.literal

	function types.var(level)
		return { kind = "var", level = level or state.level, lower = NONE, upper = NONE, lower_from = NONE, upper_from = NONE,
			seen_lower = NONE, seen_upper = NONE }
	end
	local var = types.var
	-- var[key], where a bound can be added: its own from now on.
	function types.grow(var, key)
		local found = var[key]
		if found == NONE then
			found = {}
			var[key] = found
		end
		return found
	end
	local grow = types.grow

	function types.union(list)
		local members, seen = {}, {}
		for _, member in ipairs(list) do
			for _, one in ipairs(member.kind == "union" and member.members or { member }) do
				if not seen[one] then
					seen[one] = true
					members[#members + 1] = one
				end
			end
		end
		return #members == 1 and members[1] or { kind = "union", members = members }
	end

	-- Each type has one Optional, so that it is recognized when it comes again. Its `base` is the type.
	function types.optional(type)
		if type == NIL or type.kind == "top" then
			return type
		elseif not type.optional then
			local is_named = type.kind == "union" and type.name
			type.optional = is_named and types.new_union("Optional(" .. type.name .. ")", type.of) or types.union({ type, NIL })
			type.optional.base = type
			if is_named and not type.unfinished then
				types.finish_union(type, type)
			end
		end
		return type.optional
	end
	-- Which fields a copy of a type doesn't have.
	types.NOT_COPIED = { adjusted = true, optional = true, is_finished = true, closed = true, views = true }

	-- A declared OneOf whose cases aren't known yet, as they can contain it. finish_union(union, type): it is that type.
	-- name: how it is written; of: the declared name in that
	function types.new_union(name, of)
		return { kind = "union", members = {}, name = name, of = of, unfinished = true }
	end
	function types.finish_union(union, type)
		union.members, union.unfinished = type.kind == "union" and type.members or { type }, nil
		local waiting = union.waiting_views
		union.waiting_views = nil
		for _, one in ipairs(waiting or {}) do
			local members = {}
			for index, member in ipairs(union.members) do
				members[index] = types.view(member, one.label)
			end
			types.finish_union(one.union, types.union(members))
		end
		if union.optional then
			types.finish_union(union.optional, types.union({ type, NIL }))
		end
	end
	local optional = types.optional

	local constrain, at

	-- Views -------------------------------------------------------------------------------------------------------------

	-- A readonly view of a table type is { kind = "table", view_of = the type, readonly_by = the label that makes it so, see readonly.lua }. It is the same type by name and
	-- identity: only what comes out of it is a view too, and nothing can be set in it.
	local SAME = { name = true, declared = true, file = true, node = true, label = true, class_name = true, order = true, class = true, shape = true, literals = true }
	local VIEW = { __index = function(view, key)
		local base = view.view_of
		if SAME[key] then
			return base[key]
		elseif key == "fields" and not base.declared then
			return base.fields
		elseif key == "fields" then
			local fields = {}
			for name, entry in in_order(base.fields) do
				fields[name] = { get = types.view(entry.get, view.readonly_by), tag = entry.tag, is_method = entry.is_method, self_label = entry.self_label }
			end
			view.fields = fields
			return fields
		elseif key == "index" and base.index then
			local index = base.index
			local seen = types.view(index.key.get, view.readonly_by)
			view.index = { key = { get = seen, set = seen }, value = { get = types.view(index.value.get, view.readonly_by) } }
			return view.index
		end
	end }
	local WEAK = { __mode = "v" }
	-- The view of a table that is none yet.
	function types.make_view(base, label)
		base.views = base.views or setmetatable({}, WEAK)
		local view = base.views[label] or setmetatable({ kind = "table", view_of = base, readonly_by = label }, VIEW)
		base.views[label] = view
		return view
	end
	-- What a type is without its view, and what makes it readonly, or nil if it can be changed.
	local function unview(type)
		local base = type.view_of
		if not base then
			return type, nil
		end
		return base, not readonly.is_changeable(type.readonly_by) and type.readonly_by or nil
	end
	types.unview = unview

	-- What comes out of something readonly. Calling a function in it isn't changing it, and what a T is only the caller knows.
	function types.view(type, label)
		local kind = type.kind
		if type.is_wrong or readonly.is_changeable(label) then
			return type
		elseif kind == "table" then
			local base, own = unview(type)
			return own == label and type or types.make_view(base, readonly.join(own, label))
		elseif kind == "union" then
			return types.view_union(type, label)
		elseif kind == "var" then
			local yes = types.split(type, { kind = "readonly", name = label }, state.site)
			yes.of = yes.of or type.of
			-- For `expected`: what is demanded of the whole is no demand of its view, but says what it is.
			yes.view_from = type
			return yes
		end
		return type
	end
	function types.view_union(type, label)
		if type.viewed then
			return types.view_union(type.viewed, readonly.join(type.readonly_by, label))
		elseif type.views and type.views[label] then
			return type.views[label]
		elseif type.base then
			return optional(types.view(type.base, label))
		end
		type.views = type.views or setmetatable({}, WEAK)
		local union = type.name and types.new_union(type.name, type.of) or nil
		type.views[label] = union
		if union then
			-- It is made anew from that where a T in it gets a type.
			union.viewed, union.readonly_by = type, label
		end
		if type.unfinished then
			type.waiting_views = type.waiting_views or {}
			type.waiting_views[#type.waiting_views + 1] = { union = union, label = label }
			return union
		end
		local members, is_same = {}, true
		for index, member in ipairs(type.members) do
			members[index] = types.view(member, label)
			is_same = is_same and members[index] == member
		end
		if union then
			types.finish_union(union, types.union(members))
		end
		local view = union or is_same and type or types.union(members)
		type.views[label] = view
		return view
	end
	-- What a value is that is of either type, if they only differ in what makes them readonly: then it can be changed if both can; or nil.
	function types.same(first, second)
		if first == second then
			return first
		end
		local base, other = first.view_of or first.viewed or first, second.view_of or second.viewed or second
		if base ~= other then
			return nil
		end
		return types.view(types.view(base, first.readonly_by), second.readonly_by)
	end
	-- In a demand: what a readonly place takes. What a variable gets there it is.
	local function as_demand(type, label)
		return type.kind == "var" and type or types.view(type, label)
	end

	-- What only has to hold if a label gets changeable is compared with that label as `state.given`, and a bound that comes from it keeps it: lower_if[i] of lower[i],
	-- upper_if[i] of upper[i].
	local function given(label, run, ...)
		if readonly.is_changeable(label) then
			run(...)
			return
		elseif label == readonly.ALWAYS then
			return
		end
		local before, fail = state.given, state.fail
		state.given = readonly.join(before, label)
		state.fail = function(...)
			types.fail_if(state.given, ...)
		end
		run(...)
		state.given, state.fail = before, fail
	end
	-- An error once a label gets changeable, or now. Then it isn't one of what is being compared any more.
	function types.fail_if(label, ...)
		local site, inside, is_inner, count, found = state.site, state.inside, state.is_inner, select("#", ...), { ... }
		readonly.when(label, function()
			local own_site, own_inside, own_inner = state.site, state.inside, state.is_inner
			state.site, state.inside, state.is_inner = site, inside, is_inner
			state.fail_later(unpack(found, 1, count))
			state.site, state.inside, state.is_inner = own_site, own_inside, own_inner
		end)
	end
	-- Adds a bound at the end of var[key], "lower" or "upper". `from`: its site
	function types.add_bound(var, key, bound, from)
		local bounds = grow(var, key)
		bounds[#bounds + 1], grow(var, key .. "_from")[#bounds + 1] = bound, from
		if state.given then
			local name = key .. "_if"
			var[name] = var[name] or {}
			var[name][#bounds] = state.given
		end
	end
	-- Whether this was seen before, for sure or given what holds now. seen: { [what] = true or { [label] = true } }
	local function is_seen(seen, what)
		local known = seen[what]
		if known == true or known and state.given and known[state.given] then
			return true
		elseif not state.given then
			seen[what] = true
			return false
		end
		known = known or {}
		seen[what], known[state.given] = known, true
		return false
	end

	-- Something of this label gets where it can be changed if `to_label` can be, or for sure without one. how: "write" if it is changed right there, "same" if it is only compared
	-- the other way around, as what is in a table that can be changed has to be of exactly one type, or else "handed"
	local function change(table, label, to_label, how)
		if not label then
			return
		end
		local site, inside, is_inner, is_now = state.site, state.inside, state.is_inner, true
		local node = site.target_node or site.whole or site.node
		readonly.demand(label, readonly.join(state.given, to_label), function()
			if is_now then
				return state.fail("readonly", table, nil, site, site)
			end
			local own_site, own_inside, own_inner = state.site, state.inside, state.is_inner
			state.site, state.inside, state.is_inner = site, inside, is_inner
			state.fail_later("readonly", table, nil, site, site)
			state.site, state.inside, state.is_inner = own_site, own_inside, own_inner
		end, readonly.mode == "infer" and node and { path = site.file, from = node.from, to = node.to, how = state.given and "same" or how } or nil)
		is_now = false
	end

	-- The `rest` of a pack that isn't known yet: a pack variable, as Luau has them for its type packs.
	function types.tail()
		local result = var()
		result.packs, result.items = {}, {}
		return result
	end
	-- There may be nothing at this place of a `rest`, nor after it. Its variable keeps that as `ends`, for what arrives
	-- later.
	local function end_rest(rest, place, to)
		if not rest.packs then
			return rest ~= NIL and constrain(rest, NOTHING, state.site, to)
		elseif rest.ends and rest.ends.place <= place then
			return
		elseif not rest.closed then
			rest.ends = { place = place, to = to }
		end
		for _, one in ipairs(rest.packs) do
			types.end_pack(one.pack, one.count + place, one.from, to)
		end
	end
	function types.end_pack(pack, place, from, to)
		for index = place, #pack do
			constrain(pack[index], NOTHING, from, to)
		end
		if pack.rest then
			end_rest(pack.rest, math.max(1, place - #pack), to)
		end
	end

	-- A pack arrives at such a variable, without the first `count`. site?: where nil comes from if the pack is too short
	function types.add_pack(tail, pack, count, from, site)
		if tail.closed then
			for index = count + 1, #pack do
				constrain(pack[index], at({ rest = tail }, index - count), from, from)
			end
			if pack.rest then
				constrain(pack.rest, tail, from, from)
			end
			return
		end
		tail.packs[#tail.packs + 1] = { pack = pack, count = count, from = from, site = site }
		types.adjust_pack(pack, tail.level)
		for index = count + 1, #pack do
			constrain(pack[index], tail, from, from)
		end
		if pack.rest then
			constrain(pack.rest, tail, from, from)
		end
		for place, item in in_order(tail.items) do
			constrain(at(pack, count + place), item, count + place > #pack and site or from, from)
		end
		if tail.ends then
			types.end_pack(pack, count + tail.ends.place, from, tail.ends.to)
		end
	end

	-- The type that is at a place of a pack.
	function types.at(pack, index)
		local rest, place = pack.rest, index - #pack
		if pack.is_never then
			return var()
		elseif place <= 0 or not rest then
			return pack[index] or NIL
		elseif not rest.packs then
			return optional(rest)
		elseif not rest.items[place] then
			local item = var(rest.level)
			rest.items[place] = item
			for _, one in ipairs(rest.packs) do
				local found = one.count + place
				constrain(at(one.pack, found), item, found > #one.pack and one.site or one.from, one.from)
			end
			item.closed, item.of, item.file, item.found_in = rest.closed, rest.of, rest.file, rest.found_in
		end
		return rest.items[place]
	end
	at = types.at

	-- What `lower` is of `upper`, if it was declared to extend that, directly or in steps, in this file or one that it
	-- requires, as with instances in Haskell; or nil. Of `Signal(Animal)` it is some `Signal(...)`, whose parameters are still
	-- to be compared. Two files can each say one half of a circle. seen: what was looked at
	local function as_parent(lower, upper, seen)
		lower, upper = lower.view_of or lower, upper.view_of or upper
		local source = lower.constructor or lower
		if lower == upper or source == upper.constructor then
			return lower
		end
		seen = seen or {}
		seen[source] = true
		for index, parent in ipairs(source.parents or {}) do
			local from = source.parents_from[index]
			if (from == source.file or state.known_files[from]) and not seen[parent.constructor or parent] then
				local found = as_parent(lower.args and types.parent_at(lower, index) or parent, upper, seen)
				if found then
					return found
				end
			end
		end
		return lower.bound and as_parent(lower.bound, upper, seen)
	end
	types.as_parent = as_parent

	-- type: a declared type, a class or a constructor. path: the file that says so. What the type's own file says comes first,
	-- then the others by their paths, so that it doesn't matter which of them is checked first.
	function types.extend(type, parent, path)
		type.parents, type.parents_from = type.parents or {}, type.parents_from or {}
		local position = #type.parents + 1
		while path ~= type.file and position > 1 and type.parents_from[position - 1] ~= type.file
			and type.parents_from[position - 1] > path do
			position = position - 1
		end
		table.insert(type.parents, position, parent)
		table.insert(type.parents_from, position, path)
	end
	-- Takes one of state.extended back, or adds it once more.
	function types.take_back(one, path)
		local list = one.type and one.type.parents or one.param and one.param.goes
		for index = #list, 1, -1 do
			if one.type and one.type.parents_from[index] == path then
				table.remove(list, index)
				table.remove(one.type.parents_from, index)
			elseif one.param and list[index].from == path then
				table.remove(list, index)
			end
		end
	end
	function types.add_again(one, path)
		if one.type then
			types.extend(one.type, one.parent, path)
		else
			one.goes.from = path
			types.lead(one.param, one.goes)
		end
	end

	-- Levels ------------------------------------------------------------------------------------------------------------

	-- Makes sure that nothing in a type has a level above `level`, so that nothing in it becomes generic there.
	local adjust
	adjust = deep(function(type, level)
		local kind = type.kind
		if type.closed or type.is_finished then
			return
		elseif kind == "var" then
			if type.level > level then
				type.level = level
				for _, bound in ipairs(type.lower) do
					adjust(bound, level)
				end
				for _, bound in ipairs(type.upper) do
					adjust(bound, level)
				end
				for _, item in in_order(type.items or {}) do
					adjust(item, level)
				end
				for _, one in ipairs(type.packs or {}) do
					types.adjust_pack(one.pack, level)
				end
			end
		elseif kind == "table" then
			if (type.level or type.adjusted) and (type.level or type.adjusted) <= level then
				return
			end
			-- Nothing is added to one without a level, a list or a demand, so once is enough: it can have parts twice.
			type[type.level and "level" or "adjusted"] = level
			types.each_part(type, function(part)
				adjust(part, level)
			end)
		elseif kind == "ordered" then
			type.level = math.min(type.level, level)
		elseif kind == "param" then
			local whole = type.of or type
			if type.level > level and not whole.has_escaped then
				whole.has_escaped = true
				state.fail("escapes", type, nil, state.site, state.site)
			end
		elseif kind == "poly" then
			if type.level > level then
				-- What is generic in it stays so.
				type.level = level
				types.each_in_body(type, function(part)
					if part.level > level and not type.generic[part] then
						adjust(part, level)
					end
				end)
			end
		else
			-- One of an annotation can have the same part many times over.
			if (type.adjusted or math.huge) <= level then
				return
			end
			type.adjusted = level
			types.each_part(type, function(part)
				adjust(part, level)
			end)
		end
	end)
	types.adjust = adjust
	-- What is at the places of a tail is asked for later, see types.at, so it lives as long as the tail.
	function types.adjust_pack(pack, level)
		for index = 1, #pack do
			adjust(pack[index], level)
		end
		if pack.rest then
			adjust(pack.rest, level)
		end
	end

	-- Calls visit(part, flips) for each type that a type is made of, without the bounds of a variable. flips: whether the
	-- part is on the other side of a constraint than the type is.
	function types.each_part(type, visit)
		local kind = type.kind
		local pack
		function pack(list, flips)
			for index = 1, #list do
				visit(list[index], flips)
			end
			if list.rest then
				visit(list.rest, flips)
			end
			if list.present then
				pack(list.present, flips)
			end
			for _, line in ipairs(list.lines or {}) do
				pack(line, flips)
			end
		end
		local function entry(one)
			if one.get or one.call then
				visit(one.get or one.call, false)
			end
			if one.value then
				visit(one.value, false)
			end
			if one.set then
				visit(one.set, true)
			end
		end
		if type.view_of or type.viewed then
			visit(type.view_of or type.viewed, false)
		elseif kind == "function" then
			pack(type.params, true)
			pack(type.results, false)
		elseif type.args then
			for index, uses in ipairs(types.uses(type.constructor)) do
				if uses.out then
					visit(type.args[index], false)
				end
				if uses["in"] then
					visit(type.args[index], true)
				end
			end
		elseif type.base and type.base.args then
			visit(type.base, false)
		elseif kind == "union" and not type.name then
			pack(type.members, false)
		elseif kind == "split" then
			visit(type.yes, false)
			visit(type.no, false)
		elseif kind == "poly" then
			visit(type.body, false)
		elseif kind == "table" and not type.declared then
			for _, one in in_order(type.fields) do
				entry(one)
			end
			if type.index then
				entry(type.index.key)
				entry(type.index.value)
			end
			if type.instances then
				visit(type.instances, false)
			elseif type.class then
				visit(type.class, false)
			end
		end
	end

	-- Calls visit(part) for all that has a level in the body of a poly.
	function types.each_in_body(poly, visit)
		local seen = {}
		local walk
		walk = deep(function(type)
			-- What is generic in a scheme of another file has a level above 0, but that is no business of this one.
			if seen[type] or type.closed or type.is_finished then
				return
			end
			seen[type] = true
			if type.level and type.kind ~= "poly" then
				visit(type)
			end
			if type.kind == "var" then
				for _, bound in ipairs(type.lower) do
					walk(bound)
				end
				for _, bound in ipairs(type.upper) do
					walk(bound)
				end
				for _, item in in_order(type.items or {}) do
					walk(item)
				end
			end
			types.each_part(type, walk)
		end)
		walk(poly.body)
	end

	-- More than any message can show of it: one level of `show` in errors.lua for each variable.
	local LONGEST_CHAIN = 6

	-- The scheme of a definition whose type was found at the level above `level`. Of a variable that is only reached as a
	-- result, nothing new can arrive from below, so its upper bounds are dropped, and the other way around: the removal of
	-- polar variables in the paper's simplification. Without it, each use of a function copies all of its body.
	-- bodies: the types of definitions that use each other. Returns the scheme of each.
	function types.generalize(bodies, level)
		-- demanded: the variables, in the order in which they were found
		local positive, negative, generic, demanded = {}, {}, {}, {}
		local reach
		reach = deep(function(type, is_positive)
			local seen = is_positive and positive or negative
			if seen[type] then
				return
			end
			seen[type] = true
			if type.kind == "poly" then
				-- What is generic in another scheme is that one's, and keeps its bounds.
				if type.level > level then
					types.each_in_body(type, function(part)
						if type.generic[part] then
							generic[part], positive[part], negative[part] = true, true, true
						else
							reach(part, true)
							reach(part, false)
						end
					end)
				end
				return
			end
			if type.closed or type.kind == "table" and type.level and type.level <= level then
				return
			end
			if type.level and type.level > level then
				generic[type] = true
			end
			if type.kind == "var" and not is_positive then
				demanded[#demanded + 1] = type
			end
			if type.kind == "var" then
				if type.level > level then
					for _, bound in ipairs(is_positive and type.lower or type.upper) do
						reach(bound, is_positive)
					end
					for _, item in in_order(type.items or {}) do
						reach(item, is_positive)
					end
				end
				return
			end
			types.each_part(type, function(part, flips)
				reach(part, is_positive ~= flips)
			end)
			if type.kind == "table" and type.open and type.level > level then
				-- It can be read and written later, through all of its fields.
				reach(type, not is_positive)
			end
		end)
		for _, body in ipairs(bodies) do
			reach(body, true)
		end
		for type in pairs(generic) do
			if type.kind == "var" then
				if not negative[type] then
					type.upper, type.upper_from, type.upper_if = {}, {}, nil
				end
				if not positive[type] then
					type.lower, type.lower_from, type.lower_if, type.packs = {}, {}, nil, type.packs and {}
				end
				type.reads, type.splits = nil, nil
			end
		end
		-- The only demand of a variable that nothing but demands lead to, if it is another such variable. A parameter that is
		-- handed on through many functions would get one for each of them, and so would each scheme on the way.
		local function next_of(type)
			local found = #type.upper == 1 and type.upper[1]
			return found and not type.upper_if and found.kind == "var" and generic[found] and not positive[found] and not found.packs and not found.is_wrong
				and found or nil
		end
		for _, type in ipairs(demanded) do
			local last, count = generic[type] and not positive[type] and type or nil, 0
			while last and count < LONGEST_CHAIN do
				last, count = next_of(last), count + 1
			end
			local skipped = last and next_of(last)
			while skipped and skipped ~= last do
				last.upper, last.upper_from, last.upper_if = { unpack(skipped.upper) }, { unpack(skipped.upper_from) }, skipped.upper_if
				skipped = next_of(last)
			end
		end
		local schemes = {}
		for index, body in ipairs(bodies) do
			local is_generic = body.kind ~= "poly" and next(generic) ~= nil
			schemes[index] = is_generic and { kind = "poly", level = level, body = body, generic = generic } or body
		end
		return schemes
	end

	-- A type can double with each function that is written, so there is a limit, as `type_length_limit` in rustc.
	-- state.is_too_large: one was, which walk.lua reports
	local MOST_COPIES = 50000

	-- A copy of the body of a poly, with new variables of the current level for those that are generic.
	-- copies?: what else to replace, { [type] = type }. Gets all that is copied
	function types.instantiate(poly, copies)
		if poly.kind ~= "poly" then
			return poly
		end
		local count = 0
		copies = copies or {}
		local copy

		local copy_pack
		function copy_pack(pack)
			local result = { sure = pack.sure, is_stated = pack.is_stated, is_partial = pack.is_partial, is_exact = pack.is_exact,
				is_never = pack.is_never, are_together = pack.are_together, rest = pack.rest and copy(pack.rest),
				present = pack.present and copy_pack(pack.present) }
			local changed = result.rest ~= pack.rest or result.present ~= pack.present
			for index, line in ipairs(pack.lines or {}) do
				result.lines = result.lines or {}
				result.lines[index] = copy_pack(line)
				changed = changed or result.lines[index] ~= line
			end
			for index = 1, #pack do
				result[index] = copy(pack[index])
				changed = changed or result[index] ~= pack[index]
			end
			return changed and result or pack
		end
		local function copy_entry(entry)
			local result, changed = {}, false
			for key, value in pairs(entry) do
				local is_type = key == "get" or key == "set" or key == "call" or key == "value"
				result[key] = is_type and copy(value) or value
				changed = changed or result[key] ~= value
			end
			return changed and result or entry
		end
		local function shallow(type)
			local result = {}
			for key, value in pairs(type) do
				result[key] = not types.NOT_COPIED[key] and value or nil
			end
			copies[type], result.copy_of = result, type.copy_of or poly.level < math.huge and type or nil
			count = count + 1
			return result
		end

		-- How many of the schemes around it a level is generic in. One inside another stays a scheme.
		local limits = { poly.level }
		local function new_level(level)
			local above = 0
			for _, limit in ipairs(limits) do
				above = above + (level > limit and 1 or 0)
			end
			return state.level + above - 1
		end

		copy = deep(function(type)
			if copies[type] or type.is_wrong then
				return copies[type] or type
			end
			local kind = type.kind
			if count > MOST_COPIES then
				state.is_too_large = true
				return var()
			elseif type.view_of then
				local base = copy(type.view_of)
				copies[type] = base ~= type.view_of and base.kind == "table" and types.make_view(base, type.readonly_by)
					or base == type.view_of and type or base
				return copies[type]
			elseif type.viewed then
				local base = copy(type.viewed)
				copies[type] = base == type.viewed and type or types.view(base, type.readonly_by)
				return copies[type]
			elseif type.args then
				local args = copy_pack(type.args)
				copies[type] = types.apply(type.constructor, args)
				return copies[type]
			elseif kind == "union" and type.base then
				return types.optional(copy(type.base))
			elseif type.level and (type.level <= poly.level or type.closed and not poly.generic[type]) or type.declared
				or kind == "union" and type.name then
				return type
			elseif kind == "param" then
				-- Whatever isn't nil in it is still what the caller decides.
				local whole = type.of or type
				copies[whole] = copies[whole] or var(new_level(whole.level))
				copies[type], count = copies[whole], count + 1
				return copies[type]
			elseif kind == "var" then
				local result = var(new_level(type.level))
				copies[type], count = result, count + 1
				if #type.lower > 0 then
					result.lower, result.lower_from = {}, {}
				end
				if #type.upper > 0 then
					result.upper, result.upper_from = {}, {}
				end
				result.lower_if, result.upper_if = type.lower_if and { unpack(type.lower_if, 1, #type.lower) }, type.upper_if and { unpack(type.upper_if, 1, #type.upper) }
				for index, bound in ipairs(type.lower) do
					result.lower[index], result.lower_from[index] = copy(bound), type.lower_from[index]
				end
				for index, bound in ipairs(type.upper) do
					result.upper[index], result.upper_from[index] = copy(bound), type.upper_from[index]
				end
				if type.packs then
					result.packs, result.items, result.ends = {}, {}, type.ends
					for index, one in ipairs(type.packs) do
						result.packs[index] = { pack = copy_pack(one.pack), count = one.count, from = one.from, site = one.site }
					end
					for place, item in in_order(type.items) do
						result.items[place] = copy(item)
					end
				end
				return result
			elseif kind == "ordered" then
				local result = shallow(type)
				result.level = new_level(type.level)
				return result
			elseif kind == "function" then
				local params, results = copy_pack(type.params), copy_pack(type.results)
				if params ~= type.params or results ~= type.results then
					type = shallow(type)
					type.params, type.results = params, results
				else
					copies[type] = type
				end
				return type
			elseif kind == "union" then
				local members = copy_pack(type.members)
				return members ~= type.members and types.union(members) or type
			elseif kind == "split" then
				local yes, no = copy(type.yes), copy(type.no)
				if yes ~= type.yes or no ~= type.no then
					type = shallow(type)
					type.yes, type.no = yes, no
				end
				return type
			elseif kind == "poly" then
				limits[#limits + 1] = type.level
				local result = shallow(type)
				result.level = new_level(type.level)
				result.body = copy(type.body)
				result.generic = {}
				for part in pairs(type.generic) do
					result.generic[copies[part] or part] = true
				end
				limits[#limits] = nil
				return result
			elseif kind == "table" then
				local result = type.open and shallow(type)
				local fields, changed = {}, type.open
				for name, entry in in_order(type.fields) do
					fields[name] = copy_entry(entry)
					changed = changed or fields[name] ~= entry
				end
				local index = type.index
				if index then
					index = { key = copy_entry(index.key), value = copy_entry(index.value) }
					changed = changed or index.key ~= type.index.key or index.value ~= type.index.value
				end
				if not changed then
					return type
				end
				result = result or shallow(type)
				result.fields, result.index = fields, index
				if type.open then
					-- It was made by the call that this is the result of.
					result.level, result.frame, result.branch = new_level(type.level), nil, nil
					result.instances = type.instances and copy(type.instances)
					result.class = type.class and copy(type.class)
					result.bound = type.bound and copy(type.bound)
				end
				return result
			end
			return type
		end)
		local result = copy(poly.body)
		if state.is_too_large then
			-- What is made of it isn't copied again and again.
			result = var()
			types.give_up(result)
		end
		return result
	end
	local instantiate = types.instantiate

	-- Constraints -------------------------------------------------------------------------------------------------------

	-- Whether all values that can ever be in it are known, as nothing in it is still to be found out.
	function types.is_settled(type)
		type = type.view_of or type
		for _, member in ipairs(type.kind == "union" and type.members or {}) do
			if not types.is_settled(member) then
				return false
			end
		end
		return type.is_settled or type.kind ~= "var" and type.kind ~= "poly" and not type.open and not type.unfinished
	end

	-- The same text for two tests that ask the same, and for no others. A key can have any text, and 1 isn't "1".
	local function id_of(test)
		if test.kind ~= "field" then
			return test.kind .. " " .. (test.name or "")
		end
		return type(test.key) .. " " .. #tostring(test.key) .. " " .. test.key .. " " .. test.value
	end

	-- What a type becomes by a test, as two types: what passes and what doesn't.
	-- test: { kind = "truthy" }, { kind = "nil" }, { kind = "type", name } or { kind = "field", key, value }
	function types.split(type, test, site)
		local id = id_of(test)
		local is_own = type.kind == "var" and not type.closed
		local cache = is_own and type.splits or {}
		if is_own then
			type.splits = cache
		end
		if not cache[id] then
			local level = is_own and type.level or state.level
			local split = { kind = "split", test = test, yes = var(level), no = var(level) }
			split.yes.is_settled = types.is_settled(type)
			split.no.is_settled = split.yes.is_settled
			cache[id] = split
			types.constrain(type, split, site)
		end
		return cache[id].yes, cache[id].no
	end

	-- Calls visit(demand, site) for all that a value of a type has to be. What a test for nil lets pass is the same value.
	-- seen: the variables that were visited. of_some: also for what only some of the values have to be, and for each case of
	-- a union
	function types.demands(type, visit, seen, of_some)
		seen = seen or {}
		local follow
		follow = deep(function(one, site)
			if one.kind == "var" then
				if not seen[one] then
					seen[one] = true
					for index = 1, #one.upper do
						follow(one.upper[index], one.upper_from[index])
					end
				end
			elseif one.kind == "split" and one.test.kind == "readonly" then
				follow(one.yes, site)
			elseif one.kind == "split" and (of_some or one.test.kind == "truthy" or one.test.kind == "nil") then
				follow(one.yes, site)
				follow(one.no, site)
			else
				visit(one, site)
				for _, member in ipairs(of_some and one.kind == "union" and one.members or {}) do
					follow(member, site)
				end
			end
		end)
		follow(type)
	end

	-- The type that is expected of what is written at a place of this type, or nil: what is demanded of a variable, or else
	-- what is known to be in it. Of two declared types it is the one that extends the other.
	function types.expected(type)
		if type.kind == "poly" then
			return nil
		elseif type.kind ~= "var" then
			return type
		end
		local found
		local function consider(one)
			local kind = one.kind
			-- What a call demands of a function isn't what the function takes.
			if kind == "function" and not one.direct or kind == "union"
				or kind == "table" and (one.declared or (one.view_of or one).open or one.index) then
				if not found or one.declared and (not found.declared or as_parent(one, found)) then
					found = one
				end
			end
		end
		types.demands(type, consider)
		if not found then
			for _, lower in ipairs(type.lower) do
				consider(lower)
			end
		end
		if type.view_from and not (found and (found.view_of or found).declared) then
			found = types.expected(type.view_from) or found
		end
		return found
	end

	local LUA_TYPES = { Number = "number", String = "string", Boolean = "boolean" }

	-- Whether a value of a type that isn't a variable passes a test: true, false, or nil if either is possible.
	local function passes(type, test)
		local kind = type.kind
		if kind == "var" or kind == "union" or test.kind == "readonly" then
			return nil
		elseif kind == "param" then
			-- It can be anything, but what was tested for nil is there. That it isn't `false` isn't kept.
			if type.of and test.kind == "nil" then
				return false
			end
			return nil
		end
		if test.kind == "truthy" then
			if kind == "nil" then
				return false
			elseif kind == "prim" and type.plain == "Boolean" or kind == "top" then
				return nil
			end
			return kind ~= "literal" or type.value ~= false
		elseif test.kind == "nil" then
			if kind == "top" then
				return nil
			end
			return kind == "nil"
		elseif test.kind == "type" then
			if kind == "top" then
				return nil
			end
			local name = kind == "literal" and type.base.name or type.plain
			if kind == "prim" and not name then
				-- One of library.lua that only has a name says nothing of what it is.
				return nil
			end
			return (LUA_TYPES[name] or kind) == test.name
		end
		local entry = kind == "table" and type.fields[test.key]
		local tag = entry and entry.tag
		if not tag then
			return nil
		end
		if type.closed and not entry.is_fixed then
			-- Any file that requires the one that made it can assign another text.
			return nil
		end
		-- From here on this field tells what the table is, so it has to stay.
		entry.is_fixed = true
		return tag == test.value
	end
	types.passes = passes

	local function route(lhs, split, from, to)
		if split.test.kind == "readonly" then
			return constrain(types.view(lhs, split.test.name), split.yes, from, to)
		end
		local passed = passes(lhs, split.test)
		if passed == nil and split.test.kind == "truthy" and lhs == BOOLEAN then
			constrain(literal(true), split.yes, from, to)
			constrain(literal(false), split.no, from, to)
			return
		end
		local is_present = lhs.kind == "param" and not lhs.of and types.not_nil(lhs)
		if passed ~= false then
			constrain(split.test.kind ~= "nil" and is_present or lhs, split.yes, from, to)
		end
		if passed ~= true then
			constrain(split.test.kind == "nil" and is_present or lhs, split.no, from, to)
		end
	end

	local function base_of(type)
		if type.kind == "prim" and type.parents then
			return as_parent(type, PLAIN[type.plain]) or type
		end
		return type.kind == "literal" and type.base or type.kind == "param" and type.of or type
	end

	types.base_of = base_of

	-- What `is` demands of a value that it makes one of `wanted`.
	function types.stored(wanted)
		if wanted.kind == "prim" and wanted.declared then
			return { kind = "stored", of = wanted }
		elseif wanted.kind == "union" and not wanted.name and not wanted.viewed then
			local members, is_same = {}, true
			for index, member in ipairs(wanted.members) do
				members[index] = types.stored(member)
				is_same = is_same and members[index] == member
			end
			return is_same and wanted or types.union(members)
		end
		return wanted
	end

	-- Whether a function can be handed over where this is demanded.
	function types.takes_function(demand)
		for _, one in ipairs(demand.members or { demand }) do
			if one.kind == "function" then
				return true
			end
		end
		return false
	end

	-- Whether what is of one type, but no variable or union, also is of another one, by their kinds and names: true, false, or
	-- nil if only their parts can say so, as with two functions.
	local is_a
	function is_a(lower, upper)
		lower, upper = lower.view_of or lower, upper.view_of or upper
		local left, right = lower.kind, upper.kind
		if lower == upper or right == "top" or right == "changed" or base_of(lower) == upper then
			return true
		elseif right == "stored" then
			return base_of(lower) == PLAIN[upper.of.plain] or is_a(lower, upper.of)
		elseif right == "some" then
			return left ~= "nil" and left ~= "top" and (left ~= "param" or lower.of ~= nil)
		elseif upper.declared or upper.open then
			if upper.kind == "function" and (lower.made_for or lower.is_argument) then
				return not lower.made_for or as_parent(lower.made_for, upper) ~= nil
			end
			local parent = as_parent(lower, upper)
			if not parent or parent == upper then
				return parent ~= nil
			end
			return nil
		elseif left == right and (left == "function" or left == "table") then
			return nil
		end
		return false
	end
	types.is_a = is_a

	local function constrain_union(lhs, rhs, from, to)
		local variable, found
		local declared, count = nil, 0
		local own = lhs.view_of or lhs
		for _, member in ipairs(rhs.members) do
			if member.kind == "table" and member.declared then
				declared, count = member, count + 1
			end
			if member.kind == "var" or member.kind == "top" then
				variable = member
			elseif is_a(lhs, member) ~= false and (member.declared or (member.view_of or member).open
				or lhs.kind == "function" or lhs.kind == "prim" or not (own.declared or own.bound)) then
				-- The types in an annotation can be told apart, so there is only one.
				found = found or member
			end
		end
		local whole = found and (found.view_of or found)
		if found and whole.args and whole.constructor.is_record and rhs.name then
			-- The case has no name of its own.
			local fail = state.fail
			state.fail = function(kind, one, _, ...)
				fail(kind, one, rhs, ...)
			end
			constrain(lhs, found, from, to)
			state.fail = fail
			return
		elseif found or variable then
			return constrain(lhs, found or variable, from, to)
		elseif count == 1 and lhs.kind == "table" and own.open and not own.class and not own.instances then
			-- The other cases aren't tables, so this is about its type.
			return constrain(lhs, declared, from, to)
		end
		state.fail("kind", lhs, rhs, from, to)
	end

	-- Whether it is a string, also if that is only known of something in a variable: then all else in it is wrong.
	types.is_string = deep(function(type, seen)
		seen = seen or {}
		for _, lower in ipairs(type.kind == "var" and not seen[type] and type.lower or {}) do
			seen[type] = true
			if types.is_string(lower, seen) then
				return true
			end
		end
		return base_of(type) == STRING
	end)
	-- Whether all that is known to be in it are numbers, and there is something.
	types.is_number = deep(function(type, seen)
		seen = seen or {}
		if type.kind ~= "var" or seen[type] then
			return type == NUMBER or type.kind == "var"
		end
		seen[type] = true
		for _, lower in ipairs(type.lower) do
			if not types.is_number(lower, seen) then
				return false
			end
		end
		return #type.lower > 0
	end)

	-- The one of the types of a library function that takes so many arguments. can_be_more: at least so many
	function types.form(func, count, can_be_more)
		if not func.forms then
			return func
		end
		local found = func.forms[count < func.forms[1].count and not can_be_more and 1 or #func.forms]
		for _, form in ipairs(func.forms) do
			found = form.count == count and not can_be_more and form or found
		end
		return instantiate(found.type)
	end

	local function is_nilable(type)
		for _, member in ipairs(type.kind == "union" and type.members or { type }) do
			if member.kind == "nil" or member.kind == "top" or member.kind == "param" and not member.of then
				return true
			end
		end
		return false
	end

	-- So many of the values of a pack are there, if only as nil. Of stated ones those at the end can be missing, but not the
	-- first result, see agree.
	function types.sure(pack)
		if pack.sure then
			return pack.sure
		end
		local count = #pack
		while pack.is_stated and count > (pack.is_exact and 1 or 0) and is_nilable(pack[count]) do
			count = count - 1
		end
		return count
	end

	-- How many results a pack is, or nil if that can be any number or isn't known. seen: the tails that were visited. Second:
	-- whether it can change, as more arrives at a tail
	local function count_of(pack, seen)
		local rest = pack.rest
		if not rest or pack.is_never then
			return not pack.is_never and #pack or nil, false
		elseif not rest.packs then
			return nil, false
		elseif seen[rest] then
			return nil, true
		end
		seen[rest] = true
		local most = nil
		for _, one in ipairs(rest.packs) do
			local count = count_of(one.pack, seen)
			if not count and not one.pack.is_never and not (one.pack.rest and seen[one.pack.rest]) then
				most = nil
				break
			end
			most = count and math.max(most or 0, count - one.count) or most
		end
		seen[rest] = nil
		return most and #pack + most, true
	end

	-- Whether a pack can have no value at all, as far as that is known. seen: the tails that were visited
	local function can_be_none(pack, seen)
		local rest = pack.rest
		if pack.is_never or types.sure(pack) > 0 or rest and seen[rest] then
			return false
		end
		for _, one in ipairs(rest and rest.packs or {}) do
			seen[rest] = true
			if #pack <= one.count and can_be_none(one.pack, seen) then
				return true
			end
		end
		return not (rest and rest.packs)
	end

	-- As in Luau, a function gives as many results as the type says that it is passed as, and all that one call can call give
	-- the same number. That is the most that it returns: those that can be nil may be left out where it returns fewer, as in
	-- `return x` next to `return nil, "why"`. But if a type has results, the first is always there, as some functions take
	-- nil, but not nothing. Without a type, nothing is the same as one nil. A number that is still open is looked at by
	-- check_counts, when the file is done. Returns false if it's wrong; second: what check_counts gets
	local function agree(lhs, rhs, from, to, is_done)
		local other = rhs
		if rhs.direct then
			if (not rhs.first or rhs.first.results.is_never) and rhs.direct.file == state.path then
				rhs.first = lhs
			end
			other = rhs.first or lhs
		elseif not rhs.results.is_exact then
			return true
		end
		local given, can_change = count_of(lhs.results, {})
		local wanted, can_too = count_of(other.results, {})
		if (can_change or can_too) and not is_done then
			local later = { lhs = lhs, rhs = rhs, from = from, to = to, site = state.site, inside = state.inside,
				is_inner = state.is_inner }
			state.open_counts[#state.open_counts + 1] = later
			return true, later
		end
		-- If the first result can't be nil, that is wrong with its type already.
		local is_path = not rhs.direct and other.results[1] and is_nilable(other.results[1]) and can_be_none(lhs.results, {})
		if is_path or given and wanted and math.max(given, 1) ~= math.max(wanted, 1) then
			given, wanted = is_path and 0 or given, wanted or #other.results
			local can_be_nil = given < wanted
			for index = given + 1, wanted do
				can_be_nil = can_be_nil and is_nilable(other.results[index] or NIL)
			end
			state.fail(rhs.direct and "counts" or "count", lhs, other, from, to,
				{ given = given, wanted = wanted, can_be_nil = can_be_nil, is_path = is_path })
			return false
		end
		return true
	end
	function types.check_counts()
		for _, one in ipairs(state.open_counts) do
			state.site, state.inside, state.is_inner = one.site, one.inside, one.is_inner
			if not one.is_reported then
				agree(one.lhs, one.rhs, one.from, one.to, true)
			end
		end
		state.inside, state.is_inner = nil, false
	end

	-- Runs compare() for two types that can contain themselves, or the same ones many times over. As in the cache of the
	-- paper, they fit while they are being compared, if nothing else fails. What fitted once in a file fits for the rest of
	-- it, and what didn't is an error once for each site.
	local function compare_once(lhs, rhs, compare)
		local for_sure = state.compared[lhs]
		if state.given and for_sure and for_sure[rhs] == true then
			return
		end
		local all = state.compared
		if state.given then
			all[state.given] = all[state.given] or {}
			all = all[state.given]
		end
		local compared = all[lhs] or {}
		if compared[rhs] == true or compared[rhs] and compared[rhs] == state.site then
			return
		end
		all[lhs], compared[rhs] = compared, true
		local failed = state.failed
		compare()
		if state.failed > failed then
			compared[rhs] = state.site
		end
	end

	local function constrain_function(lhs, rhs, from, to)
		local facts = lhs.facts or {}
		lhs = types.form(lhs, #rhs.params, rhs.params.rest or rhs.params.is_partial)
		local params, args = lhs.params, rhs.params
		local site = state.site
		local function hand(arg, param, index, is_missing)
			local origin = to
			if rhs.direct then
				local where, given = rhs.direct, rhs.sites[index] or rhs.sites.rest
				origin = { file = where.file, node = given.node, kind = "argument", callee = where.callee, position = index,
					is_method = where.is_method, func = lhs, is_missing = is_missing or given.is_missing, wanted = param }
				-- Unless it is about the function, as that is an argument itself, or comes from another file.
				state.site = (site.kind == "argument" or origin.file ~= site.file) and site or origin
			end
			-- What the library demands has no place of its own: it is where it is called.
			local was_inner = state.is_inner
			state.is_inner = was_inner and state.site ~= origin
			constrain(arg, param, origin, lhs.site or origin)
			state.is_inner = was_inner
		end
		for index = 1, math.max(#params, #args) do
			local param = params[index] or params.rest
			if param then
				local is_unstated = index > #args and args.is_partial and not args.rest
				hand(is_unstated and UNKNOWN_ARGUMENT or at(args, index), param, index, not args[index])
			end
		end
		if params.rest and args.rest then
			hand(args.rest, params.rest, math.max(#params, #args) + 1)
		end
		if not rhs.is_counted then
			if types.sure(args) < (facts.counts or 0) then
				state.fail("too few", lhs, rhs, from, to, facts.counts)
			elseif facts.is_exact and (args.rest or args.is_partial or #args > #params) then
				state.fail("too many", lhs, rhs, from, to, #params)
			end
		end
		state.site = site
		local was_inner = state.is_inner
		state.is_inner = true
		local given, wanted = lhs.results, rhs.results
		local failed, does_agree, later = state.failed, agree(lhs, rhs, from, to)
		if not does_agree then
			state.site = site
			return
		end
		if rhs.is_loop and given.are_together then
			wanted = {}
			for index, target in ipairs(rhs.results) do
				wanted[index] = given[index] and { kind = "split", test = IS_NIL, yes = types.TOP, no = target } or target
			end
		elseif rhs.is_loop then
			given = given.present or given
		end
		if wanted.lines and wanted.lines ~= given.lines and not given.is_never then
			-- Each way in which it returns has to be one of those that are asked for, as whoever tests one of the values concludes the others from it.
			for _, one in ipairs(given.lines or { given }) do
				local line = lines.line_of(one, wanted.lines)
				if not line then
					state.site = site
					state.fail("lines", lhs, rhs, from, to, one)
					break
				end
				for index, target in ipairs(line) do
					constrain(at(one, index), target, from, to)
				end
			end
			state.is_inner = was_inner
			return
		end
		local is_open = wanted.rest and wanted.rest.packs
		for index = 1, is_open and #wanted or math.max(#given, #wanted) do
			local target = wanted[index] or wanted.rest
			if target then
				constrain(at(given, index), target, index > #given and lhs.site or from, to)
			end
		end
		if is_open then
			types.add_pack(wanted.rest, given, #wanted, from, lhs.site)
		elseif wanted.is_exact and not wanted.rest then
			types.end_pack(given, #wanted + 1, from, to)
		elseif given.rest and wanted.rest then
			constrain(given.rest, wanted.rest, from, to)
		end
		state.is_inner = was_inner
		if later and state.failed > failed then
			-- One mistake is one error.
			later.is_reported = true
		end
	end

	-- Tables ------------------------------------------------------------------------------------------------------------

	local index_of

	-- The place of the key in what is read or written at a site, as what is wrong with it isn't about the table.
	local function key_site(site)
		local whole = site.whole or site.target_node
		return whole and whole.key and { kind = "key", file = site.file, node = whole.key, whole = whole } or site
	end

	-- Checks a key that is written in the program against what the index of a table takes. demand?: the site that uses it,
	-- which isn't state.site if the table only gets there now. One of another file doesn't count: what is wrong is in this one
	local function constrain_key(key, table, demand)
		local before = state.site
		state.site = key_site(before)
		if demand and demand.file == state.site.file and state.site.node.value ~= key then
			state.site = key_site(demand)
		end
		constrain(literal(key), index_of(table).key.set, state.site, state.site)
		state.site = before
	end

	-- Whether a field may not be set yet where the program is. What left the function that made it has all of them.
	local function is_unset(table, entry)
		local is_left = table.completed and (not table.frame or table.frame.is_left)
		return entry.value and not is_left and not state.assigned.has(entry)
	end

	-- A table is used for something else than reading and setting its fields. All of them have to be set by then, as those
	-- of an object in Swift before its initializer may use `self`.
	function types.complete(table)
		table = table.view_of or table
		if not table.open or table.class or table.closed then
			return
		end
		if table.completed and not table.may_lack then
			return
		end
		-- Again, as it can have been complete on another path only.
		local is_first, missing = not table.completed, nil
		table.completed = table.completed or state.site
		for key, entry in in_order(table.fields) do
			if entry.value and entry.definition then
				if is_first then
					state.use(entry.definition)
				end
			elseif is_unset(table, entry) then
				if is_first and (type(key) == "number" or table.index) then
					-- An item of a list or a map, which may be missing.
					table.fields[key] = nil
					constrain_key(key, table)
					constrain(entry.value, table.index.value.set, state.site, state.site)
				else
					missing = missing or key
				end
			end
		end
		if missing ~= nil then
			types.incomplete(table, missing, table.fields[missing].set_at, state.site)
		end
	end

	-- Says that a table was used before this field was set. set_at?: where that happens. used_at?: where it is first used
	function types.incomplete(table, key, set_at, used_at)
		local before = state.site
		state.site = used_at or table.completed
		state.fail("incomplete", table, nil, state.site, set_at or state.site, key)
		state.site = before
	end

	-- The type of an entry, which can be a scheme. One that is written for a function holds for each use of it, also inside
	-- and above of it.
	local function of_entry(entry)
		local own = entry.definition and state.use(entry.definition)
		return entry.stated or own or entry.value or entry.get
	end
	types.of_entry = of_entry

	-- The type of what is read from an entry.
	local function read_entry(table, entry, key)
		entry.is_unread = nil
		if entry.definition then
			return of_entry(entry)
		elseif is_unset(table, entry) then
			state.fail("unset", table, nil, state.site, entry.set_at or state.site, key)
			return var()
		end
		return entry.value or entry.get
	end

	-- A field of the instances, which this one of the literals that they are made of doesn't have.
	function types.is_absent(literal_table, entry, instances)
		local origin = { file = literal_table.file, node = literal_table.node, kind = "literal", instances = instances,
			entry = entry }
		constrain(NIL, entry.get, origin, origin)
	end

	-- What a known key is and has is also what the index of its table reads, if that is there already.
	function types.join_index(table, key, type)
		if table.index then
			constrain(literal(key), table.index.key.set, state.site, state.site)
			constrain(type, table.index.value.set, state.site, state.site)
		end
	end

	-- The only way for a table to get a field, except after an error. So none is missing in its index, and none is a
	-- metamethod, which would change what the operators do. An entry with a definition joins the index once that is done.
	function types.add_field(table, key, entry)
		if METAMETHODS[key] then
			state.fail("metamethod", table, nil, state.site, state.site, key)
			return entry
		end
		table.fields[key] = entry
		if not entry.definition then
			types.join_index(table, key, entry.stated or entry.value or entry.get)
		end
		return entry
	end

	-- The entry of a table for a key that is known, or nil if there can't be one; and the table that it is in: for an
	-- instance, that can be the class. is_set: it is needed to set it. demand: as constrain_key has it
	local function field(table, key, is_set, demand)
		local index = table.index
		local entry = table.fields[key]
		if entry then
			return entry, table
		elseif table.class and table.class.fields[key] then
			return table.class.fields[key], table.class
		elseif table.class and type(key) == "number" then
			return nil
		elseif table.completed and not table.bound and type(key) == "number" then
			index = index_of(table)
		end
		-- Once a table has items of any key, a key that isn't set for sure is one of those.
		local is_item = not table.open or table.bound or not table.class and (table.completed or not is_set)
		if index and not (demand and demand.is_method and types.is_number(index.key.get)) and (table.is_map
			or is_item and not (is_set and table.open and type(key) == "string" and not table.bound)) then
			constrain_key(key, table, demand)
			return { get = index.value.get and optional(index.value.get), set = index.value.set }, table
		elseif not table.open or table.closed or table.bound or not table.class and (table.completed or not is_set)
			or not is_set and table.class.later[key] then
			return nil
		end
		local value = var(table.level)
		value.of = { table = table, key = key }
		if table.class then
			entry = { get = value, set = value }
			for _, one in ipairs(table.literals) do
				if not one.fields[key] then
					types.is_absent(one, entry, table)
				end
			end
		else
			entry = { value = value, set = value, held_by = table }
		end
		return types.add_field(table, key, entry), table
	end

	-- The type of what is read from a known field, which can be a scheme; or nil after an error
	function types.read(table, key, wanted, from, to)
		local base, label = unview(table)
		if base ~= table then
			local found = types.read(base, key, wanted, from, to)
			return found and not (wanted and wanted.call) and types.view(found, label) or found
		end
		local entry, owner = field(table, key, false, to)
		local later = table.open and not entry and (table.class or table).later[key]
		if later then
			state.fail("early", table, wanted, from, later, key)
			return nil
		elseif not entry then
			local kind = table.open and not (table.class or table.closed or table.completed) and "unset" or "no field"
			state.fail(kind, table, wanted, from, to, key)
			return nil
		elseif entry.is_method and wanted and not (wanted.is_method or wanted.call) then
			state.fail("method", table, wanted, from, to, key)
			return nil
		end
		if state.names then
			state.names.add_known(to, key)
		end
		return read_entry(owner, entry, key)
	end

	-- Writes to a known field. from: where the value comes from, to: where the table does. is_followed: this runs in the
	-- function that made the table, whenever the program gets here
	function types.write(table, key, type, from, to, is_followed)
		local base, label = unview(table)
		change(table, label, nil, "write")
		table = base
		if METAMETHODS[key] then
			return state.fail("metamethod", table, nil, to, from, key)
		end
		local entry, owner = field(table, key, true, from)
		if not entry and is_followed and table.open and not table.class and not table.bound then
			types.incomplete(table, key, state.site)
			local value = var(table.level)
			entry, owner = { value = value, set = value, held_by = table }, table
			-- Its index gets nothing, as that would be a second error.
			table.fields[key] = entry
		end
		if not entry then
			return state.fail("no field", table, type, to, from, key)
		elseif not entry.set or owner ~= table then
			return state.fail("read-only", table, type, to, from, key)
		elseif entry.is_fixed and not (type.kind == "literal" and type.value == entry.tag) then
			return state.fail("tag", table, type, to, from, key)
		elseif entry.value and table.instances and table.instances.fields[key] then
			state.fail("late", table, type, to, from, key)
		end
		if not table.closed and (type.kind ~= "literal" or type.value ~= entry.tag) then
			entry.tag = nil
		end
		if is_followed then
			state.assigned.add(entry)
		end
		if table.open and not table.closed then
			entry.set_at = entry.set_at or state.site
		end
		constrain(type, entry.set, from, to)
	end

	-- What a table can be read and written as with keys that aren't known. Made for a literal when it is needed. One that is
	-- written with them is a map: all its values have one type, and none is known to be there.
	function index_of(table, is_written)
		if not table.open or table.class or table.closed and table.index and (table.is_map or not is_written) then
			return table.index
		end
		-- One of a finished file stays as it is.
		local index, is_kept, site = table.index, table.closed, state.site
		if not index then
			local level, of = is_kept and 0 or table.level, { table = table }
			local key, value = var(level), var(level)
			key.of, value.of = of, of
			index = { key = { get = key, set = key }, value = { get = value, set = value } }
			table.index = not is_kept and index or nil
			for name, entry in in_order(table.fields) do
				constrain(literal(name), key, site, site)
				constrain(of_entry(entry), value, site, site)
			end
		end
		if is_written and not table.is_map then
			local can_be = not table.instances and not table.bound
			for _, entry in in_order(table.fields) do
				can_be = can_be and entry.set and not entry.is_fixed
			end
			table.is_map = not is_kept
			if not can_be then
				state.fail("not a map", table, index.value.get, site, site)
				return not is_kept and index or nil
			end
			for _, entry in in_order(table.fields) do
				-- Those who read it before see what is written now. For a field that nobody has seen, all that is written would only be
				-- repeated: that would take the square of their number.
				local upper = entry.set.upper
				if not entry.is_unread or not upper or #upper ~= 1 or upper[1] ~= index.value.get then
					constrain(index.value.get, entry.set, site, site)
				end
			end
			table.fields = is_kept and table.fields or {}
		end
		if is_kept then
			for _, one in ipairs({ index.key.get, index.value.get }) do
				one.closed, one.file = "read", table.file
			end
		end
		return index
	end

	-- The case of a union that a table literal is, by its tags. tag_of(key) -> the string that the literal has there
	function types.case_of(union, tag_of)
		local found
		for _, member in ipairs(union.members) do
			local fits = member.kind == "table"
			for key, entry in in_order(fits and member.fields or {}) do
				fits = fits and (not entry.tag or entry.tag == tag_of(key))
			end
			if fits then
				found = found or member
			end
		end
		return found
	end

	-- A table gets a declared type, by an annotation or by the place that its literal is written at: from now on it has one
	-- entry for each of the fields, and no others.
	function types.bind(table, declared, site)
		if table.bound or table.is_map then
			return types.constrain(table, declared, site)
		end
		-- What is written for a readonly place takes readonly parts. It has to say what it is before anybody else gets it, so nobody can have it as more than that.
		local base, label = unview(declared)
		state.created_types[base] = true
		local before, was_inner = state.site, state.is_inner
		state.site, state.is_inner = site, false
		local has_extra = false
		for key in in_order(table.fields) do
			if not declared.fields[key] then
				state.fail("extra", table, declared, site, site, key)
				has_extra = true
				break
			end
		end
		for _, key in ipairs(declared.order) do
			local wanted = declared.fields[key]
			-- What a computed key may have set is no different from what it sets later.
			local entry = table.fields[key] or table.index and field(table, key, true)
			if wanted.is_method then
				state.fail("needs class", table, declared, site, site, key)
				break
			end
			state.inside = { key = key, owner = declared, is_absent = not entry, outer = state.inside }
			if entry then
				constrain(read_entry(table, entry, key), wanted.get, site, site)
			else
				local absent = var(table.level)
				entry = types.add_field(table, key, { get = absent, set = absent })
				constrain(NIL, absent, site, site)
				-- A wrong name is likely that of the missing one.
				if not has_extra then
					constrain(absent, wanted.get, site, site)
				end
			end
			local set = label ~= readonly.ALWAYS and base.fields[key].set
			if set and not entry.set then
				given(label, state.fail, "read-only", table, declared, site, site, key)
			elseif set then
				entry.tag = nil
				given(label, constrain, set, entry.set, site, site)
			end
			state.inside = state.inside.outer
		end
		table.bound = declared
		state.site, state.is_inner = before, was_inner
	end

	-- Whether the one type is also the other, without an error and without a change to either; nil if one isn't all known.
	-- Only for what is an error already: what it remembers as fitting can rest on something that doesn't.
	function types.would_fit(lhs, rhs)
		if not types.is_ground(lhs) or not types.is_ground(rhs) then
			return nil
		end
		return types.fits(lhs, rhs, { kind = "value" })
	end
	-- As constrain, but returns whether they fit so far in place of an error.
	function types.fits(lhs, rhs, where)
		local fail, failed, site, inside, is_inner, later = state.fail, state.failed, state.site, state.inside, state.is_inner, state.fail_later
		state.fail = function()
			state.failed = state.failed + 1
		end
		state.fail_later = function() end
		state.site, state.inside, state.is_inner = where, nil, false
		constrain(lhs, rhs, where, where)
		local does_fit = state.failed == failed
		state.fail, state.failed, state.site, state.inside, state.is_inner, state.fail_later = fail, failed, site, inside, is_inner, later
		return does_fit
	end

	-- What a declared function takes and gives, without its name.
	function types.unnamed(func)
		return { kind = "function", params = func.params, results = func.results }
	end

	-- The demand of a call with one more argument, before the others. origin: where that comes from
	function types.with_self(call, self, origin)
		local params, sites = { self, unpack(call.params) }, { origin, unpack(call.sites) }
		params.rest, params.sure, sites.rest = call.params.rest, types.sure(call.params) + 1, call.sites.rest
		return { kind = "function", params = params, results = call.results, sites = sites, direct = call.direct,
			is_counted = call.is_counted }
	end

	-- Compares two uses of one constructor. All that is wrong with their parameters is one error, about lhs: what `own` is of.
	-- label?, to_label?: what makes them readonly. Where nothing can be set, a list of one type also is one of a more general one: then there is only what comes out
	local function constrain_args(own, rhs, lhs, from, to, label, to_label)
		compare_once(label and types.make_view(own, label) or own, to_label and types.make_view(rhs, to_label) or rhs, function()
			local fail, has_failed, is_other_way = state.fail, false, false
			state.fail = function(kind, ...)
				if kind == "readonly" then
					return fail(kind, ...)
				end
				state.failed, has_failed = state.failed + 1, true
			end
			for index, uses in ipairs(types.uses(own.constructor)) do
				local one, other = own.args[index], rhs.args[index]
				for _, way in ipairs(uses) do
					local only_if = readonly.join(way.only_if, way.is_set and to_label)
					if not has_failed and only_if ~= readonly.ALWAYS then
						local by, to_by = readonly.join(way.by, way.is_data and label), readonly.join(way.by, way.is_data and to_label)
						if way.is_in then
							given(only_if, constrain, types.view(other, to_by), as_demand(one, by), to, from)
							is_other_way = has_failed and uses.out
						else
							given(only_if, constrain, types.view(one, by), as_demand(other, to_by), from, to)
						end
					end
				end
			end
			state.fail = fail
			if has_failed then
				state.fail("kind", lhs, rhs, from, to, is_other_way and "same" or nil)
			end
		end)
	end

	-- What else has to hold for a table with an index that gets where it is only readonly so far, once it can be changed there.
	local function constrain_changeable(lhs, rhs, from, to)
		local index = index_of(lhs, true)
		if not index then
			return
		elseif not index.value.set then
			return state.fail("read-only", lhs, rhs, from, to)
		end
		constrain(rhs.index.key.set, index.key.set, to, from)
		constrain(rhs.index.value.set, index.value.set, to, from)
	end

	-- For a table of a file without types that isn't written where the declared type is needed. It can serve several types, so it may have more fields than this one. If it lacks one that
	-- has to be there, any other field that the type doesn't have can be the old name of that, and is an error.
	-- One that another file made isn't compared: binding it would change the types of that file, and what is found would depend on the order of the checks.
	local function constrain_names(lhs, declared, from, to)
		if lhs.closed or (lhs.file or lhs.found_in) ~= state.path then
			return
		end
		local own = unview(declared)
		for _, key in ipairs(own.order) do
			if not lhs.fields[key] and not types.fits(NIL, own.fields[key].get, from) then
				return types.bind(lhs, declared, from and from.file == state.path and from or state.site)
			end
		end
		for _, key in ipairs(own.order) do
			if lhs.fields[key] then
				constrain(of_entry(lhs.fields[key]), own.fields[key].get, from, to)
			end
		end
	end

	-- receiver?: what a method is called on, if it isn't lhs: a string
	local function constrain_table(lhs, rhs, from, to, receiver)
		local whole, label, to_label = lhs, nil, nil
		lhs, label = unview(lhs)
		rhs, to_label = unview(rhs)
		if rhs.declared or rhs.open then
			local own = as_parent(lhs, rhs)
			if own then
				change(whole, label, to_label, "handed")
				return own ~= rhs and constrain_args(own, rhs, lhs, from, to, to_label and label, to_label) or nil
			elseif (rhs.declared or rhs.bound) and lhs.open and not lhs.class and not lhs.instances and not lhs.bound then
				if state.names and not lhs.is_map then
					-- A file without types doesn't say what the table is. The names in a map aren't known.
					return constrain_names(lhs, rhs.declared and rhs or rhs.bound, from, to)
				end
				return state.fail("untyped", lhs, rhs, from, to)
			end
			return state.fail("kind", lhs, rhs, from, to)
		elseif rhs.shape and (lhs.class or lhs.shape and lhs.shape ~= rhs.shape) then
			return state.fail("kind", lhs, rhs, from, to)
		elseif rhs.shape and lhs.open and not lhs.closed then
			-- As with a declared type, the first one that it is used as is its own.
			lhs.shape = rhs.shape
		end
		-- What fails from here on is about what is in the table, or comes out of it, and not about the table.
		local was_inner = state.is_inner
		for key, wanted in in_order(rhs.fields) do
			state.is_inner = was_inner
			if wanted.call then
				-- x:m(...): the method gets the x that it was found in, so each case of a union its own.
				local func = types.read(whole, key, wanted, from, to)
				state.is_inner = true
				local pattern = func and func.facts and func.facts.pattern
				if pattern then
					func = state.signature(pattern, wanted.captures)
				end
				if func then
					constrain(func, types.with_self(wanted.call, receiver or whole, from), from, to)
				end
			elseif wanted.get then
				local found = types.read(whole, key, wanted, from, to)
				state.is_inner = true
				if found then
					-- What is in a variable has places of its own; anything else shows where it is read.
					constrain(found, wanted.get, found.kind == "var" and from or to, to)
				end
			end
			if wanted.set then
				types.write(whole, key, wanted.set, to, from)
			end
		end
		if rhs.index then
			local can_be_set = rhs.index.value.set ~= nil
			local is_set = can_be_set and not to_label
			if can_be_set then
				change(whole, label, to_label, rhs.shape and "handed" or "write")
				label = to_label and label
			end
			-- A new table that is used as a list, a map or a set is one from then on, also where it is only read.
			local index = index_of(lhs, is_set or can_be_set and rhs.shape ~= nil and not lhs.closed)
			if not index then
				return state.fail("no index", lhs, rhs, from, to)
			end
			state.is_inner = true
			local key, value = rhs.index.key, rhs.index.value
			local before, where = state.site, key_site(to)
			if before == to and where ~= to then
				state.site, state.is_inner = where, false
			end
			constrain(key.set, readonly.mode and not is_set and as_demand(index.key.set, readonly.ALWAYS) or index.key.set, where, from)
			state.site, state.is_inner = before, true
			if key.get then
				constrain(types.view(index.key.get, label), as_demand(key.get, to_label), from, to)
			end
			if value.get then
				constrain(types.view(index.value.get, label), optional(as_demand(value.get, to_label)), from, to)
			end
			if is_set and index.value.set then
				constrain(value.set, index.value.set, to, from)
			elseif is_set then
				state.fail("read-only", lhs, rhs, from, to)
			elseif can_be_set and to_label ~= readonly.ALWAYS then
				given(to_label, constrain_changeable, lhs, rhs, from, to)
			end
		end
		state.is_inner = was_inner
	end

	-- Whether this was handed on for closed variables before.
	local function is_passed(lhs, rhs)
		local seen = state.passed[lhs] or {}
		state.passed[lhs] = seen
		return is_seen(seen, rhs)
	end

	-- Whether a closed variable tells of a value that arrives in it. seen: the variables that were visited; seen.like: the
	-- first type in them that it has to be compared with then, or nil
	local tells
	tells = deep(function(rhs, lhs, seen)
		seen[rhs] = true
		for _, lower in ipairs(rhs.lower) do
			local fits = is_a(lhs, lower)
			if fits and lhs.view_of and lower.kind == "table" then
				-- Whoever reads it there can only change it if they can change all that is there.
				seen.has_view, seen.label, fits = true, readonly.join(seen.label, (select(2, unview(lower)))), false
			end
			if fits or lower.kind == "var" and not seen[lower] and tells(lower, lhs, seen) then
				return true
			elseif fits == nil or lower.class and lhs.kind == "table" then
				seen.like = seen.like or types.is_ground(lower) and lower or nil
			end
		end
		return false
	end)

	-- A value of another file arrives in a variable of a finished one. Nothing in that changes by it.
	local function arrive(lhs, rhs, from)
		local failed = state.failed
		for index = 1, #rhs.upper do
			given(rhs.upper_if and rhs.upper_if[index], constrain, lhs, rhs.upper[index], from, rhs.upper_from[index])
		end
		local seen = {}
		if rhs.closed ~= "read" or state.failed > failed or tells(rhs, lhs, seen) then
			return
		elseif seen.has_view then
			change(lhs, select(2, unview(lhs)), seen.label, "handed")
		elseif seen.like then
			constrain(lhs, seen.like, from, state.site)
		else
			state.fail("closed", lhs, rhs, from, state.site)
		end
	end

	-- constrain(lhs, rhs, from, to): what is an `lhs` also has to be an `rhs`. from, to: the sites where the value and the
	-- demand come from. state.site is what is being checked now.
	constrain = deep(function(lhs, rhs, from, to)
		if lhs == rhs or lhs.is_wrong or rhs.is_wrong then
			return
		end
		local left, right = lhs.kind, rhs.kind
		if left == "poly" then
			return constrain(instantiate(lhs), rhs, from, to)
		elseif right == "top" then
			return
		elseif left == "union" then
			local own, other = lhs.viewed or lhs, rhs.viewed or rhs
			if own.args and own.constructor == other.constructor then
				local label, to_label = lhs.readonly_by, rhs.readonly_by
				label = not readonly.is_changeable(label) and label or nil
				to_label = not readonly.is_changeable(to_label) and to_label or nil
				change(lhs, label, to_label, "handed")
				return constrain_args(own, other, lhs, from, to, to_label and label, to_label)
			end
			compare_once(lhs, rhs, function()
				for _, member in ipairs(lhs.members) do
					constrain(member, rhs, from, to)
				end
			end)
		elseif left == "var" and lhs.closed and (right ~= "var" or rhs.closed) then
			if not is_passed(lhs, rhs) then
				for index = 1, #lhs.lower do
					given(lhs.lower_if and lhs.lower_if[index], constrain, lhs.lower[index], rhs, lhs.lower_from[index], to)
				end
			end
		elseif left == "var" and not lhs.closed and (right ~= "var" or rhs.level <= lhs.level) then
			if is_seen(grow(lhs, "seen_upper"), rhs) then
				return
			end
			adjust(rhs, lhs.level)
			local count = #lhs.lower
			types.add_bound(lhs, "upper", rhs, to)
			for index = 1, count do
				given(lhs.lower_if and lhs.lower_if[index], constrain, lhs.lower[index], rhs, lhs.lower_from[index], to)
			end
		elseif right == "var" then
			if left == "table" then
				types.complete(lhs)
			end
			if rhs.closed then
				return not is_passed(lhs, rhs) and arrive(lhs, rhs, from) or nil
			end
			if is_seen(grow(rhs, "seen_lower"), lhs) then
				return
			end
			from = rhs.origin or from
			adjust(lhs, rhs.level)
			local count = #rhs.upper
			types.add_bound(rhs, "lower", lhs, from)
			for index = 1, count do
				given(rhs.upper_if and rhs.upper_if[index], constrain, lhs, rhs.upper[index], from, rhs.upper_from[index])
			end
		elseif right == "split" then
			route(lhs, rhs, from, to)
		elseif right == "union" then
			constrain_union(lhs, rhs, from, to)
		elseif right == "changed" then
			if left == "table" then
				change(lhs, select(2, unview(lhs)), rhs.readonly_by, "handed")
			end
		elseif right == "handled" then
			local entry = left == "table" and lhs.declared and lhs.fields[rhs.key]
			if entry and entry.tag or rhs.is_impossible then
				state.fail("unhandled", lhs, rhs, from, to)
			end
		elseif right == "none" then
			if left ~= "nil" and not lhs.unstated then
				state.fail("returned", lhs, rhs, from, to)
			end
		elseif right == "some" or right == "stored" then
			if not is_a(lhs, rhs) then
				state.fail("kind", lhs, rhs, from, to)
			end
		elseif right == "ordered" then
			local base = base_of(lhs)
			if base ~= NUMBER and base ~= STRING or rhs.base and rhs.base ~= base then
				return state.fail("kind", lhs, rhs, from, to)
			end
			if rhs.closed and not rhs.base then
				return state.fail("closed", lhs, rhs, from, to)
			end
			rhs.base = rhs.base or base
		elseif left == "function" and right == "function" then
			if rhs.declared then
				if not lhs.made_for and lhs.is_argument then
					lhs.made_for = rhs
					state.lent[lhs] = lhs.is_finished and rhs or nil
				end
				local own = as_parent(lhs.made_for or lhs, rhs)
				if not own then
					return state.fail("kind", lhs, rhs, from, to)
				elseif not lhs.made_for then
					return own ~= rhs and constrain_args(own, rhs, lhs, from, to) or nil
				end
			end
			return constrain_function(lhs, rhs, from, to)
		elseif left == "table" and right == "table" then
			constrain_table(lhs, rhs, from, to)
		elseif base_of(lhs) == STRING and right == "table" and next(rhs.fields) and not rhs.index and not rhs.declared
			and not rhs.open then
			-- The methods of strings.
			constrain_table(state.string_library, rhs, from, to, lhs)
		elseif base_of(lhs) ~= rhs and not (left == "prim" and as_parent(lhs, rhs)) then
			state.fail("kind", lhs, rhs, from, to)
		end
	end)

	-- A variable that an error was found for fits everything from here on, as the error types of compilers do. Otherwise all
	-- that comes to a parameter without a type would mix in what it is used for, which grows with the square of the program.
	function types.give_up(var)
		var.is_wrong, var.lower, var.upper, var.lower_from, var.upper_from, var.lower_if, var.upper_if = true, {}, {}, {}, {}, nil, nil
	end

	-- The only way in: checks `lhs` against `rhs` for a site { file, node, kind, ... }; see errors.lua.
	function types.constrain(lhs, rhs, site)
		local before, was_inner = state.site, state.is_inner
		state.site, state.is_inner = site, false
		constrain(lhs, rhs, site, site)
		state.site, state.is_inner = before, was_inner
	end

	-- Tables of other parts --------------------------------------------------------------------------------------------

	function types.demand(key, entry)
		return { kind = "table", fields = { [key] = entry } }
	end

	-- A table that holds values by keys of any number. set: what can be written, if it isn't what is read, or false
	function types.map(key, value, set)
		return { kind = "table", fields = {}, index = {
			key = { get = key, set = key },
			value = { get = value, set = set == nil and value or set or nil } } }
	end

	-- frame?, branch?: see above
	function types.new_table(node, file, frame, branch)
		return { kind = "table", open = true, fields = {}, later = {}, level = state.level, node = node, file = file,
			frame = frame, branch = branch }
	end

	new_generics(state, types)
	lines = new_lines(types)
	return types
end

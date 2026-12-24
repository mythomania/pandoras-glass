-- The translation of checked files into the core: section 3 of docs/types.md. What it makes is a program of core.lua,
-- which core.check then checks without any help from here.
--
-- translate(path, parsed, requires, role, refused) -> file, result. The file is done and sealed: see seal.lua. What comes
-- out depends on these arguments and on nothing else.
--   parsed, requires: see prepare.lua
--   role: "main", what runs and may return anything; "part", one of several that run one after the other; or "required"
--   refused: { [Call] = message }, the calls of `require` that aren't possible where they are in the program
-- result = { core, errors, calls, types }. core: a file of core.lua, which only counts if there are no errors here
--     and in what the file requires. errors: of the form in source_file.lua, with `cause`: see new_error
--     calls: { node, path, is_first }[], the calls of `require` in their order. is_first: whether the other file can run
--     there for the first time. types: { [node] = type } of each Function, Table, and local, for tests
--
-- Files are gone through again and again, see learned.lua. What a pass finds out about a result, a class field, a
-- captured local or a local that a loop assigns can only grow. Once nothing grows, a last pass makes the terms and the
-- errors.
local any_number = require("any_number")
local core = require("core")
local find_types = require("find")
local learned = require("learned")
local library = require("library")
local locals = require("locals")
local made_here = require("made_here")
local prepare = require("prepare")
local same_object = require("same_object")
local seal = require("seal")
local source_file = require("source_file")
local table_types = require("parts")
local translate_wrappers = require("translate_wrappers")
local wording = require("wording")

local strip, constant_key = locals.strip, locals.constant_key
local same, optional, func_type, show = core.same, core.optional, core.func, wording.show
local NUMBER, STRING, BOOLEAN = core.number, core.string, core.boolean
-- The type for what nothing is known about, where any will do.
local ANY = { kind = "Boolean", is_any = true }
local TRUE, FALSE = { constant = true }, { constant = false }
-- How many passes one file may take. Only a chain of variables is why it takes many, as each pass can carry a `nil` one
-- further.
local PASSES = 4000

-- The type of what is known to be `nil` and nothing else: any Optional will do for it.
local NOTHING = core.named("nil")
local NIL = optional(NOTHING)
-- What has no type yet, or none because of an error. It never gets into a program without an error.
local UNKNOWN = { kind = "Unknown" }
-- What is known of something if no type fits all that it gets: UNKNOWN for good.
local NEVER = { kind = "Unknown" }

local function is_nil(found)
	return found.kind == "Optional" and found.of == NOTHING
end

local LIBRARIES, CONSTANTS, INSTEAD = library.tables, library.constants, library.instead
local FORMS, COUNTS_ARGUMENTS = library.forms, library.counts_arguments

local function copy(map)
	local result = {}
	for key, value in pairs(map) do
		result[key] = value
	end
	return result
end

local counted, with_article = wording.counted, wording.type

local function can_be_false(found)
	return found.kind == "Boolean" or found.kind == "Parameter" or found.kind == "Unknown"
end

local function is_call(node)
	return node.type == "Call" or node.type == "MethodCall"
end


local function translate(path, parsed, requires, role, refused)
	local errors = {}
	-- What is being translated:
	--   file; env: { [declaration] = binding } of the locals; here: where the next term goes, { term, field, level,
	--   dead, ended }. level: 0 where the code certainly runs, once
	--   dead: a number if the types say that this never runs, or nothing gets here. It is checked like all code, but its
	--   terms go nowhere, and nothing is learned from what leaves it. Within such code, a larger number is what never
	--   runs even if that does. ended: the path ended before, so nothing leaves it
	--   tested: what a test on the way here found not to be `nil`, though only a test of a local counts:
	--   { text, node, before = tested }
	--   is_shared: something else uses the same env, so that it can't be changed
	--   frame: { func, results?, simple?, export? }, the function; loops: { leave, continue }[]; chain: the label of `?.`
	--   is_called: whether the name that is read next is called. in_table: within the table of a caretaker
	--   place: how many groups of definitions were placed before, see `place`; only while learning
	-- env: a table that has what the function in it binds. The rest it gets by its metatable, see `inside`
	-- A binding is { atom, type, origin } for a `let`; { ref, type, func, fixed } for a `ref`; or { thing }, another
	-- name. origin: the same as long as only tests have changed what is known of the local. For messages, it is also a
	-- source: { node?, from?, id?, slot? }, where a value comes from. node: the expression; from: the source of the local
	-- that this is, or of what arrived here; id: of a local that has no value yet; slot: of a parameter
	local now
	local parents
	-- learning: the state of learned.lua while a file is gone through to learn, otherwise nothing.
	-- changed: whether the pass has learned something. raised: a cell, whether it found that a parameter or a result can
	-- be missing. pass: which one it is. last_grown: the node where it learned something last
	local learning, changed, raised, pass, last_grown
	local calls = {}  -- see above

	-- more?: { text?, places?, cause?, beside? }, see source_file.lua for text and places
	--   cause: anything that is the same for errors that are one mistake, which are reported as one: the first of them.
	--   beside: what that one says about the place of this one, if it isn't only listed there
	local function new_error(node, message, more)
		return { file = path, from = node.from, to = node.to, message = message, text = more and more.text,
			places = more and more.places, cause = more and more.cause, beside = more and more.beside }
	end

	local function report(node, message, more)
		if not learning then
			errors[#errors + 1] = new_error(node, message, more)
		end
	end

	local function code(node)
		return wording.code(node, now.file.source)
	end

	-- What is known of the file, see learned.lua.
	local function state()
		return now.file.learned
	end

	-- What section 5 says that isn't written: see find.lua. message?: to report if there is no answer
	local function ask(role, node, message, key)
		local answer = state().ask_types(now.file.found.find, learned.same_answers, role, node, key)
		if not answer and message then
			report(node, message)
		end
		return answer
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Types

	local function strip_optional(found)
		return found.kind == "Optional" and found.of or found
	end

	local function report_any_number(node)
		report(node, node.type == "Vararg"
			and "nothing is known about '...', not even how many there are: it can only be handed on whole"
			or "nothing is known about what " .. code(node) .. " gives, not even how many: it can only be handed on whole", {
			text = "at the end of 'return', or to a function that takes '...'", cause = now.frame.func })
	end

	local function extends(from, to)
		if from == to then
			return true
		end
		local seen, waiting = { [from] = true }, { from }
		while #waiting > 0 do
			local one = table.remove(waiting)
			for _, parent in ipairs(one.stands_for and { one.stands_for } or parents[one] or {}) do
				if parent == to then
					return true
				elseif not seen[parent] then
					seen[parent] = true
					waiting[#waiting + 1] = parent
				end
			end
		end
		return false
	end

	-- The case of a OneOf that a record goes to.
	local function case_for(one_of, named)
		for _, case in ipairs(one_of.cases) do
			if extends(named, case) then
				return case
			end
		end
		return nil
	end

	local function fits(from, to)
		if from == UNKNOWN or to == UNKNOWN or same(from, to) then
			return true
		elseif to.kind == "Optional" then
			return is_nil(from) or fits(strip_optional(from), to.of)
		elseif from.kind == "Named" and to.kind == "Named" then
			return extends(from, to)
		elseif from.kind == "Named" and to.kind == "OneOf" then
			return case_for(to, from) ~= nil
		elseif from.kind == "OneOf" and to.kind == "OneOf" then
			for _, case in ipairs(from.cases) do
				if not core.has_case(to, case) then
					return false
				end
			end
			return true
		end
		return false
	end

	-- The least type that both fit, if one of them already does apart from Optional. narrowed: both are what tests left
	-- of the same value, so the cases of both are possible. Something without a type and `nil` have none together: the
	-- Optional isn't known.
	local function join(a, b, narrowed)
		if a == UNKNOWN and is_nil(b) or b == UNKNOWN and is_nil(a) then
			return UNKNOWN
		elseif a == UNKNOWN or b ~= UNKNOWN and fits(a, b) then
			return b
		elseif b == UNKNOWN or fits(b, a) then
			return a
		elseif a.kind == "Optional" or b.kind == "Optional" then
			local inner = is_nil(a) and strip_optional(b) or is_nil(b) and strip_optional(a)
				or join(strip_optional(a), strip_optional(b), narrowed)
			return inner and optional(inner)
		elseif narrowed and (a.kind == "Named" or a.kind == "OneOf") and (b.kind == "Named" or b.kind == "OneOf") then
			local cases = {}
			for _, side in ipairs({ a, b }) do
				for _, case in ipairs(side.kind == "OneOf" and side.cases or { side }) do
					if not core.has_case({ cases = cases }, case) then
						cases[#cases + 1] = case
					end
				end
			end
			return core.one_of(cases)
		end
		return nil
	end

	local function has_unknown(found)
		if found.kind == "Optional" then
			return has_unknown(found.of)
		elseif found.kind == "Map" then
			return has_unknown(found.key) or has_unknown(found.value)
		elseif found.kind == "Function" then
			for _, list in ipairs({ found.params, found.results }) do
				for _, inner in ipairs(list) do
					if has_unknown(inner) then
						return true
					end
				end
			end
		end
		return found == UNKNOWN
	end

	local binding_of

	-- Where the value of an expression comes from.
	local function source_of(node)
		local binding = node and binding_of(node)
		return { node = node, from = binding, file = now.file }
	end

	-- The test of an expression that isn't a local, if there was one on this path, though it doesn't count.
	local function test_of(node)
		node = strip(node)
		local text, tested = now.file.source:sub(node.from, node.to), now.here.tested
		while tested and tested.text ~= text do
			tested = tested.before
		end
		return tested
	end

	-- Says that `nil` may be at a parameter or result whose type isn't written, because of node. is_absent: nothing is
	-- given there, or not as many results as `position`. Returns whether that is possible; then it is so from the next
	-- pass on. Code that never runs says nothing, and may do it.
	local function raise(file, slot, only_ask, source)
		local possible, is_new = file.found.raise(slot, only_ask, source)
		if is_new then
			state().write(raised, true)
		end
		return possible, is_new
	end

	local function make_optional(slot, node, is_absent, position)
		if not slot then
			return false
		end
		local source = node and source_of(node)
		if source then
			source.is_absent, source.position, source.is_tested = is_absent, position, not is_absent and test_of(node) ~= nil
		end
		-- As it was before: raising it is something that this says.
		local was_raised = state().ask_types(now.file.found.is_raised, rawequal, slot)
		local possible = state().say(raise, now.file, slot, now.here.dead, source)
		return possible and (now.here.dead or not was_raised or state().read(raised))
	end

	-- Two types that would be equal if some parameters and results of functions were Optional, which nothing says yet.
	-- Returns whether they will be. node: where they meet
	local function settle(a, b, node)
		a, b = strip_optional(a), strip_optional(b)
		if a.kind ~= b.kind then
			return false
		elseif a.kind == "Map" then
			return settle(a.key, b.key, node) or settle(a.value, b.value, node)
		elseif a.kind ~= "Function" or #a.params ~= #b.params or #a.results ~= #b.results then
			return false
		end
		local settled = false
		for _, field in ipairs({ "params", "results" }) do
			for index, one in ipairs(a[field]) do
				local other = b[field][index]
				if one.kind ~= "Optional" and other.kind == "Optional" then
					settled = make_optional(a.slots and a.slots[field][index], node) or settled
				elseif one.kind == "Optional" and other.kind ~= "Optional" then
					settled = make_optional(b.slots and b.slots[field][index], node) or settled
				end
				settled = settle(one, other, node) or settled
			end
		end
		return settled
	end

	-- The type that section 5 finds for two that don't fit each other.
	local function common(a, b, role, node, key)
		if settle(a, b) then
			return UNKNOWN
		end
		local answer = ask(role, node, nil, key)
		if not answer or answer == UNKNOWN then
			return answer
		end
		answer = (a.kind == "Optional" or b.kind == "Optional") and answer.kind ~= "Optional" and optional(answer) or answer
		return fits(a, answer) and fits(b, answer) and answer or nil
	end

	-- What is known of `key` of `owner` so far, or nothing.
	local function known(owner, key)
		local found = state().known(owner, key)
		return found == NEVER and UNKNOWN or found
	end

	local function grow(owner, key, value, node)
		state().set_known(owner, key, value)
		changed, last_grown = true, node
		-- The type of a definition table or a class has it as well, from the next time that `refresh` is called.
		local definition = now.file.definition_of[owner]
		local made = definition and definition.table or owner.entries and owner
		if made and made.stale then
			made.stale[definition and definition.key or key] = true
		end
	end

	local function join_known(owner, key, found, node, source)
		if source and found.kind == "Optional" then
			state().set_source(owner, key, source)
		end
		found = has_unknown(found) and UNKNOWN or found
		local before = state().known(owner, key)
		if before == NEVER then
			return UNKNOWN
		end
		local all = before and (join(before, found) or common(before, found, "kept", owner, key)) or not before and found
		if not all then
			return nil
		elseif all == UNKNOWN and before and before ~= UNKNOWN and not is_nil(before) then
			-- That stays so, as every pass has to learn something new.
			grow(owner, key, NEVER, node)
			return UNKNOWN
		elseif not before or before ~= all and not (before.kind == all.kind and same(before, all)) then
			grow(owner, key, all, node)
			return all
		end
		return before
	end

	-- dead: as in `now.here`
	local function add_known(owner, key, found, node, source, dead)
		local here = now.here
		if here.dead ~= dead then
			now.here = { dead = dead }
		end
		local all = join_known(owner, key, found, node, source)
		now.here = here
		return all
	end

	-- Adds a type to what is known of `key` of `owner`. Returns the type for all so far, or nothing if there is none.
	-- source?: where it comes from
	local function learn(owner, key, found, node, source)
		return state().say(add_known, owner, key, found, node, source, now.here.dead)
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Terms

	local function next_dead(dead)
		return (dead or 0) + 1
	end

	-- Whether this never runs, even if what is there with `dead` does.
	local function is_dead_within(here, dead)
		return (here.dead or 0) > (dead or 0)
	end

	local function emit(term)
		local here = now.here
		here.term[here.field] = term
		now.here = { term = term, field = "body", level = here.level, dead = here.dead, tested = here.tested }
	end

	local function finish_path(term)
		local here = now.here
		if term then
			here.term[here.field] = term
		end
		now.here = { term = {}, field = "body", level = here.level, dead = next_dead(here.dead), ended = true }
	end

	local function new_var(name, found)
		return { name = name, type = found }
	end

	local function let(value, found, name)
		local var = new_var(name or value.kind, found)
		emit({ kind = "Let", var = var, value = value })
		return var
	end

	-- Calls callee, with types already checked. Returns the variables of the results.
	local function call(callee, args, results, type_args, node)
		local vars = {}
		for index, result in ipairs(results) do
			vars[index] = new_var("result", result)
		end
		emit({ kind = "Call", vars = vars, callee = callee, type_args = type_args, args = args,
			at = node and { file = now.file.path, from = node.from, to = node.to } })
		return vars
	end

	local function operator(name, args, result, type_args)
		return call({ library = name }, args, { result }, type_args)[1]
	end

	-- Splits the path at a term. Returns where it goes on in each of these fields.
	local function split(term, ...)
		local here = now.here
		here.term[here.field] = term
		local ways = {}
		for index, field in ipairs({ ... }) do
			ways[index] = { term = term, field = field, level = here.level + 1, dead = here.dead, tested = here.tested }
		end
		return unpack(ways)
	end

	-- Goes on somewhere with env.
	local function go(here, env)
		now.here, now.env, now.is_shared = here, env, true
	end

	local function copy_env(env)
		return setmetatable(copy(env), getmetatable(env))
	end

	local function set_binding(declaration, binding)
		if now.is_shared then
			now.env, now.is_shared = copy_env(now.env), false
		end
		now.env[declaration] = binding
	end

	-- The env of a definition: empty, with `around` behind it, what is bound where it is placed.
	local function around(definition, declaration)
		return definition.around[declaration]
	end
	local function inside(definition)
		local file = now.file
		return setmetatable({}, { __index = function(env, declaration)
			local found = file.learned.ask(around, learned.same_bindings, definition, declaration)
			if found then
				rawset(env, declaration, found)
			end
			return found
		end })
	end


	local start, open, jump

	-- Turns an atom into one of another type that it `fits`.
	local function adapt(atom, from, to)
		if from == UNKNOWN or to == UNKNOWN or same(from, to) then
			return atom
		elseif is_nil(from) then
			return { none = to }
		elseif to.kind == "Optional" and from.kind == "Optional" then
			local env = now.env
			now.is_shared = true
			local label = open()
			local term = { kind = "Case", value = atom, var = new_var("value", from.of) }
			local none, some = split(term, "none", "some")
			go(none, env)
			jump(label, { atom = { none = to }, type = to })
			go(some, env)
			local inner = adapt(term.var, from.of, to.of)
			jump(label, { atom = let({ kind = "Some", value = inner }, to), type = to })
			return (start(label, to))
		elseif to.kind == "Optional" then
			return let({ kind = "Some", value = adapt(atom, from, to.of) }, to)
		elseif to.kind == "Named" then
			return let({ kind = "View", type = to, value = atom }, to)
		end
		if from.kind == "Named" then
			local case = case_for(to, from)
			atom = adapt(atom, from, case)
		end
		return let({ kind = "Inject", type = to, value = atom }, to)
	end

	local report_missing, report_wrong

	-- The same, or an error at node. Returns an atom in any case. slot?: see find.lua, if `to` is the type of a
	-- parameter or a result. wants, a, b, c: what wants that type, a key of `clauses` and its arguments
	local function convert(atom, from, to, node, slot, wants, a, b, c)
		if fits(from, to) then
			return adapt(atom, from, to)
		elseif from.kind == "Optional" and to.kind ~= "Optional" and (is_nil(from) or fits(from.of, to))
			and make_optional(slot, node, c == "absent", wants == "result" and a) or settle(from, to, node) then
			return atom
		elseif has_unknown(from) or has_unknown(to) then
			return atom
		end
		report_wrong(from, to, node, wants, a, b, c)
		return atom
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Where paths meet

	-- Declares a place that paths can jump to, before they split. Code that comes next is before that place.
	function open(node)
		local here = now.here
		local term = { kind = "Join", label = {}, params = {} }
		here.term[here.field] = term
		now.here = { term = term, field = "rest", level = here.level + 1, dead = here.dead, tested = here.tested }
		now.is_shared = true
		return { term = term, env = now.env, edges = {}, dead_edges = {}, level = here.level, dead = here.dead,
			tested = here.tested, node = node }
	end

	-- value?: { atom, type, node? }, handed to what follows the label. All jumps to it have one, or none has.
	-- more?: further values, which are `nil` in jumps that don't have them
	function jump(label, value, more)
		local here = now.here
		if not here.ended then
			local edges = is_dead_within(here, label.dead) and label.dead_edges or label.edges
			edges[#edges + 1] = { here = here, env = now.env, value = value, more = more or {} }
			now.is_shared = true
		end
		finish_path()
	end

	-- The type for all of these, or an error at node.
	-- name?: what it is called, if not as `node`. key: what it is, for section 5. sources?: where each comes from
	local function join_all(types, narrowed, node, name, key, sources)
		local all = types[1]
		for index = 2, #types do
			local found = types[index]
			local both = join(all, found, narrowed) or common(all, found, "joined", node, key)
			if not both then
				local places = {}
				for place = 1, index do
					local at = sources and sources[place].node
					if at and at ~= node and (place == index or not same(types[place], types[place - 1] or UNKNOWN)) then
						places[#places + 1] = { from = at.from, to = at.to, text = with_article(types[place]) }
					end
				end
				report(node, (name or code(node)) .. " would be " .. with_article(all) .. " or " .. with_article(found) .. " here", {
					places = places })
				return UNKNOWN
			end
			all = both
		end
		return all
	end

	-- Goes on after a label. Returns the atom and type of the value that arrived, and a list of the further ones,
	-- { atom, type }[]. hint: the type wanted for it
	function start(label, hint)
		local edges, term, dead = label.edges, label.term, label.dead
		if #edges == 0 then
			-- Nothing jumps here, but the core wants a term.
			term.body = { kind = "Fail", message = { constant = "never" } }
			edges, term, dead = label.dead_edges, { params = {} }, next_dead(label.dead)
			if #edges == 0 then
				now.here = { term = {}, field = "body", level = label.level, dead = dead, ended = true, tested = label.tested }
				now.env, now.is_shared = label.env, true
				return { none = NIL }, UNKNOWN, {}
			end
		end
		local args, env, is_same, tested = {}, label.env, true, edges[1].here.tested
		for index, edge in ipairs(edges) do
			args[index] = {}
			is_same = is_same and edge.env == env
			tested = tested == edge.here.tested and tested or label.tested
		end
		env = is_same and env or copy_env(env)
		local function add(name, found, values)
			local param = new_var(name, found)
			term.params[#term.params + 1] = param
			for index, edge in ipairs(edges) do
				now.here, now.env, now.is_shared = edge.here, edge.env, true
				local value = values[index]
				args[index][#term.params] = fits(value.type, found) and adapt(value.atom, value.type, found) or value.atom
				edge.here = now.here
			end
			return param
		end
		local differing, seen = {}, {}
		for _, edge in ipairs(is_same and {} or edges) do
			for declaration, binding in pairs(edge.env) do
				local before = not seen[declaration] and label.env[declaration]
				if before and before.atom and binding.atom ~= before.atom then
					seen[declaration], differing[#differing + 1] = true, declaration
				end
			end
		end
		table.sort(differing, function(a, b)
			return a.from < b.from
		end)
		for _, declaration in ipairs(differing) do
			local narrowed, bindings, types = true, {}, {}
			for index, edge in ipairs(edges) do
				local binding = edge.env[declaration]
				bindings[index], types[index] = binding, binding.type
				narrowed = narrowed and binding.origin == bindings[1].origin
			end
			local name = now.file.locals[declaration] and now.file.locals[declaration].name or "self"
			local found = join_all(types, narrowed, label.node or now.file.chunk, "'" .. name .. "'", declaration, bindings)
			local from = found.kind == "Optional" and bindings[1]
			for index = 2, from and #bindings or 0 do
				from = from.type.kind == "Optional" and from or bindings[index]
			end
			env[declaration] = { atom = add(name, found, bindings), type = found,
				origin = narrowed and bindings[1].origin or {}, from = from or nil }
		end
		local result, result_type
		if edges[1].value then
			local values, types, all_fit = {}, {}, hint ~= nil and not hint.partial
			for index, edge in ipairs(edges) do
				values[index], types[index] = edge.value, edge.value.type
				all_fit = all_fit and fits(edge.value.type, hint)
			end
			result_type = all_fit and hint or join_all(types, false, label.node or now.file.chunk, nil, "value", values)
			result = add("value", result_type, values)
		end
		local more, count = {}, 0
		for _, edge in ipairs(edges) do
			count = math.max(count, #edge.more)
		end
		for place = 1, count do
			local values, types = {}, {}
			for index, edge in ipairs(edges) do
				values[index] = edge.more[place] or { atom = { none = NIL }, type = edge.value.type == UNKNOWN and UNKNOWN or NIL }
				types[index] = values[index].type
			end
			local found = join_all(types, false, label.node or now.file.chunk)
			more[place] = { atom = add("value", found, values), type = found }
		end
		for index, edge in ipairs(edges) do
			edge.here.term[edge.here.field] = { kind = "Jump", label = term.label, args = args[index] }
		end
		now.here = { term = term, field = "body", level = label.level, dead = dead, tested = tested }
		now.env, now.is_shared = env, is_same
		return result, result_type, more
	end

	-- Starts a loop: what comes next runs once each round. extra?: { atom, type }, a further variable of the loop.
	-- Returns the loop, and the variable for this round.
	local function start_loop(node, extra)
		local loop = { node = node, declarations = {}, types = {}, term = { kind = "Join", label = {}, params = {} },
			dead = now.here.dead }
		local args, env, params = {}, now.env, loop.term.params
		for declaration in pairs(now.file.assigned[node]) do
			if env[declaration] and env[declaration].atom then
				loop.declarations[#loop.declarations + 1] = declaration
			end
		end
		table.sort(loop.declarations, function(a, b)
			return a.from < b.from
		end)
		local inner = copy_env(env)
		for index, declaration in ipairs(loop.declarations) do
			local before = env[declaration]
			local found = learn(node, declaration, before.type, node, before) or before.type
			loop.types[index] = found
			args[index] = adapt(before.atom, before.type, found)
			params[index] = new_var("loop", found)
			inner[declaration] = { atom = params[index], type = found, origin = {},
				from = state().source(node, declaration) }
		end
		if extra then
			args[#args + 1], params[#params + 1] = extra.atom, new_var("round", extra.type)
		end
		local body, rest = split(loop.term, "body", "rest")
		if not rest.dead then
			loop.term.rest = { kind = "Jump", label = loop.term.label, args = args }
		end
		go(body, inner)
		return loop, extra and params[#params]
	end

	local function next_round(loop, extra)
		if now.here.ended or is_dead_within(now.here, loop.dead) then
			return
		end
		local args = {}
		for index, declaration in ipairs(loop.declarations) do
			local binding = now.env[declaration]
			if not learn(loop.node, declaration, binding.type, loop.node, binding) then
				join_all({ loop.types[index], binding.type }, false, loop.node,
					"'" .. now.file.locals[declaration].name .. "'", nil, { {}, binding })
			end
			args[index] = fits(binding.type, loop.types[index])
				and adapt(binding.atom, binding.type, loop.types[index]) or binding.atom
		end
		args[#args + 1] = extra
		finish_path({ kind = "Jump", label = loop.term.label, args = args })
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Names

	local value, values, results_of, some_results, run_file, thing_as_value

	local function is_ref(declaration)
		local found = now.file.locals[declaration]
		return found and found.captured and #found.assigns > 0
	end

	-- Gives a new local its value. written?: its type. given?: the expression that gives it; slot?: that of a parameter,
	-- or of the result that it is
	local function bind(declaration, atom, found, written, node, given, slot)
		if written then
			atom, found = convert(atom, found, written, node, nil, "is", declaration), written
		end
		local from = given and found.kind == "Optional" and binding_of(given) or nil
		local id = not given and declaration or nil
		now.file.types[declaration] = found
		if is_ref(declaration) then
			local source = { node = given, from = from, id = id, slot = slot, file = now.file }
			local kept = written or learn(declaration, "ref", found, node, source) or found
			atom = adapt(atom, found, kept)
			local name = now.file.locals[declaration].name
			set_binding(declaration, { ref = let({ kind = "Ref", value = atom }, core.ref(kept), name), type = kept,
				func = now.frame.func, fixed = written ~= nil,
				from = kept.kind == "Optional" and state().source(declaration, "ref") or source })
		else
			set_binding(declaration, { atom = atom, type = found, origin = {}, node = given, from = from, id = id, slot = slot })
		end
	end

	local function read_binding(binding)
		if binding.ref then
			return let({ kind = "Get", ref = binding.ref }, binding.type), binding.type
		end
		return binding.atom, binding.type
	end

	-- Whether a definition or an entry is there already. While learning, those that come later are still there from the
	-- last pass. `place` of a thing: that of `now` where it came to be, if that was around the definitions.
	local function is_there(thing)
		return not now.place or thing.file ~= now.file or not thing.place or thing.place <= now.place
	end

	-- What an entry of a definition table that is no function was given: { thing } or { atom, type }.
	local function binding_in(entry)
		return is_there(entry) and entry.binding or nil
	end
	local function binding_of_entry(entry)
		return state().ask(binding_in, learned.same_bindings, entry)
	end

	-- What a name leads to when it isn't a value of its own: a definition, a table or an entry of locals.lua, or
	-- { kind = "library", name }.
	local function thing_of(node)
		node = strip(node)
		if node.type == "Name" then
			local declaration = now.file.declarations[node]
			if type(declaration) == "string" then
				return { kind = "library", name = declaration }
			end
			local binding = now.env[declaration]
			return now.file.definitions[declaration] or now.file.tables[declaration] or binding and binding.thing
		elseif node.type == "Index" and not node.safe then
			local object = thing_of(node.object)
			local key = constant_key(node.key)
			if object and object.kind == "table" and object.entries[key] then
				local entry = object.entries[key]
				local binding = entry.kind == "value" and binding_of_entry(entry)
				return binding and binding.thing or entry
			elseif object and object.kind == "library" and LIBRARIES[object.name] and key then
				return { kind = "library", name = object.name .. "." .. key }
			end
		elseif node.type == "Call" and now.file.declarations[node.callee] == "require" then
			return run_file(node).thing
		end
		return nil
	end

	function binding_of(node)
		node = strip(node)
		return node.type == "Name" and now.env[now.file.declarations[node]] or nil
	end

	-- The declaration and binding of an expression that is a local which tests can say something about.
	local function tested_local(node)
		local binding = binding_of(node)
		if binding and binding.atom then
			return now.file.declarations[strip(node)], binding
		end
		return nil
	end

	local function narrow(declaration, atom, found)
		if declaration then
			local before = now.env[declaration]
			set_binding(declaration, { atom = atom, type = found, origin = before.origin, node = before.node, from = before.from,
				id = before.id, slot = before.slot })
		end
	end

	-----------------------------------------------------------------------------------------------------------------
	-- What messages say

	-- How many places explain where a `nil` comes from.
	local MOST_PLACES = 4

	local field_place

	-- The same for all errors about a field of a class that may be missing for one reason. place: that of field_place
	local function field_cause(named, key, place)
		return named.made and place and "field " .. (place.file or now.file.path) .. " " .. place.from .. " " .. tostring(key) or nil
	end

	local function because_of(file, place)
		return (file == now.file and "line " or file.path .. ":") .. source_file.line(file.source, place.from)
	end

	-- When the value of an expression is `nil`.
	local function when_nil(node, file)
		if node.type == "Nil" then
			return "nil here"
		elseif node.type == "Index" and file.read_from[node] and file.read_from[node].kind == "Map" then
			return "nil if nothing is there"
		elseif node.type == "Chain" then
			return "nil if what is before a '?.' is"
		elseif is_call(node) and not file.result_slots[node] then
			local reason = library.nil_if[file.library_calls[node]]
			return reason and "nil if " .. reason or "may be nil"
		end
		return "may be nil"
	end

	-- Adds to places where a `nil` comes from. Returns what is the same for all that come from there.
	local function explain(source, file, places)
		local cause
		local function add(node, text)
			node = strip(node)
			-- Of a function that ends without `return`, its end.
			local from = node.type == "Function" and node.to - 2 or node.type == "FunctionDecl" and node.to - 2 or node.from
			places[#places + 1] = { file = file.path, from = from, to = node.to, text = text }
		end
		-- An expression with where it comes from. Returns the source of that.
		local function add_value(node, slot, before)
			node = strip(node)
			slot = slot or file.result_slots[node] and file.result_slots[node][1]
			local reason = slot and now.file.found.why.missing(slot)
			if not reason then
				add(node, before .. when_nil(node, file))
				local owner = node.type == "Index" and file.read_from[node]
				if owner and owner.kind == "Named" and #places < MOST_PLACES then
					places[#places + 1] = field_place(owner, constant_key(node.key))
					cause = field_cause(owner, constant_key(node.key), places[#places]) or cause
				end
				return nil
			end
			local returned = strip(reason.node)
			add(node, before .. "nil because of " .. because_of(reason.file, returned.type == "Function"
				and { from = returned.to } or returned))
			file = reason.file
			if #places < MOST_PLACES then
				add(returned, reason.is_absent and (reason.position == 1 and "nothing" or "no " .. wording.ordinal(reason.position)
					.. " value") .. " is returned here" or returned.type == "Nil" and "nil is returned here"
					or when_nil(returned, file))
			end
			return reason.from
		end
		while source and #places < MOST_PLACES do
			file = source.file or file
			if source.slot and not source.node then
				local name = "'" .. (source.id and source.id.name or "self") .. "'"
				local reason = now.file.found.why.missing(source.slot)
				if not reason then
					return cause or source.id
				end
				file, cause = reason.file, strip(reason.node)
				if reason.is_absent then
					add(cause, name .. " isn't passed here")
					return cause
				elseif cause.type == "Nil" then
					add(cause, "nil is passed as " .. name)
					return cause
				elseif reason.from then
					add(cause, "passed as " .. name)
					source = reason.from
				else
					local at = #places + 1
					source = add_value(cause, nil, "passed as " .. name .. ", ")
					if reason.is_tested then
						places[at].text = places[at].text .. ": a test only counts for a local"
					end
				end
			elseif source.from then
				source = source.from
			elseif source.node then
				cause = strip(source.node)
				source = add_value(cause, source.slot, "")
			elseif source.id and source.id.name then
				cause = source.id
				add(cause, "nil until something is assigned")
				return cause
			else
				return cause
			end
		end
		return cause
	end

	-- Where it is said what a field of a record or a class is, or why it may be missing.
	function field_place(named, key)
		local made, part = named.made, named.parts[key]
		if not made or part and part.at then
			return part and part.at
		end
		for _, literal in ipairs(made.literals) do
			local has = false
			for _, item in ipairs(literal.items) do
				has = has or item.key ~= nil and constant_key(item.key) == key
			end
			if not has then
				return { file = made.file.path, from = literal.from, to = literal.to, text = "has no '" .. key .. "' yet" }
			end
		end
		local source = made.file.learned.source(made, key)
		return source and source.node and { file = made.file.path, from = source.node.from, to = source.node.to,
			text = when_nil(strip(source.node), made.file) }
	end

	-- Reports that an expression may be `nil`. clause?: what takes it, "'fade' takes a Song first". places?: where that
	-- is said
	function report_missing(node, clause, places)
		if learning then
			return
		end
		node, places = strip(node), places or {}
		local file, name, ending = now.file, code(node), " may be nil"
		local text = file.source:sub(node.from, node.to)
		local tested = test_of(node)
		local binding, cause = binding_of(node), nil
		if binding then
			if binding.ref and binding.func ~= now.frame.func then
				ending = " may be nil when this function runs"
				-- Why a test around the function doesn't count.
				local found = file.locals[file.declarations[node]]
				for _, one in ipairs(found and found.assigns or {}) do
					if one.node.from > node.to then
						places[#places + 1] = { from = one.node.from, to = one.node.to,
							text = "the function may run before or after this" }
						break
					end
				end
			elseif tested then
				ending = " may be nil, though it was tested"
				places[#places + 1] = { from = tested.node.from, to = tested.node.to,
					text = "doesn't count, as a function assigns " .. name }
			end
			cause = explain(binding, file, places) or binding.origin
		else
			local owner = node.type == "Index" and file.read_from[node]
			local is_map = owner and owner.kind == "Map"
			if tested then
				ending = " may be nil, though it was tested"
				places[#places + 1] = { from = tested.node.from, to = tested.node.to,
					text = "a test only counts for a local" }
			elseif is_call(node) and file.result_slots[node] then
				local before = #places
				explain({ node = node }, file, places)
				table.remove(places, before + 1)
			elseif owner and owner.kind == "Named" then
				places[#places + 1] = field_place(owner, constant_key(node.key))
				cause = field_cause(owner, constant_key(node.key), places[#places])
			end
			-- What is read from one list, or again and again from one field, is one decision.
			cause = cause or file.path .. " " .. now.frame.func.from .. " "
				.. (is_map and file.source:sub(node.object.from, node.object.to) or text)
		end
		report(node, (clause and clause .. ", but " or "") .. name .. ending, { places = places, cause = cause })
	end

	-- The arguments that are fitted to parameters: the types of all parameters, what is called, and how many parameters
	-- come before those; and how many there are.
	local fit_params, fit_target, fit_skipped, fit_count

	-- What is called by a call.
	local function callee_name(node)
		if type(fit_target) == "string" then
			return "'" .. fit_target .. "'"
		elseif node.type == "MethodCall" then
			local text = now.file.source:sub(node.from, node.method.to)
			return #text <= 40 and not text:find("[\r\n]") and "'" .. text .. "'" or "'" .. node.method.value .. "'"
		end
		local name = node.type == "Call" and code(node.callee) or "this"
		return name == "this" and fit_target and "'" .. fit_target.name .. "'" or name
	end

	-- How a library function would be written with its types. Returns the place of a parameter in that.
	local function library_place(index)
		local texts, from, to = {}, 1, #fit_target
		local length = #fit_target + 1
		for place, param in ipairs(fit_params) do
			texts[place] = param == UNKNOWN and "..." or show(param)
			if place == index then
				from, to = length + 1, length + #texts[place]
			end
			length = length + #texts[place] + 2
		end
		return { line = fit_target .. "(" .. table.concat(texts, ", ") .. ")", from = from, to = to }
	end

	-- The Id of a parameter of what is called, if that is known.
	local function param_id(index)
		if type(fit_target) ~= "table" then
			return nil
		end
		return fit_target.func.params[index + fit_skipped - (fit_target.method and 1 or 0)]
	end

	local function text_of(file, name)
		if file.path == name then
			return file.source
		end
		for _, other in ipairs(file.required or {}) do
			local source = text_of(other, name)
			if source then
				return source
			end
		end
		return nil
	end

	-- Adds a reason of find.lua to places, and returns how the text for what it is about goes on.
	local function add_reason(reason, file, place, places)
		if not reason then
			return ""
		end
		places[#places + 1] = reason
		local line = source_file.line(text_of(now.file, reason.file), reason.from)
		return reason.file ~= file.path and ", because of " .. reason.file .. ":" .. line
			or line ~= source_file.line(file.source, place.from) and ", because of line " .. line or ""
	end

	-- The parameter that an argument goes to, and why it has its type, for places. found?: the type that doesn't fit
	local function param_places(index, wanted, found)
		if type(fit_target) == "string" then
			return { library_place(index) }
		end
		local id = param_id(index)
		if not id then
			return {}
		end
		local places = { { file = fit_target.file.path, from = id.from, to = id.to } }
		local reason = found and fit_target.file.found.why.param(fit_target.func, index + fit_skipped, wanted, found)
		places[1].text = wording.both_types(wanted, found or wanted) .. add_reason(reason, fit_target.file, id, places)
		return places
	end

	-- What translate_wrappers.lua returns.
	local wrappers

	-- What a function is called where it is defined.
	local function function_name(func)
		local definition = now.file.definition_of[func]
		if definition then
			return "'" .. (definition.table and definition.table.name .. (definition.method and ":" or ".") or "")
				.. definition.name .. "'"
		end
		return "this function"
	end

	-- Why a local has its type, if that isn't written.
	local function found_reason(node, found)
		local reason = now.file.found.why.value(node, strip_optional(found))
		return reason and (reason.file ~= now.file.path or reason.from ~= node.from) and reason or nil
	end

	-- The same for all errors about the type of one local or field in a function.
	local function type_cause(node)
		return "type " .. now.file.path .. " " .. now.frame.func.from .. " " .. now.file.source:sub(node.from, node.to)
	end

	-- What a type is wanted for: each returns "'fade' takes a Song first" and the places where that is said. wanted: the
	-- type with its article. Those for which a `nil` is said better without that aren't in `named_clauses`.
	local clauses, named_clauses = {}, { argument = true, field = true, result = true, value = true, is = true, ref = true }
	function clauses.argument(wanted, to, from, index, node)
		local shift = node.type == "MethodCall" and type(fit_target) ~= "string" and 1 - fit_skipped or 0
		if fit_params[index] and fit_params[index].stands_for then
			return callee_name(node) .. " takes only 'self' there, as nothing says that it fits another "
				.. fit_params[index].name
		end
		return callee_name(node) .. " takes " .. wanted .. (#fit_params - shift > 1 and " " .. wording.ordinal(index - shift) or ""),
			param_places(index, to, from)
	end
	function clauses.operand(_, to, from, op, _, _, node)
		return "'" .. op .. "' takes " .. show(to) .. "s", { from and found_reason(node, from) or nil }
	end
	function clauses.key(wanted, to, from, map)
		local places = {}
		add_reason(from and now.file.found.why.part(map, "key", to, from), now.file, map, places)
		return "a key of " .. code(map) .. " is " .. wanted, places
	end
	function clauses.value(wanted, to, from, map)
		local places = {}
		add_reason(from and now.file.found.why.part(map, "value", to, from), now.file, map, places)
		return "a value in " .. code(map) .. " is " .. wanted, places
	end
	function clauses.field(wanted, to, from, key, named)
		local made, places = named.made, {}
		if made and not named.parts[key].inherited then
			add_reason(from and made.file.found.why.field(made, key, to, from), made.file, made.id, places)
		else
			places[1] = named.parts[key].at
		end
		return "'" .. key .. "' of " .. wording.a(named.name) .. " is " .. wanted, places
	end
	function clauses.result(wanted, to, from, index, count)
		local places = {}
		local func = now.frame.func
		add_reason(from and func.type == "Function" and now.file.found.why.result(func, index, to, from), now.file, func,
			places)
		return function_name(func) .. " gives " .. wanted .. (count > 1 and " " .. wording.ordinal(index) or ""), places
	end
	function clauses.ref(wanted, to, from, declaration)
		local places = {}
		add_reason(from and now.file.found.why.kept(declaration, to, from), now.file, declaration, places)
		return "'" .. declaration.name .. "' is " .. wanted, places
	end
	function clauses.is(wanted, _, _, declaration)
		return "'" .. declaration.name .. "' is written as " .. wanted, {}
	end

	-- Reports that an expression isn't of the type that is wanted. See `convert`.
	function report_wrong(from, to, node, wants, a, b, c)
		if learning then
			return
		end
		if to.kind == "Optional" then
			-- That it may be `nil` as well has nothing to do with it.
			to, from = to.of, strip_optional(from)
		end
		if from.kind == "Optional" and (is_nil(from) or fits(from.of, to)) then
			local clause, places
			if named_clauses[wants] or is_nil(from) then
				clause, places = clauses[wants](with_article(to), to, nil, a, b, c)
			end
			if not is_nil(from) then
				report_missing(node, clause, places)
			elseif c == "absent" then
				-- For a result, b is how many there are; for an argument, the call.
				local shift = wants == "argument" and b.type == "MethodCall" and type(fit_target) ~= "string"
					and 1 - fit_skipped or 0
				report(node, clause .. ", but " .. (wants == "result" and (b == 1 and "nothing" or "no " .. wording.ordinal(a)
					.. " value") .. " is returned here" or fit_count == shift and "gets nothing"
					or "only gets " .. counted(fit_count - shift, "argument")), { places = places,
					cause = wants == "argument" and b or nil })
			else
				report(node, clause .. ", but " .. (strip(node).type == "Nil" and "gets nil" or code(node) .. " is nil"), {
					places = places })
			end
			return
		end
		from = strip_optional(from)
		local wanted_text, found_text = wording.both_types(to, from)
		local clause, places = clauses[wants](wanted_text, to, from, a, b, c, node)
		local name = wants == "is" and strip(node).name == a.name and "it" or code(node)
		local made = from.made
		local ending = " is " .. found_text
		if made and not made.class and to.kind ~= "Function" then
			ending, found_text = " isn't one", nil
			places[#places + 1] = { file = made.file.path, from = made.id.from, to = made.id.to,
				text = "a table that gets its entries one by one is a type of its own" }
		end
		report(node, clause .. ", but " .. name .. ending, { places = places, text = found_text,
			cause = wants == "argument" and b or wants == "value" and a.type == "Table" and a
				or wants == "operand" and type_cause(node) or nil,
			beside = wants == "argument" and c ~= "swapped" and found_text or nil })
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Functions

	local new_signature

	-- "count" of a function: how many results are known of it.
	local function known_results(node)
		local results = {}
		for index = 1, known(node, "count") or 0 do
			results[index] = known(node, index) or UNKNOWN
		end
		return results
	end

	-- What is written about a function: { params, results?, type_params? }. definition?: when it is one. hint?: the type
	-- wanted; its results may be missing
	-- Of a definition, it is the same for a whole pass.
	local signature_of

	local function signature(node, definition, hint)
		if definition then
			return state().ask_types(signature_of, learned.same_signatures, definition)
		end
		return new_signature(node, nil, hint)
	end

	function new_signature(node, definition, hint)
		local file = now.file
		local answer = ask("function", node)
		local result = { params = {}, slots = answer and answer.slots, type_params = answer and answer.type_params
			or definition and ask("type_params", node, nil, definition) }
		local self = definition and definition.method and 1 or 0
		if self == 1 then
			result.params[1] = definition.table.type
		end
		local written = definition and file.written_functions[definition]
		written = written and file.reader.read(written)
		if written and (written.kind ~= "Function" or #written.params ~= #node.params + self) then
			report(node, "this function is written as " .. with_article(written) .. ", but takes "
				.. counted(#node.params + self, "parameter"))
			written = nil
		end
		if answer and answer.slots and #answer.params ~= #node.params + self then
			local own, wanted = #node.params + self, #answer.params
			local at, decided_by, is_function = file.found.why.parameters(node, self)
			local advice = "add '_' for each that it doesn't need"
			if is_function and own > wanted then
				at.text = at.text .. ": " .. advice
			end
			report(node, "this function takes " .. counted(own - self, "parameter") .. (is_function
				and ", but another one for the same place takes " or ", but where it is used, it gets ") .. wanted - self, {
				text = own < wanted and advice or nil, places = { at }, cause = decided_by })
			result.has_error = true
			for index = #answer.params + 1, #node.params + self do
				answer.params[index] = UNKNOWN
			end
		end
		result.has_written_results = written ~= nil or not answer or not answer.results
		result.results = written and written.results or answer and answer.results or hint and hint.results
		local types = file.written_params(node.body)
		for index, param in ipairs(node.params) do
			local place = index + self
			local found = written and written.params[place]
			if not found and types[param] then
				found = file.reader.read(types[param]) or UNKNOWN
			end
			found = found or answer and answer.params[place] or hint and hint.params and hint.params[place]
			result.params[place] = found or ask("parameter", param, "the type of '" .. param.name .. "' isn't written")
				or UNKNOWN
		end
		if result.type_params and #result.type_params == 0 then
			result.type_params = nil
		end
		if definition and node.vararg and not (definition.table and definition.table.class) then
			local rest = any_number.of(file.any_number, node)
			result.takes_rest, result.params[#node.params + self + 1] = true, rest
			if definition.vararg == "returned" then
				result.results = { unpack(result.results or known_results(node)) }
				result.results[#result.results + 1] = rest
			end
			result.type_params = { unpack(result.type_params or {}) }
			result.type_params[#result.type_params + 1] = rest
		end
		return result
	end

	local function make_signature(definition)
		return state().aside(new_signature, definition.func, definition)
	end

	function signature_of(definition)
		local found = now.file.found
		if definition.pass == pass and definition.kept.type == nil then
			-- A slot was raised meanwhile. That counts from the next pass on.
			found.outdate()
			return definition.signature
		elseif definition.pass ~= pass and not learning then
			-- The last pass makes it again, for what is wrong with it.
			definition.kept = {}
		end
		definition.kept = definition.kept or {}
		definition.signature, definition.pass = found.keep(definition.kept, make_signature, definition), pass
		return definition.signature
	end

	local function with_slots(found, slots, first)
		found.slots = slots and { params = { unpack(slots.params, first or 1) }, results = slots.results,
			any_number = slots.any_number }
		return found
	end

	local function definition_type(definition)
		if definition.file ~= now.file then
			return definition.whole, definition.type_params
		end
		local found = signature(definition.func, definition)
		return with_slots(func_type(found.params, found.results or known_results(definition.func)),
			found.slots), found.type_params
	end

	local parts = table_types({ unknown = UNKNOWN, known = known, ask = ask,
		definition_type = definition_type, method_type = function(definition)
			local whole = definition_type(definition)
			return with_slots(func_type({ unpack(whole.params, 2) }, whole.results), whole.slots, 2)
		end, given = function(definition)
			definition.given = definition.given
				or { params = {}, results = made_here.results(definition.func, definition.file.declarations) }
			return definition.given
		end })

	-- Around the definitions of a file nothing depends on what is read here, as `stale` says when it changes.
	local function refresh(made)
		if not learning then
			return
		elseif now.frame and now.frame.func ~= now.file.chunk then
			state().say(parts.refresh, made)
		else
			state().aside(parts.refresh, made)
		end
	end

	local statements

	-- Translates a function. Returns its value and type.
	local function function_value(node, found, method)
		local params = {}
		local made = { kind = "Function", params = params }
		local outer = copy(now)
		now.here = { term = made, field = "body", level = 1 }
		now.is_shared = true
		now.frame = { func = node, results = found.results, slots = found.slots, has_written_results = found.has_written_results }
		now.loops, now.chain = {}, nil
		if node.vararg and not found.takes_rest then
			report(node, "only a definition, or the function that a wrapper takes, can have '...': take a list")
		end
		now.frame.is_around = found.is_around
		local ids, is_written = method and { method } or {}, now.file.written_params(node.body)
		for _, param in ipairs(node.params) do
			ids[#ids + 1] = param
		end
		for index, id in ipairs(ids) do
			params[index] = new_var(id.name or "self", found.params[index])
			bind(id, params[index], found.params[index], is_written[id] and found.params[index], id, nil,
				found.slots and found.slots.params[index])
		end
		if found.takes_rest then
			now.frame.rest = new_var("...", (any_number.of(now.file.any_number, node)))
			params[#ids + 1] = now.frame.rest
		end
		statements(node.body)
		if not now.here.ended then
			now.frame.finish({}, node)
		end
		made.results = found.results or known_results(node)
		now.here, now.env, now.frame, now.loops, now.chain = outer.here, outer.env, outer.frame, outer.loops, outer.chain
		now.is_shared = true
		now.tag_test = outer.tag_test
		local whole = with_slots(func_type({ unpack(found.params, 1, #params) }, made.results), found.slots)
		now.file.types[node] = whole
		return made, found.has_error and UNKNOWN or whole
	end

	-- Values that aren't known after an error, any number of them.
	local function unknown_results(node)
		return { { atom = { none = NIL }, type = UNKNOWN, node = node, any_number = true } }
	end

	-- One of a list of values: `nil` where there is none. After an error in a call, how many it gives isn't known.
	local function at_place(list, index, node)
		local last = list[#list]
		return list[index] or { atom = { none = NIL }, type = last and (last.any_number or last.type == UNKNOWN) and UNKNOWN
			or NIL, node = node, is_absent = true }
	end

	local function learn_count(func, count, node)
		if count > (known(func, "count") or 0) then
			grow(func, "count", count, node)
		end
	end

	-- What `return` does. list: { atom, type, node }[]
	local function finish_function(list, node)
		local frame = now.frame
		local wanted, atoms = frame.results, {}
		if now.here.ended or now.here.dead and not (wanted and frame.has_written_results) then
			finish_path()
			return
		end
		local last = list[#list]
		if frame.is_around then
			if #list ~= 1 or not (last.type == wanted[1] or last.type == UNKNOWN) then
				report(#list > 0 and node or frame.func, "this function has to return exactly what 'call' gives, as in "
					.. "'return call(...)'" .. (#list == 0 and ", but nothing is returned "
					.. (node == frame.func and "at its end" or "here") or ""), { cause = frame.func })
			end
			finish_path({ kind = "Return", values = { last and last.atom } })
			return
		elseif last and any_number.is(last.type) ~= (wanted ~= nil and #wanted > 0 and any_number.is(wanted[#wanted]))
			or wanted and #wanted > 0 and any_number.is(wanted[#wanted]) and #list ~= #wanted then
			report(node, last and any_number.is(last.type) and "this can't be returned here"
				or function_name(frame.func) .. " gives '...' at another 'return', so it has to do so here")
			finish_path()
			return
		end
		if not wanted then
			state().say(learn_count, frame.func, #list, node)
			wanted = {}
			for index = 1, known(frame.func, "count") or 0 do
				local given = at_place(list, index, node)
				wanted[index] = learn(frame.func, index, given.type, node)
					or join_all({ known(frame.func, index), given.type }, false, node, "result " .. index, nil, { {}, given })
			end
		elseif #list > #wanted and not (frame.slots and frame.slots.endless) and not list[#list].any_number then
			report(node, function_name(frame.func) .. " gives " .. counted(#wanted, "result") .. ", but " .. #list
				.. " are returned here")
		end
		for index, result in ipairs(wanted) do
			local given = at_place(list, index, node)
			atoms[index] = convert(given.atom, given.type, result, given.node or node, frame.slots and frame.slots.results[index],
				"result", index, #wanted, given.is_absent and "absent")
		end
		finish_path({ kind = "Return", values = atoms })
	end

	local function definition_value(definition)
		return function_value(definition.func, signature(definition.func, definition), definition.method and definition.node)
	end

	-- Goes through a definition that is around no other, to learn. It only sees what it could see at its place.
	local function go_inside(definition)
		local outer = now
		now = { file = outer.file, here = { term = {}, field = "body", level = 1 }, env = inside(definition), is_shared = true,
			frame = { func = definition.func }, loops = {}, place = outer.place }
		definition_value(definition)
		now = outer
	end
	local function visit(definition)
		state().visit(definition, go_inside)
	end

	-- Makes the definitions of a group.
	local function place(group)
		local list = {}
		local is_around = now.place and now.frame.func == now.file.chunk
		if is_around then
			-- What is before the group, in it, and after it.
			now.place = math.floor(now.place) + 1
		end
		for index, definition in ipairs(group) do
			local found, type_params
			if is_around then
				type_params = signature(definition.func, definition).type_params
				definition.place, definition.around = now.place, now.env
				now.is_shared = true
			else
				found, type_params = definition_type(definition)
			end
			definition.var = new_var(definition.name, found)
			definition.var.type_params = type_params
			definition.in_group = true
			list[index] = { var = definition.var }
		end
		local term = { kind = "Functions", list = list }
		emit(term)
		for index, definition in ipairs(group) do
			if is_around then
				visit(definition)
			else
				list[index].value, definition.var.type = definition_value(definition)
			end
		end
		for _, definition in ipairs(group) do
			definition.in_group = nil
			if definition.table then
				refresh(definition.table)
			end
		end
		if is_around then
			table.insert(now.file.groups, group)
			now.place = now.place + 0.5
		end
	end

	-- The same for all groups that are around no other, when what is around them has nothing new.
	local function place_again(file)
		for index, group in ipairs(file.groups) do
			now.place = index
			for _, definition in ipairs(group) do
				definition.in_group = true
			end
			for _, definition in ipairs(group) do
				visit(definition)
			end
			for _, definition in ipairs(group) do
				definition.in_group = nil
				if definition.table then
					refresh(definition.table)
				end
			end
		end
	end

	-- What the type parameters stand for, from a type where `param` is wanted.
	local function match(param, given, bound, open_params)
		if given == UNKNOWN or given == NOTHING or param.partial then
			return
		elseif param.kind == "Parameter" and open_params[param] then
			if not bound[param] and not is_nil(given) then
				bound[param] = strip_optional(given)
			end
		elseif param.kind == "Optional" then
			match(param.of, strip_optional(given), bound, open_params)
		elseif param.kind == "Map" and given.kind == "Map" then
			match(param.key, given.key, bound, open_params)
			match(param.value, given.value, bound, open_params)
		elseif param.kind == "Function" and given.kind == "Function" then
			for index, inner in ipairs(param.params) do
				match(inner, given.params[index] or UNKNOWN, bound, open_params)
			end
			for index, inner in ipairs(param.results) do
				match(inner, given.results and given.results[index] or UNKNOWN, bound, open_params)
			end
		end
	end

	local function mentions(found, open_params, bound)
		if found.kind == "Parameter" then
			return open_params[found] and not bound[found]
		elseif found.kind == "Optional" then
			return mentions(found.of, open_params, bound)
		elseif found.kind == "Map" then
			return mentions(found.key, open_params, bound) or mentions(found.value, open_params, bound)
		elseif found.kind == "Function" then
			for _, list in ipairs({ found.params, found.results }) do
				for _, inner in ipairs(list) do
					if mentions(inner, open_params, bound) then
						return true
					end
				end
			end
		end
		return false
	end

	local function as_set(list)
		local set = {}
		for _, item in ipairs(list or {}) do
			set[item] = true
		end
		return set
	end

	-- What to expect of an argument, as far as the type parameters are known.
	local function hint_for(param, open_params, bound)
		if not param or type(param) ~= "table" then
			return nil
		elseif param.partial then
			return param
		elseif not mentions(param, open_params, bound) then
			return core.substitute(param, bound)
		elseif param.kind == "Function" and not mentions(func_type(param.params, {}), open_params, bound) then
			return { kind = "Function", partial = true, params = core.substitute(func_type(param.params, {}), bound).params }
		end
		return nil
	end

	-- What each type parameter stands for, in order. Any type will do for one that nothing is known about.
	-- only?: that of a constant
	local function type_args_of(type_params, bound, only)
		if not type_params then
			return nil
		end
		local args = {}
		for index, param in ipairs(type_params) do
			bound[param] = bound[param] or only and only[param] and only[param][1] or ANY
			args[index] = bound[param]
		end
		return args
	end

	-- What section 5 says that the type parameters stand for at one use: { [Parameter] = type }.
	local function found_type_args(type_params, node)
		local bound, answer = {}, ask("type_args", node)
		for index, param in ipairs(type_params) do
			bound[param] = answer and answer[index] or nil
		end
		return bound
	end

	-- Evaluates arguments. given: those before them, { atom, type, node }[]. param_at(index) -> the type wanted
	-- result?: the type of the first result. The type that is wanted for it says what a type parameter is if the
	-- arguments don't. call_node: what section 5 knows the type parameters by. Returns given, with the arguments, and
	-- what the type parameters stand for
	local function arguments(nodes, given, param_at, type_params, result, call_node)
		local open_params, bound, expected = as_set(type_params), {}, {}
		if type_params then
			bound = found_type_args(type_params, call_node)
		end
		if result and type_params and now.hint and not now.hint.partial then
			match(result, now.hint, expected, open_params)
		end
		local by_result = setmetatable({}, { __index = function(_, param)
			return bound[param] or expected[param]
		end })
		local function learn_from(index)
			local param = param_at(index)
			if param and type(param) == "table" then
				match(param, given[index].type, bound, open_params)
			end
		end
		for index in ipairs(given) do
			learn_from(index)
		end
		for index, node in ipairs(nodes) do
			local place = #given + 1
			if index == #nodes and is_call(node) then
				for _, result in ipairs(some_results(node, nil)) do
					given[#given + 1] = result
				end
			elseif index == #nodes and node.type == "Vararg" and now.frame.rest then
				given[place] = { atom = now.frame.rest, type = now.frame.rest.type, node = node }
			else
				local atom, found = value(node, hint_for(param_at(place), open_params, by_result))
				given[place] = { atom = atom, type = found, node = node }
			end
			for filled = place, #given do
				local param = param_at(filled)
				if any_number.is(given[filled].type) and not (type(param) == "table" and any_number.is(param)) then
					report_any_number(node)
					given[filled] = unknown_results(node)[1]
				end
				learn_from(filled)
			end
		end
		for _, param in ipairs(type_params or {}) do
			bound[param] = by_result[param]
		end
		return given, bound
	end

	-- Whether an argument that doesn't fit is only at the wrong place: another one that doesn't fit either should be here.
	local function is_swapped(given, params, index)
		for other, param in ipairs(params) do
			if other ~= index and given[other] and fits(given[other].type, params[index]) and fits(given[index].type, param)
				and not fits(given[other].type, param) then
				return true
			end
		end
		return false
	end

	-- Fits arguments to parameters. Returns the atoms. target?: what is called, a definition or something with its func
	-- and file, or the name of a library function. skipped?: how many of its parameters come before params
	local function fit(given, params, node, slots, target, skipped)
		local atoms = {}
		fit_params, fit_target, fit_skipped, fit_count = params, target, skipped or 0, #given
		if #given > #params then
			local extra, places, cause = given[#params + 1].node or node, {}, nil
			local shift = node.type == "MethodCall" and type(target) ~= "string" and not skipped and 1 or 0
			if type(target) == "string" then
				local place = library_place(0)
				place.from, place.to = #target + 1, #place.line
				places[1] = place
			elseif target then
				local ids = target.func.params
				places[1] = { file = target.file.path, from = (ids[1] or target.func).from, to = ids[1] and ids[#ids].to
					or target.func.from }
			elseif node.type == "Call" then
				places[1], cause = now.file.found.why.callee(node.callee)
			end
			report(extra, callee_name(node) .. " takes " .. counted(#params - shift, "argument") .. ", but gets " .. #given - shift,
				{ places = places, cause = cause })
		end
		for index, param in ipairs(params) do
			local one = at_place(given, index, node)
			atoms[index] = convert(one.atom, one.type, param, one.node or node, slots and slots.params[index], "argument",
				index, node, one.is_absent and "absent" or not fits(one.type, param) and is_swapped(given, params, index)
				and "swapped" or nil)
		end
		return atoms
	end

	local function as_results(vars, node, slots)
		local results = {}
		if slots then
			now.file.result_slots[node] = slots.results
		end
		for index, var in ipairs(vars) do
			results[index] = { atom = var, type = var.type, node = node, slot = slots and slots.results[index] }
		end
		if slots and slots.any_number then
			results[#results + 1] = unknown_results(node)[1]
		end
		return results
	end

	local function is_placed(definition, node)
		if definition.var and is_there(definition) then
			return true
		end
		report(node, "'" .. definition.name .. "' is defined below, or uses something that is", { places = { {
			file = definition.file.path, from = definition.node.from, to = definition.node.to } } })
		return false
	end

	local function call_definition(definition, nodes, given, node)
		if not is_placed(definition, node) then
			arguments(nodes, given, function() end)
			return unknown_results(node)
		end
		if definition.vararg == "used" then
			-- That is an error there.
			arguments(nodes, given, function() end)
			return unknown_results(node)
		end
		local found, type_params = definition_type(definition)
		local bound
		given, bound = arguments(nodes, given, function(index)
			return found.params[index]
		end, type_params, found.results[1], node)
		if definition.in_group then
			bound = {}
			for _, param in ipairs(type_params or {}) do
				bound[param] = param
			end
		end
		if definition.vararg then
			local last, fixed = given[#given], #found.params - 1
			if #given ~= fixed + 1 or not (any_number.is(last.type) or last.type == UNKNOWN) then
				report(node, "'" .. definition.name .. "' takes " .. (fixed > 0 and counted(fixed, "argument") .. " and then " or "")
					.. "a whole '...', or all that 'call' gives", { places = { { file = definition.file.path,
					from = definition.func.from, to = definition.func.to } }, cause = definition.func })
				return unknown_results(node)
			elseif last.type == UNKNOWN then
				return unknown_results(node)
			end
		end
		local type_args = type_args_of(type_params, bound)
		wrappers.check_needs(type_params, type_args, node, definition.name, function(param)
			for index, one in ipairs(given) do
				if found.params[index] and mentions(found.params[index], { [param] = true }, {}) then
					return one.node
				end
			end
		end)
		found = core.substitute(found, bound)
		return as_results(call({ atom = definition.var }, fit(given, found.params, node, found.slots, definition),
			found.results, type_args, node), node, found.slots)
	end

	local function call_value(atom, found, nodes, given, node)
		if found.kind ~= "Function" then
			local callee = node.callee or node
			if found.kind == "Optional" then
				report_missing(callee)
			elseif found ~= UNKNOWN then
				report(callee, code(callee) .. " is " .. with_article(found) .. ", which can't be called")
			end
			arguments(nodes, given, function() end)
			return unknown_results(node)
		end
		given = arguments(nodes, given, function(index)
			return found.params[index]
		end)
		if #found.params == 1 and any_number.is(found.params[1]) and not (#given == 1 and given[1].type == found.params[1]) then
			if not (given[1] and given[#given].type == UNKNOWN) then
				report(node, code(node.callee) .. " takes exactly '...', all that the function was called with")
			end
			return as_results({ { type = found.results[1], none = NIL } }, node)
		end
		-- A local that is a function literal is as good as a definition for messages.
		local binding = node.callee and binding_of(node.callee)
		local literal = binding and binding.node and strip(binding.node)
		literal = literal and literal.type == "Function" and { func = literal, file = now.file, name = "this" } or nil
		return as_results(call({ atom = atom }, fit(given, found.params, node, found.slots, literal), found.results, nil,
			node), node, found.slots)
	end

	-----------------------------------------------------------------------------------------------------------------
	-- The library

	-- Whether an argument comes from a call that may give fewer values than its type says.
	local function may_be_absent(nodes, given, index)
		local last = nodes[#nodes]
		return not given[index] or last and is_call(last) and given[index].node == last and given[index].type.kind == "Optional"
	end

	local special = {}

	-- Where an entry of a definition table is made.
	local function place_of(entry)
		return { file = entry.file.path, from = entry.target.from, to = entry.target.to }
	end

	-- A tag in a literal that isn't the one of its type.
	local function report_tag(item, key, part, named)
		report(item, "'" .. key .. "' of " .. wording.a(named.name) .. " is " .. ("%q"):format(part.value) .. ", but "
			.. code(item.value) .. " is given", { places = { part.at } })
	end

	-- Why a literal is made as this type, unless that is said where it stands.
	local function literal_places(node, named)
		local reason = now.file.found.why.literal(node, named)
		if reason and (reason.file ~= now.file.path or reason.to < node.from or reason.from > node.to) then
			return reason
		end
		return nil
	end

	-- A literal without a field that its type has.
	local function report_lacking(node, key, named)
		report(node, "this " .. named.name .. " has no '" .. key .. "'", { places = { named.parts[key].at,
			literal_places(node, named) }, cause = node })
	end

	-- given: what comes before nodes, for a method. count: how many results are wanted, if that is known
	local function call_library(name, nodes, given, node, count)
		if special[name] then
			return special[name](nodes, given, node)
		elseif INSTEAD[name] then
			report(node, "'" .. name .. "' is refused: use " .. INSTEAD[name])
			return unknown_results(node)
		end
		local function form(arguments_count)
			return FORMS[name] and FORMS[name][arguments_count] or name
		end
		local before = #given
		local written = form(before + #nodes)
		local by_function = name == "string.gsub"
		local constant = core.library[by_function and "string.gsub/Map" or written]
		if not constant then
			report(node, "there is no '" .. name .. "'")
			return unknown_results(node)
		end
		local bound
		given, bound = arguments(nodes, given, function(index)
			if by_function and index == 3 then
				local replacement = nodes[index - before] and strip(nodes[index - before])
				if replacement and replacement.type == "Function" then
					local params = { STRING }
					for place = 2, #replacement.params do
						params[place] = optional(STRING)
					end
					return func_type(params, { optional(STRING) })
				end
				return constant.params[3]
			end
			return constant.params[index] or constant.rest
		end, constant.type_params, constant.results[1], node)

		written = form(#given)
		if by_function then
			local kind = given[3] and given[3].type.kind
			written = name .. "/" .. (kind == "Map" and "Map" or kind == "Function" and "Function" or "String")
		end
		constant = core.library[written]
		if COUNTS_ARGUMENTS[name] then
			for index = COUNTS_ARGUMENTS[name], math.max(#given, name == "string.format" and 0 or 1) do
				if may_be_absent(nodes, given, index) then
					local last = nodes[#nodes]
					report(last or node, "'" .. name .. "' refuses an argument that isn't there, and " .. (last and code(last)
						.. " may give nothing: put it in parentheses" or "gets none"))
				end
			end
		end

		local params = {}
		for index, param in ipairs(constant.params) do
			params[index] = param
		end
		if constant.callback and given[constant.callback] then
			params[constant.callback] = given[constant.callback].type
		end
		local type_args = type_args_of(constant.type_params, bound, constant.only)
		for index, param in ipairs(params) do
			params[index] = type(param) == "table" and core.substitute(param, bound) or UNKNOWN
		end
		for index = #params + 1, constant.rest and #given or 0 do
			params[index] = constant.rest == "any" and given[index].type or constant.rest
		end
		if constant.only and type_args and type_args[1] ~= UNKNOWN
			and not (type_args[1].kind == "Number" or type_args[1].kind == "String") then
			report(given[1].node or node, "'" .. name .. "' takes a list of Numbers or of Strings, but "
				.. code(given[1].node or node) .. " is " .. with_article(given[1].type))
		end
		local atoms = fit(given, params, node, nil, name)
		if constant.callback and params[constant.callback].kind == "Function" then
			local made = params[constant.callback]
			local fine = made.params[1] and same(made.params[1], STRING) and #made.results == 1
				and fits(made.results[1], optional(STRING))
			for index = 2, #made.params do
				fine = fine and same(made.params[index], optional(STRING))
			end
			if not fine then
				report(given[constant.callback].node or node, "'" .. name .. "' takes a function that gets a String, then any "
					.. "number of Optional(String), and gives a String or nothing, but " .. code(given[constant.callback].node or node)
					.. " is " .. with_article(made))
			end
		end

		local results = {}
		for index, result in ipairs(constant.results) do
			results[index] = core.substitute(result, bound)
		end
		if constant.unlimited then
			if not count then
				report(node, "'" .. name .. "' gives as many results as there are captures, and nothing here says how many "
					.. "are wanted", { text = "put it in parentheses for one" })
				return unknown_results(node)
			end
			for index = #results + 1, count do
				results[index] = constant.unlimited
			end
			for index = #results, count + 1, -1 do
				results[index] = nil
			end
		end
		now.file.library_calls[node] = name
		return as_results(call({ library = written }, atoms, results, type_args, node), node)
	end

	function special.error(nodes, given, node)
		given = arguments(nodes, given, function() end)
		local atoms = fit(given, { STRING, optional(NUMBER) }, node, nil, "error")
		finish_path({ kind = "Fail", message = atoms[1] })
		return unknown_results(node)
	end

	function special.require(_, _, node)
		local export = run_file(node)
		local atom, found = export.atom, export.type
		if export.thing then
			atom, found = thing_as_value(export.thing, node)
		end
		return { { atom = atom, type = found, node = node } }
	end

	function special.weak_map(nodes, _, node)
		if #nodes > 0 then
			report(node, "'weak_map' takes no arguments")
		end
		local wanted = ask("table", node) or now.hint and strip_optional(now.hint)
		if wanted == UNKNOWN then
			return unknown_results(node)
		elseif not wanted or wanted.kind ~= "Map" then
			report(node, "nothing says what is in this weak map")
			return unknown_results(node)
		end
		return as_results(call({ library = "weak_map" }, {}, { wanted }, { wanted.key, wanted.value }, node), node)
	end

	for _, name in ipairs({ "ipairs", "pairs", "string.gmatch" }) do
		special[name] = function(_, _, node)
			report(node, "'" .. name .. "' can only be used in 'for'")
			return unknown_results(node)
		end
	end

	-- A new instance of a class.
	function special.setmetatable(nodes, _, node)
		local literal, class = nodes[1], nodes[2] and thing_of(nodes[2])
		if #nodes ~= 2 or literal.type ~= "Table" then
			report(node, "'setmetatable' takes a new table literal and a class")
			return unknown_results(node)
		elseif not class or class.kind ~= "table" or not class.class then
			for _, item in ipairs(nodes[2].type == "Table" and nodes[2].items or {}) do
				if item.key and constant_key(item.key) == "__mode" then
					report(node, "'setmetatable' with a '__mode' is refused: use weak_map()")
					return unknown_results(node)
				end
			end
			local id = nodes[2].type == "Name" and now.file.declarations[nodes[2]]
			local message = wording.no_class(code(nodes[2]))
			report(nodes[2], message, { places = type(id) == "table" and { { from = id.from, to = id.to } } or nil,
				cause = message })
			return unknown_results(node)
		elseif class.file ~= now.file then
			report(node, "instances of a class are made in its own file")
			return unknown_results(node)
		end
		local fields, methods, named = {}, {}, class.type
		for _, item in ipairs(literal.items) do
			local key = item.key and constant_key(item.key)
			local part = key and named.parts[key]
			if not key then
				report(item, "a field of " .. wording.a(named.name) .. " needs a constant name")
			elseif fields[key] then
				report(item, "'" .. key .. "' comes twice")
			elseif part and part.how == "tag" then
				fields[key] = false
				if item.value.type ~= "String" or item.value.value ~= part.value then
					report_tag(item, key, part, named)
				end
			else
				local wanted = part and part.how == "field" and part.type or UNKNOWN
				local atom, found = value(item.value, wanted ~= UNKNOWN and wanted or nil)
				if part and not part.inherited then
					learn(class, key, found, item, found.kind == "Optional" and source_of(item.value))
				end
				fields[key] = convert(atom, found, wanted, item.value, nil, "field", key, named)
			end
		end
		for _, key in ipairs(named.keys) do
			local part = named.parts[key]
			if part.how == "field" and fields[key] == nil then
				if part.type.kind == "Optional" then
					fields[key] = { none = part.type }
				elseif part.type ~= UNKNOWN then
					report_lacking(literal, key, named)
				end
			elseif part.how == "tag" then
				if fields[key] == nil then
					report_lacking(literal, key, named)
				end
				fields[key] = nil
			end
		end
		for _, key in ipairs(class.order) do
			local entry = class.entries[key]
			if is_placed(entry, node) and entry.method then
				methods[key] = entry.var
			end
		end
		local made = let({ kind = "New", type = named, fields = fields, methods = methods }, named, named.name)
		return { { atom = made, type = named, node = node } }
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Things as values


	local function table_as_value(made, node)
		if made.class then
			report(node, "'" .. made.name .. "' is a class, which isn't a value: only its instances are")
			return { none = NIL }, UNKNOWN
		end
		local entries = {}
		for _, key in ipairs(made.order) do
			local entry = made.entries[key]
			local part = made.type.parts[key]
			if entry.kind == "function" then
				if is_placed(entry, node) and part then
					entries[key] = entry.var
				end
			elseif not binding_of_entry(entry) then
				report(node, "'" .. key .. "' of '" .. made.name .. "' is defined below", { places = { place_of(entry) } })
			elseif part then
				entries[key] = binding_of_entry(entry).atom
			end
		end
		return let({ kind = "Entries", type = made.type, id = made.id_var, entries = entries }, made.type, made.name),
			made.type
	end

	function thing_as_value(thing, node, hint)
		if thing.kind == "table" then
			return table_as_value(thing, node)
		elseif thing.kind == "value" then
			local binding = binding_of_entry(thing)
			if not binding then
				report(node, code(node) .. " is defined below", { places = { place_of(thing) } })
				return { none = NIL }, UNKNOWN
			end
			return binding.atom, binding.type
		elseif thing.kind == "function" then
			if not is_placed(thing, node) then
				return { none = NIL }, UNKNOWN
			elseif thing.vararg then
				if thing.vararg ~= "used" then
					report(node, code(node) .. " takes '...', so it can only be called")
				end
				return { none = NIL }, UNKNOWN
			end
			local found, type_params = definition_type(thing)
			if not type_params then
				return thing.var, found
			end
			local bound = found_type_args(type_params, node)
			if thing.in_group then
				for _, param in ipairs(type_params) do
					bound[param] = param
				end
			elseif hint then
				match(found, strip_optional(hint), bound, as_set(type_params))
			end
			local type_args = type_args_of(type_params, bound)
			wrappers.check_needs(type_params, type_args, node, thing.name, function() end)
			found = core.substitute(found, bound)
			return let({ kind = "Instance", value = thing.var, type_args = type_args }, found, thing.name), found
		end
		local name = thing.name
		local constant = core.library[name]
		if CONSTANTS[name] then
			local plain = CONSTANTS[name]
			return { constant = plain }, type(plain) == "number" and NUMBER or STRING
		elseif not constant or special[name] or FORMS[name] or COUNTS_ARGUMENTS[name] or constant.rest
			or constant.unlimited or constant.callback then
			report(node, INSTEAD[name] and "'" .. name .. "' is refused: use " .. INSTEAD[name]
				or (constant or special[name]) and "'" .. name .. "' can only be called: it isn't a value"
				or LIBRARIES[name] and "'" .. name .. "' isn't a value: only what is in it can be used"
				or "nothing is known about '" .. name .. "': there is no type for it")
			return { none = NIL }, UNKNOWN
		end
		local found, bound = func_type(constant.params, constant.results), found_type_args(constant.type_params or {}, node)
		if hint and constant.type_params then
			match(found, strip_optional(hint), bound, as_set(constant.type_params))
		end
		local type_args = type_args_of(constant.type_params, bound, constant.only)
		found = core.substitute(found, bound)
		return let({ kind = "Library", name = name, type_args = type_args }, found, name), found
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Tests

	-- Translates a condition. yes, no: { label, value? }, where to go. value: "keep" to hand on the value of the
	-- condition, or what to hand on. hint?: the type wanted for a value that is handed on
	local test

	local function arrive(way, atom, found, node)
		jump(way.label, way.value == "keep" and { atom = atom, type = found, node = node }
			or way.value ~= "keep" and way.value or nil)
	end

	-- The same way, handing on a constant instead of the value of what is tested.
	local function flipped(way, constant)
		return { label = way.label, value = way.value == "keep" and { atom = constant and TRUE or FALSE, type = BOOLEAN }
			or way.value }
	end

	-- Goes on from `here` to where the code never runs, for a branch that the types rule out. env: what is known there
	local function go_nowhere(here, env)
		go({ term = {}, field = "body", level = here.level + 1, dead = next_dead(here.dead), tested = here.tested }, env)
	end

	-- The branches for a value, by whether it is `nil`. Calls none() and some(atom, type) where each goes on.
	local function by_none(atom, found, none, some)
		local env, here = now.env, now.here
		now.is_shared = true
		if found.kind ~= "Optional" then
			go_nowhere(here, env)
			none()
			go(here, env)
			some(atom, found)
			return
		elseif is_nil(found) then
			none()
			go_nowhere(here, env)
			some({ none = NIL }, UNKNOWN)
			return
		end
		local term = { kind = "Case", value = atom, var = new_var("value", found.of) }
		local none_here, some_here = split(term, "none", "some")
		go(none_here, env)
		none()
		go(some_here, env)
		some(term.var, found.of)
	end

	-- Keeps for messages that something was tested which can change after that, so that the test says nothing.
	local function remember_test(node, declaration)
		if not declaration and (node.type == "Index" or node.type == "Name") then
			now.here.tested = { text = now.file.source:sub(node.from, node.to), node = node, before = now.here.tested }
		end
	end

	local function test_truth(node, yes, no, hint)
		local atom, found = value(node, hint)
		local declaration = tested_local(node)
		by_none(atom, found, function()
			arrive(no, { none = NIL }, NIL)
		end, function(present, inner)
			local env, yes_here, no_here = now.env, now.here, nil
			now.is_shared = true
			if can_be_false(inner) then
				local holds = operator("truthy", { present }, BOOLEAN, { inner })
				yes_here, no_here = split({ kind = "If", test = holds }, "yes", "no")
				go(no_here, env)
			else
				go_nowhere(yes_here, env)
			end
			arrive(no, present, inner, node)
			go(yes_here, env)
			narrow(declaration, present, inner)
			if found.kind == "Optional" then
				remember_test(node, declaration)
			end
			arrive(yes, present, inner, node)
		end)
	end

	local function test_nil(node, missing, there)
		local atom, found = value(node)
		local declaration = tested_local(node)
		by_none(atom, found, function()
			arrive(missing)
		end, function(present, inner)
			narrow(declaration, present, inner)
			if found.kind == "Optional" then
				remember_test(node, declaration)
			end
			arrive(there)
		end)
	end

	-- Whether this is `x.type == "key"` for a local x that is a OneOf with that tag, or a record with it.
	local function tag_test(node)
		local left = strip(node.left)
		if left.type ~= "Index" or left.safe or node.right.type ~= "String" then
			return nil
		end
		local declaration, binding = tested_local(left.object)
		local key = constant_key(left.key)
		local found = declaration and key and binding.type
		if found and (found.kind == "OneOf" and core.is_tag(found, key)
			or found.kind == "Named" and found.parts[key] and found.parts[key].how == "tag") then
			return declaration, binding, key
		end
		return nil
	end

	local function by_case(atom, one_of, each)
		local env, here = now.env, now.here
		now.is_shared = true
		local term = { kind = "Switch", value = atom, cases = {} }
		here.term[here.field] = term
		for index, case in ipairs(one_of.cases) do
			local arm = { type = case, var = new_var(case.name, case) }
			term.cases[index] = arm
			go({ term = arm, field = "body", level = here.level + 1, dead = here.dead, tested = here.tested }, env)
			each(arm.var, case)
		end
	end

	function test(node, yes, no, hint)
		node = strip(node)
		if node.type == "Unary" and node.op == "not" then
			test(node.operand, flipped(no, false), flipped(yes, true))
			return
		elseif node.type == "Binary" and node.op == "and" then
			local middle = open(node)
			test(node.left, { label = middle }, no, hint)
			start(middle)
			test(node.right, yes, no, hint)
			return
		elseif node.type == "Binary" and node.op == "or" then
			local middle = open(node)
			local before = #yes.label.edges
			test(node.left, yes, { label = middle }, hint)
			local arrived = yes.label.edges[before + 1]
			start(middle)
			test(node.right, yes, no, hint or arrived and arrived.value and arrived.value.type)
			return
		elseif node.type == "Binary" and (node.op == "==" or node.op == "~=") then
			local equal, different = flipped(yes, true), flipped(no, false)
			if node.op == "~=" then
				equal, different = flipped(no, false), flipped(yes, true)
			end
			if node.right.type == "Nil" then
				test_nil(node.left, equal, different)
				return
			elseif node.left.type == "Nil" then
				test_nil(node.right, equal, different)
				return
			end
			local declaration, binding, key = tag_test(node)
			if declaration then
				now.tag_test = declaration
				if binding.type.kind == "Named" then
					local here, env = now.here, now.env
					now.is_shared = true
					local holds = binding.type.parts[key].value == node.right.value
					go_nowhere(here, env)
					arrive(holds and different or equal)
					go(here, env)
					arrive(holds and equal or different)
					return
				end
				by_case(binding.atom, binding.type, function(record, case)
					narrow(declaration, record, case)
					arrive(case.parts[key].value == node.right.value and equal or different)
				end)
				return
			end
		end
		test_truth(node, yes, no, hint)
	end

	local function tested_value(node, hint)
		local label = open(node)
		test(node, { label = label, value = "keep" }, { label = label, value = "keep" }, hint)
		return start(label, hint)
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Expressions

	-- An operand that LuaJIT reads after what follows it, if it is a local of this function that something captures.
	-- Returns what gives its atom and type, to be called then.
	local function operand(node, hint)
		local binding = binding_of(node)
		if binding and binding.ref and binding.func == now.frame.func then
			return function()
				return read_binding(binding)
			end
		end
		local atom, found = value(node, hint)
		return function()
			return atom, found
		end
	end

	-- The object before a suffix, without `None` if the suffix is safe.
	local function present(object, safe, atom, found)
		if not safe then
			return atom, found
		end
		local binding = binding_of(object)
		if binding and binding.ref then
			report(object, "'" .. strip(object).name .. "' can change between the test and the use, as a function captures it:"
				.. " copy it to another local first")
		end
		if found.kind ~= "Optional" then
			return atom, found
		end
		local chain, result, inner = now.chain, nil, nil
		by_none(atom, found, function()
			jump(chain, chain.wants_value and { atom = { none = NIL }, type = NIL } or nil)
		end, function(there, without)
			result, inner = there, without
		end)
		return result, inner
	end

	-- The cases of a OneOf that have no such field, as "a KeyEvent".
	local function cases_without(one_of, key)
		local lacking = {}
		for _, case in ipairs(one_of.cases) do
			if not case.parts[key] then
				lacking[#lacking + 1] = wording.a(case.name)
			end
		end
		return lacking
	end

	local function key_name(key)
		return type(key) == "number" and "[" .. key .. "]" or "'" .. key .. "'"
	end

	-- Why a value has no fields, or not this one. node: `object.key` or `object:key()`. key: nothing for a computed one
	local function no_field(node, found, key)
		if learning then
			return
		end
		local object, at = strip(node.object), node.method or node.key
		if found == UNKNOWN then
			return
		elseif found == NOTHING then
			ask("value", object, "nothing is known about " .. code(object) .. " but that it is nil")
		elseif is_nil(found) then
			local places = {}
			local binding = binding_of(object)
			explain(binding or { node = object }, now.file, places)
			report(object, code(object) .. " is always nil here", { places = binding and places or nil })
		elseif found.kind == "Optional" then
			report_missing(object)
		elseif key == nil and (found.kind == "Named" or found.kind == "OneOf") then
			local made = found.made
			report(at, code(object) .. " is " .. (made and "an instance of the class '" .. found.name .. "'" or with_article(found))
				.. ", whose fields need constant names", { places = { found.at } })
		elseif found.kind == "Named" or found.kind == "OneOf" then
			local made = found.made
			local entry = made and made.entries[key]
			if entry and not made.class then
				report(node, "'" .. key .. "' works for several types, so it can only be used as '" .. found.name .. "." .. key
					.. "', not through " .. code(object), { places = { place_of(entry) } })
			elseif entry then
				report(node, "'" .. key .. "' is a function of the class " .. found.name .. ": " .. (entry.method
					and "a method can only be called" or "write " .. found.name .. "." .. key), { places = { place_of(entry) } })
			elseif made and made.class then
				local literal = made.literals[1]
				report(at, code(object) .. " is " .. with_article(found) .. ", which has no '" .. tostring(key) .. "'", {
					places = literal and { { file = made.file.path, from = literal.from, to = literal.to,
						text = "a field has to be in here, or be assigned to 'self' in a method" } } or nil })
			else
				local lacking = found.kind == "OneOf" and cases_without(found, key) or {}
				report(at, code(object) .. " is " .. with_article(found) .. (#lacking > 0 and ", and " .. wording.list(lacking, "and", 4)
					.. " has no " or ", which has no ") .. key_name(key), { places = { found.at } })
			end
		else
			report(object, code(object) .. " is " .. with_article(found) .. ", which has no "
				.. (key == nil and "fields" or key_name(key)), { places = { found_reason(object, found) },
				cause = type_cause(object) })
		end
	end

	-- The type of a field that can be read, or nothing.
	local function field_type(found, key)
		if found.kind == "Named" then
			local part = found.parts[key]
			if part and part.how ~= "method" then
				return part.how == "tag" and STRING or part.type
			end
		elseif found.kind == "OneOf" then
			local all
			for _, case in ipairs(found.cases) do
				local one = field_type(case, key)
				if not one or all and not same(one, all) then
					return nil
				end
				all = one
			end
			return all
		end
		return nil
	end

	local function read_field(atom, found, key, node)
		local wanted = field_type(found, key)
		if not wanted then
			no_field(node, found, key)
			return { none = NIL }, UNKNOWN
		elseif found.kind == "Named" then
			if wanted.kind == "Optional" then
				now.file.read_from[node] = found
			end
			return let({ kind = "Read", record = atom, key = key }, wanted, tostring(key)), wanted
		end
		local label = open(node)
		by_case(atom, found, function(record)
			jump(label, { atom = let({ kind = "Read", record = record, key = key }, wanted), type = wanted })
		end)
		return start(label, wanted)
	end

	-- node: `map[key]`, or what gets the first round of a loop
	local function get(map, found, key, key_type, node)
		if node.type == "Index" then
			now.file.read_from[node] = found
			key = convert(key, key_type, found.key, node.key, nil, "key", node.object)
			wrappers.compared(found.key, node)
		end
		local wanted = optional(found.value)
		return operator("map.get", { map, key }, wanted, { found.key, found.value }), wanted
	end

	local function read_index(node)
		local thing = thing_of(node)
		if thing then
			return thing_as_value(thing, node, now.hint)
		end
		local owner = thing_of(node.object)
		if owner and owner.kind == "table" then
			local key = constant_key(node.key)
			report(node.key, "'" .. owner.name .. "' " .. (key and "has no '" .. key .. "'"
				or "is no List or Map, so it can't have a computed key"), { places = { owner.type.at } })
			return { none = NIL }, UNKNOWN
		end
		local key = constant_key(node.key)
		if key ~= nil then
			local atom, found = value(node.object)
			atom, found = present(node.object, node.safe, atom, found)
			if found.kind == "Map" then
				return get(atom, found, { constant = key }, type(key) == "number" and NUMBER or STRING, node)
			end
			return read_field(atom, found, key, node)
		end
		local object
		if node.safe then
			local atom, found = value(node.object)
			atom, found = present(node.object, true, atom, found)
			object = function()
				return atom, found
			end
		else
			object = operand(node.object)
		end
		local key_atom, key_type = value(node.key)
		local atom, found = object()
		if found.kind ~= "Map" then
			no_field(node, found)
			return { none = NIL }, UNKNOWN
		end
		return get(atom, found, key_atom, key_type, node)
	end

	-- Records and Maps from literals -------------------------------------------------------------------------------

	local function record_literal(node, named)
		local fields, position = {}, 0
		if named.made then
			report(node, wording.a(named.name) .. (named.made.class and " is only made by 'setmetatable'"
				or " is a definition table") .. ", not by a literal", { places = { named.at } })
			return { none = NIL }, UNKNOWN
		end
		for _, key in ipairs(named.keys) do
			if named.parts[key].how == "method" then
				report(node, wording.a(named.name) .. " has methods, so only a class or a definition table can be one", {
					places = { named.at } })
				return { none = NIL }, UNKNOWN
			end
		end
		local function add(key, item, evaluate)
			local part = named.parts[key]
			if key == nil then
				report(item, "a field of " .. wording.a(named.name) .. " needs a constant name")
				evaluate()
			elseif fields[key] ~= nil then
				report(item, "'" .. key .. "' comes twice")
			elseif not part then
				report(item, wording.a(named.name) .. " has no '" .. key .. "'", { places = { named.at,
					literal_places(node, named) }, cause = node })
				evaluate()
				fields[key] = false
			elseif part.how == "tag" then
				fields[key] = false
				if item.value.type ~= "String" or item.value.value ~= part.value then
					report_tag(item, key, part, named)
				end
			else
				local atom, found = evaluate(part.type)
				fields[key] = convert(atom, found, part.type, item.value, nil, "field", key, named)
			end
		end
		for index, item in ipairs(node.items) do
			if not item.key and index == #node.items and is_call(item.value) then
				for _, result in ipairs(some_results(item.value, nil)) do
					position = position + 1
					add(position, item, function()
						return result.atom, result.type
					end)
				end
			else
				local key
				if item.key then
					key = constant_key(item.key)
				else
					position = position + 1
					key = position
				end
				add(key, item, function(hint)
					return value(item.value, hint)
				end)
			end
		end
		local kept = {}
		for _, key in ipairs(named.keys) do
			local part = named.parts[key]
			if fields[key] == nil then
				if part.how == "field" and part.type.kind == "Optional" then
					kept[key] = { none = part.type }
				else
					report_lacking(node, key, named)
				end
			elseif part.how == "field" then
				kept[key] = fields[key]
			end
		end
		return let({ kind = "New", type = named, fields = kept }, named, named.name), named
	end

	-- The key of an item if it is a literal, also in parentheses or negative.
	local function literal_key(node)
		node = strip(node)
		if node.type == "Unary" and node.op == "-" and node.operand.type == "Number" then
			local key = constant_key(node.operand)
			return key and -key
		end
		return constant_key(node)
	end

	-- Whether LuaJIT may compute an expression when it compiles.
	local function is_constant(node)
		if node.type == "Binary" then
			return is_constant(node.left) and is_constant(node.right)
		elseif node.type == "Unary" then
			return is_constant(node.operand)
		elseif node.type == "Paren" then
			return is_constant(node.expr)
		elseif node.type == "Ternary" then
			return is_constant(node.test) and is_constant(node.yes) and is_constant(node.no)
		end
		return node.type == "Number" or node.type == "String" or node.type == "True" or node.type == "False"
			or node.type == "Nil"
	end

	-- found: the Map, or nothing if the items have to say it
	local function map_literal(node, found)
		local wanted = found or core.map(known(node, "key") or UNKNOWN, known(node, "value") or UNKNOWN)
		local type_args = { wanted.key, wanted.value }
		local map = operator("map.new", {}, wanted, type_args)
		local position, computed, seen = 0, false, {}
		local function set(key, key_type, atom, value_type, item)
			if not found then
				if not (learn(node, "key", key_type, item) and learn(node, "value", value_type, item)) then
					ask("table", node, "the keys or the values of this table don't have one type")
				end
			end
			key = convert(key, key_type, wanted.key, item.key or item, nil, "key", node)
			atom = convert(atom, value_type, wanted.value, item.value, nil, "value", node)
			call({ library = "map.set" }, { map, key, atom }, {}, type_args, item)
		end
		local has_computed, without_key = false, nil
		for _, item in ipairs(node.items) do
			has_computed = has_computed or item.key ~= nil and literal_key(item.key) == nil
			without_key = without_key or not item.key and item or nil
		end
		if has_computed and without_key then
			report(without_key, "a table with a computed key can't have values without a key: LuaJIT may store this before "
				.. "what is ahead of it. Assign one of them afterwards")
		end
		for index, item in ipairs(node.items) do
			local key = item.key and literal_key(item.key)
			if not item.key then
				key = position + 1
			end
			-- LuaJIT stores what it can compute when it compiles first, and then the others.
			if item.key and computed and (key ~= nil or is_constant(item.key)) or key == nil and index > 1 and is_constant(item.key) then
				report(item, "LuaJIT may store this before what is ahead of it: assign one of them afterwards")
			end
			if key ~= nil then
				if seen[key] then
					report(item, "'" .. key .. "' comes twice")
				end
				seen[key] = true
			else
				computed = true
			end
			if not item.key and index == #node.items and is_call(item.value) then
				for _, result in ipairs(some_results(item.value, nil)) do
					position = position + 1
					set({ constant = position }, NUMBER, result.atom, result.type, item)
				end
			elseif key ~= nil then
				position = item.key and position or position + 1
				local atom, value_type = value(item.value, found and found.value)
				set({ constant = key }, type(key) == "number" and NUMBER or STRING, atom, value_type, item)
			else
				local read_key = operand(item.key)
				local atom, value_type = value(item.value, found and found.value)
				local key_atom, key_type = read_key()
				set(key_atom, key_type, atom, value_type, item)
			end
		end
		return map, wanted
	end

	local function table_value(node, hint)
		local answer = ask("table", node)
		if answer == UNKNOWN then
			for _, item in ipairs(node.items) do
				if item.key and constant_key(item.key) == nil then
					value(item.key)
				end
				value(item.value)
			end
			return { none = NIL }, UNKNOWN
		end
		hint = answer or hint and strip_optional(hint)
		local has_computed = false
		for _, item in ipairs(node.items) do
			has_computed = has_computed or item.key ~= nil and constant_key(item.key) == nil
		end
		if not hint or hint == UNKNOWN or hint == NOTHING or hint.partial then
			hint = not has_computed
				and ask("table", node, "nothing says what this table is")
				or nil
			if not hint and not has_computed then
				for _, item in ipairs(node.items) do
					if item.value.type ~= "Table" then
						value(item.value)
					end
				end
				return { none = NIL }, UNKNOWN
			end
		end
		now.file.types[node] = hint
		if hint and hint.kind == "OneOf" then
			for _, case in ipairs(hint.cases) do
				local all = true
				for _, key in ipairs(case.keys) do
					local part, has = case.parts[key], false
					for _, item in ipairs(node.items) do
						has = has or item.key ~= nil and constant_key(item.key) == key and item.value.type == "String"
							and item.value.value == part.value
					end
					all = all and (part.how ~= "tag" or has)
				end
				if all then
					return record_literal(node, case)
				end
			end
			report(node, "this table is none of the cases of " .. show(hint), { places = { hint.at } })
			return { none = NIL }, UNKNOWN
		elseif hint and hint.kind == "Named" then
			return record_literal(node, hint)
		elseif hint and hint.kind ~= "Map" then
			report(node, wording.type(hint) .. " is wanted here, but this is a table")
			return { none = NIL }, UNKNOWN
		end
		return map_literal(node, hint)
	end

	-- Operators ---------------------------------------------------------------------------------------------------

	local ARITHMETIC = {}
	for name in ("+ - * / % ^ & | ~ << >> ~>>"):gmatch("%S+") do
		ARITHMETIC[name] = true
	end
	local COMPARISON = { ["<"] = true, ["<="] = true, [">"] = true, [">="] = true }

	local function to_text(atom, found, node)
		if found.kind == "Number" then
			return operator("number_to_string", { atom }, STRING)
		elseif is_nil(found) or found.kind == "Optional" and fits(found.of, STRING) or found.kind == "Optional"
			and fits(found.of, NUMBER) then
			return convert(atom, found, found.of.kind == "Number" and NUMBER or STRING, node, nil, "operand", "..")
		elseif not fits(found, STRING) and not has_unknown(found) then
			report(node, "'..' takes Strings and Numbers, but " .. code(node) .. " is " .. with_article(found), {
				text = with_article(found) })
		end
		return atom
	end

	local function arithmetic(op, left, left_type, left_node, right, right_type, right_node)
		if op == ".." then
			left = to_text(left, left_type, left_node)
			right = to_text(right, right_type, right_node)
			return operator("s..", { left, right }, STRING), STRING
		end
		left = convert(left, left_type, NUMBER, left_node, nil, "operand", op)
		right = convert(right, right_type, NUMBER, right_node, nil, "operand", op)
		return operator(op, { left, right }, NUMBER), NUMBER
	end

	local function equality(node)
		local left = operand(node.left)
		local right, right_type = value(node.right)
		local atom, left_type = left()
		local both = join(left_type, right_type)
		if not both then
			report(node, code(node.left) .. " is " .. with_article(left_type) .. ", so it can't be compared with "
				.. code(node.right) .. ", " .. with_article(right_type), {
				places = { found_reason(node.left, left_type) or found_reason(node.right, right_type) },
				cause = type_cause(node.left) })
			return FALSE, BOOLEAN
		end
		wrappers.compared(both, node)
		atom, right = adapt(atom, left_type, both), adapt(right, right_type, both)
		-- `None` is compared by `case`: a type parameter never stands for an Optional.
		local label = open(node)
		by_none(atom, both, function()
			by_none(right, both, function()
				jump(label, { atom = TRUE, type = BOOLEAN })
			end, function()
				jump(label, { atom = FALSE, type = BOOLEAN })
			end)
		end, function(one, one_type)
			by_none(right, both, function()
				jump(label, { atom = FALSE, type = BOOLEAN })
			end, function(other)
				jump(label, { atom = operator("equal", { one, other }, BOOLEAN, { one_type }), type = BOOLEAN })
			end)
		end)
		return start(label, BOOLEAN)
	end

	local function binary(node, hint)
		local op = node.op
		if op == "and" or op == "or" then
			return tested_value(node, hint)
		elseif op == "??" then
			local label = open(node)
			local atom, found = value(node.left, hint)
			by_none(atom, found, function()
				local other, other_type = value(node.right, hint or strip_optional(found))
				jump(label, { atom = other, type = other_type })
			end, function(there, inner)
				jump(label, { atom = there, type = inner })
			end)
			return start(label, hint)
		elseif op == "==" or op == "~=" then
			local by_test = node.left.type == "Nil" or node.right.type == "Nil" or tag_test(node)
			if by_test then
				return tested_value(node, BOOLEAN)
			end
			local atom = equality(node)
			if op == "~=" then
				return operator("equal", { atom, FALSE }, BOOLEAN, { BOOLEAN }), BOOLEAN
			end
			return atom, BOOLEAN
		elseif COMPARISON[op] then
			local left = operand(node.left)
			local right, right_type = value(node.right)
			local atom, left_type = left()
			local left_kind, right_kind = strip_optional(left_type), strip_optional(right_type)
			local wanted = (left_kind.kind == "String" or right_kind.kind == "String") and STRING or NUMBER
			if left_kind ~= UNKNOWN and right_kind ~= UNKNOWN and left_kind ~= NOTHING and right_kind ~= NOTHING
				and not (fits(left_kind, wanted) and fits(right_kind, wanted)) then
				report(node, "'" .. op .. "' takes two Numbers or two Strings, but " .. code(node.left) .. " is "
					.. with_article(left_kind) .. " and " .. code(node.right) .. " is " .. with_article(right_kind))
				return FALSE, BOOLEAN
			end
			atom = convert(atom, left_type, wanted, node.left, nil, "operand", op)
			right = convert(right, right_type, wanted, node.right, nil, "operand", op)
			return operator((wanted == STRING and "s" or "") .. op, { atom, right }, BOOLEAN), BOOLEAN
		elseif op == ".." then
			local left, left_type = value(node.left)
			local right, right_type = value(node.right)
			return arithmetic(op, left, left_type, node.left, right, right_type, node.right)
		elseif ARITHMETIC[op] then
			local left = operand(node.left)
			local right, right_type = value(node.right)
			local atom, left_type = left()
			return arithmetic(op, atom, left_type, node.left, right, right_type, node.right)
		end
		report(node, "'" .. op .. "' has no translation")
		return { none = NIL }, UNKNOWN
	end

	local function unary(node)
		if node.op == "not" then
			return tested_value(node, BOOLEAN)
		end
		local atom, found = value(node.operand)
		if node.op == "#" then
			if found.kind == "String" then
				return operator("string.len", { atom }, NUMBER), NUMBER
			elseif found.kind == "Map" and same(found.key, NUMBER) then
				return operator("map.length", { atom }, NUMBER, { found.value }), NUMBER
			elseif found.kind == "Optional" and not is_nil(found) then
				report_missing(node.operand)
			elseif found ~= UNKNOWN then
				report(node.operand, "'#' takes a String or a List, but " .. code(node.operand) .. " is "
					.. (is_nil(found) and "nil" or with_article(found)), { places = { found_reason(node.operand, found) },
					cause = type_cause(node.operand) })
			end
			return { none = NIL }, UNKNOWN
		end
		atom = convert(atom, found, NUMBER, node.operand, nil, "operand", node.op)
		return operator(node.op == "-" and "negate" or "complement", { atom }, NUMBER), NUMBER
	end

	-- Calls -------------------------------------------------------------------------------------------------------

	-- evaluated?: { atom, type } of the object, if it was evaluated already
	local function method_results(node, count, evaluated)
		local name = node.method.value
		local thing = not evaluated and thing_of(node.object)
		if thing and thing.kind == "library" then
			report(node, "'" .. thing.name .. "' has no methods")
			return unknown_results(node)
		elseif thing and thing.kind == "table" and not thing.class and not node.safe then
			local entry = thing.entries[name]
			local self, self_type = table_as_value(thing, node)
			local given = { { atom = self, type = self_type, node = node.object } }
			if entry and entry.kind == "function" then
				return call_definition(entry, node.args, given, node)
			end
		end
		local atom, found
		if evaluated then
			atom, found = evaluated.atom, evaluated.type
		else
			atom, found = value(node.object)
		end
		atom, found = present(node.object, node.safe, atom, found)
		local given = { { atom = atom, type = found, node = node.object } }
		if found.kind == "String" then
			if not node.safe_method then
				if not core.library["string." .. name] and not INSTEAD["string." .. name] and name ~= "gsub"
					and name ~= "gmatch" then
					report(node.method, code(node.object) .. " is a String, which has no method '" .. name .. "'")
					return unknown_results(node)
				end
				return call_library("string." .. name, node.args, given, node, count)
			end
		elseif found.kind == "Named" then
			local part = found.parts[name]
			if part and part.how == "method" then
				given = arguments(node.args, {}, function(index)
					return part.type.params[index]
				end)
				for index in pairs(part.given and part.given.params or {}) do
					local one = node.args[index]
					if one and one.type ~= "Table" then
						report(one, "'" .. name .. "' keeps what it gets here, so nobody else can have it", { places = { part.at },
							text = "write the list here: { a, b }" })
					end
				end
				local made = found.made
				return as_results(call({ method = name, of = atom }, fit(given, part.type.params, node, part.type.slots,
					made and made.entries[name], 1), part.type.results, nil, node), node, part.type.slots)
			elseif part and part.how ~= "tag" then
				local called, called_type = read_field(atom, found, name, node)
				if node.safe_method then
					called, called_type = present({ type = "Nil" }, true, called, called_type)
				end
				return call_value(called, called_type, node.args, given, node)
			end
		end
		no_field(node, found, name)
		arguments(node.args, {}, function() end)
		return unknown_results(node)
	end

	-- All results of a call, { atom, type, node }[]. count: how many are wanted, if something says so
	function results_of(node, count)
		if node.type == "MethodCall" then
			return method_results(node, count)
		end
		local thing = not node.safe and thing_of(node.callee)
		if thing and thing.kind == "library" then
			return call_library(thing.name, node.args, {}, node, count)
		elseif thing and thing.kind == "function" then
			return call_definition(thing, node.args, {}, node)
		end
		now.is_called = node.callee.type == "Name"
		local atom, found = value(node.callee)
		now.is_called = false
		atom, found = present(node.callee, node.safe, atom, found)
		return call_value(atom, found, node.args, {}, node)
	end

	-- The same where at least one is expected.
	function some_results(node, count)
		local results = results_of(node, count)
		if #results == 0 then
			report(node, "a value is needed here, but " .. code(node) .. " gives none")
			return unknown_results(node)
		end
		return results
	end

	-- What a chain that ends with a call gives at the end of a list, if so many are wanted.
	local function chain_results(node, count)
		local label, outer = open(node), now.chain
		label.wants_value = true
		now.chain = label
		local given = some_results(node.expr, count)
		now.chain = outer
		jump(label, given[1], { unpack(given, 2) })
		local atom, found, more = start(label)
		local results = { { atom = atom, type = found, node = node } }
		for index, one in ipairs(more) do
			results[index + 1] = { atom = one.atom, type = one.type, node = node }
		end
		return results
	end

	-- The values of a list of expressions, { atom, type, node }[]. hints: the type wanted for each
	-- count: how many are wanted, or nothing for all there are
	function values(nodes, hints, count)
		local list = {}
		for index, node in ipairs(nodes) do
			if index == #nodes and is_call(node) then
				local outer = now.hint
				now.hint = hints[index]
				local results = not count and #nodes == 1 and results_of or some_results
				for _, result in ipairs(results(node, count and math.max(count - #list, 1))) do
					list[#list + 1] = result
				end
				now.hint = outer
				for place = count and index or #list + 1, #list do
					if any_number.is(list[place].type) then
						report_any_number(node)
						list[place] = unknown_results(node)[1]
					end
				end
			elseif index == #nodes and not count and node.type == "Vararg" and now.frame.rest then
				list[index] = { atom = now.frame.rest, type = now.frame.rest.type, node = node }
			elseif index == #nodes and node.type == "Chain" and is_call(node.expr) and count and count > #nodes then
				for _, result in ipairs(chain_results(node, count - #list)) do
					list[#list + 1] = result
				end
			else
				local atom, found = value(node, hints[index])
				list[#list + 1] = { atom = atom, type = found, node = node }
			end
		end
		return list
	end

	local expressions = {
		Nil = function()
			return { none = NIL }, NIL
		end,
		True = function()
			return TRUE, BOOLEAN
		end,
		False = function()
			return FALSE, BOOLEAN
		end,
		String = function(node)
			return { constant = node.value }, STRING
		end,
		Number = function(node)
			if node.suffix then
				report(node, "there is no type for a number with '" .. node.suffix .. "': write a plain number")
			end
			return { constant = node.value }, NUMBER
		end,
		Vararg = function(node)
			if now.frame.rest then
				report_any_number(node)
			else
				report(node, "'...' is refused: pass a list")
			end
			return { none = NIL }, UNKNOWN
		end,
		Name = function(node, hint)
			local thing = thing_of(node)
			if thing then
				return thing_as_value(thing, node, hint)
			end
			local binding = binding_of(node)
			if not binding then
				report(node, "'" .. node.name .. "' has no value here")
				return { none = NIL }, UNKNOWN
			end
			local atom, found = read_binding(binding)
			if not now.is_called and found.kind == "Function" and found.params[1] and any_number.is(found.params[1]) then
				report(node, code(node) .. " can only be called: it is a different function each time")
				return { none = NIL }, UNKNOWN
			end
			return atom, found
		end,
		Paren = function(node, hint)
			return value(node.expr, hint)
		end,
		Function = function(node, hint)
			hint = hint and strip_optional(hint)
			local made, found = function_value(node, signature(node, nil, hint and hint.kind == "Function" and hint))
			return let(made, found, "function"), found
		end,
		Table = table_value,
		Index = read_index,
		Chain = function(node)
			local label, outer = open(node), now.chain
			label.wants_value = true
			now.chain = label
			local atom, found = value(node.expr)
			now.chain = outer
			jump(label, { atom = atom, type = found })
			return start(label)
		end,
		Ternary = function(node, hint)
			local done = open(node)
			local no = open(node)
			local yes = open(node)
			test(node.test, { label = yes }, { label = no })
			start(yes)
			local atom, found = value(node.yes, hint)
			jump(done, { atom = atom, type = found, node = node.yes })
			start(no)
			local other, other_type = value(node.no, hint or found)
			jump(done, { atom = other, type = other_type, node = node.no })
			return start(done, hint)
		end,
		Binary = binary,
		Unary = unary,
	}

	-- The first value of an expression: its atom and type. hint?: the type wanted, which only helps to find it
	function value(node, hint)
		if hint == UNKNOWN then
			hint = nil
		end
		local outer = now.hint
		now.hint = hint
		local atom, found
		if is_call(node) then
			local first = some_results(node, 1)[1]
			atom, found = first.atom, first.type
			if any_number.is(found) then
				report_any_number(node)
				atom, found = { none = NIL }, UNKNOWN
			end
		else
			atom, found = expressions[node.type](node, hint)
		end
		now.hint = outer
		return atom, found
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Statements

	local function block(list)
		statements(list)
	end

	-- given?: the expression that the value is, and slot?: that of the result that it is
	local function set_local(declaration, atom, found, node, given, slot)
		local binding = now.env[declaration]
		if not binding or binding.thing then
			report(node, code(node) .. " can't be assigned")
			return
		end
		local from = given and found.kind == "Optional" and binding_of(given) or nil
		if binding.ref then
			local wanted = binding.type
			if not binding.fixed then
				wanted = learn(declaration, "ref", found, node, { node = given or node, from = from, slot = slot, file = now.file })
					or wanted
			end
			atom = convert(atom, found, fits(found, binding.type) and binding.type or wanted, given or node, nil, "ref", declaration)
			emit({ kind = "Set", ref = binding.ref, value = atom })
		else
			set_binding(declaration, { atom = atom, type = found, origin = {}, node = given or node, from = from, slot = slot })
		end
	end

	-- Evaluates the parts of a target. Returns what stores a value in it, { store, freeze, hint }, or nothing after an
	-- error. freeze: reads now what LuaJIT would otherwise read when it stores
	local function target_of(node, list, index)
		local declarations = now.file.declarations
		if node.type == "Name" then
			local declaration = declarations[node]
			local binding = now.env[declaration]
			local written = list and now.file.written_after(list, index, declaration)
			return {
				declaration = declaration, hint = written and now.file.reader.read(written) or binding and binding.ref and binding.type,
				store = function(atom, found, given, slot)
					set_local(declaration, atom, found, node, given, slot)
				end,
			}
		end
		local owner = thing_of(node.object)
		if owner and owner.kind ~= "value" then
			local entry = owner.kind == "table" and owner.entries[constant_key(node.key)]
			report(node, owner.kind == "table" and code(node) .. " can only be defined once, in the block of its table and by its "
				.. "first name" or code(node) .. " can't be assigned", { places = { entry and place_of(entry) or nil } })
			return nil
		end
		local object, frozen
		local parts = {}
		if node.safe then
			local atom, found = value(node.object)
			atom, found = present(node.object, true, atom, found)
			object = function()
				return atom, found
			end
		else
			object = operand(node.object)
			parts[1] = binding_of(node.object)
		end
		local key = constant_key(node.key)
		local read_key
		if key ~= nil then
			read_key = function()
				return { constant = key }, type(key) == "number" and NUMBER or STRING
			end
		else
			read_key = operand(node.key)
			parts[2] = binding_of(node.key)
		end
		local result = { parts = parts }
		function result.freeze()
			local atom, found = object()
			local key_atom, key_type = read_key()
			frozen = { atom, found, key_atom, key_type }
		end
		-- The type that is wanted, known before the object is read again.
		local _, object_type
		if binding_of(node.object) then
			object_type = binding_of(node.object).type
		else
			_, object_type = object()
		end
		local part = key ~= nil and object_type.kind == "Named" and object_type.parts[key]
		result.hint = part and part.type or object_type.kind == "Map" and object_type.value or nil
		function result.read()
			local atom, found = object()
			if key == nil or found.kind == "Map" then
				local key_atom, key_type = read_key()
				if found.kind ~= "Map" then
					no_field(node, found, key)
					return { none = NIL }, UNKNOWN
				end
				return get(atom, found, key_atom, key_type, node)
			end
			return read_field(atom, found, key, node)
		end
		function result.store(atom, found, given, slot)
			local object_atom, owner_type, key_atom, key_type
			if frozen then
				object_atom, owner_type, key_atom, key_type = unpack(frozen)
			else
				object_atom, owner_type = object()
				key_atom, key_type = read_key()
			end
			if owner_type.kind == "Map" then
				key_atom = convert(key_atom, key_type, owner_type.key, node.key, nil, "key", node.object)
				wrappers.compared(owner_type.key, node)
				local type_args = { owner_type.key, owner_type.value }
				if found ~= UNKNOWN and not fits(strip_optional(found), owner_type.value) and not is_nil(found) then
					convert(atom, strip_optional(found), owner_type.value, given or node, nil, "value", node.object)
					return
				end
				local done = open(node)
				by_none(atom, found, function()
					call({ library = "map.remove" }, { object_atom, key_atom }, {}, type_args, node)
					jump(done)
				end, function(there, inner)
					if inner ~= NOTHING then
						there = adapt(there, inner, owner_type.value)
						call({ library = "map.set" }, { object_atom, key_atom, there }, {}, type_args, node)
					end
					jump(done)
				end)
				start(done)
				return
			end
			local written = owner_type.kind == "Named" and key ~= nil and owner_type.parts[key]
			if not written or written.how ~= "field" then
				if owner_type == UNKNOWN then
					return
				elseif written and (written.how == "tag" or written.how == "entry") then
					local entry = owner_type.made and owner_type.made.entries[key]
					local at = entry and place_of(entry) or written.at
					report(node, "'" .. key .. "' of " .. show(owner_type) .. " can't be assigned", {
						places = { at and { file = at.file, from = at.from, to = at.to, text = "defined here" } } })
				elseif owner_type.kind == "OneOf" and key ~= nil then
					report(node, code(node.object) .. " is " .. with_article(owner_type)
						.. ", so its fields can only be assigned after a test which it is")
				else
					no_field(node, owner_type, key)
				end
				return
			end
			local made = owner_type.made
			if made and not written.inherited and made.file == now.file then
				learn(made, key, found, node, found.kind == "Optional" and source_of(given or node))
			end
			atom = convert(atom, found, written.type, given or node, nil, "field", key, owner_type)
			emit({ kind = "Write", record = object_atom, key = key, value = atom })
		end
		return result
	end

	-- A statement whose targets can start with `?.`: it does nothing if that is `None`.
	local function with_chain(node, body)
		if node.type ~= "Chain" then
			body(node)
			return
		end
		local label, outer = open(node), now.chain
		now.chain = label
		body(node.expr)
		now.chain = outer
		jump(label)
		start(label)
	end

	local function assign(node, targets, value_nodes, list, index)
		local places, hints = {}, {}
		for position, target in ipairs(targets) do
			local place = target_of(target, list, index)
			places[position] = place or false
			hints[position] = place and place.hint or nil
			-- LuaJIT copies a local that an earlier target uses, when it comes to that local as a target.
			local binding = place and place.declaration and now.env[place.declaration]
			for earlier = 1, binding and binding.ref and binding.func == now.frame.func and position - 1 or 0 do
				local before = places[earlier]
				if before and before.parts and (before.parts[1] == binding or before.parts[2] == binding) then
					before.freeze()
				end
			end
		end
		local last = value_nodes[#value_nodes]
		if #targets > 1 and #targets == #value_nodes and last.type == "Chain" and is_call(last.expr) then
			report(last, "LuaJIT also stores a result of this call in a target before: put the call in parentheses")
		end
		local given = values(value_nodes, hints, #targets)
		for position = #targets, 1, -1 do
			local one = at_place(given, position)
			if places[position] then
				places[position].store(one.atom, one.type, one.node, one.slot)
			end
		end
	end

	-- A value given to an entry of a definition table.
	local function define_entry(made, key, node)
		local entry = made.entries[key]
		local thing = thing_of(node)
		entry.place = now.place and now.frame.func == now.file.chunk and now.place or nil
		if thing and not (thing.kind == "value") and not (thing.kind == "library" and CONSTANTS[thing.name]) then
			entry.binding = { thing = thing }
			local constant = thing.kind == "library" and core.library[thing.name]
			local simple = thing.kind == "table" and not thing.class
				or thing.kind == "function" and is_placed(thing, node) and not thing.var.type_params
				or constant and not (special[thing.name] or FORMS[thing.name] or COUNTS_ARGUMENTS[thing.name] or constant.rest
					or constant.unlimited or constant.callback or constant.type_params)
			if simple then
				entry.binding.atom, entry.binding.type = thing_as_value(thing, node)
				learn(made, key, entry.binding.type, node)
			end
		else
			local atom, found = value(node)
			found = learn(made, key, found, node) or found
			entry.binding = { atom = atom, type = found }
		end
		refresh(made)
	end

	-- The entry that a statement defines, if it does.
	local function defined_entry(target)
		local made = target.type == "Index" and target.object.type == "Name"
			and now.file.tables[now.file.declarations[target.object]]
		local entry = made and made.entries[constant_key(target.key)]
		return entry and entry.target == target and entry, made
	end

	-- `C.__index = C`, or a name that start_table refuses.
	local function is_metamethod(target)
		local made = target.type == "Index" and target.object.type == "Name"
			and now.file.tables[now.file.declarations[target.object]]
		return made and tostring(constant_key(target.key)):sub(1, 2) == "__"
	end

	local function check_extends(from, to, node)
		if from.kind ~= "Named" or to.kind ~= "Named" then
			report(node, "only declared records, classes and definition tables can be extended")
			return
		elseif from == to or extends(to, from) then
			report(node, "'" .. from.name .. "' and '" .. to.name .. "' extend each other")
			return
		end
		local made = from.made
		for _, key in ipairs(to.keys) do
			local wanted, part = to.parts[key], from.parts[key]
			local fine
			if not part then
				fine = false
			elseif wanted.how == "tag" then
				fine = part.how == "tag" and part.value == wanted.value
			elseif wanted.how == "method" and part.how == "entry" then
				local entry = made.entries[key]
				fine = entry.method and same(func_type({ unpack(part.type.params, 2) }, part.type.results), wanted.type)
			else
				fine = part.how == wanted.how and (part.type == UNKNOWN or same(part.type, wanted.type))
			end
			for index in pairs(fine and wanted.given and wanted.given.results or {}) do
				if not (part.given and part.given.results[index]) then
					report(node, "'" .. key .. "' of " .. to.name .. " gives away what it returns, but " .. from.name
						.. " may keep it", { places = { wanted.at, part.at or nil }, text =
						"return a new list: '{}' in a local that is only filled, read and returned" })
				end
			end
			if not fine then
				local both = part and wanted.type and part.type
				local own_type, wanted_type = "of another kind", nil
				if both then
					wanted_type, own_type = wording.both_types(wanted.type, part.type)
				end
				report(node, wording.a(from.name) .. " is no " .. to.name .. ": " .. (part and "its '" .. key .. "' is " .. own_type
					.. (both and ", not " .. wanted_type or "") or "it has no '" .. key .. "'"), {
					places = { wanted.at or nil, part and part.at or nil } })
			end
		end
	end

	local function annotated(fact)
		if fact.op == "extends" then
			local from, to = now.file.reader.read(fact.from), now.file.reader.read(fact.to)
			if from and to then
				check_extends(from, to, fact.node)
			end
			return
		end
		local wanted = now.file.reader.read(fact.type)
		if not wanted then
			return
		end
		local thing = thing_of(fact.target)
		if thing and (thing.kind == "function" or thing.kind == "table") then
			local found, generic
			if thing.kind == "function" then
				found, generic = definition_type(thing)
			else
				found = thing.type
			end
			if generic or thing.class or not same(found, wanted) then
				report(fact.node, "'" .. thing.name .. "' is " .. with_article(found) .. ", not " .. with_article(wanted))
			end
			return
		end
		local declaration = fact.target.type == "Name" and now.file.declarations[fact.target]
		local binding = declaration and now.env[declaration]
		if not binding or binding.thing then
			report(fact.node, "only a local can be given a type")
		elseif binding.ref then
			if not same(binding.type, wanted) then
				report(fact.node, "'" .. fact.target.name .. "' is captured and assigned, so it is " .. with_article(binding.type)
					.. " everywhere, not " .. with_article(wanted))
			end
		else
			local atom = convert(binding.atom, binding.type, wanted, fact.target, nil, "is", declaration)
			set_binding(declaration, { atom = atom, type = wanted, origin = {}, node = fact.target })
		end
	end

	local function start_table(made)
		made.id_var = let({ kind = "Id" }, core.id, made.name)
		for _, entry in pairs(made.entries) do
			entry.binding = nil
		end
		for _, problem in ipairs(made.problems) do
			report(problem[1], problem[2])
		end
		for _, key in ipairs(made.class and made.type.keys or {}) do
			local entry = made.entries[key]
			if type(key) == "string" and key:sub(1, 2) == "__" then
				report(made.id, "the field '" .. key .. "' of " .. made.name .. ": names that start with '__' are refused")
			elseif entry and made.type.parts[key].how ~= "method" then
				report(entry.target, "'" .. key .. "' is a function of the class " .. made.name .. " and a field of its instances")
			end
		end
		for _, key in ipairs(made.class and made.order or {}) do
			if made.entries[key].kind ~= "function" then
				report(made.entries[key].target, "every entry of a class has to be a function")
			elseif made.entries[key].method and signature(made.entries[key].func, made.entries[key]).type_params then
				report(made.entries[key].target, "a method can't be generic")
			end
		end
	end

	local function loop_body(node, list, continue, leave)
		now.loops[#now.loops + 1] = { continue = continue, leave = leave }
		block(list)
		now.loops[#now.loops] = nil
	end

	local function generic_for(node, source)
		local vars = node.vars
		local thing = source.type == "Call" and thing_of(source.callee)
		local kind = thing and thing.kind == "library" and thing.name
		local iterated, found
		if source.type == "MethodCall" and source.method.value == "gmatch" and not thing_of(source.object) then
			local object, object_type = value(source.object)
			if object_type.kind == "String" then
				kind, iterated = "string.gmatch", { { atom = object, type = object_type, node = source.object } }
			else
				local first = method_results(source, 1, { atom = object, type = object_type })[1]
				iterated, found = first and first.atom or { none = NIL }, first and first.type or NIL
			end
		end
		if kind == "string.gmatch" then
			local given = arguments(source.args, iterated or {}, function() end)
			local atoms = fit(given, { STRING, STRING }, source)
			local results = {}
			for index = 1, #vars do
				results[index] = optional(STRING)
			end
			found = func_type({}, results)
			now.file.library_calls[source] = kind
			iterated = call({ library = "string.gmatch" }, atoms, { found }, nil, source)[1]
		elseif kind == "ipairs" or kind == "pairs" then
			if #source.args ~= 1 then
				report(source, "'" .. kind .. "' takes 1 argument, but gets " .. #source.args)
				return
			end
			iterated, found = value(source.args[1])
			if found.kind ~= "Map" or kind == "ipairs" and not same(found.key, NUMBER) then
				if found.kind == "Optional" and found.of.kind == "Map" then
					report_missing(source.args[1], "'" .. kind .. "' takes a " .. (kind == "ipairs" and "List" or "Map"))
				elseif found ~= UNKNOWN then
					report(source.args[1], "'" .. kind .. "' takes a " .. (kind == "ipairs" and "List" or "Map") .. ", but "
						.. code(source.args[1]) .. " is " .. (is_nil(found) and "nil" or with_article(found)), {
						places = { found_reason(source.args[1], found) }, cause = type_cause(source.args[1]) })
				end
				found = core.map(kind == "ipairs" and NUMBER or UNKNOWN, UNKNOWN)
			end
			if #vars > 2 then
				report(vars[3], "'" .. kind .. "' gives 2 values, but here are " .. #vars .. " names")
			end
		else
			if not found then
				iterated, found = value(source)
			end
			if found.kind ~= "Function" or #found.params > 0 then
				if found ~= UNKNOWN then
					report(source, "'for' takes ipairs(xs), pairs(m), s:gmatch(p) or a function without parameters, but "
						.. code(source) .. " is " .. with_article(found))
				end
				found = func_type({}, { UNKNOWN })
			end
		end

		local leave = open(node)
		local function body(loop, extra, given)
			for index, var in ipairs(vars) do
				local one = at_place(given, index)
				bind(var, one.atom, one.type, nil, var, source)
			end
			local function continue()
				next_round(loop, extra and extra())
			end
			loop_body(node, node.body, continue, leave)
			continue()
		end
		if kind == "ipairs" then
			local loop, index = start_loop(node, { atom = { constant = 1 }, type = NUMBER })
			local got, got_type = get(iterated, found, index, NUMBER, source)
			by_none(got, got_type, function()
				jump(leave)
			end, function(item, item_type)
				body(loop, function()
					return operator("+", { index, { constant = 1 } }, NUMBER)
				end, { { atom = index, type = NUMBER }, { atom = item, type = item_type } })
			end)
		elseif kind == "pairs" then
			local key_type = optional(found.key)
			local loop, before = start_loop(node, { atom = { none = key_type }, type = key_type })
			local results = call({ library = "next" }, { iterated, before }, { key_type, optional(found.value) },
				{ found.key, found.value }, source)
			by_none(results[1], key_type, function()
				jump(leave)
			end, function(key)
				by_none(results[2], results[2].type, function()
					jump(leave)
				end, function(item)
					body(loop, function()
						return results[1]
					end, { { atom = key, type = found.key }, { atom = item, type = found.value } })
				end)
			end)
		else
			local loop = start_loop(node)
			local given = as_results(call({ atom = iterated }, {}, found.results, nil, source), source)
			local first = given[1] or { atom = { none = NIL }, type = NIL }
			by_none(first.atom, first.type, function()
				jump(leave)
			end, function(item, item_type)
				given[1] = { atom = item, type = item_type }
				body(loop, nil, given)
			end)
		end
		start(leave)
	end

	local statement_of = {
		Annotation = function(node)
			for _, fact in ipairs(now.file.facts[node]) do
				annotated(fact)
			end
		end,
		Local = function(node, list, index)
			local file = now.file
			local made = file.tables[node.names[1]]
			if made then
				start_table(made)
				return
			end
			local hints, written, things = {}, {}, {}
			for position, id in ipairs(node.names) do
				local found = file.written_after(list, index, id)
				written[position] = found and file.reader.read(found) or nil
				hints[position] = written[position] or is_ref(id) and known(id, "ref") or nil
			end
			local given = {}
			local plain = true
			for position, one in ipairs(node.values) do
				local id = node.names[position]
				if id and #file.locals[id].assigns == 0 and not written[position] then
					local thing = thing_of(one)
					if thing and thing.kind ~= "value" and not (thing.kind == "library" and CONSTANTS[thing.name]) then
						things[position] = thing
						if thing.kind == "function" then
							is_placed(thing, one)
						end
						plain = false
					end
				end
			end
			if plain then
				given = values(node.values, hints, #node.names)
			else
				for position, one in ipairs(node.values) do
					if things[position] then
						given[position] = { thing = things[position] }
					elseif position == #node.values and is_call(one) then
						for _, result in ipairs(some_results(one, math.max(#node.names - #given, 1))) do
							given[#given + 1] = result
						end
					else
						local atom, found = value(one, hints[position])
						given[position] = { atom = atom, type = found, node = one }
					end
				end
			end
			for position, id in ipairs(node.names) do
				local one = at_place(given, position)
				if one.thing then
					set_binding(id, { thing = one.thing })
				elseif not file.definitions[id] then
					bind(id, one.atom, one.type, written[position], one.node or node, one.node, one.slot)
				end
			end
		end,
		LocalFunction = function(node)
			if not now.file.definitions[node.name] then
				bind(node.name, { none = NIL }, NIL, nil, node)
				local hint = now.env[node.name].type
				local made, found = function_value(node.func, signature(node.func, nil, strip_optional(hint).kind == "Function"
					and strip_optional(hint)))
				set_local(node.name, let(made, found, node.name.name), found, node, node.func)
			end
		end,
		FunctionDecl = function(node, list, index)
			local entry = defined_entry(node.target)
			if entry or is_metamethod(node.target)
				or node.target.type == "Name" and now.file.definitions[now.file.declarations[node.target]] then
				return
			elseif node.method then
				report(node.target, "a method can only be defined for a class or a definition table, in its block")
				return
			end
			assign(node, { node.target }, { node.func }, list, index)
		end,
		Assign = function(node, list, index)
			local target = node.targets[1]
			local entry, made = defined_entry(target)
			if entry and entry.kind == "value" then
				define_entry(made, entry.key, node.values[1])
				return
			elseif entry or is_metamethod(target)
				or target.type == "Name" and now.file.definitions[now.file.declarations[target]] then
				return
			end
			if #node.targets == 1 then
				with_chain(target, function(inner)
					assign(node, { inner }, node.values, list, index)
				end)
			else
				assign(node, node.targets, node.values, list, index)
			end
		end,
		CompoundAssign = function(node)
			with_chain(node.target, function(target)
				local place, read = target_of(target), nil
				if not place then
					return
				elseif target.type ~= "Name" then
					local atom, found = place.read()
					read = function()
						return atom, found
					end
				elseif node.op == ".." then
					local atom, found = value(target)
					read = function()
						return atom, found
					end
				else
					read = operand(target)
				end
				local right, right_type = value(node.value)
				local left, left_type = read()
				local atom, found = arithmetic(node.op, left, left_type, target, right, right_type, node.value)
				place.store(atom, found, node.value)
			end)
		end,
		CallStatement = function(node)
			with_chain(node.call, function(inner)
				results_of(inner, 0)
			end)
		end,
		Do = function(node)
			block(node.body)
		end,
		While = function(node)
			local leave = open(node)
			local loop = start_loop(node)
			local go_on = open(node)
			test(node.test, { label = go_on }, { label = leave })
			start(go_on)
			local function continue()
				next_round(loop)
			end
			loop_body(node, node.body, continue, leave)
			continue()
			start(leave)
		end,
		Repeat = function(node)
			local leave = open(node)
			local loop = start_loop(node)
			-- `continue` goes to the test, which sees the locals of the body, so each has its own copy of the test.
			local function continue()
				local again = open(node)
				test(node.test, { label = leave }, { label = again })
				start(again)
				next_round(loop)
			end
			loop_body(node, node.body, continue, leave)
			continue()
			start(leave)
		end,
		If = function(node)
			local done = open(node)
			local unhandled = nil
			for _, clause in ipairs(node.clauses) do
				local no = open(clause)
				local yes = open(clause)
				local outer = now.tag_test
				now.tag_test = false
				test(clause.test, { label = yes }, { label = no })
				local has_tag_test = now.tag_test
				now.tag_test = outer
				start(yes)
				block(clause.body)
				unhandled = unhandled or has_tag_test and not now.here.ended and has_tag_test
				jump(done)
				start(no)
			end
			if node.orelse then
				block(node.orelse)
			elseif unhandled and not is_dead_within(now.here, done.dead) then
				local left = now.env[unhandled] and now.env[unhandled].type
				local name = "'" .. (unhandled.name or "self") .. "'"
				local cases = {}
				for index, case in ipairs(left and left.kind == "OneOf" and left.cases or { left }) do
					cases[index] = with_article(case)
				end
				report({ from = node.from, to = node.from + 1 }, "not every case is handled: " .. name .. " can also be "
					.. wording.list(cases, "or", 4) .. " here", { text = "add an 'elseif' for that, or an 'else'" })
			end
			jump(done)
			start(done)
		end,
		NumericFor = function(node)
			local function number(expression)
				local atom, found = value(expression)
				return convert(atom, found, NUMBER, expression, nil, "operand", "for")
			end
			local first, limit = number(node.start), number(node.limit)
			local step = node.step and number(node.step) or { constant = 1 }
			local leave = open(node)
			local loop, round = start_loop(node, { atom = first, type = NUMBER })
			local goes_on = operator("for_goes_on", { round, limit, step }, BOOLEAN)
			local env = now.env
			now.is_shared = true
			local yes, no = split({ kind = "If", test = goes_on }, "yes", "no")
			go(no, env)
			jump(leave)
			go(yes, env)
			bind(node.var, round, NUMBER, nil, node.var)
			local function continue()
				next_round(loop, operator("+", { round, step }, NUMBER))
			end
			loop_body(node, node.body, continue, leave)
			continue()
			start(leave)
		end,
		GenericFor = function(node)
			if #node.values ~= 1 then
				report(node, "'for' over several values is refused: write pairs(m), or one function")
				return
			end
			generic_for(node, strip(node.values[1]))
		end,
		Return = function(node)
			if now.frame.simple then
				local thing = #node.values > 0 and thing_of(node.values[1])
				if thing and thing.kind ~= "value" then
					now.frame.export = { thing = thing }
					return
				end
				local first = values(node.values, {}, nil)[1]
				now.frame.export = first and { atom = first.atom, type = first.type }
				return
			end
			local hints = now.frame.results or known_results(now.frame.func)
			now.frame.finish(values(node.values, hints, nil), node)
		end,
		Break = function()
			jump(now.loops[#now.loops].leave)
		end,
		Continue = function()
			now.loops[#now.loops].continue()
			finish_path()
		end,
		Goto = function(node)
			report(node, "'goto' is refused: write 'continue', 'break', or a function with 'return'")
		end,
		Label = function(node)
			report(node, "'goto' is refused, and so are labels")
		end,
	}

	function statements(list)
		local places = now.file.placed[list] or {}
		for _, groups in pairs(places) do
			for _, group in ipairs(groups) do
				for _, definition in ipairs(group) do
					definition.var = nil
				end
			end
		end
		local frame = now.frame
		frame.finish = frame.finish or finish_function
		for index, node in ipairs(list) do
			statement_of[node.type](node, list, index)
			for _, group in ipairs(places[index] or {}) do
				place(group)
			end
		end
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Files

	-- What the file gives that a call of `require` names: { thing } or { atom, type }.
	function run_file(node)
		local file = now.file.requires[node]
		local failed = { atom = { none = NIL }, type = UNKNOWN }
		if not file then
			local argument = node.args[1]
			if argument and argument.type == "String" and argument.value == "bit" then
				return { thing = { kind = "library", name = "bit" } }
			end
			report(node, "nothing says which file " .. code(node) .. " is")
			return failed
		end
		if not learning then
			calls[#calls + 1] = { node = node, path = file.path, is_first = now.here.level == 0 }
		end
		if refused[node] then
			report(node, refused[node])
			return failed
		elseif not file.export then
			-- It comes later in a circle, so whoever puts the program together refuses this.
			return failed
		end
		emit({ kind = "File", file = file.path })
		if file.ended and now.here.level == 0 and not learning then
			finish_path()
		end
		return file.export
	end

	-- Goes through a file that others require, or one of several.
	local function run_part(file)
		if role == "part" or locals.returns_at_end(file.chunk) then
			now.frame.simple = true
			statements(file.chunk.body)
			file.export = now.frame.export or { atom = TRUE, type = BOOLEAN }
			if role == "required" and file.export.type and file.export.type.kind == "Optional" then
				report(file.chunk, "what a file returns can't be missing")
			end
			return
		end
		local label = open(file.chunk)
		function now.frame.finish(list, at)
			local first = list[1]
			if not first or first.type.kind == "Optional" then
				report(at, "a file that returns something has to do so on each path")
			end
			jump(label, first and { atom = first.atom, type = first.type } or { atom = TRUE, type = BOOLEAN })
		end
		statements(file.chunk.body)
		now.frame.finish({}, file.chunk)
		local atom, found = start(label)
		file.export = { atom = atom, type = found }
	end

	local function run(file)
		if role ~= "main" then
			run_part(file)
			return
		end
		statements(file.chunk.body)
		if not now.here.ended then
			now.frame.finish({}, file.chunk)
		end
	end

	wrappers = translate_wrappers({ special = special, now = function()
		return now
	end, is_learning = function()
		return learning
	end, report = report, report_missing = report_missing, code = code, value = value, arguments = arguments,
		convert = convert, call = call, let = let, emit = emit, new_var = new_var, settle = settle,
		function_value = function_value, signature = signature, as_results = as_results, unknown_results = unknown_results,
		has_unknown = has_unknown, binding_of = binding_of, read_binding = read_binding, UNKNOWN = UNKNOWN, ANY = ANY })

	local function add_error(node, message, more)
		errors[#errors + 1] = new_error(node, message, more)
	end
	local file = prepare(path, parsed, requires, add_error)
	parents = file.parents
	file.found = find_types(file, { converts = fits, unknown = UNKNOWN, report = function(node, message, more)
		add_error(node, message, more)
	end })
	file.learned = learned.new(file.found.follow)

	-- Forgets what an earlier time found, and starts at the top of the file. term: what gets the first term as its body
	local function start_again(term)
		file.export, file.types, file.groups = nil, {}, {}
		file.each_definition(function(definition)
			definition.var, definition.in_group = nil, nil
		end)
		for _, made in ipairs(file.tables_in_order) do
			for _, entry in pairs(made.entries) do
				entry.binding = nil
			end
		end
		now = { file = file, here = { term = term, field = "body", level = 0 }, env = {}, loops = {},
			frame = { func = file.chunk } }
	end

	-- What the definitions of the file, its classes and its captured locals are, as far as that isn't written.
	local function learn_all()
		local what_is_around = {}
		learning, raised = true, {}
		for _, made in ipairs(file.tables_in_order) do
			for _, parent in ipairs(parents[made.type] or {}) do
				made.has_own_parents = made.has_own_parents or parent.made and parent.made.file == file
			end
			parts.watch(made, parents[made.type] or {})
		end
		for count = 1, PASSES do
			changed, pass = false, count
			now = { file = file, here = { term = {}, field = "body", level = 0 } }
			state().write(raised, false)
			for _, made in ipairs(file.tables_in_order) do
				refresh(made)
			end
			if what_is_around.is_current then
				now.frame = { func = file.chunk }
				place_again(file)
			else
				start_again({})
				now.place = 0.5
				state().go_through(what_is_around, function()
					run(file)
				end)
			end
			if raised.value then
				-- What was learned may contain types of functions that are different now. Every slot is raised once at most.
				state().forget()
				for _, made in ipairs(file.tables_in_order) do
					made.stale = nil
				end
			elseif not changed then
				last_grown = nil
				break
			end
		end
		for _, made in ipairs(file.tables_in_order) do
			parts.stop(made)
		end
		learning, changed = nil, false
		state().finish()
	end

	learn_all()
	file.objects = same_object(file, extends)
	if last_grown then
		add_error(last_grown, "there is no number of results or no type that fits here: it would have to contain itself")
	end
	pass = pass + 1
	local term = {}
	start_again(term)
	run(file)
	assert(last_grown or not changed and not raised.value, "the last pass learned something")
	if role ~= "main" then
		file.ended = now.here.ended
		finish_path({ kind = "End" })
	end
	file.each_definition(function(definition)
		definition.whole, definition.type_params = definition_type(definition)
	end)
	file.objects.finish(function(at, message, more)
		add_error(at, message, more)
		errors[#errors].file = at.file
	end)
	local result = { errors = errors, calls = calls, types = file.types,
		core = { path = path, body = term.body, results = role == "main" and known_results(file.chunk) or nil } }
	if role ~= "main" then
		seal.file(file, file.found.give)
	end
	return file, result
end

return translate

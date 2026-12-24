-- The translation of checked files into the core: section 3 of docs/types.md. What it makes is a program of core.lua,
-- which core.check then checks without any help from here.
--
-- translate(files, main, find?) -> program, errors. The program only counts if there are no errors.
--   files: { [path] = { chunk, declarations, requires } }, the results of syntax.lua and names.lua
--   main: the path of the file that is run. The files it requires are run where `require` is first called.
--   find: see unwritten.lua
--   errors: { file = path, from, to, message }[]
--
-- Files are translated again and again. What a pass finds out about a result, a class field, a captured local or a
-- local that a loop assigns (`known`) can only grow, and the pass in which nothing grows is the one that counts.
local annotations = require("annotations")
local core = require("core")
local locals = require("locals")
local unwritten = require("unwritten")

local strip, constant_key = locals.strip, locals.constant_key
local same, optional, func_type, show = core.same, core.optional, core.func, core.show
local NUMBER, STRING, BOOLEAN = core.number, core.string, core.boolean
local TRUE, FALSE = { constant = true }, { constant = false }
local PASSES = 60

-- The type of what is known to be `nil` and nothing else: any Optional will do for it.
local NOTHING = core.named("nil")
local NIL = optional(NOTHING)
-- What has no type yet, or none because of an error. It never gets into a program without an error.
local UNKNOWN = { kind = "Unknown" }

local function is_nil(found)
	return found.kind == "Optional" and found.of == NOTHING
end

local LIBRARIES = { string = true, table = true, math = true, bit = true, coroutine = true }
local CONSTANTS = { ["math.huge"] = math.huge, ["math.pi"] = math.pi, _VERSION = _VERSION }
local INSTEAD = {
	pcall = "attempt(f)", xpcall = "attempt(f)", select = "a list", unpack = "a list", rawget = "m[k]",
	rawset = "m[k] = v", rawequal = "==", getmetatable = "weak_map(), or nothing", ["table.foreach"] = "for",
	["table.foreachi"] = "for", ["table.getn"] = "#", ["table.maxn"] = "#", coroutine = "a callback",
}
for _, name in ipairs({ "create", "isyieldable", "resume", "running", "status", "wrap", "yield" }) do
	INSTEAD["coroutine." .. name] = "a callback"
end
-- The constant that a library function is, by its number of arguments, when that decides.
local FORMS = {
	["math.log"] = { [2] = "math.log/2" }, ["bit.tohex"] = { [2] = "bit.tohex/2" }, ["string.byte"] = { [3] = "string.byte/3" },
	["table.insert"] = { [3] = "table.insert/3" }, ["table.sort"] = { [2] = "table.sort/2" },
}
-- Those that tell a missing argument from `nil`, by the number of the first argument that has to be there.
local COUNTS_ARGUMENTS = { tostring = 1, type = 1, ["string.format"] = 2 }

local function copy(map)
	local result = {}
	for key, value in pairs(map) do
		result[key] = value
	end
	return result
end

-- A type with its article, for messages.
local function with_article(found)
	return (found.kind == "Optional" and "an " or "a ") .. show(found)
end

local function can_be_false(found)
	return found.kind == "Boolean" or found.kind == "Parameter" or found.kind == "Unknown"
end

local function is_call(node)
	return node.type == "Call" or node.type == "MethodCall"
end


local function translate(files, main, find)
	local ask_for = unwritten(find)
	local errors, lasting_errors = {}, {}
	-- What is being translated:
	--   file; env: { [declaration] = binding } of the locals; here: where the next term goes, { term, field, level,
	--   dead, ended }. level: 0 where the code certainly runs, once
	--   dead: the types say that this never runs, or nothing gets here. It is checked like all code, but its terms go
	--   nowhere, and nothing is learned from what leaves it. ended: the path ended before, so nothing leaves it
	--   frame: { func, results?, simple?, export? }, the function; loops: { leave, continue }[]; chain: the label of `?.`
	-- A binding is { atom, type, origin } for a `let`; { ref, type, func, fixed } for a `ref`; or { thing }, another
	-- name. origin: the same as long as only tests have changed what is known of the local.
	local now
	local parents, known, changed, last_grown

	local function report(node, message)
		errors[#errors + 1] = { file = now.file.path, from = node.from, to = node.to, message = message }
	end

	local function ask(role, node, message)
		return ask_for(role, node, now.file, message, report)
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Types

	local function strip_optional(found)
		return found.kind == "Optional" and found.of or found
	end

	local function extends(from, to)
		if from == to then
			return true
		end
		local seen, waiting = { [from] = true }, { from }
		while #waiting > 0 do
			for parent in pairs(parents[table.remove(waiting)] or {}) do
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
	-- of the same value, so the cases of both are possible.
	local function join(a, b, narrowed)
		if a == UNKNOWN or b ~= UNKNOWN and fits(a, b) then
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

	-- Adds a type to what is known of `key` of `owner`. Returns the type for all so far, or nothing if there is none.
	local function learn(owner, key, found, node)
		local own = known[owner] or {}
		known[owner] = own
		found = has_unknown(found) and UNKNOWN or found
		local all = own[key] and join(own[key], found) or not own[key] and found
		if not all then
			return nil
		elseif not own[key] or own[key] ~= all and not (own[key].kind == all.kind and same(own[key], all)) then
			own[key], changed, last_grown = all, true, { file = now.file, node = node }
		end
		return own[key]
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Terms

	local function emit(term)
		local here = now.here
		here.term[here.field] = term
		now.here = { term = term, field = "body", level = here.level, dead = here.dead }
	end

	local function finish_path(term)
		local here = now.here
		if term then
			here.term[here.field] = term
		end
		now.here = { term = {}, field = "body", level = here.level, dead = true, ended = true }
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
			ways[index] = { term = term, field = field, level = here.level + 1, dead = here.dead }
		end
		return unpack(ways)
	end

	-- Goes on somewhere with a copy of env.
	local function go(here, env)
		now.here, now.env = here, copy(env)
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

	-- The same, or an error at node. Returns an atom in any case.
	local function convert(atom, from, to, node, what)
		if fits(from, to) then
			return adapt(atom, from, to)
		end
		what = what and what .. ": " or ""
		if from.kind == "Optional" and fits(from.of, to) then
			report(node, what .. "this may be missing: expected " .. show(to) .. ", got " .. show(from))
		else
			report(node, what .. "expected " .. show(to) .. ", got " .. show(from))
		end
		return atom
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Where paths meet

	-- Declares a place that paths can jump to, before they split. Code that comes next is before that place.
	function open(node)
		local here = now.here
		local term = { kind = "Join", label = {}, params = {} }
		here.term[here.field] = term
		now.here = { term = term, field = "rest", level = here.level + 1, dead = here.dead }
		return { term = term, env = copy(now.env), edges = {}, dead_edges = {}, level = here.level, node = node }
	end

	-- value?: { atom, type }, handed to what follows the label. All jumps to it have one, or none has.
	function jump(label, value)
		local here = now.here
		if not here.ended then
			local edges = here.dead and label.dead_edges or label.edges
			edges[#edges + 1] = { here = here, env = now.env, value = value }
		end
		finish_path()
	end

	-- The type for all of these, or an error at node.
	local function join_all(types, narrowed, node, name)
		local all = UNKNOWN
		for _, found in ipairs(types) do
			local both = join(all, found, narrowed)
			if not both then
				return ask("joined", node, name .. " would be " .. with_article(all) .. " or " .. with_article(found) .. " here")
					or UNKNOWN
			end
			all = both
		end
		return all
	end

	-- Goes on after a label. Returns the atom and type of the value that arrived. hint: the type wanted for it
	function start(label, hint)
		local edges, term, dead = label.edges, label.term, nil
		if #edges == 0 then
			-- Nothing jumps here, but the core wants a term.
			term.body = { kind = "Fail", message = { constant = "never" } }
			edges, term, dead = label.dead_edges, { params = {} }, true
			if #edges == 0 then
				now.here = { term = {}, field = "body", level = label.level, dead = true, ended = true }
				now.env = copy(label.env)
				return { none = NIL }, UNKNOWN
			end
		end
		local args, env = {}, copy(label.env)
		for index in ipairs(edges) do
			args[index] = {}
		end
		local function add(name, found, values)
			local param = new_var(name, found)
			term.params[#term.params + 1] = param
			for index, edge in ipairs(edges) do
				now.here, now.env = edge.here, edge.env
				local value = values[index]
				args[index][#term.params] = fits(value.type, found) and adapt(value.atom, value.type, found) or value.atom
				edge.here = now.here
			end
			return param
		end
		for declaration, before in pairs(label.env) do
			local differs, narrowed, bindings, types = false, true, {}, {}
			for index, edge in ipairs(edges) do
				local binding = edge.env[declaration]
				bindings[index], types[index] = binding, binding.type
				differs = differs or binding.atom ~= before.atom
				narrowed = narrowed and binding.origin == edges[1].env[declaration].origin
			end
			if differs and before.atom then
				local name = now.file.locals[declaration] and now.file.locals[declaration].name or "self"
				local found = join_all(types, narrowed, label.node or now.file.chunk, "'" .. name .. "'")
				env[declaration] = { atom = add(name, found, bindings), type = found,
					origin = narrowed and bindings[1].origin or {} }
			end
		end
		local result, result_type
		if edges[1].value then
			local values, types, all_fit = {}, {}, hint ~= nil and not hint.partial
			for index, edge in ipairs(edges) do
				values[index], types[index] = edge.value, edge.value.type
				all_fit = all_fit and fits(edge.value.type, hint)
			end
			result_type = all_fit and hint or join_all(types, false, label.node or now.file.chunk, "this")
			result = add("value", result_type, values)
		end
		for index, edge in ipairs(edges) do
			edge.here.term[edge.here.field] = { kind = "Jump", label = term.label, args = args[index] }
		end
		now.here = { term = term, field = "body", level = label.level, dead = dead }
		now.env = env
		return result, result_type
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
		local inner = copy(env)
		for index, declaration in ipairs(loop.declarations) do
			local before = env[declaration]
			local found = learn(node, declaration, before.type, node) or before.type
			loop.types[index] = found
			args[index] = adapt(before.atom, before.type, found)
			params[index] = new_var("loop", found)
			inner[declaration] = { atom = params[index], type = found, origin = {} }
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
		if now.here.ended or now.here.dead and not loop.dead then
			return
		end
		local args = {}
		for index, declaration in ipairs(loop.declarations) do
			local binding = now.env[declaration]
			if not learn(loop.node, declaration, binding.type, loop.node) then
				join_all({ loop.types[index], binding.type }, false, loop.node,
					"'" .. now.file.locals[declaration].name .. "'")
			end
			args[index] = fits(binding.type, loop.types[index])
				and adapt(binding.atom, binding.type, loop.types[index]) or binding.atom
		end
		args[#args + 1] = extra
		finish_path({ kind = "Jump", label = loop.term.label, args = args })
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Names

	local value, values, results_of, run_file, thing_as_value

	local function is_ref(declaration)
		local found = now.file.locals[declaration]
		return found and found.captured and #found.assigns > 0
	end

	-- Gives a new local its value. written?: its type
	local function bind(declaration, atom, found, written, node)
		if written then
			atom, found = convert(atom, found, written, node), written
		end
		if is_ref(declaration) then
			local kept = written or learn(declaration, "ref", found, node) or found
			atom = adapt(atom, found, kept)
			local name = now.file.locals[declaration].name
			now.env[declaration] = { ref = let({ kind = "Ref", value = atom }, core.ref(kept), name), type = kept,
				func = now.frame.func, fixed = written ~= nil }
		else
			now.env[declaration] = { atom = atom, type = found, origin = {} }
		end
	end

	local function read_binding(binding)
		if binding.ref then
			return let({ kind = "Get", ref = binding.ref }, binding.type), binding.type
		end
		return binding.atom, binding.type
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
				return entry.binding and entry.binding.thing or entry
			elseif object and object.kind == "library" and LIBRARIES[object.name] and key then
				return { kind = "library", name = object.name .. "." .. key }
			end
		elseif node.type == "Call" and now.file.declarations[node.callee] == "require" then
			return run_file(node).thing
		end
		return nil
	end

	local function binding_of(node)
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
			now.env[declaration] = { atom = atom, type = found, origin = now.env[declaration].origin }
		end
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Functions

	-- What is written about a function: { params, results?, type_params? }. definition?: when it is one. hint?: the type
	-- wanted; its results may be missing
	local function signature(node, definition, hint)
		local file = definition and definition.file or now.file
		if definition and definition.signature then
			return definition.signature
		end
		local answer = ask("function", node)
		local result = { params = {}, type_params = answer and answer.type_params }
		local self = definition and definition.method and 1 or 0
		if self == 1 then
			result.params[1] = definition.table.type
		end
		local written = definition and file.written_functions[definition]
		written = written and file.reader.read(written)
		if written and (written.kind ~= "Function" or #written.params ~= #node.params + self) then
			report(node, "this function isn't " .. with_article(written))
			written = nil
		end
		result.results = written and written.results or hint and hint.results
		local types = file.written_params(node.body)
		for index, param in ipairs(node.params) do
			local place = index + self
			local found = answer and answer.params[index] or written and written.params[place]
			if not found and types[param] then
				found = file.reader.read(types[param]) or UNKNOWN
			end
			found = found or hint and hint.params and hint.params[place]
			result.params[place] = found or ask("parameter", param, "the type of '" .. param.name .. "' isn't written")
				or UNKNOWN
		end
		if definition then
			definition.signature = result
		end
		return result
	end

	local function known_results(node)
		local own, results = known[node] or {}, {}
		for index = 1, own.count or 0 do
			results[index] = own[index] or UNKNOWN
		end
		return results
	end

	local function definition_type(definition)
		local found = signature(definition.func, definition)
		return func_type(found.params, found.results or known_results(definition.func)), found.type_params
	end

	-- The type of a definition table as a value, or of the instances of a class, as far as it is known.
	local function refresh(made)
		local named = made.type
		named.keys, named.parts = {}, {}
		if not made.class then
			for _, key in ipairs(made.order) do
				local entry, found, generic = made.entries[key], nil, nil
				if entry.kind == "function" then
					found, generic = definition_type(entry)
				else
					found = known[made] and known[made][key]
				end
				if found and not generic then
					core.set_part(named, key, { how = "entry", type = found })
				end
			end
			return
		end
		local inherited, order = {}, copy(made.fields)
		local seen = {}
		for _, key in ipairs(order) do
			seen[key] = true
		end
		local function inherit(from)
			for parent in pairs(parents[from] or {}) do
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
		end
		inherit(named)
		for _, key in ipairs(order) do
			local always = #made.literals > 0
			for _, literal in ipairs(made.literals) do
				local has = false
				for _, item in ipairs(literal.items) do
					has = has or item.key ~= nil and constant_key(item.key) == key
				end
				always = always and has
			end
			local found = inherited[key] or known[made] and known[made][key] or UNKNOWN
			if found.how then
				core.set_part(named, key, found)
			else
				if not always and found ~= UNKNOWN and found.kind ~= "Optional" and not inherited[key] then
					found = optional(found)
				end
				core.set_part(named, key, { how = "field", type = found, inherited = inherited[key] ~= nil })
			end
		end
		for _, key in ipairs(made.order) do
			local entry = made.entries[key]
			if entry.kind == "function" and entry.method and not named.parts[key] then
				local whole = definition_type(entry)
				core.set_part(named, key, { how = "method",
					type = func_type({ unpack(whole.params, 2) }, whole.results) })
			end
		end
	end

	local statements

	-- Translates a function. Returns its value and type.
	local function function_value(node, found, method)
		local params = {}
		local made = { kind = "Function", params = params }
		local outer = copy(now)
		now.here = { term = made, field = "body", level = 1 }
		now.env = copy(outer.env)
		now.frame = { func = node, results = found.results }
		now.loops, now.chain = {}, nil
		if node.vararg then
			report(node, "a function can't take '...': take a list")
		end
		local ids, is_written = method and { method } or {}, now.file.written_params(node.body)
		for _, param in ipairs(node.params) do
			ids[#ids + 1] = param
		end
		for index, id in ipairs(ids) do
			params[index] = new_var(id.name or "self", found.params[index])
			bind(id, params[index], found.params[index], is_written[id] and found.params[index], id)
		end
		statements(node.body)
		if not now.here.ended then
			now.frame.finish({}, node)
		end
		made.results = found.results or known_results(node)
		now.here, now.env, now.frame, now.loops, now.chain = outer.here, outer.env, outer.frame, outer.loops, outer.chain
		now.tag_test = outer.tag_test
		return made, func_type({ unpack(found.params, 1, #ids) }, made.results)
	end

	-- What `return` does. list: { atom, type, node }[]
	local function finish_function(list, node)
		local frame = now.frame
		local wanted, atoms = frame.results, {}
		if now.here.ended or now.here.dead and not wanted then
			finish_path()
			return
		end
		if not wanted then
			local own = known[frame.func] or { count = 0 }
			known[frame.func] = own
			if #list > own.count then
				own.count, changed, last_grown = #list, true, { file = now.file, node = node }
			end
			wanted = {}
			for index = 1, own.count do
				local found = list[index] and list[index].type or NIL
				wanted[index] = learn(frame.func, index, found, node)
					or join_all({ own[index], found }, false, node, "result " .. index)
			end
		elseif #list > #wanted then
			report(node, "expected " .. #wanted .. " results, got " .. #list)
		end
		for index, result in ipairs(wanted) do
			local given = list[index] or { atom = { none = NIL }, type = NIL, node = node }
			atoms[index] = convert(given.atom, given.type, result, given.node or node, "result " .. index)
		end
		finish_path({ kind = "Return", values = atoms })
	end

	-- Makes the definitions of a group.
	local function place(group)
		local list = {}
		for index, definition in ipairs(group) do
			local found, type_params = definition_type(definition)
			definition.var = new_var(definition.name, found)
			definition.var.type_params = type_params
			definition.in_group = true
			list[index] = { var = definition.var }
		end
		local term = { kind = "Functions", list = list }
		emit(term)
		for index, definition in ipairs(group) do
			list[index].value, definition.var.type = function_value(definition.func, signature(definition.func, definition),
				definition.method and definition.node)
		end
		for _, definition in ipairs(group) do
			definition.in_group = nil
			if definition.table then
				refresh(definition.table)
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
			bound[param] = bound[param] or only and only[param] and only[param][1] or BOOLEAN
			args[index] = bound[param]
		end
		return args
	end

	-- Evaluates arguments. given: those before them, { atom, type, node }[]. param_at(index) -> the type wanted
	-- result?: the type of the first result. The type that is wanted for it says what a type parameter is if the
	-- arguments don't. Returns given, with the arguments, and what the type parameters stand for
	local function arguments(nodes, given, param_at, type_params, result)
		local open_params, bound, expected = as_set(type_params), {}, {}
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
				for _, result in ipairs(results_of(node, nil)) do
					given[#given + 1] = result
				end
			else
				local atom, found = value(node, hint_for(param_at(place), open_params, by_result))
				given[place] = { atom = atom, type = found, node = node }
			end
			for filled = place, #given do
				learn_from(filled)
			end
		end
		for _, param in ipairs(type_params or {}) do
			bound[param] = by_result[param]
		end
		return given, bound
	end

	-- Fits arguments to parameters. Returns the atoms.
	local function fit(given, params, node)
		local atoms = {}
		if #given > #params then
			report(node, "expected " .. #params .. " arguments, got " .. #given)
		end
		for index, param in ipairs(params) do
			local one = given[index] or { atom = { none = NIL }, type = NIL, node = node }
			atoms[index] = convert(one.atom, one.type, param, one.node or node, "argument " .. index)
		end
		return atoms
	end

	local function as_results(vars, node)
		local results = {}
		for index, var in ipairs(vars) do
			results[index] = { atom = var, type = var.type, node = node }
		end
		return results
	end

	local function is_placed(definition, node)
		if definition.var then
			return true
		end
		report(node, "'" .. definition.name .. "' is defined below, or uses something that is")
		return false
	end

	local function call_definition(definition, nodes, given, node)
		if not is_placed(definition, node) then
			arguments(nodes, given, function() end)
			return { { atom = { none = NIL }, type = UNKNOWN, node = node } }
		end
		local found, type_params = definition_type(definition)
		local bound
		given, bound = arguments(nodes, given, function(index)
			return found.params[index]
		end, type_params, found.results[1])
		if definition.in_group then
			bound = {}
			for _, param in ipairs(type_params or {}) do
				bound[param] = param
			end
		end
		local type_args = type_args_of(type_params, bound)
		found = core.substitute(found, bound)
		return as_results(call({ atom = definition.var }, fit(given, found.params, node), found.results, type_args, node),
			node)
	end

	local function call_value(atom, found, nodes, given, node)
		if found.kind ~= "Function" then
			if found.kind == "Optional" then
				report(node, "what is called may be missing: it is an " .. show(found))
			elseif found ~= UNKNOWN then
				report(node, with_article(found) .. " can't be called")
			end
			arguments(nodes, given, function() end)
			return { { atom = { none = NIL }, type = UNKNOWN, node = node } }
		end
		given = arguments(nodes, given, function(index)
			return found.params[index]
		end)
		return as_results(call({ atom = atom }, fit(given, found.params, node), found.results, nil, node), node)
	end

	-----------------------------------------------------------------------------------------------------------------
	-- The library

	local function unknown_results(node)
		return { { atom = { none = NIL }, type = UNKNOWN, node = node } }
	end

	-- Whether an argument comes from a call that may give fewer values than its type says.
	local function may_be_absent(nodes, given, index)
		local last = nodes[#nodes]
		return not given[index] or last and is_call(last) and given[index].node == last and given[index].type.kind == "Optional"
	end

	local special = {}

	-- given: what comes before nodes, for a method. count: how many results are wanted, if that is known
	local function call_library(name, nodes, given, node, count)
		if special[name] then
			return special[name](nodes, given, node)
		elseif INSTEAD[name] then
			report(node, "'" .. name .. "' is refused: use " .. INSTEAD[name])
			return {}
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
			return {}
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
		end, constant.type_params, constant.results[1])

		written = form(#given)
		if by_function then
			local kind = given[3] and given[3].type.kind
			written = name .. "/" .. (kind == "Map" and "Map" or kind == "Function" and "Function" or "String")
		end
		constant = core.library[written]
		if (written == "math.log/2" or written == "bit.tohex/2") and given[2].type.kind == "Optional" then
			report(node, "'" .. name .. "' refuses a second argument that is nil, and this one may be missing")
		elseif COUNTS_ARGUMENTS[name] then
			for index = COUNTS_ARGUMENTS[name], math.max(#given, name == "string.format" and 0 or 1) do
				if may_be_absent(nodes, given, index) then
					report(node, "'" .. name .. "' refuses an argument that isn't there, and this call may give none:"
						.. " put it in parentheses")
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
		if constant.only and type_args and not (type_args[1] == NUMBER or type_args[1] == STRING) then
			report(node, "'" .. name .. "' takes a list of numbers or of strings here, not of " .. show(type_args[1]))
		end
		local atoms = fit(given, params, node)
		if constant.callback and params[constant.callback].kind == "Function" then
			local made = params[constant.callback]
			local fine = made.params[1] and same(made.params[1], STRING) and #made.results == 1
				and fits(made.results[1], optional(STRING))
			for index = 2, #made.params do
				fine = fine and same(made.params[index], optional(STRING))
			end
			if not fine then
				report(node, "a replacement is a function that takes a String, then any number of Optional(String), and "
					.. "gives a String or an Optional(String), not " .. with_article(made))
			end
		end

		local results = {}
		for index, result in ipairs(constant.results) do
			results[index] = core.substitute(result, bound)
		end
		if constant.unlimited then
			if not count then
				report(node, "'" .. name .. "' gives as many results as there are captures, and nothing here says how many "
					.. "are wanted: write it in parentheses for one")
				return unknown_results(node)
			end
			for index = #results + 1, count do
				results[index] = constant.unlimited
			end
			for index = #results, count + 1, -1 do
				results[index] = nil
			end
		end
		return as_results(call({ library = written }, atoms, results, type_args, node), node)
	end

	function special.error(nodes, given, node)
		given = arguments(nodes, given, function() end)
		local atoms = fit(given, { STRING, optional(NUMBER) }, node)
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
		local wanted = now.hint and strip_optional(now.hint)
		if not wanted or wanted.kind ~= "Map" then
			report(node, "the type of this weak map isn't written")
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
			report(nodes[2], "this is no class: a class is 'local C = {}', directly followed by 'C.__index = C'")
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
				report(item, "a field of an instance needs a constant name")
			elseif fields[key] then
				report(item, "'" .. key .. "' comes twice")
			elseif part and part.how == "tag" then
				fields[key] = false
				if item.value.type ~= "String" or item.value.value ~= part.value then
					report(item, "'" .. key .. "' has to be " .. ("%q"):format(part.value))
				end
			else
				local wanted = part and part.how == "field" and part.type or UNKNOWN
				local atom, found = value(item.value, wanted ~= UNKNOWN and wanted or nil)
				if part and not part.inherited then
					learn(class, key, found, item)
				end
				fields[key] = convert(atom, found, wanted, item.value, "'" .. key .. "'")
			end
		end
		for _, key in ipairs(named.keys) do
			local part = named.parts[key]
			if part.how == "field" and fields[key] == nil then
				if part.type.kind == "Optional" then
					fields[key] = { none = part.type }
				elseif part.type ~= UNKNOWN then
					report(node, "this " .. named.name .. " has no '" .. key .. "'")
				end
			elseif part.how == "tag" then
				if fields[key] == nil then
					report(node, "this " .. named.name .. " has no '" .. key .. "'")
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
			report(node, "the class '" .. made.name .. "' isn't a value, and not an instance")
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
			elseif not entry.binding then
				report(node, "'" .. key .. "' is defined below")
			elseif part then
				entries[key] = entry.binding.atom
			end
		end
		return let({ kind = "Entries", type = made.type, id = made.id_var, entries = entries }, made.type, made.name),
			made.type
	end

	function thing_as_value(thing, node, hint)
		if thing.kind == "table" then
			return table_as_value(thing, node)
		elseif thing.kind == "value" then
			if not thing.binding then
				report(node, "'" .. thing.name .. "' is defined below")
				return { none = NIL }, UNKNOWN
			end
			return thing.binding.atom, thing.binding.type
		elseif thing.kind == "function" then
			if not is_placed(thing, node) then
				return { none = NIL }, UNKNOWN
			end
			local found, type_params = definition_type(thing)
			if not type_params then
				return thing.var, found
			end
			local bound = {}
			if thing.in_group then
				for _, param in ipairs(type_params) do
					bound[param] = param
				end
			elseif hint then
				match(found, strip_optional(hint), bound, as_set(type_params))
			end
			local type_args = type_args_of(type_params, bound)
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
			report(node, "'" .. name .. "' isn't a value" .. (INSTEAD[name] and ": use " .. INSTEAD[name] or ""))
			return { none = NIL }, UNKNOWN
		end
		local found, bound = func_type(constant.params, constant.results), {}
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

	local function arrive(way, atom, found)
		jump(way.label, way.value == "keep" and { atom = atom, type = found } or way.value ~= "keep" and way.value or nil)
	end

	-- The same way, handing on a constant instead of the value of what is tested.
	local function flipped(way, constant)
		return { label = way.label, value = way.value == "keep" and { atom = constant and TRUE or FALSE, type = BOOLEAN }
			or way.value }
	end

	-- Goes to where the code never runs, for a branch that the types rule out. env: what is known there
	local function go_nowhere(level, env)
		go({ term = {}, field = "body", level = level, dead = true }, env)
	end

	-- The branches for a value, by whether it is `nil`. Calls none() and some(atom, type) where each goes on.
	local function by_none(atom, found, none, some)
		local env, here = now.env, now.here
		if found.kind ~= "Optional" then
			go_nowhere(here.level + 1, env)
			none()
			go(here, env)
			some(atom, found)
			return
		elseif is_nil(found) then
			none()
			go_nowhere(here.level + 1, env)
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

	local function test_truth(node, yes, no, hint)
		local atom, found = value(node, hint)
		local declaration = tested_local(node)
		by_none(atom, found, function()
			arrive(no, { none = NIL }, NIL)
		end, function(present, inner)
			local env, yes_here, no_here = now.env, now.here, nil
			if can_be_false(inner) then
				local holds = operator("truthy", { present }, BOOLEAN, { inner })
				yes_here, no_here = split({ kind = "If", test = holds }, "yes", "no")
				go(no_here, env)
			else
				go_nowhere(yes_here.level + 1, env)
			end
			arrive(no, present, inner)
			go(yes_here, env)
			narrow(declaration, present, inner)
			arrive(yes, present, inner)
		end)
	end

	local function test_nil(node, missing, there)
		local atom, found = value(node)
		local declaration = tested_local(node)
		by_none(atom, found, function()
			arrive(missing)
		end, function(present, inner)
			narrow(declaration, present, inner)
			arrive(there)
		end)
	end

	-- Whether this is `x.type == "key"` for a local x that is a OneOf with that tag.
	local function tag_test(node)
		local left = strip(node.left)
		if left.type ~= "Index" or left.safe or node.right.type ~= "String" then
			return nil
		end
		local declaration, binding = tested_local(left.object)
		local key = constant_key(left.key)
		if declaration and key and binding.type.kind == "OneOf" and core.is_tag(binding.type, key) then
			return declaration, binding, key
		end
		return nil
	end

	local function by_case(atom, one_of, each)
		local env, here = now.env, now.here
		local term = { kind = "Switch", value = atom, cases = {} }
		here.term[here.field] = term
		for index, case in ipairs(one_of.cases) do
			local arm = { type = case, var = new_var(case.name, case) }
			term.cases[index] = arm
			go({ term = arm, field = "body", level = here.level + 1, dead = here.dead }, env)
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
				now.tag_test = true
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

	-- Why a value has no fields, or not this one.
	local function no_field(node, found, key)
		if found == UNKNOWN then
			return
		elseif found == NOTHING then
			ask("value", node, "nothing is known about this value but that it is nil")
		elseif found.kind == "Optional" then
			report(node, "this may be missing: it is an " .. show(found))
		elseif found.kind == "Named" or found.kind == "OneOf" then
			local made = now.classes[found]
			local entry = made and made.class and made.entries[key]
			if entry then
				report(node, "'" .. key .. "' is a function of the class " .. found.name .. ": " .. (entry.method
					and "a method can only be called" or "write " .. found.name .. "." .. key))
			else
				report(node, show(found) .. " has no '" .. tostring(key) .. "'")
			end
		else
			report(node, with_article(found) .. " has no fields")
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
			return let({ kind = "Read", record = atom, key = key }, wanted, tostring(key)), wanted
		end
		local label = open(node)
		by_case(atom, found, function(record)
			jump(label, { atom = let({ kind = "Read", record = record, key = key }, wanted), type = wanted })
		end)
		return start(label, wanted)
	end

	local function get(map, found, key, key_type, node)
		key = convert(key, key_type, found.key, node, "key")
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
			report(node, "'" .. owner.name .. "' has no entry " .. (constant_key(node.key) and "'" .. constant_key(node.key)
				.. "'" or "with a computed key"))
			return { none = NIL }, UNKNOWN
		end
		local key = constant_key(node.key)
		if key ~= nil then
			local atom, found = value(node.object)
			atom, found = present(node.object, node.safe, atom, found)
			if found.kind == "Map" then
				return get(atom, found, { constant = key }, type(key) == "number" and NUMBER or STRING, node.key)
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
			if found.kind == "Named" or found.kind == "OneOf" then
				report(node, "a field of " .. with_article(found) .. " has to have a constant name")
			else
				no_field(node, found, "computed")
			end
			return { none = NIL }, UNKNOWN
		end
		return get(atom, found, key_atom, key_type, node.key)
	end

	-- Records and Maps from literals -------------------------------------------------------------------------------

	local function record_literal(node, named)
		local fields, position = {}, 0
		if now.classes[named] then
			report(node, "a " .. named.name .. (now.classes[named].class and " is only made by 'setmetatable'"
				or " is a definition table"))
			return { none = NIL }, UNKNOWN
		end
		for _, key in ipairs(named.keys) do
			if named.parts[key].how == "method" then
				report(node, named.name .. " has methods, so only a class or a definition table can be one")
				return { none = NIL }, UNKNOWN
			end
		end
		local function add(key, item, evaluate)
			local part = named.parts[key]
			if key == nil then
				report(item, "a field of a " .. named.name .. " has to have a constant name")
				evaluate()
			elseif fields[key] ~= nil then
				report(item, "'" .. key .. "' comes twice")
			elseif not part then
				report(item, named.name .. " has no '" .. key .. "'")
				evaluate()
				fields[key] = false
			elseif part.how == "tag" then
				fields[key] = false
				if item.value.type ~= "String" or item.value.value ~= part.value then
					report(item, "'" .. key .. "' has to be " .. ("%q"):format(part.value))
				end
			else
				local atom, found = evaluate(part.type)
				fields[key] = convert(atom, found, part.type, item.value, "'" .. key .. "'")
			end
		end
		for index, item in ipairs(node.items) do
			if not item.key and index == #node.items and is_call(item.value) then
				for _, result in ipairs(results_of(item.value, nil)) do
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
					report(node, "this " .. named.name .. " has no '" .. key .. "'")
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
		local own = known[node] or {}
		local wanted = found or core.map(own.key or UNKNOWN, own.value or UNKNOWN)
		local type_args = { wanted.key, wanted.value }
		local map = operator("map.new", {}, wanted, type_args)
		local position, computed, seen = 0, false, {}
		local function set(key, key_type, atom, value_type, item)
			if not found then
				if not (learn(node, "key", key_type, item) and learn(node, "value", value_type, item)) then
					ask("table", node, "the keys or the values of this table don't have one type")
				end
			end
			key = convert(key, key_type, wanted.key, item.key or item, "key")
			atom = convert(atom, value_type, wanted.value, item.value, "value of a Map")
			call({ library = "map.set" }, { map, key, atom }, {}, type_args, item)
		end
		for index, item in ipairs(node.items) do
			local key = item.key and literal_key(item.key)
			if not item.key then
				key = position + 1
			end
			-- LuaJIT stores what it can compute when it compiles first, and then the others.
			if computed and (key ~= nil or is_constant(item.key)) or key == nil and index > 1 and is_constant(item.key) then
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
				for _, result in ipairs(results_of(item.value, nil)) do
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
		hint = hint and strip_optional(hint)
		local has_computed = false
		for _, item in ipairs(node.items) do
			has_computed = has_computed or item.key ~= nil and constant_key(item.key) == nil
		end
		if not hint or hint == UNKNOWN or hint == NOTHING or hint.partial then
			hint = not has_computed
				and ask("table", node, "nothing written says which record this is; if it is a list or a map, write is(x, List(T))")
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
			report(node, "this is none of the cases of " .. show(hint))
			return { none = NIL }, UNKNOWN
		elseif hint and hint.kind == "Named" then
			return record_literal(node, hint)
		elseif hint and hint.kind ~= "Map" then
			report(node, "expected " .. show(hint) .. ", got a table")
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
		elseif not fits(found, STRING) then
			report(node, "expected String or Number, got " .. show(found))
		end
		return atom
	end

	local function arithmetic(op, left, left_type, left_node, right, right_type, right_node)
		if op == ".." then
			left = to_text(left, left_type, left_node)
			right = to_text(right, right_type, right_node)
			return operator("s..", { left, right }, STRING), STRING
		end
		left = convert(left, left_type, NUMBER, left_node)
		right = convert(right, right_type, NUMBER, right_node)
		return operator(op, { left, right }, NUMBER), NUMBER
	end

	local function equality(node)
		local left = operand(node.left)
		local right, right_type = value(node.right)
		local atom, left_type = left()
		local both = join(left_type, right_type)
		if not both then
			report(node, with_article(left_type) .. " is compared with " .. with_article(right_type))
			return FALSE, BOOLEAN
		end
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
			local wanted = (left_type.kind == "String" or right_type.kind == "String") and STRING or NUMBER
			atom = convert(atom, left_type, wanted, node.left)
			right = convert(right, right_type, wanted, node.right)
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
			elseif found ~= UNKNOWN then
				report(node, "'#' takes a String or a Map(Number, T), not " .. with_article(found))
			end
			return { none = NIL }, UNKNOWN
		end
		atom = convert(atom, found, NUMBER, node.operand)
		return operator(node.op == "-" and "negate" or "complement", { atom }, NUMBER), NUMBER
	end

	-- Calls -------------------------------------------------------------------------------------------------------

	-- evaluated?: { atom, type } of the object, if it was evaluated already
	local function method_results(node, count, evaluated)
		local name = node.method.value
		local thing = not evaluated and thing_of(node.object)
		if thing and thing.kind == "library" then
			report(node, "'" .. thing.name .. "' has no methods")
			return {}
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
					report(node, "a String has no method '" .. name .. "'")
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
				return as_results(call({ method = name, of = atom }, fit(given, part.type.params, node), part.type.results,
					nil, node), node)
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
		local atom, found = value(node.callee)
		atom, found = present(node.callee, node.safe, atom, found)
		return call_value(atom, found, node.args, {}, node)
	end

	-- The values of a list of expressions, { atom, type, node }[]. hints: the type wanted for each
	-- count: how many are wanted, or nothing for all there are
	function values(nodes, hints, count)
		local list = {}
		for index, node in ipairs(nodes) do
			if index == #nodes and is_call(node) then
				local outer = now.hint
				now.hint = hints[index]
				for _, result in ipairs(results_of(node, count and math.max(count - #list, 0))) do
					list[#list + 1] = result
				end
				now.hint = outer
			else
				if index == #nodes and node.type == "Chain" and is_call(node.expr) and count and count > #nodes then
					report(node, "LuaJIT hands on all results of this call here, not only the first: put it in parentheses")
				end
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
			report(node, "'...' is refused: pass a list")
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
			return read_binding(binding)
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
			jump(done, { atom = atom, type = found })
			start(no)
			local other, other_type = value(node.no, hint or found)
			jump(done, { atom = other, type = other_type })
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
			local first = results_of(node, 1)[1]
			if first then
				atom, found = first.atom, first.type
			else
				atom, found = { none = NIL }, NIL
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

	local function set_local(declaration, atom, found, node)
		local binding = now.env[declaration]
		if not binding or binding.thing then
			report(node, "this name can't be assigned")
		elseif binding.ref then
			local wanted = binding.type
			if not binding.fixed then
				wanted = learn(declaration, "ref", found, node) or wanted
			end
			atom = convert(atom, found, fits(found, binding.type) and binding.type or wanted, node)
			emit({ kind = "Set", ref = binding.ref, value = atom })
		else
			now.env[declaration] = { atom = atom, type = found, origin = {} }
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
				store = function(atom, found)
					set_local(declaration, atom, found, node)
				end,
			}
		end
		local owner = thing_of(node.object)
		if owner and owner.kind ~= "value" then
			report(node, owner.kind == "table" and "'" .. tostring(constant_key(node.key) or "this")
				.. "' of '" .. owner.name .. "' can only be defined once, in the block of its table and by its first name"
				or "this can't be assigned")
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
				return get(atom, found, key_atom, key_type, node.key)
			end
			return read_field(atom, found, key, node)
		end
		function result.store(atom, found)
			local object_atom, owner_type, key_atom, key_type
			if frozen then
				object_atom, owner_type, key_atom, key_type = unpack(frozen)
			else
				object_atom, owner_type = object()
				key_atom, key_type = read_key()
			end
			if owner_type.kind == "Map" then
				key_atom = convert(key_atom, key_type, owner_type.key, node.key, "key")
				local type_args = { owner_type.key, owner_type.value }
				if found ~= UNKNOWN and not fits(strip_optional(found), owner_type.value) and not is_nil(found) then
					report(node, "expected " .. show(owner_type.value) .. ", got " .. show(found))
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
				if written and (written.how == "tag" or written.how == "entry") then
					report(node, "'" .. key .. "' of " .. show(owner_type) .. " can't be assigned")
				elseif owner_type.kind == "OneOf" then
					report(node, "a field of " .. with_article(owner_type) .. " can only be assigned after a test which case it is")
				elseif key == nil then
					report(node, "a field needs a constant name")
				else
					no_field(node, owner_type, key)
				end
				return
			end
			local made = now.classes[owner_type]
			if made and not written.inherited and made.file == now.file then
				learn(made, key, found, node)
			end
			atom = convert(atom, found, written.type, node, "'" .. key .. "'")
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
		local given = values(value_nodes, hints, #targets)
		for position = #targets, 1, -1 do
			local one = given[position] or { atom = { none = NIL }, type = NIL }
			if places[position] then
				places[position].store(one.atom, one.type)
			end
		end
	end

	-- A value given to an entry of a definition table.
	local function define_entry(made, key, node)
		local entry = made.entries[key]
		local thing = thing_of(node)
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
			report(node, from.name .. " and " .. to.name .. " extend each other")
			return
		end
		local made = now.classes[from]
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
			if not fine then
				report(node, from.name .. " doesn't extend " .. to.name .. ": " .. (part and "its '" .. key
					.. "' is of another type" or "it has no '" .. key .. "'"))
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
			local atom = convert(binding.atom, binding.type, wanted, fact.node)
			now.env[declaration] = { atom = atom, type = wanted, origin = {} }
		end
	end

	local function start_table(made)
		made.id_var = let({ kind = "Id" }, core.id, made.name)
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
			iterated = call({ library = "string.gmatch" }, atoms, { found }, nil, source)[1]
		elseif kind == "ipairs" or kind == "pairs" then
			if #source.args ~= 1 then
				report(source, "'" .. kind .. "' takes one argument")
				return
			end
			iterated, found = value(source.args[1])
			if found.kind ~= "Map" or kind == "ipairs" and not same(found.key, NUMBER) then
				if found ~= UNKNOWN then
					report(source.args[1], "'" .. kind .. "' takes a " .. (kind == "ipairs" and "List" or "Map") .. ", got "
						.. show(found))
				end
				found = core.map(kind == "ipairs" and NUMBER or UNKNOWN, UNKNOWN)
			end
			if #vars > 2 then
				report(node, "'" .. kind .. "' gives two values")
			end
		else
			if not found then
				iterated, found = value(source)
			end
			if found.kind ~= "Function" or #found.params > 0 then
				if found ~= UNKNOWN then
					report(source, "'for' takes ipairs(xs), pairs(m), s:gmatch(p) or a function without parameters, not a "
						.. show(found))
				end
				found = func_type({}, { UNKNOWN })
			end
		end

		local leave = open(node)
		local function body(loop, extra, given)
			for index, var in ipairs(vars) do
				local one = given[index] or { atom = { none = NIL }, type = NIL }
				bind(var, one.atom, one.type, nil, var)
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
				hints[position] = written[position] or is_ref(id) and known[id] and known[id].ref or nil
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
						for _, result in ipairs(results_of(one, math.max(#node.names - #given, 0))) do
							given[#given + 1] = result
						end
					else
						local atom, found = value(one, hints[position])
						given[position] = { atom = atom, type = found }
					end
				end
			end
			for position, id in ipairs(node.names) do
				local one = given[position] or { atom = { none = NIL }, type = NIL }
				if one.thing then
					now.env[id] = { thing = one.thing }
				elseif not file.definitions[id] then
					bind(id, one.atom, one.type, written[position], one.node or node)
				end
			end
		end,
		LocalFunction = function(node)
			if not now.file.definitions[node.name] then
				bind(node.name, { none = NIL }, NIL, nil, node)
				local hint = now.env[node.name].type
				local made, found = function_value(node.func, signature(node.func, nil, strip_optional(hint).kind == "Function"
					and strip_optional(hint)))
				set_local(node.name, let(made, found, node.name.name), found, node)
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
				place.store(atom, found)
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
			local unhandled = false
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
				unhandled = unhandled or has_tag_test and not now.here.ended
				jump(done)
				start(no)
			end
			if node.orelse then
				block(node.orelse)
			elseif unhandled then
				report(node, "not every case is handled: add an 'elseif' or an 'else'")
			end
			jump(done)
			start(done)
		end,
		NumericFor = function(node)
			local function number(expression)
				local atom, found = value(expression)
				return convert(atom, found, NUMBER, expression)
			end
			local first, limit = number(node.start), number(node.limit)
			local step = node.step and number(node.step) or { constant = 1 }
			local leave = open(node)
			local loop, round = start_loop(node, { atom = first, type = NUMBER })
			local goes_on = operator("for_goes_on", { round, limit, step }, BOOLEAN)
			local env = now.env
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

	-- Whether `return` only comes at the end of a file, so that its definitions can be used by who requires it.
	local children = require("syntax").children
	local function returns_at_end(chunk)
		local count = 0
		local function walk(node)
			if node.type == "Return" then
				count = count + 1
			elseif node.type ~= "Function" then
				for _, field in ipairs(children[node.type]) do
					local inner = node[field]
					if inner and inner.type then
						walk(inner)
					else
						for _, item in ipairs(inner or {}) do
							walk(item)
						end
					end
				end
			end
		end
		walk(chunk)
		local last = #chunk.body
		while last > 0 and chunk.body[last].type == "Annotation" do
			last = last - 1
		end
		return count == 0 or count == 1 and chunk.body[last].type == "Return"
	end

	-- Runs the file that a call of `require` names, if it is the first to do so. Returns what it gives: { thing } or
	-- { atom, type }.
	function run_file(node)
		local file = now.file.requires[node]
		local failed = { atom = { none = NIL }, type = UNKNOWN }
		if not file then
			local argument = node.args[1]
			if argument and argument.type == "String" and argument.value == "bit" then
				return { thing = { kind = "library", name = "bit" } }
			end
			report(node, "this file isn't known")
			return failed
		elseif file.export then
			return file.export
		elseif file.running then
			report(node, "'" .. file.path .. "' requires itself")
			return failed
		elseif now.here.level > 0 then
			report(node, "'" .. file.path .. "' would run here for the first time: require it at the top of the file")
			return failed
		end
		file.running = true
		local outer = now
		now = { file = file, here = outer.here, env = {}, loops = {}, classes = outer.classes,
			frame = { func = file.chunk, simple = true } }
		if not returns_at_end(file.chunk) then
			local label = open(file.chunk)
			now.frame.simple = nil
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
		else
			statements(file.chunk.body)
			file.export = now.frame.export or { atom = TRUE, type = BOOLEAN }
			if file.export.type and file.export.type.kind == "Optional" then
				report(file.chunk, "what a file returns can't be missing")
			end
		end
		outer.here = now.here
		now = outer
		file.running = nil
		return file.export
	end

	local prepared = {}
	local function prepare(file, path)
		file.path = path
		file.tables = {}
		prepared[#prepared + 1] = file
		local requires = {}
		for _, required in ipairs(file.requires) do
			requires[required.call] = files[required.file]
		end
		file.requires = requires
		file.reader = annotations(file, function(node, message)
			lasting_errors[#lasting_errors + 1] = { file = path, from = node.from, to = node.to, message = message }
		end)
		locals.analyze(file)
	end

	local paths = {}
	for path in pairs(files) do
		paths[#paths + 1] = path
	end
	table.sort(paths)
	for _, path in ipairs(paths) do
		prepare(files[path], path)
	end

	-- The types of definition tables stay the same objects in every pass; their parts are what is known.
	local classes = {}
	for _, file in ipairs(prepared) do
		for _, made in pairs(file.tables) do
			made.type, made.file = core.named(made.name), file
			classes[made.type] = made
		end
	end
	for _, file in ipairs(prepared) do
		file.reader.read_declared()
		file.written_functions = {}
		local function each_definition(visit)
			for _, definition in pairs(file.definitions) do
				visit(definition)
			end
			for _, made in pairs(file.tables) do
				for _, entry in pairs(made.entries) do
					entry.file = file
					if entry.kind == "function" then
						visit(entry)
					end
				end
			end
		end
		each_definition(function(definition)
			definition.file = file
			for _, statement in ipairs(definition.list) do
				for _, fact in ipairs(statement.type == "Annotation" and file.facts[statement] or {}) do
					local target = fact.op == "is" and fact.target
					local names = target and target.type == "Name" and definition.id
						and file.declarations[target] == definition.id
					local is_entry = target and target.type == "Index" and definition.table and target.object.type == "Name"
						and file.declarations[target.object] == definition.table.id and constant_key(target.key) == definition.key
					if names or is_entry then
						file.written_functions[definition] = fact.type
					end
				end
			end
		end)
		file.each_definition = each_definition
	end

	parents = {}
	for _, file in ipairs(prepared) do
		for _, facts in pairs(file.facts) do
			for _, fact in ipairs(facts) do
				local from = fact.op == "extends" and file.reader.read(fact.from)
				local to = from and file.reader.read(fact.to)
				if to and from.kind == "Named" and to.kind == "Named" and from ~= to then
					parents[from] = parents[from] or {}
					parents[from][to] = true
				end
			end
		end
	end

	known = {}
	local program
	for pass = 1, PASSES do
		errors, changed = {}, false
		program = { results = {} }
		local file = files[main]
		now = { file = file, here = { term = program, field = "body", level = 0 }, env = {}, loops = {}, classes = classes,
			frame = { func = file.chunk } }
		for _, one in ipairs(prepared) do
			one.export, one.running = nil, nil
			one.each_definition(function(definition)
				definition.signature, definition.var, definition.in_group = nil, nil, nil
			end)
			for _, made in pairs(one.tables) do
				for _, entry in pairs(made.entries) do
					entry.binding = nil
				end
			end
		end
		-- What is unwritten in a definition is reported here, for each file by itself.
		for _, one in ipairs(prepared) do
			now.file = one
			for _, made in pairs(one.tables) do
				refresh(made)
			end
		end
		now.file = file
		statements(file.chunk.body)
		if not now.here.ended then
			now.frame.finish({}, file.chunk)
		end
		program.results = known_results(file.chunk)
		if not changed then
			break
		elseif pass == PASSES then
			now.file = last_grown.file
			report(last_grown.node or file.chunk, "there is no number of results or no type that fits here: it would "
				.. "have to contain itself")
		end
	end

	for _, found in ipairs(lasting_errors) do
		errors[#errors + 1] = found
	end
	table.sort(errors, function(a, b)
		if a.file ~= b.file then
			return a.file < b.file
		elseif a.from ~= b.from then
			return a.from < b.from
		elseif a.to ~= b.to then
			return a.to < b.to
		end
		return a.message < b.message
	end)
	local distinct = {}
	for _, found in ipairs(errors) do
		local last = distinct[#distinct]
		if not last or last.file ~= found.file or last.from ~= found.from or last.message ~= found.message then
			distinct[#distinct + 1] = found
		end
	end
	return program, distinct
end

return translate

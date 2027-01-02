-- The walk over the syntax tree of one file: the typing rules of Simple-sub for each construct of Lua. The rest is about
-- locals, which can be assigned in Lua: they are typed as in static single assignment form, where each assignment makes a
-- new variable and paths that meet join them, and tests refine them (Tobin-Hochstadt and Felleisen, "Logical Types for
-- Untyped Languages", ICFP 2010). A local that is assigned and used in a function inside is a `ref` of ML instead.
--
-- walker(state, types, annotations, library) -> walk
-- walk(file, chunk, names, found, require_file) -> the type of what the file returns; a list of the types that other
--   files can name, besides those of annotations
--   file: { path, source, kept? }. Gets `type_named(name)`: a type for the annotations of other files, or nil;
--     `refused`: the annotations that are none; and in `kept` what facts.lua tells
--   names: the result of lua/annotated_lua/names.lua; found: that of scan.lua, with fields_read of uses.lua;
--   require_file(path, node, fields) -> its type, its file. fields?: the keys that are read of the type, if nothing else is done with it
--     node: the call
local deep = require("annotated_lua.deep")
local in_order = require("annotated_lua.in_order")
local messages = require("annotated_lua.messages")
local new_lines = require("annotated_lua.lines")
local errors = require("annotated_lua.errors")
local show, show_returns = errors.show, errors.show_returns
local new_parameters = require("annotated_lua.parameters")
local new_paths = require("annotated_lua.paths")
local new_patterns = require("annotated_lua.patterns")
local new_reasons = require("annotated_lua.reasons")
local readonly = require("annotated_lua.readonly")

return function(state, types, annotations, library)
	local check_parameters, patterns = new_parameters(types), new_patterns(types)
	local reason_of = new_reasons(types, show)
	local lines = new_lines(types)
	state.signature = patterns.signature
	local NUMBER, STRING, BOOLEAN, NIL = types.NUMBER, types.STRING, types.BOOLEAN, types.NIL
	local var, optional, at = types.var, types.optional, types.at
	local TEXT = types.union({ STRING, NUMBER })
	local WITH_LENGTH = types.union({ STRING, { kind = "table", fields = {}, shape = "list" } })
	local TRUTHY, IS_NIL = { kind = "truthy" }, { kind = "nil" }
	-- Instead of a type in `old`: the local wasn't there before.
	local NONE = {}
	local ALL = setmetatable({}, { __index = function() return true end })
	-- The types that annotations have by themselves.
	local WORDS = { Number = true, String = true, Boolean = true, Nil = true, Optional = true, List = true, Map = true, Set = true,
		Function = true, OneOf = true }
	return function(file, chunk, names, found, require_file)
		local declarations, locals = names.declarations, found.locals
		-- env[declaration]: the type of a local here. modules[declaration]: the file that it stands for. aliases: the types
		-- of the locals of annotations. own_types: the tables and classes that are made in this file, by the local's name.
		local env, modules, aliases, own_types, declared = {}, {}, {}, {}, {}
		-- What has changed in env since the branch began: old = { [declaration] = type before }, order, assigned = set.
		local changes = { old = {}, order = {}, assigned = {} }
		-- The calls so far that may have run a function of ours, how many and the last one: see is_changed_since
		local calls = { count = 0 }
		-- is_dead: nothing gets here. returns: the packs of this function, and `expected`?: the pack that it should return.
		-- rest: the type of its `...`. loop: the innermost, { heads, exits, causes, mark, continues? }. causes: { [path] = lost }:
		-- the likeliest of what may change it in a round
		local is_dead, returns, rest, loop = false, nil, nil, nil
		-- What is surely assigned here. here: a table for each branch, to know what is made in it.
		local assigned, here = state.assigned, {}
		-- The block being walked: { definitions, open, mark }. definitions: those of its functions; open: see
		-- definitions.lua; mark: what was assigned when the statement began
		local block
		-- An annotation right behind the statement being walked, or nil. stated[declaration]: the type that `is` gave it.
		-- write_types.lua writes annotations, but never changes one: where one no longer fits, that is an ordinary error, and a person decides which of the two is wrong. Rewriting
		-- them is only to be built once it is needed.
		local following, stated = nil, {}
		-- The parameters whose types have to be known at the end, see parameters.lua. literals: those of the function
		-- literals in this statement. visible: the types that annotations declared in the blocks around here.
		local parameters, literals, visible = {}, {}, {}
		-- resolved: what the types in annotations stand for, by the node. mistakes: how many annotations had. excused: the
		-- parameters whose own annotation has one.
		local resolved, mistakes, excused = {}, 0, {}
		-- letters: the T and U of the annotations of this function, { names = { [name] = param }, outer, level?, refused? }. Only a
		-- definition has a level, and can have some of its own: that of its body, so that none gets into what is around it.
		-- letters_of: by the Function that they are of, or the call of `is_function`. type_params: those of declared types, by
		-- the Id
		local letters, letters_of, type_params = { names = {} }, {}, {}
		-- signatures[Function]: what the annotation at the top of its body says of it, or false, see signature_of. in_signature: the calls of `returns` in those
		local signatures, in_signature = {}, {}
		-- unstated[Function]: the Ids of its parameters that no `is` at the top of its body is of, and has_rest: whether one is of `...`
		local unstated = {}
		-- What the annotation that is being read is about, for readonly.lua
		local purpose = "declaration"
		-- is_parameter[declaration]: whether a local is one: "given" if something else says already what it gets, as its function's signature does
		local is_parameter = {}
		-- untyped: what parameters.lua finds, to be reported when all types are known
		local untyped = {}
		local kept = file.kept
		local function keep(what, node, type)
			if kept then
				kept[what][node] = type
			end
		end
		local function keep_held(id, type)
			if kept then
				kept.held[id] = kept.held[id] or {}
				table.insert(kept.held[id], type)
			end
		end
		local function find_untyped(first)
			for index = #parameters, first, -1 do
				local param = table.remove(parameters)
				local problem = not param.is_known and not excused[param.node] and check_parameters.find(param, file.path)
				if problem then
					if kept then
						-- What was demanded of it, as nothing is left of that below.
						kept.demanded[param.node] = { kind = "var", level = param.type.level, lower = param.type.lower, upper = param.type.upper, upper_from = param.type.upper_from }
					end
					untyped[#untyped + 1] = problem
					types.give_up(param.type)
				end
			end
		end
		local chunk_function, stated_type, signature_of, resolve, declare_type, function_type, declare_constructor, results_type
		file.refused = {}
		local required = {}
		for _, one in ipairs(names.requires) do
			required[one.call] = one.file
		end

		local expression, scheme, pack_of, call, test, statements, walk_function

		-- origin?: what is the same for all errors that come from one mistake
		local function report(node, message, help, other, label, origin)
			state.report({ file = file.path, from = node.from, to = node.to, message = message, help = help, origin = origin,
				places = other and { { file = file.path, from = other.from, to = other.to, text = label } } })
		end
		local function text(node)
			local shown = file.source:sub(node.from, node.to)
			return #shown <= 50 and not shown:find("\n") and shown or "this"
		end
		local function site(kind, node, more)
			more = more or {}
			more.kind, more.file, more.node = kind, file.path, node
			return more
		end

		-- Locals ----------------------------------------------------------------------------------------------------------

		local function from_here(type, node)
			local result = var()
			result.is_settled = types.is_settled(type)
			types.constrain(type, result, site("value", node))
			return result
		end

		-- declaration: or a path, see paths.lua. Its type can be { kind = "lost", node?, rank, since? }: something was
		-- known of it, until this node may have changed it. rank: see LIKELY. since: the first that may have, if that is another
		local function set_type(declaration, type, is_assignment)
			if not changes.old[declaration] then
				changes.old[declaration] = env[declaration] or NONE
				changes.order[#changes.order + 1] = declaration
			end
			changes.assigned[declaration] = changes.assigned[declaration] or is_assignment
			env[declaration] = type
			keep_held(declaration, type)
		end

		-- The key of an Index if it is known, or nil.
		local function constant_key(node)
			local key = node.key
			if key.type == "String" or key.type == "Number" and not key.suffix then
				return key.value
			end
		end

		local paths = new_paths(declarations, locals, constant_key)

		-- Locals that got their values from one call whose function states several ways to return. What is known of that is kept in `env` as what is known of a path is, for each
		-- of these locals: { kind = "lines", lines = those that it can still have been, ids = { [place] = Id, or false for one that got another value } }
		local link_keys = {}
		local function link_key(declaration)
			if not link_keys[declaration] then
				link_keys[declaration] = { is_path = true, from = declaration.from }
			end
			return link_keys[declaration]
		end
		local function link_of(declaration)
			local link = link_keys[declaration] and env[link_keys[declaration]]
			return link and link.kind == "lines" and link or nil
		end
		-- A local gets another value.
		local function unlink(declaration)
			local link = link_of(declaration)
			if not link then
				return
			end
			local rest_of_it = { kind = "lines", lines = link.lines, ids = {} }
			for place, id in ipairs(link.ids) do
				rest_of_it.ids[place] = id ~= declaration and id
			end
			for _, id in ipairs(rest_of_it.ids) do
				if id then
					set_type(link_key(id), rest_of_it, true)
				end
			end
			set_type(link_key(declaration), { kind = "lost", rank = 0 }, true)
		end
		-- list: the lines of the call. ids: the Id of the local that gets the result at each place, or false
		local function link(ids, list)
			local own, count = {}, 0
			for place = 1, #list[1] do
				local info = locals[ids[place]]
				own[place] = info ~= nil and not info.is_ref and ids[place]
				count = count + (own[place] and 1 or 0)
			end
			if count < 2 then
				return
			end
			local made = { kind = "lines", lines = list, ids = own }
			for _, id in ipairs(made.ids) do
				if id then
					set_type(link_key(id), made, true)
				end
			end
		end
		-- More than any code tells apart. Each test can add some.
		local MOST_LINES = 16
		-- What holds if one of several does: the lines of all, or nil if they aren't about the same locals.
		local function join_links(list)
			local first, all, seen = list[1], {}, {}
			for _, one in ipairs(list) do
				if one.kind ~= "lines" or #one.ids ~= #first.ids then
					return nil
				end
				for place, id in ipairs(one.ids) do
					if id ~= first.ids[place] then
						return nil
					end
				end
				for _, line in ipairs(one.lines) do
					if not seen[line] then
						seen[line], all[#all + 1] = true, line
					end
				end
			end
			return #all <= MOST_LINES and { kind = "lines", lines = all, ids = first.ids } or nil
		end

		-- What is known of a path here, or nil.
		local function known(path)
			local type = env[path]
			return type and type.kind ~= "lost" and type or nil
		end
		local function list_path(path)
			if not path.is_listed then
				path.is_listed = true
				paths.all[#paths.all + 1] = path
			end
		end
		local function learn(path, type, is_assignment)
			list_path(path)
			set_type(path, type, is_assignment)
		end
		-- How likely it is that something changed a field: a message names the likeliest of all that may have.
		local LIKELY = { library = 1, call = 2, loop = 3, assignment = 4, ["function"] = 5 }

		local function give_cause(path, lost)
			local type = env[path]
			if type and type.kind ~= "lost" then
				set_type(path, lost, true)
			elseif type and type.rank < lost.rank then
				set_type(path, { kind = "lost", node = lost.node, rank = lost.rank, since = type.since or type.node }, true)
			end
			local causes = loop and not is_dead and loop.causes
			if causes and (not causes[path] or causes[path].rank < lost.rank) then
				causes[path] = lost
			end
		end
		-- Forgets those that is_changed(path) holds for. node: what may have changed them
		local function lose(node, is_changed, cause)
			for _, path in ipairs(paths.all) do
				if is_changed(path) then
					give_cause(path, { kind = "lost", node = node, rank = LIKELY[cause] })
				end
			end
		end
		local function lose_all(node, cause)
			lose(node, function() return true end, cause)
		end
		-- Whether a path begins with a local, or has it as a key.
		local function mentions(path, declaration)
			while path.parent and path.key ~= declaration do
				path = path.parent
			end
			return path.key == declaration or path.root == declaration
		end

		-- LuaJIT copies most operands before it goes on, but uses a local where it is: a function that is called later in the
		-- same expression can have assigned it. Whether that may be so for the Name of an operand; then what was known of it is
		-- lost. before: `calls.count` when it was read. What `env` has can't tell, as `?.` tests a local without a word to it.
		-- copied?: { [declaration] = `calls.count` when LuaJIT did copy it }
		local function is_changed_since(node, before, copied)
			while node.type == "Paren" do
				node = node.expr
			end
			local info = node.type == "Name" and locals[declarations[node]]
			local copied_at = copied and copied[declarations[node]]
			if not (info and info.is_ref and info.frame == returns and (copied_at or calls.count) > before) then
				return false
			end
			local path = paths.of(node)
			local known = env[path]
			if copied_at or not known or known.kind == "lost" then
				learn(path, { kind = "lost", node = calls.last, rank = LIKELY.call }, true)
			end
			return true
		end

		-- The type of a place, of which `type` is known wherever it is read.
		local function recall(path, type)
			local here_known = path and env[path]
			if not here_known or here_known.kind == "lost" and (not here_known.node or type.kind ~= "union" and type.kind ~= "var") then
				return type
			elseif here_known.kind ~= "lost" then
				return here_known
			end
			local result = var()
			result.origin = site("changed", here_known.node, { path = path, since = here_known.since,
				by_library = here_known.rank == LIKELY.library })
			types.constrain(type, result, result.origin)
			return result
		end

		-- What a test says: { types = { [declaration] = type }, is_dead?, tag? }. tag: { of, declaration, key }: the last test
		-- of a field that tells cases apart
		local function nothing_said(dead)
			return { types = {}, is_dead = dead }
		end
		local function both(first, second)
			local result = nothing_said(first.is_dead or second.is_dead)
			for _, one in ipairs({ first, second }) do
				for declaration, type in in_order(one.types) do
					result.types[declaration] = type
				end
			end
			result.tag = second.tag or first.tag
			return result
		end

		-- { [declaration] = { [type] = node } }: which value gave a local this type, for errors.
		local given = {}
		local function came_from(declaration, type, value)
			given[declaration] = given[declaration] or {}
			given[declaration][type] = value
		end
		local function origin(declaration, type, node)
			return site("value", given[declaration] and given[declaration][type] or node)
		end

		-- One type for all that arrives where paths meet. declaration?: of the local that has it
		local function join(list, node, declaration)
			local result = list[1]
			if result and result.kind == "lines" then
				return join_links(list) or { kind = "lost", rank = 0 }
			end
			for index = 2, #list do
				result = result and types.same(result, list[index])
			end
			if result or #list == 0 then
				return result or var()
			end
			result = var()
			for _, type in ipairs(list) do
				types.constrain(type, result, origin(declaration or list, type, node))
			end
			return result
		end

		local function either(first, second, node)
			if first.is_dead or second.is_dead then
				return first.is_dead and second or first
			end
			local result = nothing_said()
			for declaration, type in in_order(first.types) do
				if second.types[declaration] then
					result.types[declaration] = join({ type, second.types[declaration] }, node, declaration)
				end
			end
			result.tag = first.tag or second.tag
			return result
		end

		-- What follows runs where `said` holds, until end_branch gets what this returns.
		local function begin_branch(said)
			local begun = { changes = changes, is_dead = is_dead, here = here, mark = assigned.mark() }
			changes, is_dead = { old = {}, order = {}, assigned = {} }, is_dead or said.is_dead or false
			for declaration, type in in_order(said.types) do
				set_type(declaration, type)
			end
			here = {}
			return begun
		end
		-- Undoes what the branch has changed in env, and returns that as { types, order, assigned, is_dead, added }.
		local function end_branch(begun)
			local result = { types = {}, order = {}, assigned = changes.assigned, is_dead = is_dead,
				added = assigned.since(begun.mark) }
			assigned.undo(begun.mark)
			for _, declaration in ipairs(changes.order) do
				local before = changes.old[declaration]
				if before ~= NONE or declaration.is_path then
					result.types[declaration] = env[declaration]
					result.order[#result.order + 1] = declaration
				end
				env[declaration] = before ~= NONE and before or nil
			end
			changes, is_dead, here = begun.changes, begun.is_dead, begun.here
			return result
		end
		-- Runs run() where `said` holds, and returns what end_branch does.
		local function branch(said, run)
			local begun = begin_branch(said)
			run()
			return end_branch(begun)
		end

		-- What is known of a place where paths meet, from what is known on each; or nil if it isn't known on one.
		local function meet(list, count, node, declaration)
			local lost
			for index = 1, count do
				local type = list[index] or { kind = "lost", rank = math.huge }
				if type.kind == "lost" and (not lost or lost.rank < type.rank) then
					lost = type
				end
			end
			return lost or join(list, node, declaration)
		end

		-- After an expression that may have run in a branch, or not: what it has changed is what it is on either path, and no
		-- longer what `said` says. Returns that without it.
		local function after(said, ran, node)
			local result = nothing_said(said.is_dead)
			result.tag = said.tag
			for declaration, type in pairs(said.types) do
				result.types[declaration] = type
			end
			for _, path in ipairs(ran.order) do
				if ran.assigned[path] then
					local type = ran.types[path]
					set_type(path, type.kind == "lost" and type or meet({ type, env[path] }, 2, node, path), true)
					result.types[path] = nil
				end
			end
			return result
		end

		-- Whether the locals that a path is made of exist here: after a branch, those that were declared in it don't.
		local function is_in_scope(path)
			while path.parent do
				if locals[path.key] and not env[path.key] then
					return false
				end
				path = path.parent
			end
			return env[path.root or path] ~= nil
		end

		-- Goes on after branches that ran instead of each other.
		local function merge(branches, node)
			local live = {}
			for _, one in ipairs(branches) do
				if not one.is_dead then
					live[#live + 1] = one
				end
			end
			if #live == 0 then
				-- What follows is still checked, as if the last path went on.
				is_dead, live = true, { branches[#branches] }
			end
			local added = {}
			for index, one in ipairs(live) do
				added[index] = one.added
			end
			assigned.meet(added)
			local seen = {}
			for _, one in ipairs(live) do
				for _, declaration in ipairs(one.order) do
					local list, is_assigned, in_all = {}, false, true
					for index, other in ipairs(live) do
						list[index] = other.types[declaration] or env[declaration]
						is_assigned = is_assigned or other.assigned[declaration]
						in_all = in_all and other.types[declaration] ~= nil
					end
					-- What a test said only counts afterwards if a path ends that it excludes.
					if not seen[declaration] and (is_assigned or in_all and #live < #branches)
						and (not declaration.root or is_in_scope(declaration)) then
						seen[declaration] = true
						set_type(declaration, meet(list, #live, node, declaration), is_assigned)
					end
				end
			end
		end

		-- The branches that the `?.` before this place in a Chain have begun: { begun, skipped }[], see in_chain
		local chain
		-- What comes after `?.` only runs if there is something before it. said: what holds then; skipped: what does otherwise
		local function go_on_if(said, skipped)
			chain[#chain + 1] = { begun = begin_branch(said), skipped = skipped }
		end
		-- Runs run() for a Chain, or for the statement that assigns to one, and returns what it does.
		local function in_chain(node, run)
			local outer = chain
			chain = {}
			local result = run()
			for index = #chain, 1, -1 do
				local ran = end_branch(chain[index].begun)
				merge({ ran, branch(chain[index].skipped, function() end) }, node)
			end
			chain = outer
			return result
		end

		-- The local or the path that a test of this node says something about, and its type. given?: that of the node
		local function refinable(node, given)
			while node.type == "Paren" do
				node = node.expr
			end
			local declaration = node.type == "Name" and declarations[node]
			local info = locals[declaration]
			if info and not info.is_ref then
				local type = env[declaration]
				if type and type.kind ~= "poly" and type.kind ~= "definition" then
					return declaration, type
				end
				return nil
			end
			local path = paths.of(node)
			local type = path and (given or scheme(node))
			if type and type.kind ~= "poly" then
				list_path(path)
				return path, type
			end
		end

		-- What a test of a local says of the others that got their values from the same call. passes: whether this one passed it
		local function refine_others(said, declaration, condition, passes, node)
			local link, place = link_of(declaration), nil
			for index, id in ipairs(link.ids) do
				place = id == declaration and index or place
			end
			local left = lines.only(link.lines, place, condition, passes)
			if #left == 0 then
				said.is_dead = true
				return
			end
			local now, whole = { kind = "lines", lines = left, ids = link.ids }, lines.together(left)
			for index, id in ipairs(link.ids) do
				if id then
					said.types[link_key(id)] = now
				end
				if id and id ~= declaration and #left < #link.lines then
					said.types[id] = whole[index].kind == "union" and from_here(whole[index], node) or whole[index]
				end
			end
		end

		local function refine(node, condition, tag, given)
			local declaration, type = refinable(node, given)
			local yes, no = nothing_said(), nothing_said()
			if declaration then
				yes.types[declaration], no.types[declaration] = types.split(type, condition, site("value", node))
				if link_of(declaration) then
					refine_others(yes, declaration, condition, true, node)
					refine_others(no, declaration, condition, false, node)
				end
				if tag then
					no.tag = { of = text(node), declaration = declaration, key = tag }
					yes.tag = no.tag
				end
			end
			return yes, no
		end

		-- Tables ----------------------------------------------------------------------------------------------------------

		-- Whether an expression only gives another name to something, so that it can stay a scheme.
		local function is_path(node)
			return node.type == "Name" or node.type == "Index" and constant_key(node) ~= nil
		end

		-- Whether an expression at the end of a list can give any number of values.
		local function gives_many(node)
			local kind = node.type == "Chain" and node.expr.type or node.type
			return kind == "Call" or kind == "MethodCall" or kind == "Vararg"
		end

		local function at_site(where, run, ...)
			local before = state.site
			state.site = where
			local result = run(...)
			state.site = before
			return result
		end

		-- The type of a known field, which can be a scheme.
		local function read_field(object, key, where)
			local wanted = {}
			if object.kind == "table" then
				return at_site(where, types.read, object, key, wanted, where, where) or var()
			end
			-- All reads of one field of one variable have one type.
			local is_own = object.kind == "var" and not object.closed
			local reads = is_own and object.reads or {}
			if is_own then
				object.reads = reads
			end
			if not reads[key] then
				wanted.get = var(is_own and object.level or nil)
				reads[key] = wanted.get
				types.constrain(object, types.demand(key, wanted), where)
			end
			return reads[key]
		end

		local function write_field(object, key, type, where)
			if object.kind == "table" then
				at_site(where, types.write, object, key, type, where, where, object.frame == returns)
			else
				types.constrain(object, types.demand(key, { set = type }), where)
			end
		end

		local function key_type(node)
			local type = expression(node)
			types.constrain(type, types.SOME, site("operand", node, { op = "[]", wants = "a key" }))
			return type
		end

		local function read_index(node, object)
			local before = calls.count
			local key, value = key_type(node.key), var()
			if is_changed_since(node.object, before) then
				object = expression(node.object)
			end
			types.constrain(object, { kind = "table", fields = {}, index = { key = { set = key }, value = { get = value } } },
				site("index", node.object, { whole = node }))
			return optional(value)
		end

		-- The type of what fields are read from or set in, which isn't more use of a table than that, see types.complete.
		local function object_type(node)
			local type = node.type == "Name" and locals[declarations[node]] and env[declarations[node]]
			if type and type.kind == "table" and type.open and type.frame == returns then
				keep("types", node, type)
				return type
			end
			return expression(node)
		end

		-- The object of an Index or a call. After `?.` it is there, as the rest of the chain doesn't run otherwise.
		local function object_of(node, object)
			local type = object_type(object)
			if node.safe then
				local skipped, said = refine(object, IS_NIL, nil, type)
				go_on_if(said, skipped)
				return (select(2, types.split(type, IS_NIL, site("value", object))))
			end
			return type
		end

		-- The type that is expected of what is assigned to a Name or an Index, or nil.
		local function expected_at(target)
			if target.type == "Chain" then
				target = target.expr
			end
			if target.type == "Name" then
				local declaration = declarations[target]
				return stated[declaration] or locals[declaration] and locals[declaration].is_ref and env[declaration] or nil
			end
			local object = types.expected(object_type(target.object))
			-- If it is readonly that is an error, but not of what is written.
			object = object and object.view_of or object
			local key = constant_key(target)
			if not object or object.kind ~= "table" then
				return nil
			elseif key ~= nil and object.fields[key] then
				object.fields[key].is_unread = nil
				return object.fields[key].set
			end
			return object.index and (object.index.value.set or object.index.value.get)
		end

		-- The type that an annotation gives a local, for another value than before: whether that can be changed has nothing to do with what was in it until then.
		local function as_new(type)
			if not readonly.mode then
				return type
			elseif type.kind == "union" and type.base then
				return optional(as_new(type.base))
			end
			return types.view(type.view_of or type.viewed or type, readonly.new_place(nil, true))
		end
		local function assign_name(name, type, value)
			local declaration = declarations[name]
			local info = locals[declaration]
			if not info then
				return
			end
			lose(name, function(path) return mentions(path, declaration) end, "assignment")
			unlink(declaration)
			if info.is_ref then
				types.constrain(type, env[declaration], site("value", value))
				if info.frame == returns then
					assigned.add(info)
				end
				learn(paths.of(name), type.kind == "union" and from_here(type, value) or type, true)
				came_from(paths.of(name), env[paths.of(name)], value)
			else
				local wanted = stated[declaration]
				if wanted then
					wanted = as_new(wanted)
					types.constrain(type, wanted, site("set", value, { target = name.name, target_node = name }))
					type = wanted.kind == "union" and type or wanted
				end
				if type.kind == "table" and type.open and not type.closed then
					type.label = type.label or name.name
				end
				set_type(declaration, type.kind == "union" and from_here(type, value) or type, true)
				came_from(declaration, env[declaration], value)
			end
		end

		-- Finds where a Name or an Index is assigned, which LuaJIT does before it evaluates the value.
		-- Returns { target, store, changes, path?, count }. store(type, value, copied): copied as in is_changed_since
		--   changes(path): whether that can give the path another value. path: of an Index, if it has one. count: `calls.count`
		local function place_of(target)
			if target.type == "Chain" then
				target = target.expr
			end
			if target.type == "Name" then
				return { target = target, count = calls.count, changes = function(path)
					return mentions(path, declarations[target])
				end, store = function(type, value)
					assign_name(target, type, value)
				end }
			end
			local before = calls.count
			local object, key = object_of(target, target.object), constant_key(target)
			local unknown_key = key == nil and key_type(target.key)
			-- Whether the key surely is a number, and not only as far as is known by now: the table takes no other, or no more can
			-- arrive in its type.
			local function changes_path(path)
				local is_number = unknown_key and (object.index and object.index.key.set == NUMBER
					or types.is_settled(unknown_key) and types.is_number(unknown_key))
				return paths.reaches(path, key, is_number)
			end
			local function store(type, value, copied)
				if is_changed_since(target.object, before, copied) then
					-- LuaJIT reads the local once more, without the test of `?.`.
					object = object_type(target.object)
				end
				if is_changed_since(target.key, before, copied) then
					unknown_key = key_type(target.key)
				end
				local where = site("set", value, { target = text(target), target_node = target })
				if not unknown_key then
					write_field(object, key, type, where)
				else
					local index = { key = { set = unknown_key }, value = { set = type } }
					types.constrain(object, { kind = "table", fields = {}, index = index }, where)
				end
				lose(target, changes_path, "assignment")
			end
			-- What is stored there is only changeable through this place if what is read from there is, whatever it was before.
			local function view(type)
				if type.kind ~= "table" and type.kind ~= "union" and type.kind ~= "var" then
					return type
				end
				local there
				if object.kind == "table" then
					local entry = not unknown_key and object.fields[key] or object.index and object.index.value
					there = entry and entry.get
				else
					there = unknown_key and read_index(target, object) or not unknown_key and read_field(object, key, site("field", target.object, { key = key, whole = target }))
				end
				if not there then
					return type
				end
				-- Not one that is changeable if nothing speaks against it: what is read there can be of a type that only another file knows.
				local label = readonly.new_place()
				types.constrain(there, { kind = "changed", readonly_by = label }, site("field", target.object, { key = key, whole = target }))
				return types.view(type, label)
			end
			return { target = target, store = store, changes = changes_path, view = view, path = paths.of(target), count = calls.count }
		end

		-- What may have made the path of a place lead to another one, or changed what is there, since the place was found:
		-- a node and how likely that is; or nil. All of places are stored.
		local function changed_by(place, places)
			local path, root = place.path, locals[place.path.root]
			-- What leads there was read before the value was evaluated, except for a local that LuaJIT uses where it is.
			if calls.count > place.count and (path.parent.parent or root.is_ref and root.frame ~= returns) then
				return calls.last, LIKELY.call
			end
			local is_later = true
			for _, other in ipairs(places) do
				is_later = is_later and other ~= place
				-- Those stored later can be the same place by another name.
				local name = declarations[other.target]
				if other.changes(is_later and path or path.parent) or name and path.key == name then
					return other.target, LIKELY.assignment
				end
			end
		end
		-- Stores at places what they get, the last one first, as LuaJIT does: that counts if two of them are the same.
		-- get(index) -> the type, the node of the value
		local function store_all(places, get)
			local copied = {}
			for index = #places, 1, -1 do
				local place = places[index]
				local type, value = get(index)
				place.store(type, value, copied)
				-- LuaJIT copies a local when it comes to it as a target, for the places before that use it.
				copied[declarations[place.target] or place.target] = place.count
			end
			for index = #places, 1, -1 do
				local path, type, value = places[index].path, get(index)
				type = path and readonly.mode and type.kind ~= "poly" and places[index].view(type) or type
				local node, rank
				if path and type.kind ~= "poly" then
					node, rank = changed_by(places[index], places)
				end
				-- In a circle of tables a place can lead to itself. Then nothing is known of it, and nothing has to say why.
				if path and type.kind ~= "poly" and node ~= places[index].target then
					learn(path, node and { kind = "lost", node = node, rank = rank }
						or type.kind == "union" and from_here(type, value) or type, true)
					came_from(path, env[path], value)
				end
			end
		end
		local function assign(target, type, value)
			store_all({ place_of(target) }, function() return type, value end)
		end

		-- The declared type that a literal is written for, or what is expected of its entries; or nil.
		local function goal_of(node, wanted)
			local goal = wanted and types.expected(wanted)
			if goal and goal.kind == "union" then
				goal = types.case_of(goal, function(key)
					for _, item in ipairs(node.items) do
						if item.key and item.key.value == key and item.value.type == "String" then
							return item.value.value
						end
					end
				end)
			end
			return goal and goal.kind == "table" and not (goal.view_of or goal).open and goal or nil
		end

		local function table_literal(node, wanted)
			keep("wanted", node, wanted and types.expected(wanted))
			local result = types.new_table(node, file.path, returns, here)
			local goal = goal_of(node, wanted)
			local position = 0
			-- The value of an entry. key: nil if it isn't known
			local function value_of(value, key)
				local entry = goal and goal.fields[key == nil and NONE or key] or goal and goal.index and goal.index.value
				return expression(value, entry and (entry.set or entry.get))
			end
			local function add_unknown(key, type, item)
				types.constrain(result, { kind = "table", fields = {}, index = { key = { set = key }, value = { set = type } } },
					site("value", item))
			end
			local function add(key, given, item)
				if result.is_map then
					return add_unknown(types.literal(key), given, item)
				end
				local entry = result.fields[key]
				if entry then
					-- LuaJIT doesn't always take the last value of a key that is there twice.
					entry.tag = nil
				else
					local slot = var()
					slot.of = { table = result, key = key }
					entry = at_site(site("value", item), types.add_field, result, key, { get = slot, set = slot, is_unread = true,
						tag = item.value.type == "String" and item.value.value or nil })
				end
				types.constrain(given, entry.set, site("value", item.value))
			end
			for index, item in ipairs(node.items) do
				local value = item.value
				if item.key and (item.named or item.key.type == "String" or item.key.type == "Number") then
					add(item.key.value, value_of(value, item.key.value), item)
				elseif item.key then
					local before = calls.count
					local key = key_type(item.key)
					local type = value_of(value)
					add_unknown(is_changed_since(item.key, before) and key_type(item.key) or key, type, item)
				elseif index == #node.items and gives_many(value) then
					local pack = pack_of({ value })
					for _, type in ipairs(pack) do
						position = position + 1
						add(position, type, item)
					end
					if pack.rest then
						add_unknown(NUMBER, optional(pack.rest), item)
					end
				else
					position = position + 1
					add(position, value_of(value, position), item)
				end
			end
			if goal and goal.declared then
				-- It is a new one, so only what is in it can keep it from being changed, and not the place that it is written at.
				local own = goal.view_of and types.view(goal.view_of, readonly.new_place(nil, true)) or goal
				types.bind(result, own, site("literal", node))
				return own
			end
			return result
		end

		-- C.__index = C: from here on C is a class.
		local function make_class(table)
			local class = types.new_table(table.node, file.path)
			class.level = table.level
			class.name, class.class, class.literals = table.label or "class", table, {}
			table.instances, table.class_name = class, class.name
		end

		-- Runs use(scheme) as soon as that of a definition is known.
		local function when_done(definition, use)
			if definition.scheme then
				use(definition.scheme)
			else
				definition.uses[#definition.uses + 1] = use
			end
		end

		-- M.f = function, or function M.f: a definition, if M is made in this function. Its type can be a scheme. value: a
		-- definition or a type. stated?: the type that is written for it; `own` is what it has by itself
		local function define(object, key, value, node, stated)
			local instances = object.instances
			local of_instances = instances and instances.fields[key]
			if object.completed and not object.fields[key] then
				types.incomplete(object, key, site("set", node))
			elseif object.fields[key] then
				local before = object.fields[key].set_at
				report(node, messages.defined_twice(text(node)), nil, before and before.node, messages.label.defined)
				return
			elseif of_instances then
				report(node, messages.field_twice(tostring(key), instances.name))
				return
			end
			local definition = value.uses and value
			stated = stated and not stated.is_wrong and stated or nil
			local entry = { value = definition and NIL or stated or value, definition = definition or nil, stated = stated,
				own = value, set_at = site("set", node) }
			at_site(entry.set_at, types.add_field, object, key, entry)
			assigned.add(entry)
			if definition then
				when_done(definition, function(type)
					entry.value, entry.own, entry.definition = stated or type, type, nil
					types.adjust(type, object.level)
					at_site(site("value", node), types.join_index, object, key, entry.value)
				end)
			end
		end

		-- Calls -----------------------------------------------------------------------------------------------------------

		-- The types of a list of expressions, as a pack. The last one can give any number.
		-- expected?: function(index, pack) -> the type that is expected there, or nil. pack: what comes before
		-- with_schemes: what only gets another name keeps its scheme
		function pack_of(list, expected, with_schemes)
			local pack = { sites = {} }
			for index, node in ipairs(list) do
				if index == #list and gives_many(node) and node.type ~= "Vararg" then
					local results = call(node)
					for _, type in ipairs(results) do
						pack[#pack + 1] = type
						pack.sites[#pack] = site("value", node)
					end
					pack.rest, pack.sure, pack.is_open = results.rest, index - 1 + types.sure(results), true
					pack.lines, pack.before_lines = results.lines, index - 1
				elseif index == #list and node.type == "Vararg" then
					pack.rest, pack.sure, pack.is_open = rest or NIL, index - 1, true
				else
					local type_of = with_schemes and is_path(node) and scheme or expression
					pack[index], pack.sites[index] = type_of(node, expected and expected(index, pack)), site("value", node)
				end
				pack.sites.rest = site("value", node)
			end
			return pack
		end

		-- The demand of a call of something that isn't known to be a function yet.
		local function unknown_call(args, where)
			args.sites.rest = args.sites.rest or where
			local results = { var(), rest = types.tail(), sure = 0 }
			return { kind = "function", params = args, results = results, sites = args.sites, direct = where }
		end

		-- The Functions that are written as an argument
		local is_argument = {}
		-- The same, and those that are one of the values that an argument can have, as in `is_on and function() end or nil`
		local in_argument = {}
		local function note_argument(node)
			if node.type == "Function" then
				in_argument[node] = true
			elseif node.type == "Paren" then
				note_argument(node.expr)
			elseif node.type == "Binary" then
				note_argument(node.left)
				note_argument(node.right)
			elseif node.type == "Ternary" then
				note_argument(node.yes)
				note_argument(node.no)
			end
		end
		-- Nodes that can hold a literal, whose type depends on what is expected of it.
		local HAS_CONTEXT = { Table = true, Function = true, Paren = true, Binary = true, Ternary = true }

		-- The types of the arguments of a call. A literal among them is checked against its parameter, which what is passed
		-- before it can decide, as the list does in table.insert(songs, { ... }): local type inference (Pierce, Turner 2000).
		-- func?: what is called, if that is known. self?: the object that a method is called on; its node
		local function arguments(func, nodes, name, self, self_node)
			for _, node in ipairs(nodes) do
				is_argument[node] = node.type == "Function" or nil
				note_argument(node)
			end
			local known = func and types.expected(func)
			if not known or known.kind ~= "function" or known.forms then
				return pack_of(nodes)
			end
			local offset, params = self and 1 or 0, known.params
			return pack_of(nodes, function(index, before)
				local param = params[offset + index] or params.rest
				if not param or not HAS_CONTEXT[nodes[index].type] then
					return nil
				end
				for position = 1, offset + index - 1 do
					local earlier = params[position] or params.rest
					if earlier.kind ~= "prim" then
						local is_self = position <= offset
						local where = site("argument", is_self and self_node or nodes[position - offset], { callee = name,
							position = position, is_method = offset == 1, func = known, wanted = earlier })
						types.constrain(is_self and self or before[position - offset], earlier, where)
					end
				end
				return param
			end)
		end

		-- node: the call; callee: the node of what is called, name: how messages call it
		local function call_with(func, args, node, callee, name)
			local where = site("call", callee, { callee = name, is_method = callee == node.method })
			if func.kind ~= "function" then
				local called = unknown_call(args, where)
				types.constrain(func, called, where)
				return called.results
			end
			local facts = func.facts or {}
			local last = node.args[#node.args]
			last = last and text(last) ~= "this" and text(last) or nil
			func = types.form(func, #args, args.rest)
			-- So many arguments are surely there, whatever the last call gives.
			local gets = args.is_open and types.sure(args) or #args
			local is_over = gets > #func.params and not func.params.rest
			if facts.is_exact and args.is_open and (args.rest or #args > #func.params) then
				if not is_over then
					report(node, messages.too_many_values(name, last))
				end
				args.rest = nil
			end
			-- What a call may leave out arrives as nil, which a parameter of a basic type refuses by itself.
			local needs = args.is_open and func.params[facts.counts]
			if types.sure(args) < (facts.counts or 0) and not (needs and needs.kind == "prim") then
				local own = callee == node.method and 1 or 0
				local position = (args.is_open and facts.counts or math.min(#args + 1, facts.counts)) - own
				report(node, messages.value_expected(position, name, args.is_open, last, position > #node.args))
			end
			-- More arguments than it takes do no harm, so this is only said where the function is known.
			if is_over and (facts.is_exact or not args.is_open) then
				local takes = #func.params
				if callee == node.method then
					takes, gets = takes - 1, gets - 1
				end
				report(node, messages.too_many_arguments(name, takes, gets))
			end
			args.sites.rest = args.sites.rest or site("value", node)
			for index = #args + 1, #func.params do
				args.sites[index] = args.is_open and args.sites.rest or site("value", node)
			end
			types.constrain(func, { kind = "function", params = args, results = {}, sites = args.sites, direct = where,
				is_counted = true }, where)
			if facts.ends then
				is_dead = true
			end
			return func.results
		end

		-- setmetatable({ ... }, C)
		local function make_instance(node)
			local literal, class = node.args[1], node.args[2]
			local class_type = class and #node.args == 2 and expression(class)
			if not class_type or literal.type ~= "Table" or class_type.kind ~= "table" or not class_type.instances then
				report(node, messages.setmetatable())
				return var()
			end
			local made, instances = table_literal(literal, class_type.instances), class_type.instances
			if made.index then
				report(literal, messages.instance_items(instances.name))
			end
			for key, entry in in_order(made.fields) do
				local field = instances.fields[key]
				if type(key) == "number" then
					report(literal, messages.instance_items(instances.name))
				elseif class_type.fields[key] then
					report(literal, messages.field_twice(tostring(key), instances.name))
				elseif not field and instances.closed then
					at_site(site("set", literal), state.fail, "no field", instances, nil, state.site, state.site, key)
				elseif not field then
					types.adjust(entry.get, instances.level)
					field = { get = entry.get, set = entry.set }
					types.add_field(instances, key, field)
					for _, earlier in ipairs(instances.literals) do
						types.is_absent(earlier, field, instances)
					end
				else
					types.constrain(entry.get, field.set, site("value", literal))
				end
			end
			if not instances.closed then
				instances.literals[#instances.literals + 1] = made
			end
			state.created_types[instances] = true
			for key, entry in in_order(instances.fields) do
				if not made.fields[key] then
					at_site(site("value", literal), types.is_absent, made, entry, instances)
				end
			end
			return instances
		end

		-- The text that an expression surely has, as its type is one text, or nil. What was only learned of a place doesn't count:
		-- it may no longer hold when the call gets there.
		local function text_in(node)
			while node and node.type == "Paren" do
				node = node.expr
			end
			local path = node and paths.of(node)
			if path and known(path) or not path and not (node and node.type == "String") then
				return nil
			end
			local type = expression(node)
			return type.kind == "literal" and type.base == STRING and type.value or nil
		end

		-- What is called, with new variables. Of a library function with several types the one for this number of arguments.
		local function function_of(func, node, offset)
			func = types.instantiate(func)
			local last = node.args[#node.args]
			local facts = func.facts or {}
			if facts.pattern then
				return patterns.signature(facts.pattern, site("capture", node, { pattern = text_in(node.args[2 - offset]) }))
			elseif facts.format then
				local format = offset == 1 and node.object or node.args[1]
				local format_text = text_in(format)
				if not format_text then
					return func
				end
				-- Too few of them, or none where a call gives none: nil is a value here, but no value isn't.
				local wanted, problem = patterns.format(format_text)
				if not wanted then
					report(format, problem)
					return { kind = "function", params = { STRING, rest = types.TOP }, results = { STRING }, is_library = true }
				end
				return { kind = "function", params = { STRING, unpack(wanted) }, results = { STRING }, is_library = true,
					facts = { counts = #wanted + 1 } }
			end
			if func.kind == "function" and not (last and gives_many(last)) then
				func = types.form(func, #node.args + offset)
			end
			return func
		end

		-- "library" if a call surely runs none of our functions: a function of the library that takes none, or gets none
		local function only_library(func, args)
			if not func.is_library then
				return nil
			end
			for index, param in ipairs(types.form(func, #args, args.rest).params) do
				local arg = at(args, index)
				local is_other = arg.kind == "prim" or arg.kind == "literal" or arg.kind == "table"
				if not is_other and types.takes_function(param) then
					return nil
				end
			end
			return "library"
		end

		-- The results of a Call or a MethodCall, as a pack. Second: whether what is known of fields stays,
		-- or else "library" if it calls none of ours
		local function results_of(node)
			if node.type == "Chain" then
				local results = { rest = types.tail(), sure = 0 }
				local found = in_chain(node, function() return call(node.expr) end)
				for index = 1, math.max(1, #found) do
					results[index] = optional(at(found, index))
				end
				for _, pack in ipairs({ found, {} }) do
					types.add_pack(results.rest, pack, #results, site("value", node))
				end
				return results, true
			elseif node.type == "MethodCall" then
				local object = object_of(node, node.object)
				local name = node.method.value
				local where = site("field", node.object, { key = name })
				local of = types.is_string(object) and state.string_library or object
				where.is_method, where.target = true, text(node.object) .. "." .. name
				local func
				if node.safe_method then
					func = select(2, types.split(read_field(object, name, where), IS_NIL, site("value", node)))
					go_on_if(nothing_said(), nothing_said())
				elseif of.kind == "table" then
					func = at_site(where, types.read, of, name, { call = true }, where, where) or var()
				end
				if func then
					func = function_of(func, node, 1)
					local args = arguments(func, node.args, name, object, node.object)
					table.insert(args, 1, object)
					table.insert(args.sites, 1, site("value", node.object))
					args.sure = args.sure and args.sure + 1
					return call_with(func, args, node, node.method, name), only_library(func, args)
				end
				-- Its type is only needed for the literals among the arguments.
				local known = types.expected(object)
				local entry = known and known.kind == "table" and (known.fields[name] or known.class and known.class.fields[name])
				local method = entry and types.instantiate(types.of_entry(entry))
				local args = arguments(method, node.args, name, object, node.object)
				local called = unknown_call(args, site("call", node.method, { callee = name, is_method = true }))
				local captures = site("capture", node, { pattern = text_in(node.args[1]) })
				types.constrain(object, types.demand(name, { call = called, captures = captures }), where)
				return called.results
			elseif required[node] then
				return { (require_file(required[node], node, nil)) }
			elseif declarations[node.callee] == "require" then
				local argument = node.args[1]
				return { argument and library.globals[argument.value] or var() }, true
			end
			local func = node.safe and object_of(node, node.callee) or scheme(node.callee)
			local facts = (func.body or func).facts or {}
			if facts.makes_instance then
				return { make_instance(node) }, true
			elseif facts.asserts and node.args[1] and not (#node.args == 1 and gives_many(node.args[1])) then
				-- Its first argument passes as a condition, or it doesn't return.
				local type, yes = test(node.args[1])
				for declaration, refined in in_order(yes.types) do
					set_type(declaration, refined)
				end
				local others = { unpack(node.args, 2) }
				local results = pack_of(others)
				if others[1] then
					types.constrain(at(results, 1), types.form(func, #node.args).params[2], site("argument", others[1], { callee = "assert", position = 2 }))
				end
				table.insert(results, 1, (types.split(type, TRUTHY, site("value", node))))
				is_dead = is_dead or yes.is_dead or false
				return results, true
			end
			local name = text(node.callee)
			func = function_of(func, node, 0)
			local args = arguments(func, node.args, name)
			return call_with(func, args, node, node.callee, name), only_library(func, args)
		end
		function call(node)
			local results, stays = results_of(node)
			keep("results", node, results)
			if stays ~= true then
				lose_all(node, stays or "call")
				if stays ~= "library" then
					calls.count, calls.last = calls.count + 1, node
				end
			end
			return results
		end

		-- Expressions -----------------------------------------------------------------------------------------------------

		local ARITHMETIC = { ["+"] = true, ["-"] = true, ["*"] = true, ["/"] = true, ["%"] = true, ["^"] = true }
		local BITS = { ["&"] = true, ["|"] = true, ["~"] = true, ["<<"] = true, [">>"] = true, ["~>>"] = true }
		local ORDER = { ["<"] = true, [">"] = true, ["<="] = true, [">="] = true }

		local operands
		function operands(op, nodes, wanted, wants)
			local before = calls.count
			for _, node in ipairs(nodes) do
				types.constrain(expression(node), wanted, site("operand", node, { op = op, wants = wants }))
			end
			-- Those of `..` and of a loop are copied.
			if op ~= ".." and op ~= "for" and is_changed_since(nodes[1], before) then
				operands(op, { nodes[1] }, wanted, wants)
			end
		end

		local function binary(op, left, right)
			if ARITHMETIC[op] or BITS[op] then
				operands(op, { left, right }, NUMBER, "Number")
				return NUMBER
			elseif op == ".." then
				operands(op, { left, right }, TEXT, "String or Number")
				return STRING
			elseif ORDER[op] then
				operands(op, { left, right }, { kind = "ordered", level = state.level }, "Number or String")
				return BOOLEAN
			elseif op == "==" or op == "~=" then
				expression(left)
				expression(right)
				return BOOLEAN
			end
			error("no such operator: " .. op)
		end

		-- `x == nil`, `x.type == "key"` and `type(x) == "string"`: the node of x, the condition, and the tag's key
		local function comparison(node)
			local left, right = node.left, node.right
			if left.type == "Nil" or left.type == "String" then
				left, right = right, left
			end
			if right.type == "Nil" then
				return left, IS_NIL
			elseif right.type ~= "String" then
				return nil
			elseif left.type == "Index" and constant_key(left) ~= nil then
				return left.object, { kind = "field", key = constant_key(left), value = right.value }, constant_key(left)
			elseif left.type == "Call" and declarations[left.callee] == "type" and #left.args == 1 then
				return left.args[1], { kind = "type", name = right.value }
			end
		end

		-- The type of an expression, and what is known where it holds and where it doesn't. wanted?: see `expression`
		test = deep(function(node, wanted)
			local kind = node.type
			if kind == "Paren" then
				return test(node.expr, wanted)
			elseif kind == "True" or kind == "False" or kind == "Nil" then
				return expression(node), nothing_said(kind ~= "True"), nothing_said(kind == "True")
			elseif kind == "Name" or kind == "Index" then
				local type = expression(node)
				return type, refine(node, TRUTHY)
			elseif kind == "Unary" and node.op == "not" then
				local _, yes, no = test(node.operand)
				return BOOLEAN, no, yes
			elseif kind == "Binary" and (node.op == "==" or node.op == "~=") then
				local type = binary(node.op, node.left, node.right)
				local of, condition, tag = comparison(node)
				if not of then
					return type, nothing_said(), nothing_said()
				end
				local yes, no = refine(of, condition, tag)
				if node.op == "~=" then
					yes, no = no, yes
				end
				return type, yes, no
			elseif kind == "Binary" and node.op == "??" then
				local _, there = types.split(expression(node.left, wanted), IS_NIL, site("value", node.left))
				local right
				local ran = branch(refine(node.left, IS_NIL), function()
					right = expression(node.right, wanted)
				end)
				after(nothing_said(), ran, node)
				return ran.is_dead and there or join({ there, right }, node), nothing_said(), nothing_said()
			elseif kind == "Binary" and (node.op == "and" or node.op == "or") then
				local is_and = node.op == "and"
				local left, left_yes, left_no = test(node.left, not is_and and wanted or nil)
				local truthy, falsy = types.split(left, TRUTHY, site("value", node.left))
				local go_on, stop = left_yes, left_no
				if not is_and then
					go_on, stop = left_no, left_yes
				end
				local right, right_yes, right_no
				local ran = branch(go_on, function()
					right, right_yes, right_no = test(node.right, wanted)
				end)
				go_on = after(go_on, ran, node)
				local short = is_and and falsy or truthy
				local type = ran.is_dead and not is_dead and short or join({ short, right }, node)
				if ran.is_dead then
					right_yes, right_no = nothing_said(true), nothing_said(true)
				end
				if is_and then
					return type, both(go_on, right_yes), either(stop, both(go_on, right_no), node)
				end
				return type, either(stop, both(go_on, right_yes), node), both(go_on, right_no)
			end
			local type = expression(node, wanted)
			local passes = types.passes(types.instantiate(type), TRUTHY)
			return type, nothing_said(passes == false), nothing_said(passes == true)
		end)

		local expression_of = {
			Nil = function() return NIL end,
			True = function() return types.literal(true) end,
			False = function() return types.literal(false) end,
			String = function(node) return types.literal(node.value) end,
			Number = function(node)
				if node.suffix then
					report(node, messages.number(text(node), node.suffix))
				end
				return NUMBER
			end,
			Vararg = function() return optional(rest or NIL) end,
			Paren = function(node, wanted) return expression(node.expr, wanted) end,
			Function = function(node, wanted) return walk_function(node, nil, nil, wanted, literals) end,
			Table = table_literal,
			Name = function(node)
				local declaration = declarations[node]
				if type(declaration) == "string" then
					if not library.globals[declaration] then
						report(node, messages.unsupported(declaration, library.instead[declaration]))
					end
					return library.globals[declaration] or var()
				end
				local info, type = locals[declaration], env[declaration]
				if type and type.kind == "definition" then
					if type.definition then
						local own = state.use(type.definition)
						local wanted = stated[declaration]
						return wanted and not wanted.is_wrong and wanted or own
					end
					local message, help = messages.undefined_yet(node.name, true)
					report(node, message, help)
					return var()
				elseif info and info.is_unset and not assigned.has(info) then
					-- It is nil then, as every local without a value.
					types.constrain(NIL, type, site("value", declaration))
				elseif type and type.kind == "table" then
					at_site(site("use", node, { is_captured = type.frame ~= returns }), types.complete, type)
				end
				return info and info.is_ref and recall(paths.of(node), type) or type or var()
			end,
			Index = function(node)
				local object, key = object_of(node, node.object), constant_key(node)
				local path = paths.of(node)
				if key == nil then
					return recall(path, read_index(node, object))
				end
				return recall(path, read_field(object, key, site("field", node.object, { key = key, whole = node })))
			end,
			Binary = function(node, wanted)
				if node.op == "and" or node.op == "or" or node.op == "??" then
					return (test(node, wanted))
				end
				return binary(node.op, node.left, node.right)
			end,
			Unary = function(node)
				if node.op == "not" then
					test(node.operand)
					return BOOLEAN
				elseif node.op == "#" then
					operands("#", { node.operand }, WITH_LENGTH, "String or List")
					return NUMBER
				end
				operands(node.op, { node.operand }, NUMBER, "Number")
				return NUMBER
			end,
			Ternary = function(node, wanted)
				local _, yes, no = test(node.test)
				local list = {}
				for index, part in ipairs({ { yes, node.yes }, { no, node.no } }) do
					after(nothing_said(), branch(part[1], function()
						list[index] = expression(part[2], wanted)
					end), node)
				end
				return join(list, node)
			end,
			Chain = function(node)
				local kind = node.expr.type
				return (kind == "Call" or kind == "MethodCall") and at(call(node), 1)
					or optional(in_chain(node, function() return expression(node.expr) end))
			end,
		}
		expression_of.Call = function(node) return at(call(node), 1) end
		expression_of.MethodCall = expression_of.Call

		-- The type of an expression. A scheme stays one, for what gives it another name. wanted?: the type of the place that
		-- it is written at. Only literals ask for it, and what can hold one: bidirectional checking (Pierce, Turner 2000).
		scheme = deep(function(node, wanted)
			local type = expression_of[node.type](node, wanted)
			keep("types", node, type)
			return type
		end)
		function expression(node, wanted)
			return types.instantiate(scheme(node, wanted))
		end

		-- Functions -------------------------------------------------------------------------------------------------------

		-- One pack for all that a function returns on some of its paths.
		local function join_packs(packs)
			local count = 0
			for _, pack in ipairs(packs) do
				count = math.max(count, #pack)
			end
			-- With a rest, more can be there than have a place of their own.
			local results, sure, rests = {}, packs[1] and math.huge or 0, {}
			for _, pack in ipairs(packs) do
				sure = math.min(sure, types.sure(pack))
				if pack.rest then
					rests[#rests + 1] = pack.rest
				end
			end
			for index = 1, count do
				if #packs == 1 then
					results[index] = packs[1][index]
				else
					results[index] = var()
					for _, pack in ipairs(packs) do
						local where = pack.sites[index] or site("missing", pack.node)
						types.constrain(at(pack, index), results[index], where)
					end
				end
			end
			results.rest = rests[1]
			if rests[1] and #packs > 1 then
				-- Those that come after a rest of one path can be the values of another.
				results.rest = types.tail()
				for _, pack in ipairs(packs) do
					types.add_pack(results.rest, pack, count, site("value", pack.node), site("missing", pack.node))
				end
			end
			results.sure = sure
			return results
		end
		local function function_results(packs)
			local results, present = join_packs(packs), {}
			for _, pack in ipairs(packs) do
				if at(pack, 1) ~= NIL then
					present[#present + 1] = pack
				end
			end
			results.is_never = packs.is_never
			if #results > 1 and present[1] and #present < #packs then
				results.present = join_packs(present)
			end
			return results
		end

		-- Whether what a function returns is what the annotation at its top says. packs: what it returns on each path. inferred: function_results of those. func: the Function
		local function check_results(results, packs, inferred, func)
			local of = packs.of or func
			local name = of.type == "Id" and { type = "Name", name = of.name, from = of.from, to = of.to } or of
			local function compare(given, wanted)
				local whole = { kind = "function", params = {}, results = wanted }
				types.constrain({ kind = "function", params = {}, results = given, site = site("function", func) }, whole, site("is", name, { wanted = whole, gives = given }))
			end
			if #results == 0 and results.rest == types.UNKNOWN then
				-- `returns()`. What a function gives whose own type states no results may be handed on, so that `return go_on()` can stay a tail call.
				for _, pack in ipairs(packs) do
					for index = 1, #pack do
						types.constrain(pack[index], types.NONE, pack.sites[index] or site("value", pack.node))
					end
					if pack.rest then
						types.constrain(pack.rest, types.NONE, pack.sites.rest or site("value", pack.node))
					end
				end
			elseif not results.lines then
				compare(inferred, results)
			else
				for _, pack in ipairs(packs) do
					for _, case in ipairs(pack.cases or { pack }) do
						local line, is_unclear = lines.line_of(case, results.lines)
						-- What is left out at the end is nil, as in `return song`.
						for index = #case + 1, #case > 0 and not case.rest and line and #line or 0 do
							case[index], case.sites[index] = NIL, site("missing", case.node)
						end
						if line then
							compare(case, line)
						else
							local shown, nilable = {}, nil
							for index = 1, #results do
								local type = at(case, index)
								local value = case.node.values and case.node.values[index]
								local is_nil = types.passes(type, IS_NIL)
								shown[index] = is_nil and "Nil" or show(type)
								nilable = nilable or shown[index]:find("^Optional%(") and value and value.type == "Name" and value.name or nil
							end
							report(case.node, messages.no_line(shown, #case, is_unclear, nilable, show_returns(case)))
						end
					end
				end
			end
		end

		-- self?: the FunctionDecl of a method; self_type: what its `self` is. wanted?: the type that is expected of it.
		-- list?: where its parameters go to be checked, if not to `parameters`
		function walk_function(node, self, self_type, wanted, list)
			local func = { kind = "function", params = {}, results = {}, site = site("function", node) }
			-- What it calls isn't called where it is written.
			local count, last_call = calls.count, calls.last
			local outer_returns, outer_rest, outer_loop, outer_dead = returns, rest, loop, is_dead
			local outer_letters = letters
			letters = letters_of[node] or { names = {}, outer = letters }
			local goal = wanted and types.expected(wanted)
			for _, member in ipairs(goal and goal.kind == "union" and goal.members or {}) do
				goal = member.kind == "function" and member or goal
			end
			goal = goal and goal.kind == "function" and goal or nil
			func.made_for = goal and goal.declared and goal
			func.is_argument = is_argument[node]
			list = list or parameters
			local signature = signature_of(node, self, self_type)
			returns, loop, is_dead = { expected = signature and signature.type.results or goal and goal.results, of = found.functions[node], node = node }, nil, false
			if self then
				func.params[1] = self_type or var()
				env[self], locals[self].frame = func.params[1], returns
			end
			for index, param in ipairs(node.params) do
				local type = var()
				type.of = { node = param, name = param.name }
				func.params[#func.params + 1] = type
				env[param], locals[param].frame = type, returns
				local given = signature and signature.params[param] or goal and (goal.params[#func.params] or goal.params.rest)
				is_parameter[param] = given and "given" or true
				if given and given.is_wrong then
					types.give_up(type)
				elseif given then
					types.constrain(given, type, site("value", param))
				end
				list[#list + 1] = { type = type, name = param.name, node = param, func = node, visible = visible,
					is_known = given ~= nil and list == parameters }
			end
			rest = node.vararg and var() or nil
			func.params.rest = rest
			if rest and node ~= chunk_function then
				local given = signature and signature.params["..."] or goal and goal.params.rest
				if given then
					types.constrain(given, rest, site("value", node))
				end
				parameters[#parameters + 1] = { type = rest, name = "...", node = node, func = node, visible = visible,
					is_known = given ~= nil }
			end
			branch(nothing_said(), function()
				-- It runs at some other time.
				lose_all(node, "function")
				statements(node.body)
				if not is_dead and #returns > 0 then
					-- Its `end`.
					returns[#returns + 1] = { node = { from = node.to - 2, to = node.to }, sites = {} }
				elseif is_dead and #returns == 0 then
					func.facts, returns.is_never = { ends = true }, true
				end
			end)
			returns.is_left = true
			local inferred = function_results(returns)
			if signature and not signature.type.is_wrong then
				check_results(signature.type.results, returns, inferred, node)
			end
			-- What is asked of a function that says nothing of its results is what its body is checked against.
			local asked = not signature and goal and goal.results.lines and goal.results or nil
			if asked then
				check_results(asked, returns, inferred, node)
			end
			func.results = signature and signature.type.results or asked or inferred
			func.params = signature and signature.is_whole and signature.type.params or func.params
			-- A compiler has to know how many values there are, also those that nobody can use.
			keep("functions", node, #func.results == 0 and { kind = "function", params = func.params, results = inferred } or func)
			-- What is written as an argument is typed by its context.
			if node ~= chunk_function and not goal and not in_argument[node] then
				local parameters, has_results = {}, signature ~= nil
				for _, param in ipairs(unstated[node]) do
					if not stated[param] then parameters[#parameters + 1] = param.name end
				end
				if node.vararg and not unstated[node].has_rest then parameters[#parameters + 1] = "..." end
				if #parameters > 0 or not has_results then
					func.undeclared = { node = node, parameters = parameters, has_results = has_results, returns_nothing = #inferred == 0 and not inferred.rest }
				end
			end
			returns, rest, loop, is_dead = outer_returns, outer_rest, outer_loop, outer_dead
			letters = outer_letters
			calls.count, calls.last = count, last_call
			return func
		end

		-- The definition of a function, see definitions.lua. id?: the local that it is of. Its body is walked with the locals
		-- as they are now, wherever the program is by then.
		local function define_function(node, wanted, id, self, self_type)
			local own_env, own_visible = {}, visible
			local definition = { block = block, level = state.level, uses = {} }
			letters_of[node] = letters_of[node] or { names = {}, outer = letters }
			letters_of[node].level = state.level + 1
			if id then
				env[id].definition = definition
			end
			for declaration, type in pairs(env) do
				-- A function inside only sees a local that has a link if nothing ever assigns it, so that link stays.
				own_env[declaration] = declaration.is_path and type.kind ~= "lost" and type.kind ~= "lines"
					and { kind = "lost", node = node, rank = LIKELY["function"] } or type
			end
			function definition.walk(inner)
				definition.first = #parameters + 1
				local outer = { env, changes, is_dead, rest, loop, here, block, following, literals, visible }
				local outer_returns, level, where, inside, is_inner = returns, state.level, state.site, state.inside, state.is_inner
				-- Where it is used can be a branch, but it can be used again after that.
				local hidden = assigned.since(definition.block.mark)
				assigned.undo(definition.block.mark)
				env, changes, is_dead, rest, loop, here = own_env, { old = {}, order = {}, assigned = {} }, false, nil, nil, {}
				following, literals, visible, returns = nil, {}, own_visible, nil
				state.level, state.inside, state.is_inner = definition.level + 1, nil, false

				local failed = state.failed
				local type = walk_function(node, self, self_type, wanted)
				types.constrain(type, inner, site("value", node))
				definition.has_failed = state.failed > failed

				state.level, state.site, state.inside, state.is_inner = level, where, inside, is_inner
				env, changes, is_dead, rest, loop, here, block, following, literals, visible = unpack(outer, 1, 10)
				returns = outer_returns
				for _, one in ipairs(hidden) do
					assigned.add(one)
				end
				return type
			end
			function definition.complete()
				find_untyped(definition.first)
			end
			function definition.finish(scheme)
				for _, use in ipairs(definition.uses) do
					use(scheme)
				end
			end
			block.definitions[#block.definitions + 1] = definition
			return definition
		end
		local function define_local(id, node, wanted, given)
			stated[id] = given
			if not locals[id].is_late then
				set_type(id, { kind = "definition" })
			end
			define_function(node, wanted, id)
		end

		-- What defines the function that an expression names, if it isn't checked yet; or nil.
		local function definition_of(node)
			local type = node.type == "Name" and env[declarations[node]]
			if type then
				return type.kind == "definition" and type.definition or nil
			elseif node.type == "Index" and constant_key(node) ~= nil then
				local object = locals[declarations[node.object]] and env[declarations[node.object]]
				local entry = object and object.kind == "table" and object.fields[constant_key(node)]
				return entry and entry.definition or nil
			end
		end

		-- What the signature of the function that an expression names says, or nil.
		local function stated_of(node)
			if node.type == "Name" then
				return stated[declarations[node]]
			end
			return object_type(node.object).fields[constant_key(node)].stated
		end

		-- Whether what an annotation is about is declared, and set if it is a field of a table that this file makes.
		local function is_there(node)
			local object = node.type == "Index" and env[declarations[node.object]]
			if object and object.open and constant_key(node) ~= nil then
				return object.fields[constant_key(node)] ~= nil
			end
			return node.type ~= "Name" or declarations[node] ~= nil
		end

		-- Statements ------------------------------------------------------------------------------------------------------

		-- value?: the node that the type is of, so that an error can say where a nil comes from; nil for `local x`
		local function declare(id, type, value)
			local info = locals[id]
			if type.kind == "union" and value then
				type = from_here(type, value)
			end
			if info.is_late then
				set_type(id, { kind = "definition" })
			elseif info.is_ref then
				env[id] = var()
				keep_held(id, env[id])
				info.frame, info.is_unset = returns, not value
				if value then
					types.constrain(type, env[id], site("value", value))
				end
			else
				set_type(id, type)
				if value then
					came_from(id, type, value)
				end
				if type.kind == "table" and type.open and not type.label and not type.closed then
					type.label, type.later = id.name, found.later[id] or type.later
					-- The type with the name of an interface is the one of its implementations.
					if not found.interfaces.tables[id] then own_types[id.name] = type end
					keep("tables", id, type)
				end
			end
		end

		-- The type that an annotation right behind this statement gives to a local or a field, or nil. func?: the Function
		-- that it gets, which can also begin with that annotation. is_definition: that is all it ever gets
		-- Second: what it is for calls, where its letters are what each one decides. self?, self_type?: as walk_function takes them
		local function type_behind(node, func, is_definition, self, self_type)
			local signature = func and signature_of(func, self, self_type, is_definition)
			if signature and signature.is_whole then
				if kept then
					kept.signed[func] = signature.type
					kept.signed[locals[node] and node or func] = signature.type
				end
				return signature.type, signature.generic
			end
			local wanted = declarations[node] or locals[node] and node or text(node):gsub(":", ".")
			for _, annotation in ipairs({ func and func.body[1] or following, following }) do
				for _, statement in ipairs(annotation.type == "Annotation" and annotation.statements or {}) do
					local target = statement.type == "CallStatement" and statement.call.args and statement.call.args[1]
					-- A method is written with a dot there.
					if target and (declarations[target] or text(target)) == wanted then
						local of, type, generic = stated_type(statement, is_definition and func)
						if of then
							return type, generic
						end
					end
				end
			end
		end

		-- M in `M.k = v`, if it is a table that is made in this function and branch, so that this runs once for each.
		local function made_here(node)
			if node.type ~= "Index" or constant_key(node) == nil or node.object.type ~= "Name" then
				return nil
			end
			local object = object_type(node.object)
			return object.kind == "table" and object.branch == here and not object.is_map and object
		end

		-- heads: { declaration, type }[]: the type that each local which the loop assigns has at the start of a round
		local function loop_over(node, run)
			local heads, outer = {}, loop
			-- The end of a round can change what was tested before the loop.
			lose_all(node, "loop")
			for _, declaration in ipairs(found.assigned[node]) do
				if env[declaration] and not locals[declaration].is_ref then
					local head = var()
					types.constrain(env[declaration], head, origin(declaration, env[declaration], node))
					set_type(declaration, head, true)
					unlink(declaration)
					heads[#heads + 1] = { declaration = declaration, type = head }
				end
			end
			loop = { heads = heads, exits = {}, added = {}, causes = {}, mark = assigned.mark(), node = node }
			run()
			assigned.meet(loop.added)
			if #loop.exits == 0 then
				is_dead = true
			end
			for index, head in ipairs(heads) do
				local list = {}
				for position, exit in ipairs(loop.exits) do
					list[position] = exit[index]
				end
				set_type(head.declaration, meet(list, #loop.exits, node, head.declaration), true)
			end
			local causes = loop.causes
			loop = outer
			for path, lost in in_order(causes) do
				give_cause(path, lost)
			end
		end
		-- The next round, or the end of the loop, gets the locals as they are here, or as `said`.
		local function go_round(said)
			for _, head in ipairs(is_dead and {} or loop.heads) do
				local type = said and said.types[head.declaration] or env[head.declaration]
				types.constrain(type, head.type, origin(head.declaration, type, loop.node))
			end
		end
		local function leave(said)
			if is_dead or said and said.is_dead then
				return
			end
			local exit = {}
			for index, head in ipairs(loop.heads) do
				exit[index] = said and said.types[head.declaration] or env[head.declaration]
			end
			loop.exits[#loop.exits + 1] = exit
			loop.added[#loop.added + 1] = assigned.since(loop.mark)
		end

		local statement_of = {}

		function statement_of.Local(node)
			local values = node.values
			if #node.names == 1 and #values == 1 then
				local id, value = node.names[1], values[1]
				if value.type == "Function" and locals[id].count == 0 then
					define_local(id, value, type_behind(id, value, true))
					return
				elseif value.type == "Call" and required[value] then
					local type, other = require_file(required[value], value, found.fields_read[value])
					modules[id] = other
					keep("modules", id, other.path)
					declare(id, type)
					return
				end
			end
			local pack = pack_of(values, function(index)
				return node.names[index] and type_behind(node.names[index])
			end, true)
			for index, id in ipairs(node.names) do
				declare(id, at(pack, index), values[index] or values[#values])
			end
			if pack.lines then
				local ids = {}
				for place = 1, #pack.lines[1] do
					ids[place] = node.names[pack.before_lines + place] or false
				end
				link(ids, pack.lines)
			end
		end

		function statement_of.LocalFunction(node)
			local id = node.name
			local wanted, generic = type_behind(id, node.func, not locals[id].is_ref)
			if locals[id].is_ref then
				env[id] = var()
				types.constrain(walk_function(node.func, nil, nil, wanted), env[id], site("value", id))
				return
			end
			define_local(id, node.func, wanted, generic)
		end

		-- Whether a statement assigns to a member of an interface. What that gets can be a key, but not be called: it has no body.
		local function declares_interface_member(node, target)
			local interface_local = target.type == "Index" and target.object.type == "Name" and declarations[target.object]
			if not interface_local or not found.interfaces.tables[interface_local] then return false end
			local object, key = made_here(target), constant_key(target)
			if not found.interfaces.member_statements[node] or not object then
				report(node, messages.interface_member(text(target)))
			elseif not object.fields[key] then
				define(object, key, types.provided.InterfaceMember, target)
			end
			return true
		end

		function statement_of.FunctionDecl(node)
			local target = node.target
			if declares_interface_member(node, target) then return end
			local object, key = made_here(target), target.type == "Index" and constant_key(target)
			local entry = object and object.fields[key]
			local is_late = (locals[declarations[target]] or {}).is_late
			local is_definition = is_late or object and not (entry and entry.set)
			local self_type = node.method and object_type(target.object) or nil
			self_type = self_type and self_type.instances or self_type
			local given, generic = type_behind(target, node.func, is_definition, node.method and node or nil, self_type)
			local wanted = given or not node.method and expected_at(target) or nil
			if target.type == "Name" then
				if is_late then
					define_local(declarations[target], node.func, wanted, generic)
				else
					assign(target, walk_function(node.func, nil, nil, wanted), node)
				end
				return
			end
			if self_type and readonly.mode then
				-- What its annotation says of `self`, or else that it isn't changed.
				local own = given and given.kind == "function" and given.params[1]
				is_parameter[node] = own and "given" or true
				local signature = signature_of(node.func, node, self_type, is_definition)
				local first = not signature and node.func.body[1] or nil
				for _, statement in ipairs(first and first.type == "Annotation" and first.statements or {}) do
					local call_node = statement.type == "CallStatement" and statement.call
					local of = call_node and call_node.args and call_node.args[1]
					if of and of.type == "Name" and declarations[of] == node then
						own = select(2, stated_type(statement)) or own
					end
				end
				self_type = own and own.kind == "table" and (own.view_of or own) == self_type and own
					-- Without an annotation it is inferred, as the parameters of any function are.
					or types.view(self_type, readonly.new_place())
			end
			if is_definition then
				define(object, key, define_function(node.func, wanted, nil, node.method and node, self_type), target, generic)
			else
				assign(target, walk_function(node.func, node.method and node, self_type, wanted), target)
			end
		end

		local function assign_all(node)
			local targets, values = node.targets, node.values
			for _, target in ipairs(targets) do
				if declares_interface_member(node, target) then return end
			end
			if #targets == 1 and #values == 1 then
				local target, value = targets[1], values[1]
				local object = made_here(target)
				local key = target.type == "Index" and constant_key(target)
				local is_late = (locals[declarations[target]] or {}).is_late
				local given, generic = type_behind(target, value.type == "Function" and value, is_late or object and not object.fields[key])
				if object and key == "__index" and value.type == "Name" and object_type(value) == object
					and not object.instances then
					make_class(object)
					return
				elseif is_late then
					define_local(declarations[target], value, given, generic)
					return
				elseif object and value.type == "Function" and not object.fields[key] then
					define(object, key, define_function(value, given), target, generic)
					return
				elseif object and not object.fields[key] and definition_of(value) then
					-- What its own signature promises holds under the new name, too. Its real type is only more exact as long as nothing is readonly.
					define(object, key, definition_of(value), target, generic or readonly.mode and stated_of(value) or nil)
					return
				elseif object and not object.fields[key] and is_path(value) then
					local type = scheme(value)
					if type.kind == "poly" or type.kind == "function" then
						define(object, key, type, target, given)
						return
					end
				end
			end
			local wanted, places = {}, {}
			for index, target in ipairs(targets) do
				wanted[index] = type_behind(target) or HAS_CONTEXT[values[index] and values[index].type] and expected_at(target) or nil
				places[index] = place_of(target)
			end
			local pack = pack_of(values, function(index) return wanted[index] end)
			store_all(places, function(index)
				return at(pack, index), values[index] or values[#values]
			end)
			if pack.lines then
				local ids, is_there = {}, {}
				for index, target in ipairs(targets) do
					local id = target.type == "Name" and declarations[target] or nil
					-- Of two that are the same, the first one counts, as it is stored last.
					if index > pack.before_lines then
						ids[index - pack.before_lines] = id and not is_there[id] and id or false
					end
					is_there[id or NONE] = true
				end
				for place = #ids + 1, #pack.lines[1] do
					ids[place] = false
				end
				link(ids, pack.lines)
			end
		end

		function statement_of.Assign(node)
			-- After `?.`, nothing happens if there is no object. Such a target is the only one.
			if node.targets[1].type == "Chain" then
				in_chain(node, function() assign_all(node) end)
			else
				assign_all(node)
			end
		end

		function statement_of.CompoundAssign(node)
			local target = node.target
			if target.type == "Chain" then
				return in_chain(node, function()
					statement_of.CompoundAssign({ target = target.expr, op = node.op, value = node.value })
				end)
			end
			local place = place_of(target)
			local type = binary(node.op:gsub("=$", ""), target, node.value)
			store_all({ place }, function() return type, node.value end)
		end

		function statement_of.CallStatement(node)
			call(node.call)
		end

		function statement_of.Do(node)
			statements(node.body)
		end

		function statement_of.If(node)
			local otherwise, branches, falls_through = nothing_said(), {}, false
			for _, clause in ipairs(node.clauses) do
				local yes, no
				otherwise = after(otherwise, branch(otherwise, function()
					yes, no = select(2, test(clause.test))
				end), clause.test)
				local ran = branch(both(otherwise, yes), function()
					statements(clause.body)
				end)
				falls_through = falls_through or not ran.is_dead
				branches[#branches + 1] = ran
				otherwise = both(otherwise, no)
			end
			local tag = otherwise.tag
			local left = tag and (otherwise.types[tag.declaration] or env[tag.declaration])
			if left and left.kind ~= "lost" and falls_through and not node.orelse and not otherwise.is_dead then
				types.constrain(left, { kind = "handled", key = tag.key },
					site("handled", node, { of = tag.of }))
			end
			for declaration, type in in_order(node.orelse and {} or otherwise.types) do
				-- The tests leave no value that it could have, so one of the branches runs.
				if type.is_settled and #type.lower == 0 then
					types.constrain(type, { kind = "handled", is_impossible = true },
						site("handled", node, { of = tag and tag.of or declaration.name or "it" }))
					otherwise.is_dead = true
				end
			end
			branches[#branches + 1] = branch(otherwise, function()
				statements(node.orelse or {})
			end)
			merge(branches, node)
		end

		function statement_of.While(node)
			loop_over(node, function()
				local _, yes, no = test(node.test)
				branch(yes, function()
					statements(node.body)
					go_round()
				end)
				leave(no)
			end)
		end

		-- Before the test of a `repeat`: each `continue` in its body is a path that gets here.
		local function meet_continues(node)
			local continues = loop.continues
			if #continues == 0 then
				return
			end
			local branches = { { types = {}, order = {}, assigned = {}, is_dead = is_dead, added = assigned.since(loop.mark) } }
			for _, one in ipairs(continues) do
				for declaration, type in in_order(env) do
					local earlier = one.types[declaration]
					if type.kind == "definition" then
						if earlier and earlier ~= type and type.definition then
							set_type(declaration, { kind = "definition" })
						end
						one.types[declaration] = nil
					elseif earlier ~= type and (earlier or declaration.is_path) then
						one.types[declaration] = earlier or { kind = "lost", rank = math.huge }
						one.order[#one.order + 1], one.assigned[declaration] = declaration, true
					end
				end
				branches[#branches + 1] = one
			end
			assigned.undo(loop.mark)
			is_dead = false
			merge(branches, node)
		end

		function statement_of.Repeat(node)
			loop_over(node, function()
				loop.continues = {}
				branch(nothing_said(), function()
					statements(node.body, function()
						meet_continues(node)
						local _, yes, no = test(node.test)
						leave(yes)
						if not no.is_dead then
							go_round(no)
						end
					end)
				end)
			end)
		end

		function statement_of.NumericFor(node)
			operands("for", { node.start, node.limit, node.step }, NUMBER, "Number")
			loop_over(node, function()
				branch(nothing_said(), function()
					declare(node.var, NUMBER, node.var)
					statements(node.body)
					go_round()
				end)
				leave()
			end)
		end

		function statement_of.GenericFor(node)
			local pack = pack_of(node.values)
			local results = {}
			for index = 1, #node.vars do
				results[index] = var()
			end
			local iterator, control = at(pack, 1), var()
			types.constrain(at(pack, 3), control, site("value", node.values[#node.values]))
			-- The loop ends when the first one is nil.
			local function present(result, where)
				return select(2, types.split(result, IS_NIL, where))
			end
			types.constrain(present(results[1], site("value", node.values[1])), control, site("value", node.values[1]))
			local where = site("call", node.values[1], { callee = text(node.values[1]) })
			local sites = { rest = where }
			for index = 1, 2 do
				sites[index] = site("value", node.values[index + 1] or node.values[#node.values],
					{ is_missing = not pack[index + 1] and not pack.rest })
			end
			types.constrain(iterator, { kind = "function", params = { at(pack, 2), control }, results = results, sites = sites,
				direct = where, is_loop = true }, where)
			loop_over(node, function()
				branch(nothing_said(), function()
					for index, id in ipairs(node.vars) do
						declare(id, index == 1 and present(results[1], site("value", id)) or results[index], id)
					end
					statements(node.body)
					go_round()
				end)
				leave()
			end)
		end

		-- The values of a `return` for each line that they can be of, where they come from a call or from locals that were linked: then each has to be one of ours.
		local function cases_of(pack, values)
			local list, places = pack.lines, {}
			for place = 1, list and #list[1] or 0 do
				places[pack.before_lines + place] = place
			end
			for index, value in ipairs(list and {} or values) do
				local found = value.type == "Name" and locals[declarations[value]] and link_of(declarations[value])
				if found and (not list or found.lines == list) then
					list = found.lines
					for place, id in ipairs(found.ids) do
						places[index] = id == declarations[value] and place or places[index]
					end
				end
			end
			local cases = {}
			for number, line in ipairs(list or {}) do
				local own = { sites = pack.sites, node = pack.node, rest = pack.rest, sure = pack.sure }
				for index = 1, #pack do
					own[index] = places[index] and line[places[index]] or pack[index]
				end
				cases[number] = own
			end
			return #cases > 0 and cases or { pack }
		end

		function statement_of.Return(node)
			local expected = returns.expected
			local pack = pack_of(node.values, expected and function(index)
				return expected[index] or expected.rest
			end)
			pack.node = node
			for index, value in ipairs(node.values) do
				if value.type == "Table" and returns.of then
					pack[index].returned_by = text(returns.of):gsub(":", ".")
				end
			end
			if not is_dead then
				returns[#returns + 1] = pack
				pack.cases = expected and expected.lines and cases_of(pack, node.values)
			end
			is_dead = true
		end
		function statement_of.Break()
			leave()
			is_dead = true
		end
		function statement_of.Continue()
			if not loop.continues then
				go_round()
			elseif not is_dead then
				local now = {}
				for declaration, type in pairs(env) do
					-- A function that is assigned further down isn't there yet.
					now[declaration] = type.kind == "definition" and not type.definition and { kind = "definition" } or type
				end
				loop.continues[#loop.continues + 1] = { types = now, order = {}, assigned = {}, added = assigned.since(loop.mark) }
			end
			is_dead = true
		end
		function statement_of.Goto(node)
			report(node, messages.go_to())
		end
		function statement_of.Label() end

		-- Annotations -----------------------------------------------------------------------------------------------------

		local function type_named(name_node)
			local value, outer = found.declared_types[name_node], letters
			local outer_purpose = purpose
			letters, purpose = { names = {} }, "declaration"
			if not declared[name_node] and value.type == "FunctionDecl" then
				declared[name_node] = declare_constructor(name_node.name, value, function(begun)
					declared[name_node], begun.file = begun, file.path
					begun.is_interface = found.interfaces.tables[name_node] and true or nil
					for index, id in ipairs(value.func.params) do
						type_params[id] = begun.params[index]
					end
				end) or types.wrong()
			elseif not declared[name_node] then
				declared[name_node] = declare_type(name_node.name, value, function(begun)
					declared[name_node], begun.file = begun, file.path
					begun.is_interface = found.interfaces.tables[name_node] and true or nil
				end)
			end
			letters, purpose = outer, outer_purpose
			return declared[name_node]
		end

		if kept then
			kept.type_of = type_named
		end

		local function resolve_for(what, read, ...)
			local before = purpose
			purpose = what
			local result = read(...)
			purpose = before
			return result
		end
		-- What a letter that nothing declares stands for here, or nil.
		local function letter(node)
			local scope = letters
			while scope do
				if scope.names[node.name] then
					return scope.names[node.name]
				end
				scope = scope.outer
			end
			if letters.level then
				letters.names[node.name] = types.param(node.name, letters.level)
			end
			return letters.names[node.name]
		end

		-- The type that a name stands for, or with is_constructor whether it is one that annotations have by themselves.
		-- is_called: it has types in parentheses
		local function named(node, is_constructor, is_called)
			local declaration = declarations[node]
			if is_constructor then
				return type(declaration) == "string"
			elseif node.type == "Index" then
				local other = node.object.type == "Name" and modules[declarations[node.object]]
				local type = other and other.type_named(node.key.value)
				if not type then
					mistakes = mistakes + 1
					report(node, messages.unknown_type(text(node)))
				end
				return type
			end
			if found.declared_types[declaration] then
				return type_named(declaration)
			elseif type_params[declaration] then
				return type_params[declaration]
			elseif not declaration and node.name:find("^%u%d?$") then
				local param = letter(node)
				if not param then
					mistakes = mistakes + 1
					letters.refused = letters.refused or {}
					if not letters.refused[node.name] then
						letters.refused[node.name] = true
						report(node, messages.letter_outside(node.name))
					end
				end
				return param
			end
			local type, hides = aliases[declaration] or env[declaration], WORDS[node.name] and locals[declaration]
			if type and not (hides and is_called) and (aliases[declaration] or type.kind == "table" and type.open) then
				return type.instances or type
			end
			mistakes = mistakes + 1
			if declaration then
				local message, help = messages[hides and "hidden_type" or "value_as_type"](node.name)
				report(node, message, help, hides and declaration, messages.label.defined)
			end
		end
		resolve, declare_type, function_type, declare_constructor, results_type = annotations(named, function(node, message, help)
			mistakes = mistakes + 1
			report(node, message, help)
		end, text, function(node, context)
			local is_local = purpose == "local" or purpose == "given"
			if is_local and context == "" then
				return readonly.new_place(nil, purpose == "local")
			elseif not is_local and readonly.mode == "check" then
				return readonly.ALWAYS
			end
			-- What a local can be used for is what is in it can be, which is inferred. So is what a parameter can be, where its function's signature says what it gets.
			return readonly.new_place({ path = file.path, from = node.from, to = node.to, context = purpose .. (context ~= "" and "/" .. context or ""), is_inferred = is_local })
		end)

		-- What the annotation at the top of a function says of it, if that has a `returns`; or nil. is_definition: as type_behind has it. self?, self_type?: as walk_function takes them
		--   { type, generic, params = { [Id, the FunctionDecl for `self`, or "..."] = type }, is_whole }
		--   generic: the type for calls, where its letters are what each one decides. is_whole: all parameters are stated
		function signature_of(func, self, self_type, is_definition)
			if signatures[func] ~= nil then
				return signatures[func] or nil
			end
			signatures[func] = false
			local first, says, calls = func.body[1], {}, {}
			-- Several parameters can have the name `_`: each `is(_, ...)` is of the next one. unsaid: those that none was of yet
			local unsaid = { unpack(func.params) }
			unstated[func] = unsaid
			if func == chunk_function or not first or first.type ~= "Annotation" then
				return nil
			end
			for _, statement in ipairs(first.statements) do
				local node = statement.type == "CallStatement" and statement.call
				local name, args = node and node.callee and node.callee.name, node and node.args
				if name == "returns" then
					calls[#calls + 1], in_signature[node] = node, true
				elseif name == "is" and #args == 2 then
					local of = args[1].type == "Vararg" and "..." or args[1].type == "Name" and declarations[args[1]]
					for index, id in ipairs(args[1].type == "Name" and unsaid or {}) do
						if id.name == args[1].name then
							of = table.remove(unsaid, index)
							break
						end
					end
					says[of or NONE] = says[of or NONE] or args[2]
					unsaid.has_rest = unsaid.has_rest or of == "..."
					in_signature[node] = of
				end
			end
			if #calls == 0 then
				return nil
			end
			local outer, before = letters, mistakes
			if is_definition then
				letters = letters_of[func] or { names = {}, outer = letters, level = state.level + 1 }
				letters_of[func] = letters
			end
			local made = { params = {}, is_whole = true }
			local type = { kind = "function", params = { is_stated = true, is_partial = true } }
			local function param(of)
				local count = mistakes
				made.params[of] = says[of] and resolve_for("function/parameter", resolve, says[of]) or nil
				excused[of] = excused[of] or mistakes > count
				made.is_whole = made.is_whole and says[of] ~= nil
				return made.params[of]
			end
			if self then
				-- A signature that doesn't mention `self` says that it isn't changed, as one that is about it without `Mutable` does.
				local own = says[self] and param(self) or readonly.mode and types.view(self_type, readonly.mode == "check" and readonly.ALWAYS
					or readonly.new_place({ path = file.path, from = calls[1].from, to = calls[1].to, context = "function/self" })) or self_type
				type.params[1], made.params[self] = own, own
			end
			for _, id in ipairs(func.params) do
				type.params[#type.params + 1] = param(id) or types.TOP
			end
			type.params.rest = func.vararg and param("...") or nil
			type.results = resolve_for("function", results_type, calls)
			type.is_wrong = mistakes > before or nil
			made.type, made.generic = type, type
			local own = letters
			letters = outer
			if is_definition and next(own.names) and not type.is_wrong then
				made.generic = types.generalize({ type }, own.level - 1)[1]
			end
			signatures[func] = made
			return made
		end

		-- The type that an `is` or `is_function` states, and for what; or nil if the statement isn't one. Third: what it is
		-- outside of the function that it is of. func?: that one, if it is a definition
		function stated_type(statement, func)
			local node = statement.type == "CallStatement" and statement.call
			local name, args = node and node.callee and node.callee.name, node and node.args
			local before = mistakes
			if not (name == "is_function" and #args >= 3 or (name == "is" or name == "is_whole") and #args == 2) then
				return nil
			elseif not resolved[node] then
				local outer = letters
				if func or definition_of(args[1]) then
					letters = { names = {}, outer = letters, level = state.level + 1 }
					letters_of[node] = letters
				end
				local id = args[1].type == "Name" and declarations[args[1]]
				local what = name == "is_function" and "function" or args[1].type == "Index" and "is field"
					or is_parameter[id] and (is_parameter[id] == "given" and "given" or "is parameter") or "local"
				resolved[node] = name ~= "is_function" and resolve_for(what, resolve, args[2])
					or resolve_for(what, function_type, unpack(args, 2))
				letters = outer
			end
			if func then
				letters_of[func] = letters_of[node]
			end
			if mistakes > before then
				-- What a wrong annotation meant to say isn't asked for once more.
				excused[declarations[args[1]] or NONE] = true
				if resolved[node].kind == "function" then
					resolved[node].is_wrong = true
				end
			end
			local type, own = resolved[node], letters_of[node]
			if own and next(own.names) and not type.is_wrong then
				own.generic = own.generic or types.generalize({ type }, own.level - 1)[1]
				return args[1], type, own.generic
			end
			return args[1], type, type
		end

		-- The names of the types that other files can write. for_this_file: those that this file can
		function file.type_names(for_this_file)
			local list = {}
			for word in pairs(for_this_file and WORDS or {}) do
				list[#list + 1] = word
			end
			for name_node in in_order(found.declared_types) do
				list[#list + 1] = name_node.name
			end
			for name, type in in_order(own_types) do
				list[#list + 1] = type.instances and name or nil
			end
			return list
		end

		-- Those that are found by their names, but that no message proposes.
		function file.other_names()
			local list = {}
			for name, type in in_order(own_types) do
				list[#list + 1] = not type.instances and name or nil
			end
			return list
		end

		function file.type_named(name)
			for name_node in in_order(found.declared_types) do
				if name_node.name == name then
					return type_named(name_node)
				end
			end
			local type = own_types[name]
			return type and (type.instances or type)
		end

		-- is(x, T)
		-- call_node?: the `is_function` that says it
		local function state_type(node, wanted, call_node)
			local where = site("is", node, { wanted = wanted })
			if node.type == "Vararg" and rest and returns.node ~= chunk_function then
				types.constrain(rest, wanted, where)
				return
			end
			local declaration = node.type == "Name" and declarations[node]
			local definition, root = definition_of(node), node
			while root.type == "Index" do
				root = root.object
			end
			if not locals[declaration] and node.type ~= "Index" or found.declared_types[declarations[root]] then
				report(node, messages.is_target())
			elseif definition then
				local entry = node.type == "Index" and object_type(node.object).fields[constant_key(node)]
				if not (entry and entry.stated or stated[declaration] or wanted.is_wrong) then
					report(node, messages.type_too_far(text(node)))
				end
				when_done(definition, function(type)
					local level, own = state.level, letters_of[call_node]
					-- What is wrong with its letters is already an error in the body.
					if not (own and next(own.names) and definition.has_failed) then
						state.level = own and math.max(level, own.level) or level
						types.constrain(type, wanted, where)
						state.level = level
					end
				end)
			elseif node.type == "Name" and env[declaration].kind == "definition" then
				-- Its function comes further down.
				report(node, messages.type_too_far(text(node)))
			elseif node.type == "Index" or locals[declaration].is_ref then
				local type = expression(node)
				local object = node.type == "Index" and object_type(node.object)
				local entry = object and object.kind == "table" and object.fields[constant_key(node) or NONE]
				if not object then
					type = env[declaration]
				elseif entry and object.open then
					entry.is_unread, entry.declared_as = nil, wanted
					type = entry.own or entry.value or entry.get
				end
				-- It holds for all that is ever assigned, and not only for what is there now.
				types.constrain(type, wanted, where)
				-- A definition can't be assigned.
				if not entry or entry.set then
					assign(node, wanted, node)
				end
			else
				local type = env[declaration]
				if type.kind == "table" and type.open and not (type.class or type.instances or type.completed or type.closed) then
					local goal = wanted.kind == "union" and types.case_of(wanted, function(key)
						return type.fields[key] and type.fields[key].tag
					end) or wanted
					if goal.kind == "table" and goal.declared then
						types.bind(type, goal, where)
					end
				end
				-- What a parameter is said to be is demanded of the callers.
				types.constrain(type, in_signature[call_node] and wanted or types.stored(wanted), where)
				stated[declaration] = wanted
				set_type(declaration, wanted.kind == "union" and from_here(wanted, node) or wanted, true)
			end
		end

		-- is_whole(x, T): is(x, T), and the literal names all fields, also those that can be nil.
		local function state_whole(node, wanted)
			local info = node.type == "Name" and locals[declarations[node]]
			local value = info and info.value
			if wanted.is_wrong then
				return
			elseif not value or value.type ~= "Table" or wanted.kind ~= "table" or not wanted.order then
				report(node, messages.whole_target())
				return
			end
			local named = {}
			for _, item in ipairs(value.items) do
				if item.key and item.key.type == "String" then named[item.key.value] = true end
			end
			-- A required one that is missing is an error of `is` already.
			local unsaid = {}
			for _, key in ipairs(wanted.order) do
				if not named[key] and wanted.fields[key].get and wanted.fields[key].get.base then unsaid[#unsaid + 1] = key end
			end
			if #unsaid > 0 then report(value, messages.unsaid_fields(unsaid, show(wanted))) end
		end

		-- extends(A, B)
		local function state_extends(node)
			local before = mistakes
			-- What is said of `Setting(T)` holds for any T, so it is checked with one that nothing is known of.
			local outer = letters
			local own = { names = {}, level = state.level + 1 }
			letters = own
			local lower = resolve_for("extends", resolve, node.args[1], true)
			own.level = nil
			local upper = resolve_for("extends", resolve, node.args[2], true)
			letters = outer
			if mistakes > before or lower.is_wrong or upper.is_wrong then
				return
			elseif lower.kind == "prim" and upper.kind == "prim" and lower.plain ~= upper.plain then
				report(node, messages.extends_plain(show(lower), lower.plain, show(upper), upper.plain))
				return
			elseif lower.declared and upper.declared and lower.kind ~= upper.kind then
				report(node, messages.extends_kinds(show(lower), show(upper), lower.kind == "function"))
				return
			elseif lower.kind ~= upper.kind or not (lower.declared or lower.open) or not (upper.declared or upper.kind == "prim")
				or node.args[1].type == "Table" or node.args[2].type == "Table" then
				report(node, messages.extends_target())
				return
			end
			local params, seen = {}, {}
			for index, arg in ipairs(lower.args or {}) do
				if arg.kind ~= "param" or seen[arg] then
					report(node.args[1], messages.extends_letters(show(lower)))
					return
				end
				params[arg], seen[arg] = lower.constructor.params[index], true
			end
			local as_upper = types.as_parent(lower, upper)
			if as_upper and as_upper ~= upper then
				report(node, messages.extends_twice(text(node.args[1]), show(as_upper)))
				return
			elseif types.as_parent(upper, lower) then
				report(node, messages.circular_extends(text(node.args[1]), text(node.args[2])))
				return
			end
			-- It counts in itself, too, as a method of A can give an A where B has one that gives a B.
			local extended, parent = lower.constructor or lower, lower.args and types.with_params(upper, params) or upper
			if lower.args then
				local is_finite, use = types.add_parent(extended, parent, file.path)
				if not is_finite then
					report(node, messages.growing_type(lower.name, show(use)))
					return
				end
			else
				types.extend(lower, upper, file.path)
			end
			if extended.file ~= file.path then
				state.extended[#state.extended + 1] = { type = extended, parent = parent }
			end
			if upper.kind == "function" then
				local reason = reason_of(types.unnamed(lower), upper)
				if reason.difference then
					report(node, messages.extended_function(show(lower), show(upper), reason.difference))
				elseif not types.fits(types.unnamed(lower), types.unnamed(upper), site("value", node.args[1])) then
					-- A part of them is a table of this file.
					report(node, messages.extended_function(show(lower), show(upper), { part = "other" }))
				end
			end
			for _, key in ipairs(upper.order or {}) do
				local wanted = upper.fields[key]
				if wanted.is_method then
					local func = wanted.get
					local params = { types.view(lower, wanted.self_label), unpack(func.params, 2) }
					params.rest, params.is_partial, params.is_stated = func.params.rest, func.params.is_partial, true
					wanted = { is_method = true, get = { kind = "function", params = params, results = func.results } }
				end
				types.constrain(lower, types.demand(key, wanted), site("field", node.args[1],
					{ key = key, extended = upper, wanted = wanted.get }))
			end
		end

		function statement_of.Annotation(node)
			for _, statement in ipairs(node.statements) do
				local kind = statement.type
				local call_node = kind == "CallStatement" and statement.call
				local name = call_node and call_node.callee and call_node.callee.name
				-- Where there is no function yet, that is the mistake, and not its letters.
				letters.refused = (name == "is_function" or name == "is" or name == "is_whole") and call_node.args[1] and not is_there(call_node.args[1]) and ALL
					or nil
				local of, type = stated_type(statement)
				local param = in_signature[call_node or NONE]
				if of and of.type == "Name" and locals[param] and param ~= declarations[of] then
					-- Another parameter of that name hides it, so nothing in the body is about it.
				elseif of then
					if kept then
						kept.says[#kept.says + 1] = { statement = statement, of = of, type = type }
					end
					state_type(of, type, call_node)
					if name == "is_whole" then state_whole(of, type) end
				elseif found.interfaces.annotation_calls[call_node or NONE] then
					-- Read by declared_interfaces.lua.
				elseif name == "is_interface" or name == "is_interface_field" then
					report(statement, messages[name == "is_interface" and "interface_target" or "interface_field_target"]())
				elseif name == "is_data_type" then
					local data_type = #call_node.args == 1 and call_node.args[1].type == "Name" and declarations[call_node.args[1]]
					if not found.declared_types[data_type] or found.interfaces.tables[data_type] then
						report(statement, messages.data_type_target())
					else
						type_named(data_type).is_data = true
					end
				elseif name == "extends" and #call_node.args == 2 then
					state_extends(call_node)
				elseif name == "returns" then
					if not in_signature[call_node] then
						report(statement, messages.returns_at_top())
					end
				elseif kind == "Assign" and found.declared_types[statement.targets[1]] or found.declared_types[statement.target] then
					type_named(statement.target or statement.targets[1])
				elseif kind == "Local" and #statement.names == #statement.values then
					for index, id in ipairs(statement.names) do
						local value = statement.values[index]
						if required[value] then
							-- Only its types are named.
							modules[id] = select(2, require_file(required[value], value, {}))
						else
							aliases[id] = resolve_for("alias", resolve, value, true)
						end
					end
				else
					-- names.lua finds more in it, but this is all that is wrong.
					file.refused[#file.refused + 1] = statement
					local target = kind == "Assign" and #statement.targets == 1 and statement.targets[1]
					if target and target.type == "Name" then
						report(statement, (messages.type_declaration(target.name)), nil, nil, nil, file.path .. " " .. target.name)
					else
						report(statement, messages.wrong_annotation(name))
					end
				end
			end
		end

		-- at_end?: runs where the locals of the block still exist
		function statements(list, at_end)
			local outer_visible, outer_literals, outer_block = visible, literals, block
			visible = { outer = visible }
			block = { definitions = {}, open = {} }
			for _, node in ipairs(list) do
				for _, statement in ipairs(node.type == "Annotation" and node.statements or {}) do
					local declaration = statement.type == "Assign" and statement.targets[1] or statement.target
					if declaration and found.declared_types[declaration] then
						visible[#visible + 1] = declaration
					end
				end
			end
			for index, node in ipairs(list) do
				local behind = list[index + 1]
				following = behind and behind.type == "Annotation" and behind or nil
				literals = {}
				block.mark = assigned.mark()
				if state.pause then state.pause() end
				statement_of[node.type](node)
				if state.is_too_large then
					state.is_too_large = report(node, messages.too_large())
				end
				-- A function literal gets the types of its parameters from the statement that it is written in.
				for _, param in ipairs(literals) do
					param.is_known = check_parameters.is_given(param.type)
					parameters[#parameters + 1] = param
				end
			end
			block.mark = assigned.mark()
			for _, definition in ipairs(block.definitions) do
				state.use(definition)
			end
			literals = outer_literals
			if at_end then
				at_end()
			end
			visible, block = outer_visible, outer_block
		end

		-- The types that a parameter could have by the names in scope: { name, type }[].
		local function types_around(param)
			local list, seen, own = {}, {}, letters_of[param.func]
			local function add(name, type)
				if type and type.kind == "constructor" then
					-- For any T, if that can stand there. Which type it is otherwise isn't known.
					local names = {}
					for index, one in ipairs(type.params) do
						names[index] = own and one.name or "..."
					end
					name, type = name .. "(" .. table.concat(names, ", ") .. ")", types.apply(type, type.params)
				end
				if type and (type.kind == "table" or type.kind == "union") and not seen[name] then
					seen[name] = true
					list[#list + 1] = { name = name, type = type }
				end
			end
			local scope = param.visible
			while scope do
				for _, name_node in ipairs(scope) do
					add(name_node.name, type_named(name_node))
				end
				scope = scope.outer
			end
			for name, type in in_order(own_types) do
				add(name, type.instances)
			end
			for id, other in in_order(modules) do
				for _, name in ipairs(other.type_names and other.type_names() or {}) do
					add(id.name .. "." .. name, other.type_named(name))
				end
			end
			add("String", state.string_library)
			return list
		end

		for _, mistake in ipairs(found.interfaces.mistakes) do report(mistake.node, mistake.message, mistake.help) end
		chunk_function = { params = {}, vararg = true, body = chunk.body, from = chunk.from, to = chunk.to, type = "Function" }
		local func = walk_function(chunk_function)
		-- Also what is wrong in those that nothing names.
		for interface_local in in_order(found.interfaces.tables) do type_named(interface_local) end
		find_untyped(1)
		for _, problem in ipairs(untyped) do
			state.report(check_parameters.message(problem, types_around(problem.param)))
		end
		local named_types = {}
		for _, type in in_order(own_types) do
			named_types[#named_types + 1] = type.instances or type
		end
		-- `require` returns true for a file that returns nil, as in sandbox.lua.
		local result = at(func.results, 1)
		if types.passes(result, IS_NIL) ~= false then
			local absent, there = types.split(result, IS_NIL, site("value", chunk_function))
			if #absent.lower > 0 then
				result = join({ there, types.literal(true) }, chunk_function)
			end
		end
		return result, named_types
	end
end

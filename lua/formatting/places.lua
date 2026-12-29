-- The places of the grammar: what a style is asked about. formatting.listed_places has them, found by lua/annotated_lua/places.lua in what the parser reads, so no grammar is written down twice.
--
--   places.listed() -> by "Kind\tafter\tbefore", what the language allows between the two: "none", "space" or "line", each with those before it
--   places.questions(grammar, choices) -> what formatting.style's faults asks
--   places.each(program, grammar, on_gap): on_gap(kind, after, before, token) for each two neighbors, by names; token: the number of the second one's first token
-- Comments can stand at every place where the language allows a space, and are in no list.
local list = require("formatting.listed_places")
local programs = require("formatting.program")
local styles = require("formatting.style")

local M = {}

function M.listed()
	local out = {} --: is(out, Map(String, String))
	for _, one in ipairs(list.places) do
		local allowed, name = one:match("^(%l+)\t(.*)$")
		if allowed and name then out[name] = allowed end
	end
	return out
end
--: is_function(M.listed, {}, { Map(String, String) })

function M.questions(grammar, choices)
	--: is(grammar, programs.Grammar); is(choices, Map(String, List(String)))
	local names, is_token = {}, {} --: is(names, Set(String)); is(is_token, Set(String))
	for _, each in ipairs({ grammar.tokens, grammar.node_kinds, grammar.fields }) do
		for _, name in ipairs(each) do names[name] = true end
	end
	for _, name in ipairs(grammar.tokens) do is_token[name] = true end
	local joins, children = {}, {} --: is(joins, List(styles.Join)); is(children, Map(String, Set(String)))
	for _, one in ipairs(list.children) do
		local parent, field, kinds = one:match("^(%S+)\t(%S+)\t(.*)$")
		if parent and field and kinds then
			local own = {} --: is(own, Set(String))
			for child in kinds:gmatch("%S+") do
				own[child] = true
				joins[#joins + 1] = { parent = parent, field = field, child = child }
			end
			children[parent .. "\t" .. field] = own
		end
	end
	local known, at = {}, {} --: is(known, List(styles.Known)); is(at, Map(String, styles.Known))
	local function add(inside, after, before, allowed)
		--: is(inside, String); is(after, String); is(before, String); is(allowed, String)
		local name = inside .. "\t" .. after .. "\t" .. before
		local own = at[name]
		if own then
			own.can_line = own.can_line or allowed == "line"
			return
		end
		local one = {
			place = { inside = inside, after = after, before = before }, can_space = allowed ~= "none", can_line = allowed == "line",
			next = children[inside .. "\t" .. before], last = children[inside .. "\t" .. after],
		}
		--: is(one, styles.Known)
		at[name], known[#known + 1] = one, one
	end
	for _, one in ipairs(list.places) do
		local allowed, inside, after, before = one:match("^(%l+)\t(%S+)\t(%S+)\t(%S+)$")
		-- Nothing stands before the end of an annotation, which is empty.
		if allowed and inside and after and before and before ~= "annotation_end" then add(inside, after, before, allowed) end
	end
	for index = 1, #known do
		local one = known[index]
		if one and one.can_space then
			local allowed = one.can_line and "line" or "space"
			for _, comment in ipairs({ "comment", "long_comment" }) do
				-- A comment on a line of its own needs one after it.
				if comment == "long_comment" or one.can_line then
					add(one.place.inside, one.place.after, comment, allowed)
					add(one.place.inside, comment, one.place.before, allowed)
					add(one.place.inside, comment, "comment", allowed)
					add(one.place.inside, comment, "long_comment", allowed)
				end
			end
		end
	end
	return { places = known, joins = joins, names = names, spellings = choices, blocks = { body = true, orelse = true, statements = true }, is_token = is_token }
end
--: is_function(M.questions, { programs.Grammar, Map(String, List(String)) }, { styles.Questions })

function M.each(program, grammar, on_gap)
	--: is(program, programs.Program); is(grammar, programs.Grammar); is(on_gap, Function({ String, String, String, Number }, {}))
	local open, element = {}, {} --: is(open, List(Number)); is(element, List(String))
	local depth, next_node = 0, 1
	local function pop() depth = depth - 1 end
	for t, kind in ipairs(program.kinds) do
		local name = grammar.tokens[kind] or ""
		if name ~= "whitespace" and name ~= "annotation_line" then
			local from = (program.ends[t - 1] or 0) + 1
			if name == "annotation_end" then
				while grammar.node_kinds[program.node_kind[open[depth] or 0] or 0] ~= "Annotation" do pop() end
			else
				while depth > 1 and (program.node_to[open[depth] or 0] or 0) < from do pop() end
			end
			local own, own_depth, left, right = open[depth] or 0, depth, element[depth] or "", name
			if name ~= "comment" and name ~= "long_comment" and name ~= "annotation_end" and name ~= "end_of_source" then
				while program.node_from[next_node] == from or next_node == 1 do
					if depth > 0 then element[depth] = grammar.fields[(program.node_field[next_node] or 0) - #grammar.tokens] or "" end
					if depth == own_depth then right = element[depth] or name end
					depth = depth + 1
					open[depth], element[depth] = next_node, ""
					next_node = next_node + 1
				end
			end
			element[depth] = name
			if left ~= "" then on_gap(grammar.node_kinds[program.node_kind[own] or 0] or "", left, right, t) end
			if name == "annotation_end" then pop() end
		end
	end
end
--: is_function(M.each, { programs.Program, programs.Grammar, Function({ String, String, String, Number }, {}) }, {})

return M

-- The positions of the grammar that a style is asked about. lua/annotated_lua/places.lua finds them with the parser and writes
-- formatting.grammar_position_list. Comments are possible wherever the language allows a space, and aren't in the list.
local list = require("formatting.grammar_position_list")
local programs = require("formatting.flat_syntax_tree")
local styles = require("formatting.style")

local M = {}

-- Returns what the language allows at each position, by "Kind\tafter\tbefore": "none", "space" or "line". Each includes the ones before it.
function M.get_allowed_gaps()
	--: returns(Map(String, String))
	local allowed_gaps = {} --: is(allowed_gaps, Map(String, String))
	for _, entry in ipairs(list.gap_positions) do
		local allowed, name = entry:match("^(%l+)\t(.*)$")
		if allowed and name then allowed_gaps[name] = allowed end
	end
	return allowed_gaps
end

-- answers_by_choice: Those of formatting.spelling.
function M.create_style_questions(grammar, answers_by_choice)
	--: is(grammar, programs.Grammar); is(answers_by_choice, Map(String, List(String)))
	--: returns(styles.StyleQuestions)
	local names, is_token = {}, {} --: is(names, Set(String)); is(is_token, Set(String))
	for _, name_list in ipairs({ grammar.token_names, grammar.node_kind_names, grammar.field_names }) do
		for _, name in ipairs(name_list) do names[name] = true end
	end
	for _, name in ipairs(grammar.token_names) do is_token[name] = true end
	local joins, children = {}, {} --: is(joins, List(styles.ChildPosition)); is(children, Map(String, Set(String)))
	for _, entry in ipairs(list.children) do
		local parent, field, kinds = entry:match("^(%S+)\t(%S+)\t(.*)$")
		if parent and field and kinds then
			local child_kinds = {} --: is(child_kinds, Set(String))
			for child in kinds:gmatch("%S+") do
				child_kinds[child] = true
				joins[#joins + 1] = { parent = parent, field = field, child = child }
			end
			children[parent .. "\t" .. field] = child_kinds
		end
	end
	local gap_positions, gap_position_by_name = {}, {} --: is(gap_positions, List(styles.GapPosition)); is(gap_position_by_name, Map(String, styles.GapPosition))
	local function add(inside, after, before, allowed_gap)
		--: is(inside, String); is(after, String); is(before, String); is(allowed_gap, String)
		--: returns()
		local name = inside .. "\t" .. after .. "\t" .. before
		local existing = gap_position_by_name[name]
		if existing then
			existing.can_line = existing.can_line or allowed_gap == "line"
			return
		end
		local gap_position = {
			position = { inside = inside, after = after, before = before }, can_space = allowed_gap ~= "none", can_line = allowed_gap == "line",
			next = children[inside .. "\t" .. before], last = children[inside .. "\t" .. after],
		}
		--: is(gap_position, styles.GapPosition)
		gap_position_by_name[name], gap_positions[#gap_positions + 1] = gap_position, gap_position
	end
	for _, entry in ipairs(list.gap_positions) do
		local allowed_gap, inside, after, before = entry:match("^(%l+)\t(%S+)\t(%S+)\t(%S+)$")
		-- An annotation_end is empty, and no style is asked about the gap before it.
		if allowed_gap and inside and after and before and before ~= "annotation_end" then add(inside, after, before, allowed_gap) end
	end
	for index = 1, #gap_positions do
		local gap_position = gap_positions[index]
		if gap_position and gap_position.can_space then
			local allowed_gap = gap_position.can_line and "line" or "space"
			for _, comment in ipairs({ "comment", "long_comment" }) do
				-- A line comment needs a line break after it.
				if comment == "long_comment" or gap_position.can_line then
					add(gap_position.position.inside, gap_position.position.after, comment, allowed_gap)
					add(gap_position.position.inside, comment, gap_position.position.before, allowed_gap)
					add(gap_position.position.inside, comment, "comment", allowed_gap)
					add(gap_position.position.inside, comment, "long_comment", allowed_gap)
				end
			end
		end
	end
	return { places = gap_positions, child_positions = joins, is_grammar_name = names, spellings = answers_by_choice, is_block_field = { body = true, orelse = true, statements = true }, is_token = is_token }
end

-- Calls on_gap(kind, after, before, token) for each two neighbors in a node. token: The index of the first token of the second one.
function M.for_each_gap(tree, grammar, on_gap)
	--: is(tree, programs.FlatSyntaxTree); is(grammar, programs.Grammar); is(on_gap, Function({ String, String, String, Number }, {}))
	--: returns()
	local open_nodes, last_element_name = {}, {} --: is(open_nodes, List(Number)); is(last_element_name, List(String))
	local depth, next_node = 0, 1
	local function close_node() depth = depth - 1 end
	for token_index, kind in ipairs(tree.token_kind) do
		local name = grammar.token_names[kind] or ""
		if name ~= "whitespace" and name ~= "annotation_line" then
			local start_byte = (tree.token_end[token_index - 1] or 0) + 1
			if name == "annotation_end" then
				while grammar.node_kind_names[tree.node_kind[open_nodes[depth] or 0] or 0] ~= "Annotation" do close_node() end
			else
				while depth > 1 and (tree.node_end[open_nodes[depth] or 0] or 0) < start_byte do close_node() end
			end
			local node, node_depth, element_before, element_after = open_nodes[depth] or 0, depth, last_element_name[depth] or "", name
			if name ~= "comment" and name ~= "long_comment" and name ~= "annotation_end" and name ~= "end_of_source" then
				while tree.node_start[next_node] == start_byte or next_node == 1 do
					if depth > 0 then last_element_name[depth] = grammar.field_names[(tree.node_field[next_node] or 0) - #grammar.token_names] or "" end
					if depth == node_depth then element_after = last_element_name[depth] or name end
					depth = depth + 1
					open_nodes[depth], last_element_name[depth] = next_node, ""
					next_node = next_node + 1
				end
			end
			last_element_name[depth] = name
			if element_before ~= "" then on_gap(grammar.node_kind_names[tree.node_kind[node] or 0] or "", element_before, element_after, token_index) end
			if name == "annotation_end" then close_node() end
		end
	end
end

return M

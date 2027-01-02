-- Reads grammars in ABNF (RFC 5234, RFC 7405, and the lists "#rule" of RFC 9110) and converts between texts in their language and JSON
-- values. The types of the values follow from the grammar alone:
--
-- - A rule that contains no spaces, line breaks or parentheses is a text, or a number if it consists only of digits.
-- - A sequence of rules is a record with a field for each rule. A rule that can be repeated is a list. An alternative is the value of the
--   rule that matched.
-- - A literal keyword, such as UID in `"UID" SP uniqueid`, is the name of the field for what follows it. The value is true if nothing
--   follows.
-- - A record whose only field is named after a rule is replaced by the value of that field.
local json = require("web.json")
local schema = require("net.json_schema")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: local Type = types.DataType
--: Node = OneOf({ discriminator = "row", nodes = List(Node) }, { discriminator = "one of", nodes = List(Node) }, { discriminator = "again", node = Node, min_repetitions = Number, max_repetitions = Number }, { discriminator = "rule", name = String },
--: 	{ discriminator = "text", text = String, is_exact = Boolean }, { discriminator = "range", from = Number, to = Number }, { discriminator = "but", node = Node, others = List(Node) }, { discriminator = "prose", text = String })
-- written_names: The rule names as the grammar writes them, by their lowercase form.
--: AbnfGrammar = { rules = Map(String, Node), written_names = Map(String, String), rule_names = List(String) }
-- Replaces the conversion of a rule by a more precise one. text_from_value returns nil if it can't express the value. find_end(text,
-- position): Returns the position after a match that starts at position, or nil; without it, the grammar decides.
--: RuleCodec = { data_type = Type, value_from_text = Function({ String }, { Json }), text_from_value = Function({ Json }, { Optional(String) }), find_end = Optional(Function({ String, Number }, { Optional(Number) })) }
--: is_data_type(RuleCodec)
-- text_rules: Rules that are texts, whatever they contain. default_field_name: The name of a field that no rule names, "word" by default.
--: AbnfCodecOptions = { rule_codecs = Map(String, RuleCodec), text_rules = Set(String), default_field_name = Optional(String) }
-- The match of a node. The children are in the order of the inner nodes.
--: MatchTree = { from = Number, to = Number, alternative_index = Number, children = List(MatchTree) }

local UNLIMITED = math.huge

-- RFC 5234, appendix B.1. Every grammar has these rules.
local CORE_RULES = [[
ALPHA = %x41-5A / %x61-7A
BIT = "0" / "1"
CHAR = %x01-7F
CR = %x0D
CRLF = %x0D.0A
CTL = %x00-1F / %x7F
DIGIT = %x30-39
DQUOTE = %x22
HEXDIG = DIGIT / "A" / "B" / "C" / "D" / "E" / "F"
HTAB = %x09
LF = %x0A
LWSP = *(WSP / CRLF WSP)
OCTET = %x00-FF
SP = %x20
VCHAR = %x21-7E
WSP = SP / HTAB
]]

local function create_text_node(text, is_exact)
	--: is(text, String)
	--: is(is_exact, Boolean)
	--: returns(Node)
	return { discriminator = "text", text = text, is_exact = is_exact }
end
local function create_rule_node(name)
	--: is(name, String)
	--: returns(Node)
	return { discriminator = "rule", name = name:lower() }
end
local function are_rule_references(nodes)
	--: is(nodes, List(Node))
	--: returns(Boolean)
	for _, node in ipairs(nodes) do
		local is_rule = node.discriminator == "rule"
		if not is_rule then return false end
	end
	return true
end
local function create_row_node(nodes)
	--: is(nodes, List(Node))
	--: returns(Node)
	if #nodes == 1 then return nodes[1] or error("a node is missing", 0) end
	-- Parentheses around a part of a sequence change nothing, as in (["+" / "-"] "FLAGS") SP flag-list.
	local flattened = {}
	--: is(flattened, List(Node))
	for _, node in ipairs(nodes) do
		if node.discriminator == "row" then for _, inner_node in ipairs(node.nodes) do flattened[#flattened + 1] = inner_node end else flattened[#flattened + 1] = node end
	end
	return { discriminator = "row", nodes = flattened }
end
local function create_choice_node(nodes)
	--: is(nodes, List(Node))
	--: returns(Node)
	if #nodes == 1 then return nodes[1] or error("a node is missing", 0) end
	return { discriminator = "one of", nodes = nodes }
end
local function create_repetition_node(node, min_repetitions, max_repetitions)
	--: is(node, Node)
	--: is(min_repetitions, Number)
	--: is(max_repetitions, Number)
	--: returns(Node)
	return { discriminator = "again", node = node, min_repetitions = min_repetitions, max_repetitions = max_repetitions }
end

-- Reads prose such as "<any CHAR except "(" and SP>", which some specifications use instead of a rule.
local function parse_prose(text)
	--: is(text, String)
	--: returns(Node)
	local base_rule, exceptions_text = text:match("^[Aa]ny ([%w-]+) except (.*)$")
	if not base_rule then base_rule, exceptions_text = text:match("^[Aa]ny ([%w-]+)$"), "" end
	if not base_rule then return { discriminator = "prose", text = text } end
	local exceptions = {}
	--: is(exceptions, List(Node))
	local remaining = (exceptions_text or ""):gsub('"(.-)"', function(quoted)
		--: is(quoted, String)
		exceptions[#exceptions + 1] = create_text_node(quoted == "" and '"' or quoted, true)
		return " "
	end)
	for word in remaining:gmatch("[%w-]+") do
		--: is(word, String)
		if word ~= "and" and word ~= "or" then exceptions[#exceptions + 1] = create_rule_node(word) end
	end
	return { discriminator = "but", node = create_rule_node(base_rule), others = exceptions }
end

-- Parses a definition, without the name and "=".
local function parse_definition(text)
	--: is(text, String)
	--: returns(Node)
	local position = 1
	local function skip_blanks()
		while true do
			local end_position = text:match("^[ \t\r\n]*()", position) or position
			if text:sub(end_position, end_position) == ";" then end_position = text:match("^[^\n]*()", end_position) or end_position end
			if end_position == position then return end
			position = end_position
		end
	end
	local parse_alternatives

	local function parse_element()
		--: returns(Node)
		skip_blanks()
		local character = text:sub(position, position)
		local name, name_end = text:match("^([%a][%w_-]*)()", position)
		if name then
			position = name_end or position
			return create_rule_node(name)
		end
		if character == "(" or character == "[" then
			position = position + 1
			local group = parse_alternatives()
			skip_blanks()
			if text:sub(position, position) ~= (character == "(" and ")" or "]") then error("no end of a group", 0) end
			position = position + 1
			return character == "(" and group or create_repetition_node(group, 0, 1)
		end
		local mark, quoted, end_position = text:match('^(%%?[siSI]?)"([^"]*)"()', position)
		if quoted then
			position = end_position or position
			return create_text_node(quoted, (mark or ""):lower() == "%s")
		end
		local base, first_digits, next_position = text:match("^%%([xdbXDB])(%x+)()", position)
		if base and first_digits and next_position then
			local radix = ({ x = 16, d = 10, b = 2 })[base:lower()] or 16
			local first_code = tonumber(first_digits, radix) or 0
			local last_digits, past = text:match("^%-(%x+)()", next_position)
			if last_digits then
				position = past or position
				return { discriminator = "range", from = first_code, to = tonumber(last_digits, radix) or 0 }
			end
			local bytes = { string.char(first_code % 256) }
			--: is(bytes, List(String))
			position = next_position
			while true do
				local next_digits, next_at = text:match("^%.(%x+)()", position)
				if not next_digits then break end
				bytes[#bytes + 1], position = string.char((tonumber(next_digits, radix) or 0) % 256), next_at or position
			end
			return create_text_node(table.concat(bytes), true)
		end
		local prose_text, past = text:match("^<([^>]*)>()", position)
		-- In prose, ">" can only appear in quotes, as in <any TEXT-CHAR except "]">.
		if prose_text then
			position = past or position
			return parse_prose((prose_text:gsub("%s+", " ")))
		end
		error("'" .. text:sub(position, position + 10):gsub("%c.*", "") .. "' isn't known", 0)
	end

	local function parse_repetition()
		--: returns(Node)
		skip_blanks()
		local min_digits, operator, max_digits, end_position = text:match("^(%d*)([%*#])(%d*)()", position)
		if operator then
			position = end_position or position
			local repeated = parse_element()
			local min_repetitions, max_repetitions = tonumber(min_digits or "") or 0, tonumber(max_digits or "") or UNLIMITED
			if operator == "*" then return create_repetition_node(repeated, min_repetitions, max_repetitions) end
			-- RFC 9110, section 5.6.1: a list separated by commas.
			local comma = create_row_node({ create_repetition_node(create_rule_node("wsp"), 0, UNLIMITED), create_text_node(",", true), create_repetition_node(create_rule_node("wsp"), 0, UNLIMITED), repeated })
			local comma_list = create_row_node({ repeated, create_repetition_node(comma, math.max(min_repetitions - 1, 0), max_repetitions - 1) })
			return min_repetitions == 0 and create_repetition_node(comma_list, 0, 1) or comma_list
		end
		local count_digits, past = text:match("^(%d+)()", position)
		if count_digits then
			position = past or position
			local count = tonumber(count_digits) or 0
			return create_repetition_node(parse_element(), count, count)
		end
		return parse_element()
	end

	function parse_alternatives()
		--: returns(Node)
		local alternative_nodes, row_nodes = {}, {}
		--: is(alternative_nodes, List(Node)); is(row_nodes, List(Node))
		while true do
			skip_blanks()
			local character = text:sub(position, position)
			if character == "/" or character == "|" then
				if #row_nodes == 0 then error("nothing before a /", 0) end
				alternative_nodes[#alternative_nodes + 1], row_nodes, position = create_row_node(row_nodes), {}, position + 1
			elseif character == "" or character == ")" or character == "]" then
				if #row_nodes == 0 then error("nothing where something should be", 0) end
				alternative_nodes[#alternative_nodes + 1] = create_row_node(row_nodes)
				return create_choice_node(alternative_nodes)
			else row_nodes[#row_nodes + 1] = parse_repetition() end
		end
	end
	local result = parse_alternatives()
	skip_blanks()
	if position <= #text then error("more than one group ends", 0) end
	return result
end

-- Returns the grammar and a list of problems. A later definition replaces an earlier one of the same name, so corrections can be appended
-- to a grammar.
function M.parse_grammar(text)
	--: is(text, String)
	--: returns(AbnfGrammar, List(String))
	local rules, written_names, rule_names, problems = {}, {}, {}, {}
	--: is(rules, Map(String, Node)); is(written_names, Map(String, String)); is(rule_names, List(String)); is(problems, List(String))
	local name, body_lines, is_incremental = nil, {}, false
	--: is(name, Optional(String)); is(body_lines, List(String))
	local function finish_rule()
		local name = name
		if not name then return end
		local key = name:lower()
		local is_valid, definition = pcall(function() return parse_definition(table.concat(body_lines, "\n")) end)
		if not is_valid then problems[#problems + 1] = name .. ": " .. definition
		else
			local earlier_definition = rules[key]
			-- A definition such as "SP = <Defined in RFC 5234>" doesn't replace the rule.
			local is_known = earlier_definition ~= nil and definition.discriminator == "prose"
			if is_known then return end
			if earlier_definition and is_incremental then rules[key] = create_choice_node({ earlier_definition, definition })
			else
				if not earlier_definition then rule_names[#rule_names + 1] = key end
				rules[key], written_names[key] = definition, name
			end
		end
	end
	for line in (CORE_RULES .. text .. "\n"):gmatch("([^\n]*)\n") do
		--: is(line, String)
		local rule_name, incremental_mark, definition_start = line:match("^%s*([%a][%w_-]*)%s*=(/?)(.*)$")
		-- In text extracted from an RFC, all rules start in the first column. Any other line with "=" belongs to a definition or a comment.
		if rule_name and not line:find("^%s") then
			finish_rule()
			name, is_incremental, body_lines = rule_name, incremental_mark == "/", { definition_start or "" }
		else body_lines[#body_lines + 1] = line end
	end
	finish_rule()
	return { rules = rules, written_names = written_names, rule_names = rule_names }, problems
end

local function visit_rule_references(node, callback)
	--: is(node, Node)
	--: is(callback, Function({ String }, {}))
	--: returns()
	if node.discriminator == "rule" then callback(node.name)
	elseif node.discriminator == "row" or node.discriminator == "one of" then for _, inner_node in ipairs(node.nodes) do visit_rule_references(inner_node, callback) end
	elseif node.discriminator == "again" then visit_rule_references(node.node, callback)
	elseif node.discriminator == "but" then
		visit_rule_references(node.node, callback)
		for _, other_node in ipairs(node.others) do visit_rule_references(other_node, callback) end
	else return end
end

-- Returns the rules that a rule uses, in the order of the text.
function M.list_referenced_rules(grammar, name)
	--: is(grammar, AbnfGrammar)
	--: is(name, String)
	--: returns(List(String))
	local referenced, node = {}, grammar.rules[name:lower()]
	--: is(referenced, List(String))
	if node then
		visit_rule_references(node, function(rule_name)
			--: is(rule_name, String)
			referenced[#referenced + 1] = rule_name
		end)
	end
	return referenced
end

-- Returns the names that are used but not defined, in alphabetical order.
function M.list_undefined_rules(grammar)
	--: is(grammar, AbnfGrammar)
	--: returns(List(String))
	local checked_names, undefined = {}, {}
	--: is(checked_names, Set(String)); is(undefined, List(String))
	for _, name in ipairs(grammar.rule_names) do
		local node = grammar.rules[name]
		if node then
			visit_rule_references(node, function(rule_name)
				--: is(rule_name, String)
				if not grammar.rules[rule_name] and not checked_names[rule_name] then
					checked_names[rule_name] = true
					undefined[#undefined + 1] = rule_name
				end
			end)
		end
	end
	table.sort(undefined)
	return undefined
end

-- parse_value(rule_name, text): Returns the value, or nil and the furthest position that matched. The rule has to match the whole text.
-- format_value(rule_name, value): Returns the text, or nil and an error message.
-- get_command_arguments(rule_name): Returns the keyword and the fields of a rule that consists of a keyword and its arguments, otherwise
-- nil. sole_field: The name of the only field, if format_value expects the value of this field instead of a record.
-- named_types: The types that get_rule_type() refers to. It grows as types are requested.
--: AbnfCodec = { parse_rule_value = Function({ String, String }, { Optional(Json), Optional(Number) }), format_rule_value = Function({ String, Json }, { Optional(String), Optional(String) }), get_rule_type = Function({ String }, { Type }), get_command_arguments = Function({ String }, { Optional(CommandArguments) }), named_types = types.NamedTypes }
--: CommandArguments = { keyword = String, fields = List(types.Field), sole_field = Optional(String) }
local BLANK_RULES = { sp = true, wsp = true, crlf = true, cr = true, lf = true, htab = true, lwsp = true, fws = true, cfws = true }
--: is(BLANK_RULES, Set(String))
local BOOLEAN_TYPE, NO_CHILDREN = { discriminator = "boolean" }, {}
--: is(BOOLEAN_TYPE, Type); is(NO_CHILDREN, List(MatchTree))

function M.create_codec(grammar, options)
	--: is(grammar, AbnfGrammar)
	--: is(options, AbnfCodecOptions)
	--: returns(AbnfCodec)
	local rules, rule_codecs, text_rules, default_field_name = grammar.rules, options.rule_codecs, options.text_rules, options.default_field_name or "word"

	-- Returns the bytes that a node matches if it always matches exactly one byte, otherwise nil. A long run of such bytes is matched in
	-- one step.
	--: ByteSet = Map(Number, Boolean)
	local byte_set_by_rule, rules_in_progress = {}, {}
	--: is(byte_set_by_rule, Map(String, OneOf(ByteSet, Boolean))); is(rules_in_progress, Set(String))
	local get_byte_set
	function get_byte_set(node)
		--: is(node, Node)
		--: returns(Optional(ByteSet))
		if node.discriminator == "text" then
			if #node.text ~= 1 then return nil end
			local byte_set = { [node.text:byte() or 0] = true }
			--: is(byte_set, ByteSet)
			if not node.is_exact then byte_set[node.text:lower():byte() or 0], byte_set[node.text:upper():byte() or 0] = true, true end
			return byte_set
		elseif node.discriminator == "range" then
			if node.to > 255 then return nil end
			local byte_set = {}
			--: is(byte_set, ByteSet)
			for i = node.from, node.to do byte_set[i] = true end
			return byte_set
		elseif node.discriminator == "one of" then
			local byte_set = {}
			--: is(byte_set, ByteSet)
			for _, alternative in ipairs(node.nodes) do
				local alternative_set = get_byte_set(alternative)
				if not alternative_set then return nil end
				for i in pairs(alternative_set) do byte_set[i] = true end
			end
			return byte_set
		elseif node.discriminator == "but" then
			local base_set = get_byte_set(node.node)
			if not base_set then return nil end
			local result = {}
			--: is(result, ByteSet)
			for i in pairs(base_set) do result[i] = true end
			for _, exception in ipairs(node.others) do
				for i in pairs(get_byte_set(exception) or {}) do result[i] = nil end
			end
			return result
		elseif node.discriminator == "rule" then
			local name = node.name
			if rule_codecs[name] or rules_in_progress[name] then return nil end
			local known_byte_set = byte_set_by_rule[name]
			if known_byte_set ~= nil then return type(known_byte_set) == "table" and known_byte_set or nil end
			local definition = rules[name]
			if not definition then return nil end
			rules_in_progress[name] = true
			local byte_set = get_byte_set(definition)
			rules_in_progress[name] = nil
			byte_set_by_rule[name] = byte_set or false
			return byte_set
		end
		return nil
	end

	-- Matchers use continuations: If the rest of the text doesn't match, they try the next alternative, because the order of alternatives
	-- has no meaning in ABNF.
	--: MatchContinuation = Function({ Number, MatchTree }, { Boolean })
	--: Matcher = Function({ String, Number, MatchContinuation }, { Boolean })
	local matchers = {}
	--: is(matchers, Map(Node, Matcher))
	local furthest_position = 1
	local get_matcher

	local function create_matcher(node)
		--: is(node, Node)
		--: returns(Matcher)
		local byte_set = get_byte_set(node)
		if byte_set then
			return function(text, position, match_rest)
				--: is(text, String)
				--: is(position, Number)
				--: is(match_rest, MatchContinuation)
				local byte = text:byte(position)
				if not byte or not byte_set[byte] then return false end
				return match_rest(position + 1, { from = position, to = position + 1, alternative_index = 1, children = NO_CHILDREN })
			end
		end
		if node.discriminator == "text" then
			local expected, is_exact = node.text, node.is_exact
			local lower, length = expected:lower(), #expected
			return function(text, position, match_rest)
				--: is(text, String)
				--: is(position, Number)
				--: is(match_rest, MatchContinuation)
				local candidate_text = text:sub(position, position + length - 1)
				if candidate_text ~= expected and (is_exact or candidate_text:lower() ~= lower) then return false end
				if position > furthest_position then furthest_position = position end
				return match_rest(position + length, { from = position, to = position + length, alternative_index = 1, children = NO_CHILDREN })
			end
		elseif node.discriminator == "row" then
			local parts = {}
			--: is(parts, List(Matcher))
			for i, inner_node in ipairs(node.nodes) do parts[i] = get_matcher(inner_node) end
			return function(text, position, match_rest)
				--: is(text, String)
				--: is(position, Number)
				--: is(match_rest, MatchContinuation)
				local trees = {}
				--: is(trees, List(MatchTree))
				local function match_from(part_index, from)
					--: is(part_index, Number)
					--: is(from, Number)
					--: returns(Boolean)
					local matcher = parts[part_index]
					if not matcher then
						local children = {}
						--: is(children, List(MatchTree))
						for j = 1, #parts do children[j] = trees[j] end
						return match_rest(from, { from = position, to = from, alternative_index = 1, children = children })
					end
					return matcher(text, from, function(to, tree)
						--: is(to, Number)
						--: is(tree, MatchTree)
						trees[part_index] = tree
						return match_from(part_index + 1, to)
					end)
				end
				return match_from(1, position)
			end
		elseif node.discriminator == "one of" then
			local alternative_matchers = {}
			--: is(alternative_matchers, List(Matcher))
			for i, alternative in ipairs(node.nodes) do alternative_matchers[i] = get_matcher(alternative) end
			return function(text, position, match_rest)
				--: is(text, String)
				--: is(position, Number)
				--: is(match_rest, MatchContinuation)
				for i, matcher in ipairs(alternative_matchers) do
					local is_match = matcher(text, position, function(to, tree)
						--: is(to, Number)
						--: is(tree, MatchTree)
						return match_rest(to, { from = position, to = to, alternative_index = i, children = { tree } })
					end)
					if is_match then return true end
				end
				return false
			end
		elseif node.discriminator == "again" then
			local min_repetitions, max_repetitions = node.min_repetitions, node.max_repetitions
			local repeated_set = get_byte_set(node.node)
			if repeated_set then
				return function(text, position, match_rest)
					--: is(text, String)
					--: is(position, Number)
					--: is(match_rest, MatchContinuation)
					local to = position
					while to - position < max_repetitions do
						local byte = text:byte(to)
						if not byte or not repeated_set[byte] then break end
						to = to + 1
					end
					if to > furthest_position then furthest_position = to end
					for end_position = to, position + min_repetitions, -1 do
						if match_rest(end_position, { from = position, to = end_position, alternative_index = 1, children = NO_CHILDREN }) then return true end
					end
					return false
				end
			end
			local matcher = get_matcher(node.node)
			return function(text, position, match_rest)
				--: is(text, String)
				--: is(position, Number)
				--: is(match_rest, MatchContinuation)
				local trees = {}
				--: is(trees, List(MatchTree))
				local function match_more(count, from)
					--: is(count, Number)
					--: is(from, Number)
					--: returns(Boolean)
					if count < max_repetitions then
						local is_match = matcher(text, from, function(to, tree)
							--: is(to, Number)
							--: is(tree, MatchTree)
							if to == from then return false end
							trees[count + 1] = tree
							return match_more(count + 1, to)
						end)
						if is_match then return true end
					end
					if count < min_repetitions then return false end
					local children = {}
					--: is(children, List(MatchTree))
					for j = 1, count do children[j] = trees[j] end
					return match_rest(from, { from = position, to = from, alternative_index = 1, children = children })
				end
				return match_more(0, position)
			end
		elseif node.discriminator == "rule" then
			local name = node.name
			local rule_codec = rule_codecs[name]
			local find = rule_codec and rule_codec.find_end
			if find then
				return function(text, position, match_rest)
					--: is(text, String)
					--: is(position, Number)
					--: is(match_rest, MatchContinuation)
					local to = find(text, position)
					return to ~= nil and match_rest(to, { from = position, to = to, alternative_index = 1, children = NO_CHILDREN })
				end
			end
			local rule_matcher = nil
			--: is(rule_matcher, Optional(Matcher))
			return function(text, position, match_rest)
				--: is(text, String)
				--: is(position, Number)
				--: is(match_rest, MatchContinuation)
				local matcher = rule_matcher
				if not matcher then
					local definition = rules[name]
					if not definition then return false end
					matcher = get_matcher(definition)
					rule_matcher = matcher
				end
				return matcher(text, position, function(to, tree)
					--: is(to, Number)
					--: is(tree, MatchTree)
					return match_rest(to, { from = position, to = to, alternative_index = 1, children = { tree } })
				end)
			end
		end
		return function() return false end
	end
	function get_matcher(node)
		--: is(node, Node)
		--: returns(Matcher)
		local known_matcher = matchers[node]
		if known_matcher then return known_matcher end
		local matcher = create_matcher(node)
		matchers[node] = matcher
		return matcher
	end

	-- Whether the value of the node has parts instead of being a plain text.
	local has_parts_by_rule = {}
	--: is(has_parts_by_rule, Map(String, Boolean))
	local has_parts
	function has_parts(node)
		--: is(node, Node)
		--: returns(Boolean)
		if node.discriminator == "text" then return node.text:find("[%s()]") ~= nil
		elseif node.discriminator == "row" or node.discriminator == "one of" then
			for _, inner_node in ipairs(node.nodes) do if has_parts(inner_node) then return true end end
			return false
		elseif node.discriminator == "again" then return has_parts(node.node)
		elseif node.discriminator == "rule" then
			local name = node.name
			if rule_codecs[name] then return true end
			if text_rules[name] then return false end
			local known_answer = has_parts_by_rule[name]
			if known_answer ~= nil then return known_answer end
			local is_blank, definition = BLANK_RULES[name] == true, rules[name]
			has_parts_by_rule[name] = is_blank
			local rule_has_parts = is_blank or definition ~= nil and get_byte_set(definition) == nil and has_parts(definition)
			has_parts_by_rule[name] = rule_has_parts
			return rule_has_parts
		end
		return false
	end

	-- Whether the node only matches blanks or punctuation such as "(", which carry no information.
	local function is_punctuation(node)
		--: is(node, Node)
		--: returns(Boolean)
		if node.discriminator == "text" then return not node.text:find("%w")
		elseif node.discriminator == "rule" then
			if BLANK_RULES[node.name] or node.name == "dquote" then return true end
			local definition = rules[node.name]
			return definition ~= nil and not rule_codecs[node.name] and definition.discriminator == "text" and is_punctuation(definition)
		elseif node.discriminator == "again" then return is_punctuation(node.node)
		elseif node.discriminator == "row" then
			for _, inner_node in ipairs(node.nodes) do if not is_punctuation(inner_node) then return false end end
			return true
		elseif node.discriminator == "one of" then
			-- A choice between punctuation marks does carry information, such as "+" / "-".
			for _, alternative in ipairs(node.nodes) do if alternative.discriminator == "text" and alternative.text:find("%S") or not is_punctuation(alternative) then return false end end
			return true
		end
		return false
	end
	local function get_keyword(node)
		--: is(node, Node)
		--: returns(Optional(String))
		if node.discriminator == "text" and node.text:find("%a[%w.-]*%w") then return (node.text:gsub("^[%s(]+", ""):gsub("[%s(]+$", "")) end
		return nil
	end
	local function are_keywords(node)
		--: is(node, Node)
		--: returns(Boolean)
		if node.discriminator == "text" then return get_keyword(node) ~= nil end
		if node.discriminator ~= "one of" then return false end
		for _, alternative in ipairs(node.nodes) do if not are_keywords(alternative) then return false end end
		return true
	end

	-- A field that a node adds to the surrounding record. is_named_by_rule: Its name comes from a rule or is the default, and not from a
	-- keyword.
	--: RecordPart = { name = String, type = Type, is_repeated = Boolean, is_optional = Boolean, is_named_by_rule = Boolean }
	local type_from_rule, get_parts
	local named_types = {}
	--: is(named_types, types.NamedTypes)

	local function add_part(parts, part)
		--: is(parts, List(RecordPart))
		--: is(part, RecordPart)
		--: returns()
		for i, earlier_part in ipairs(parts) do
			if earlier_part.name == part.name then
				parts[i] = { name = part.name, type = earlier_part.type, is_repeated = true, is_optional = earlier_part.is_optional and part.is_optional, is_named_by_rule = part.is_named_by_rule }
				return
			end
		end
		parts[#parts + 1] = part
	end
	local function type_from_part(part)
		--: is(part, RecordPart)
		--: returns(Type)
		if part.is_repeated then return { discriminator = "list", element_type = part.type } end
		return part.type
	end
	-- Returns the only part if the record is replaced by its value.
	local function get_sole_part(parts)
		--: is(parts, List(RecordPart))
		--: returns(Optional(RecordPart))
		local first = parts[1]
		if #parts == 1 and first and first.is_named_by_rule and (first.is_repeated or not first.is_optional) then return first end
		return nil
	end
	local function type_from_parts(parts)
		--: is(parts, List(RecordPart))
		--: returns(Type)
		local sole_part = get_sole_part(parts)
		if sole_part then return type_from_part(sole_part) end
		local fields = {}
		--: is(fields, List(types.Field))
		for _, part in ipairs(parts) do fields[#fields + 1] = { name = part.name, data_type = type_from_part(part), is_required = not part.is_optional } end
		return { discriminator = "record", fields = fields, additional_fields_type = nil }
	end

	-- Returns the keyword that names the rest of a sequence, its position and the nodes after it.
	local function find_keyword(node)
		--: is(node, Node)
		--: returns(Optional(String), Optional(Number), Optional(List(Node)))
		if node.discriminator ~= "row" then return nil end
		for i, inner_node in ipairs(node.nodes) do
			local keyword = get_keyword(inner_node)
			if keyword then
				local following_nodes = {}
				--: is(following_nodes, List(Node))
				for j = i + 1, #node.nodes do
					local following_node = node.nodes[j]
					if following_node then following_nodes[#following_nodes + 1] = following_node end
				end
				return keyword, i, following_nodes
			end
		end
		return nil
	end

	-- The type of a choice is any of the types of its alternatives.
	local function type_from_alternatives(alternatives)
		--: is(alternatives, List(Node))
		--: returns(Type)
		local data_types, text_choices, seen_types = {}, {}, {}
		--: is(data_types, List(Type)); is(text_choices, List(String)); is(seen_types, Set(String))
		local is_text, allows_any_text = false, false
		local function add_type(data_type)
			--: is(data_type, Type)
			--: returns()
			if data_type.discriminator == "any_of" then for _, alternative_type in ipairs(data_type.member_types) do add_type(alternative_type) end return end
			if data_type.discriminator == "text" then
				is_text = true
				local own_choices = data_type.choices
				if own_choices then for _, choice in ipairs(own_choices) do text_choices[#text_choices + 1] = choice end else allows_any_text = true end
				return
			end
			local formatted_type = types.format_type(data_type, {}, 9)
			if not seen_types[formatted_type] then
				seen_types[formatted_type] = true
				data_types[#data_types + 1] = data_type
			end
		end
		for _, alternative in ipairs(alternatives) do
			local keyword = get_keyword(alternative)
			if keyword then add_type({ discriminator = "text", choices = { keyword } })
			elseif not has_parts(alternative) and alternative.discriminator ~= "rule" then add_type({ discriminator = "text" })
			else add_type(type_from_parts(get_parts(alternative))) end
		end
		if is_text then table.insert(data_types, 1, { discriminator = "text", choices = not allows_any_text and text_choices or nil }) end
		if #data_types == 1 then return data_types[1] or types.create_any_type("") end
		return { discriminator = "any_of", member_types = data_types }
	end

	function get_parts(node)
		--: is(node, Node)
		--: returns(List(RecordPart))
		local parts = {}
		--: is(parts, List(RecordPart))
		if is_punctuation(node) then return parts end
		if node.discriminator == "rule" then return { { name = grammar.written_names[node.name] or node.name, type = type_from_rule(node.name), is_repeated = false, is_optional = false, is_named_by_rule = true } }
		elseif node.discriminator == "text" then
			local keyword = get_keyword(node)
			if keyword then parts[1] = { name = keyword, type = BOOLEAN_TYPE, is_repeated = false, is_optional = false, is_named_by_rule = false } end
			return parts
		elseif node.discriminator == "row" then
			local keyword, keyword_index, following_nodes = find_keyword(node)
			if keyword and keyword_index and following_nodes then
				for i = 1, keyword_index - 1 do
					local preceding_node = node.nodes[i]
					if preceding_node then for _, part in ipairs(get_parts(preceding_node)) do add_part(parts, part) end end
				end
				local following_parts = get_parts({ discriminator = "row", nodes = following_nodes })
				add_part(parts, { name = keyword, type = #following_parts == 0 and BOOLEAN_TYPE or type_from_parts(following_parts), is_repeated = false, is_optional = false, is_named_by_rule = false })
				return parts
			end
			for _, inner_node in ipairs(node.nodes) do for _, part in ipairs(get_parts(inner_node)) do add_part(parts, part) end end
			return parts
		elseif node.discriminator == "again" then
			for _, part in ipairs(get_parts(node.node)) do
				add_part(parts, { name = part.name, type = part.type, is_repeated = part.is_repeated or node.max_repetitions > 1, is_optional = part.is_optional or node.min_repetitions == 0, is_named_by_rule = part.is_named_by_rule })
			end
			return parts
		elseif node.discriminator == "one of" then
			-- In a choice between nothing but rules, each rule keeps its name as an optional field.
			local are_all_rules, alternative_parts = are_rule_references(node.nodes), {}
			--: is(alternative_parts, List(RecordPart))
			for _, alternative in ipairs(node.nodes) do
				for _, part in ipairs(get_parts(alternative)) do
					add_part(alternative_parts, { name = part.name, type = part.type, is_repeated = part.is_repeated, is_optional = true, is_named_by_rule = part.is_named_by_rule })
				end
			end
			if are_all_rules then
				for i, part in ipairs(alternative_parts) do alternative_parts[i] = { name = part.name, type = part.type, is_repeated = false, is_optional = true, is_named_by_rule = true } end
				return alternative_parts
			end
			parts[1] = { name = default_field_name, type = type_from_alternatives(node.nodes), is_repeated = false, is_optional = false, is_named_by_rule = true }
			return parts
		end
		parts[1] = { name = default_field_name, type = { discriminator = "text" }, is_repeated = false, is_optional = false, is_named_by_rule = true }
		return parts
	end

	local function is_digits(node)
		--: is(node, Node)
		--: returns(Boolean)
		local repeated_node = node
		if node.discriminator == "row" then
			for _, inner_node in ipairs(node.nodes) do if not is_digits(inner_node) then return false end end
			return true
		end
		local is_repeated = node.discriminator == "again" and node.max_repetitions > 1
		if node.discriminator == "again" then repeated_node = node.node else repeated_node = node end
		if repeated_node.discriminator == "rule" then
			local definition = rules[repeated_node.name]
			if repeated_node.name == "digit" then return is_repeated or node.discriminator == "rule" end
			return definition ~= nil and is_digits(definition)
		end
		local byte_set = get_byte_set(repeated_node)
		if not byte_set then return false end
		for i in pairs(byte_set) do if i < 48 or i > 57 then return false end end
		return true
	end
	-- A choice is no number: In a date, 07 differs from 7.
	local kind_by_rule = {}
	--: is(kind_by_rule, Map(String, OneOf("number", "text", "choice", "parts", "kind")))
	local function get_rule_kind(name)
		--: is(name, String)
		--: returns(OneOf("number", "text", "choice", "parts", "kind"))
		local known_kind = kind_by_rule[name]
		if known_kind then return known_kind end
		local definition = rules[name]
		local rule_kind = "text"
		--: is(rule_kind, OneOf("number", "text", "choice", "parts", "kind"))
		local is_choice = definition ~= nil and definition.discriminator == "one of"
		if rule_codecs[name] then rule_kind = "kind"
		elseif not definition or text_rules[name] then rule_kind = "text"
		elseif is_choice and (are_keywords(definition) or has_parts(definition)) then rule_kind = "choice"
		elseif has_parts(definition) then rule_kind = "parts"
		elseif is_digits(definition) then rule_kind = "number" end
		kind_by_rule[name] = rule_kind
		return rule_kind
	end

	function type_from_rule(name)
		--: is(name, String)
		--: returns(Type)
		local rule_kind, definition, rule_codec = get_rule_kind(name), rules[name], rule_codecs[name]
		if rule_codec then return rule_codec.data_type end
		if rule_kind == "text" or not definition then return { discriminator = "text" } end
		if rule_kind == "number" then return { discriminator = "number", is_integer = true, min_value = 0 } end
		local type_name = grammar.written_names[name] or name
		if not named_types[type_name] then
			named_types[type_name] = types.create_any_type("")
			named_types[type_name] = rule_kind == "choice" and definition.discriminator == "one of" and type_from_alternatives(definition.nodes) or type_from_parts(get_parts(definition))
		end
		return { discriminator = "named", name = type_name }
	end

	-- Parsing: value_from_... mirrors type_from_... with the matched text.
	local value_from_rule, value_from_alternatives
	--: FoundValues = { fields = Map(String, Json), items_by_field = Map(String, List(Json)) }
	local function add_value(found, repeated_field_names, name, value)
		--: is(found, FoundValues)
		--: is(repeated_field_names, Set(String))
		--: is(name, String)
		--: is(value, Json)
		--: returns()
		if not repeated_field_names[name] then found.fields[name] = value return end
		local items = found.items_by_field[name] or {}
		items[#items + 1] = value
		if #items == 1 then found.items_by_field[name], found.fields[name] = items, { discriminator = "list", items = items } end
	end
	--: RecordShape = { sole_part = Optional(RecordPart), repeated_field_names = Set(String), nodes = List(Node) }
	local shape_by_node = {}
	--: is(shape_by_node, Map(Node, RecordShape))
	local function get_shape(node)
		--: is(node, Node)
		--: returns(RecordShape)
		local known_shape = shape_by_node[node]
		if known_shape then return known_shape end
		local parts, repeated_field_names = get_parts(node), {}
		--: is(repeated_field_names, Set(String))
		for _, part in ipairs(parts) do if part.is_repeated then repeated_field_names[part.name] = true end end
		local shape = { sole_part = get_sole_part(parts), repeated_field_names = repeated_field_names, nodes = {} }
		--: is(shape, RecordShape)
		shape_by_node[node] = shape
		return shape
	end
	-- Returns the sequence of the nodes after a keyword, always the same one for each node, so that its shape is only computed once.
	local following_row_by_node = {}
	--: is(following_row_by_node, Map(Node, Node))
	local function get_following_row(node, nodes)
		--: is(node, Node)
		--: is(nodes, List(Node))
		--: returns(Node)
		local known_row = following_row_by_node[node]
		if known_row then return known_row end
		local following_row = { discriminator = "row", nodes = nodes }
		--: is(following_row, Node)
		following_row_by_node[node] = following_row
		return following_row
	end

	local collect_values
	local function value_from_node(node, tree, text)
		--: is(node, Node)
		--: is(tree, MatchTree)
		--: is(text, String)
		--: returns(Json)
		local shape = get_shape(node)
		local found = { fields = {}, items_by_field = {} }
		--: is(found, FoundValues)
		collect_values(node, tree, text, found, shape.repeated_field_names)
		local sole_part = shape.sole_part
		if sole_part then
			local value = found.fields[sole_part.name]
			if value ~= nil then return value end
			if sole_part.is_repeated then return { discriminator = "list", items = {} } end
			return { discriminator = "null" }
		end
		return { discriminator = "object", fields = found.fields }
	end

	function collect_values(node, tree, text, found, repeated_field_names)
		--: is(node, Node)
		--: is(tree, MatchTree)
		--: is(text, String)
		--: is(found, FoundValues)
		--: is(repeated_field_names, Set(String))
		--: returns()
		if is_punctuation(node) then return end
		if node.discriminator == "rule" then add_value(found, repeated_field_names, grammar.written_names[node.name] or node.name, value_from_rule(node.name, tree, text))
		elseif node.discriminator == "text" then
			local keyword = get_keyword(node)
			if keyword then add_value(found, repeated_field_names, keyword, true) end
		elseif node.discriminator == "row" then
			local keyword, keyword_index, following_nodes = find_keyword(node)
			for i, inner_node in ipairs(node.nodes) do
				local child_tree = tree.children[i]
				if keyword and keyword_index and following_nodes and i == keyword_index then
					local following_trees = {}
					--: is(following_trees, List(MatchTree))
					for j = keyword_index + 1, #node.nodes do following_trees[#following_trees + 1] = tree.children[j] end
					local following_row = get_following_row(node, following_nodes)
					add_value(found, repeated_field_names, keyword, #get_parts(following_row) == 0 or value_from_node(following_row, { from = tree.from, to = tree.to, alternative_index = 1, children = following_trees }, text))
					return
				end
				if child_tree then collect_values(inner_node, child_tree, text, found, repeated_field_names) end
			end
		elseif node.discriminator == "again" then
			if #tree.children == 0 and tree.to > tree.from then return add_value(found, repeated_field_names, default_field_name, text:sub(tree.from, tree.to - 1)) end
			for _, child_tree in ipairs(tree.children) do collect_values(node.node, child_tree, text, found, repeated_field_names) end
		elseif node.discriminator == "one of" then
			local alternative, child_tree = node.nodes[tree.alternative_index], tree.children[1]
			if are_rule_references(node.nodes) and alternative and child_tree then return collect_values(alternative, child_tree, text, found, repeated_field_names) end
			add_value(found, repeated_field_names, default_field_name, value_from_alternatives(node.nodes, tree, text))
		else add_value(found, repeated_field_names, default_field_name, text:sub(tree.from, tree.to - 1)) end
	end

	function value_from_alternatives(nodes, tree, text)
		--: is(nodes, List(Node))
		--: is(tree, MatchTree)
		--: is(text, String)
		--: returns(Json)
		local alternative, child_tree = nodes[tree.alternative_index], tree.children[1]
		if not alternative or not child_tree then return text:sub(tree.from, tree.to - 1) end
		local keyword = get_keyword(alternative)
		if keyword then return keyword end
		if not has_parts(alternative) and alternative.discriminator ~= "rule" then return text:sub(child_tree.from, child_tree.to - 1) end
		return value_from_node(alternative, child_tree, text)
	end

	function value_from_rule(name, tree, text)
		--: is(name, String)
		--: is(tree, MatchTree)
		--: is(text, String)
		--: returns(Json)
		local rule_kind, definition, rule_codec = get_rule_kind(name), rules[name], rule_codecs[name]
		local matched_text = text:sub(tree.from, tree.to - 1)
		if rule_codec then return rule_codec.value_from_text(matched_text) end
		if rule_kind == "number" then return tonumber(matched_text) or matched_text end
		local child_tree = tree.children[1]
		if rule_kind == "text" or not definition or not child_tree then return matched_text end
		if rule_kind == "choice" and definition.discriminator == "one of" then return value_from_alternatives(definition.nodes, child_tree, text) end
		return value_from_node(definition, child_tree, text)
	end

	local function parse_rule_value(name, text)
		--: is(name, String)
		--: is(text, String)
		--: returns(Optional(Json), Optional(Number))
		local key = name:lower()
		local result = nil
		--: is(result, Optional(MatchTree))
		furthest_position = 1
		get_matcher(create_rule_node(key))(text, 1, function(to, tree)
			--: is(to, Number)
			--: is(tree, MatchTree)
			if to > furthest_position then furthest_position = to end
			if to ~= #text + 1 then return false end
			result = tree
			return true
		end)
		local match_tree = result
		if not match_tree then return nil, furthest_position end
		return value_from_rule(key, match_tree, text), nil
	end

	-- Formatting: A cursor counts for each field of a record how many of its values have been written.
	--: FieldCursor = { fields = Map(String, Json), used_count_by_field = Map(String, Number), remaining_count = Number }
	local format_rule, format_alternatives, format_node

	local function matches_node(node, text)
		--: is(node, Node)
		--: is(text, String)
		--: returns(Boolean)
		return get_matcher(node)(text, 1, function(to)
			--: is(to, Number)
			return to == #text + 1
		end)
	end
	local function create_cursor(node, value)
		--: is(node, Node)
		--: is(value, Json)
		--: returns(Optional(FieldCursor))
		local shape = get_shape(node)
		local sole_part = shape.sole_part
		local fields = sole_part and { [sole_part.name] = value } or schema.fields_from_json(value)
		--: is(fields, Optional(Map(String, Json)))
		if not fields then return nil end
		local used_count_by_field, remaining_count = {}, 0
		--: is(used_count_by_field, Map(String, Number))
		for name, field_value in pairs(fields) do
			local items = shape.repeated_field_names[name] and schema.items_from_json(field_value)
			remaining_count = remaining_count + (items and #items or field_value == false and 0 or 1)
		end
		return { fields = fields, used_count_by_field = used_count_by_field, remaining_count = remaining_count }
	end
	local function take_next_value(cursor, repeated_field_names, name)
		--: is(cursor, FieldCursor)
		--: is(repeated_field_names, Set(String))
		--: is(name, String)
		--: returns(Optional(Json))
		local value, use_count = cursor.fields[name], (cursor.used_count_by_field[name] or 0) + 1
		if value == nil or value == false then return nil end
		local items = repeated_field_names[name] and schema.items_from_json(value)
		local next_value = nil
		--: is(next_value, Optional(Json))
		if items then next_value = items[use_count] elseif use_count == 1 then next_value = value end
		if next_value ~= nil then
			cursor.used_count_by_field[name] = use_count
			cursor.remaining_count = cursor.remaining_count - 1
		end
		return next_value
	end
	local function copy_cursor(cursor)
		--: is(cursor, FieldCursor)
		--: returns(FieldCursor)
		local used_count_by_field = {}
		--: is(used_count_by_field, Map(String, Number))
		for name, use_count in pairs(cursor.used_count_by_field) do used_count_by_field[name] = use_count end
		return { fields = cursor.fields, used_count_by_field = used_count_by_field, remaining_count = cursor.remaining_count }
	end

	local function format_value_as_node(node, value)
		--: is(node, Node)
		--: is(value, Json)
		--: returns(Optional(String))
		local cursor = create_cursor(node, value)
		if not cursor then return nil end
		local text, next_cursor = format_node(node, cursor, get_shape(node).repeated_field_names)
		if not text or not next_cursor or next_cursor.remaining_count > 0 then return nil end
		return text
	end

	-- Returns the text and the cursor after it, or nil if the node can't express the remaining fields.
	function format_node(node, cursor, many)
		--: is(node, Node)
		--: is(cursor, FieldCursor)
		--: is(many, Set(String))
		--: returns(Optional(String), Optional(FieldCursor))
		if is_punctuation(node) then
			if node.discriminator == "text" then return node.text, cursor end
			if node.discriminator == "rule" then
				local definition = rules[node.name]
				return node.name == "crlf" and "\r\n" or node.name == "dquote" and '"' or definition and definition.discriminator == "text" and definition.text or " ", cursor
			end
			if node.discriminator == "again" then
				if node.min_repetitions == 0 then return "", cursor end
				local repeated_text = format_node(node.node, cursor, many)
				return repeated_text and repeated_text:rep(node.min_repetitions), cursor
			end
			if node.discriminator == "row" then
				local parts = {}
				--: is(parts, List(String))
				for i, inner_node in ipairs(node.nodes) do parts[i] = format_node(inner_node, cursor, many) or "" end
				return table.concat(parts), cursor
			end
			local first_alternative = node.discriminator == "one of" and node.nodes[1]
			if first_alternative then return format_node(first_alternative, cursor, many) end
			return nil, nil
		end
		if node.discriminator == "rule" then
			local next_cursor = copy_cursor(cursor)
			local value = take_next_value(next_cursor, many, grammar.written_names[node.name] or node.name)
			if value == nil then return nil, nil end
			return format_rule(node.name, value), next_cursor
		elseif node.discriminator == "text" then
			local keyword = get_keyword(node)
			if not keyword then return node.text, cursor end
			local next_cursor = copy_cursor(cursor)
			if take_next_value(next_cursor, many, keyword) == nil then return nil, nil end
			return node.text, next_cursor
		elseif node.discriminator == "row" then
			local keyword, keyword_index, following_nodes = find_keyword(node)
			local parts, current_cursor = {}, cursor
			--: is(parts, List(String))
			for i, inner_node in ipairs(node.nodes) do
				if keyword and keyword_index and following_nodes and i == keyword_index and inner_node.discriminator == "text" then
					local next_cursor = copy_cursor(current_cursor)
					local value = take_next_value(next_cursor, many, keyword)
					if value == nil then return nil, nil end
					local following_row = get_following_row(node, following_nodes)
					local text = nil
					--: is(text, Optional(String))
					if #get_parts(following_row) == 0 then text = format_node(following_row, { fields = {}, used_count_by_field = {}, remaining_count = 0 }, {}) else text = format_value_as_node(following_row, value) end
					if not text then return nil, nil end
					parts[#parts + 1] = inner_node.text .. text
					return table.concat(parts), next_cursor
				end
				local text, next_cursor = format_node(inner_node, current_cursor, many)
				if not text or not next_cursor then return nil, nil end
				parts[#parts + 1], current_cursor = text, next_cursor
			end
			return table.concat(parts), current_cursor
		elseif node.discriminator == "again" then
			local parts, current_cursor, count = {}, cursor, 0
			--: is(parts, List(String))
			while count < node.max_repetitions do
				local text, next_cursor = format_node(node.node, current_cursor, many)
				-- A repetition that uses no value is only written as often as the grammar requires.
				if not text or not next_cursor or next_cursor.remaining_count == current_cursor.remaining_count then break end
				parts[#parts + 1], current_cursor, count = text, next_cursor, count + 1
			end
			while count < node.min_repetitions do
				local text, next_cursor = format_node(node.node, current_cursor, many)
				if not text or not next_cursor then return nil, nil end
				parts[#parts + 1], current_cursor, count = text, next_cursor, count + 1
			end
			return table.concat(parts), current_cursor
		elseif node.discriminator == "one of" then
			if are_rule_references(node.nodes) then
				for _, alternative in ipairs(node.nodes) do
					local text, next_cursor = format_node(alternative, cursor, many)
					if text and next_cursor then return text, next_cursor end
				end
				return nil, nil
			end
			local next_cursor = copy_cursor(cursor)
			local value = take_next_value(next_cursor, many, default_field_name)
			if value == nil then return nil, nil end
			return format_alternatives(node.nodes, value), next_cursor
		end
		local next_cursor = copy_cursor(cursor)
		local value = take_next_value(next_cursor, many, default_field_name)
		if type(value) ~= "string" or not matches_node(node, value) then return nil, nil end
		return value, next_cursor
	end

	function format_alternatives(alternatives, value)
		--: is(alternatives, List(Node))
		--: is(value, Json)
		--: returns(Optional(String))
		for _, alternative in ipairs(alternatives) do
			local keyword = get_keyword(alternative)
			local text = nil
			--: is(text, Optional(String))
			if keyword then text = type(value) == "string" and value:lower() == keyword:lower() and keyword or nil
			elseif not has_parts(alternative) and alternative.discriminator ~= "rule" then
				local value_text = type(value) == "number" and json.serialize_number(value) or value
				text = type(value_text) == "string" and matches_node(alternative, value_text) and value_text or nil
			else text = format_value_as_node(alternative, value) end
			if text then return text end
		end
		return nil
	end

	-- The values that are being written, by rule. A rule can contain itself, such as search-key in "(" search-key ")". Trying the same
	-- value again inside of it would never end.
	local values_in_progress_by_rule = {}
	--: is(values_in_progress_by_rule, Map(String, Set(Json)))
	local format_rule_once
	function format_rule(name, value)
		--: is(name, String)
		--: is(value, Json)
		--: returns(Optional(String))
		if not values_in_progress_by_rule[name] then values_in_progress_by_rule[name] = {} end
		local values_in_progress = values_in_progress_by_rule[name]
		if values_in_progress[value] then return nil end
		values_in_progress[value] = true
		local text = format_rule_once(name, value)
		values_in_progress[value] = nil
		return text
	end
	function format_rule_once(name, value)
		--: is(name, String)
		--: is(value, Json)
		--: returns(Optional(String))
		local rule_kind, definition, rule_codec = get_rule_kind(name), rules[name], rule_codecs[name]
		if rule_codec then return rule_codec.text_from_value(value) end
		if not definition then return nil end
		if rule_kind == "text" or rule_kind == "number" then
			local value_text = type(value) == "number" and json.serialize_number(value) or value
			if type(value_text) == "string" and matches_node(definition, value_text) then return value_text end
			return nil
		end
		if rule_kind == "choice" and definition.discriminator == "one of" then return format_alternatives(definition.nodes, value) end
		return format_value_as_node(definition, value)
	end

	local function format_rule_value(name, value)
		--: is(name, String)
		--: is(value, Json)
		--: returns(Optional(String), Optional(String))
		local text = format_rule(name:lower(), value)
		if not text then return nil, name .. " has no way to say this" end
		return text, nil
	end

	local function get_command_arguments(name)
		--: is(name, String)
		--: returns(Optional(CommandArguments))
		local definition = rules[name:lower()]
		if not definition then return nil end
		local keyword = get_keyword(definition)
		if keyword then return { keyword = keyword, fields = {}, sole_field = nil } end
		local command_keyword, _, argument_nodes = find_keyword(definition)
		if not command_keyword or not argument_nodes then return nil end
		local parts = get_parts(get_following_row(definition, argument_nodes))
		local fields, sole_part = {}, get_sole_part(parts)
		--: is(fields, List(types.Field))
		for _, part in ipairs(parts) do fields[#fields + 1] = { name = part.name, data_type = type_from_part(part), is_required = not part.is_optional } end
		return { keyword = command_keyword, fields = fields, sole_field = sole_part and sole_part.name }
	end

	return { parse_rule_value = parse_rule_value, format_rule_value = format_rule_value, get_command_arguments = get_command_arguments, named_types = named_types, get_rule_type = function(name)
		--: is(name, String)
		return type_from_rule(name:lower())
	end }
end

return M

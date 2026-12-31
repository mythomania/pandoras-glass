-- places.lua [--write]: finds every place of the grammar for lua/formatting: programs grown by one or two tokens anywhere, of which those that show a new place are grown further. One that only
-- lacks its end gets it from the messages of the parser, which say what it expects. So the grammar is what syntax.lua reads, and what it learns to read shows up here.
-- Compares them with lua/formatting/grammar_position_list.lua. For places that aren't there yet, it says what the repository's style answers only by a general rule. It fails if there are any, or some are gone.
--   --write: gives that file as it should be instead
-- It also looks for ways to write one program that no style is asked about: of all grown programs with the same tree, lua/formatting/canonical_style.lua has to make the same text.
local outside = ...
local flat = require("annotated_lua.flat")
local syntax = require("annotated_lua.syntax")
local layout = outside.library("formatting.layout")
local places = outside.library("formatting.grammar_positions")
local plainest = outside.library("formatting.canonical_style")
local source_edits = outside.library("text.source_edits")
local spelling = outside.library("formatting.spelling")
local styles = outside.library("formatting.style")

local grammar = flat.grammar
local MARK = "--:"
local terminals = {}
for _, name in ipairs(grammar.token_names) do
	if name == "name" then
		break
	end
	terminals[#terminals + 1] = name
end
for _, name in ipairs({ "a", "1", "'s'", "[[s]]", MARK, "\n" }) do
	terminals[#terminals + 1] = name
end
-- LuaJIT reads the "=" of these only right after the operator. Which operators have one is for the parser to say.
for index = 1, #terminals do
	local name = terminals[index]
	if name:find("^%p+$") and syntax.parse("a " .. name .. "= a") and not syntax.parse("a " .. name .. " = a") then
		terminals[#terminals + 1] = name .. "="
		terminals[#terminals + 1] = name .. "=="
	end
end

-- found[place]: a program that has it, and which of its tokens is the second. seen: by the tree, the programs that have it
local found, order, pool, parses = {}, {}, {}, 0
local children, seen, tried = {}, {}, {}

local function shape(program)
	return table.concat(program.node_kind, ",") .. ";" .. table.concat(program.node_parent, ",") .. ";" .. table.concat(program.node_field, ",") .. ";"
		.. table.concat(program.node_content, ";")
end

local function add(text)
	if tried[text] then
		return
	end
	tried[text] = true
	parses = parses + 1
	local program = flat.read(text, true)
	if not program then
		return
	end
	local is_new = false
	places.for_each_gap(program, grammar, function(kind, after, before, token)
		local key = kind .. "\t" .. after .. "\t" .. before
		if not found[key] and not key:find("comment", 1, true) then
			found[key], order[#order + 1] = { text = text, token = token }, key
			is_new = true
		end
	end)
	for node = 2, #program.node_kind do
		local parent = grammar.node_kind_names[program.node_kind[program.node_parent[node]]]
		local key = parent .. "\t" .. grammar.field_names[program.node_field[node] - #grammar.token_names]
		children[key] = children[key] or {}
		children[key][grammar.node_kind_names[program.node_kind[node]]] = true
	end
	if is_new then
		pool[#pool + 1] = text
	end
	local key = shape(program)
	seen[key] = seen[key] or {}
	seen[key][#seen[key] + 1] = text
end

-- Whether nothing was wrong with a text but that it ended.
local function is_unfinished(text, mistake)
	return mistake.from > #text - 1 or mistake.message:find("near the end of the", 1, true) ~= nil
end
local LONGEST = 12
local function complete(text)
	for _ = 1, LONGEST do
		local _, mistake = syntax.parse(text)
		if not mistake then
			add(text)
			return
		end
		local label = mistake.message:match("^undefined label '(.-)'")
		if label then
			text = text .. " :: " .. label .. " ::"
		elseif is_unfinished(text, mistake) then
			text = text .. " " .. (mistake.message:match("^'(.-)' ") or "a") .. " "
		else
			return
		end
	end
end

for _, text in ipairs({ "", "a ( )", "while a do end", "repeat until a", "if a then end", "for a = a , a do end", "for a in a do end",
	"a = function ( ) end", "a = a -> a", "a = a" }) do
	add(text)
end
local at = 1
while pool[at] do
	local tokens = {}
	for token in pool[at]:gmatch("[^ ]+") do
		tokens[#tokens + 1] = token
	end
	for cut = 0, #tokens do
		local before, after = table.concat(tokens, " ", 1, cut), table.concat(tokens, " ", cut + 1)
		for drop = 0, math.min(2, #tokens - cut) do
			local rest = drop == 0 and after or table.concat(tokens, " ", cut + drop + 1)
			if drop > 0 then
				add(before .. " " .. rest)
			end
			for _, terminal in ipairs(terminals) do
				local one = before .. " " .. terminal .. " "
				add(one .. rest)
				-- A pair whose first token never fits there isn't tried.
				local _, mistake = syntax.parse(one)
				if not mistake or is_unfinished(one, mistake) then
					complete(one)
					for _, second in ipairs(terminals) do
						add(one .. second .. " " .. rest)
						if drop == 0 then
							complete(one .. second .. " ")
						end
					end
				end
			end
		end
	end
	at = at + 1
end

-- What the language allows at a place: the same tree with that between the two tokens.
local function allowed(key)
	local one = found[key]
	local program = flat.read(one.text, true)
	local from, to = program.token_end[one.token - 1], program.token_end[one.token - 1]
	while from > 0 and one.text:find("^%s", from) do
		from = from - 1
	end
	local level = 0
	for token = 1, one.token - 1 do
		local name = grammar.token_names[program.token_kind[token]]
		level = level + (name == "annotation" and 1 or name == "annotation_end" and -1 or 0)
	end
	local own = shape(program)
	local result = "none"
	for _, try in ipairs({ { "space", " " }, { "line", "\n" .. (MARK .. " "):rep(level) } }) do
		local other = flat.read(one.text:sub(1, from) .. try[2] .. one.text:sub(to + 1), true)
		if other and shape(other) == own then
			result = try[1]
		end
	end
	return result
end
table.sort(order)
local lines, now = {}, {}
for index, key in ipairs(order) do
	lines[index] = allowed(key) .. "\t" .. key
	now[key] = true
end
local kinds_of = {}
for key, kinds in pairs(children) do
	local names = {}
	for kind in pairs(kinds) do
		names[#names + 1] = kind
	end
	table.sort(names)
	kinds_of[#kinds_of + 1] = key .. "\t" .. table.concat(names, " ")
end
table.sort(kinds_of)

if outside.arguments[1] == "--write" then
	local function listed(list)
		local parts = {}
		for index, one in ipairs(list) do
			parts[index] = "\t\t" .. ("%q"):format(one):gsub("\\9", "\\t") .. ",\n"
		end
		return table.concat(parts)
	end
	local text = "-- Made by lua/annotated_lua/places.lua --write from what lua/annotated_lua/syntax.lua reads. Which kinds of nodes have which neighbors in\n"
	text = text .. "-- them, after what the language allows between the two; and which kinds each of their fields can have.\n"
		.. "local M = {\n\tgap_positions = {\n" .. listed(lines) .. "\t},\n\tchildren = {\n" .. listed(kinds_of) .. "\t},\n}\n--: is(M, { gap_positions = List(String), children = List(String) })\n\nreturn M\n"
	-- As the other generators do it.
	local settings = require("pdog.conventions").formatting
	if settings.is_on then
		local format = outside.library("formatting.formatter").create_formatter({ syntax_tree_reader = flat, compile_to_bytecode = outside.compile }, outside.library(settings.style))
		local edits, result = format.list_edits(text)
		text = edits and result or error(result, 0)
	end
	outside.print((text:gsub("\n$", "")))
	return true
end

local failures = 0
local function fail(text)
	failures = failures + 1
	outside.print_error(text)
end
local known, gained = places.get_allowed_gaps(), {}
for _, line in ipairs(lines) do
	local what, key = line:match("^(%l+)\t(.*)$")
	if not known[key] then
		fail("a place that lua/formatting/grammar_position_list.lua doesn't have: " .. key:gsub("\t", " ") .. ", as in `" .. found[key].text:gsub("\n", "\\n") .. "`")
		local inside, after, before = key:match("^(.-)\t(.-)\t(.*)$")
		gained[#gained + 1] = { inside = inside, after = after, before = before }
	elseif known[key] ~= what then
		fail("the language allows something else than listed at " .. key:gsub("\t", " ") .. ": " .. what)
	end
end
for key in pairs(known) do
	if not now[key] then
		fail("a listed place that isn't in the grammar: " .. key:gsub("\t", " "))
	end
end
local own_style = outside.library(require("pdog.conventions").formatting.style)
for _, text in ipairs(styles.describe_general_answers(own_style, gained)) do
	fail("  in the repository's style, " .. text)
end
if #gained > 0 then
	outside.print("Once the style answers them as it should: bin/pdog start=annotated_lua.run places.lua --write > lua/formatting/grammar_position_list.lua")
end

-- Two texts of one program.
local lay_out, respell = layout.compile_layout(plainest, grammar, known, spelling.layout_options_from_style(plainest)), spelling.compile_spelling(plainest, grammar)
local function plain(text)
	for _ = 1, 8 do
		local own = respell(flat.read(text, false))
		if #own == 0 then
			local result, problems = lay_out(flat.read(text, false))
			return problems[1] or source_edits.apply(text, result)
		end
		text = source_edits.apply(text, own)
		if not flat.read(text, false) then
			return "unreadable: " .. text
		end
	end
	return "endless: " .. text
end
local groups, compared, uncovered, shown, examples = 0, 0, 0, {}, {}
for _, texts in pairs(seen) do
	if texts[2] then
		groups = groups + 1
		local first = plain(texts[1])
		for index = 2, #texts do
			local other = plain(texts[index])
			compared = compared + 1
			if other ~= first then
				local text = ("`%s` and `%s` are the same program, but come out as `%s` and `%s`"):format(texts[1], texts[index], first, other):gsub("\n", "\\n")
				-- One example for each two texts that take the place of each other.
				local one, two = first:gmatch("%S+"), other:gmatch("%S+")
				local left, right
				repeat
					left, right = one(), two()
				until left ~= right
				local kind = tostring(left) .. " " .. tostring(right)
				if not examples[kind] then
					shown[#shown + 1] = kind
				end
				if not examples[kind] or #text < #examples[kind] then
					examples[kind] = text
				end
				uncovered = uncovered + 1
			end
		end
	end
end
table.sort(shown, function(a, b)
	return #a < #b or #a == #b and a < b
end)
for index = 1, math.min(#shown, 20) do
	fail(examples[shown[index]])
end
outside.print(("places: %d in %d programs; %d ways to write %d of them, %d not covered; %d failures, %.0f s"):format(#order, parses, compared, groups, uncovered,
	failures, outside.clock()))
return failures == 0

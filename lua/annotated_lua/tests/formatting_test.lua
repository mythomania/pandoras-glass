-- formatting_test.lua <seed> <styles>: random styles, of which those without faults have to format random programs, spaced at random, into the same programs, and settle at once; so
-- what lua/formatting/style.lua finds no fault with is held against what lua/formatting/layout.lua does. A style that never looks at how the author wrote it has to make one text of all spacings.
-- Also what puts the edits into a file (lua/text/source_edits.lua), with somebody who changes it at each moment, and programs that are deep or long.
local outside = ...
local flat = require("annotated_lua.flat")
local generate = require("annotated_lua.tests.programs")
local formatter = outside.library("formatting.formatter")
local pieces = outside.library("formatting.style_components")
local places = outside.library("formatting.grammar_positions")
local source_edits = outside.library("text.source_edits")
local spelling = outside.library("formatting.spelling")
local s = outside.library("formatting.style")

local random = outside.random(tonumber(outside.arguments[1]))
local count = tonumber(outside.arguments[2])
local grammar = flat.grammar
local tools = { syntax_tree_reader = flat, compile_to_bytecode = outside.compile }
local failures = 0
local function fail(...)
	failures = failures + 1
	if failures <= 10 then
		outside.print_error(table.concat({ ... }, "\n"))
	end
end
local function pick(list)
	return list[random(#list)]
end

local listed, keys = places.get_allowed_gaps(), {}
for key in pairs(listed) do
	keys[#keys + 1] = key
end
table.sort(keys)

-- Other white space where the grammar allows it: a line, several, or spaces.
local function spaced(text)
	local program = flat.read(text, false)
	local edits, reached = {}, 0
	places.for_each_gap(program, grammar, function(kind, after, before, token)
		local to = program.token_end[token - 1] or 0
		local from = to
		while from > 0 and text:find("^[ \t\n]", from) do
			from = from - 1
		end
		local what = listed[kind .. "\t" .. after .. "\t" .. before]
		if kind == "Annotation" or after:find("comment", 1, true) or before:find("comment", 1, true) or not what or what == "none" or from == to or from < reached
			or text:sub(1, from):match("[^\n]*$"):find("--", 1, true) or random(3) > 1 then
			return
		end
		edits[#edits + 1] = { from_byte = from, to_byte = to, replacement = what == "line" and pick({ "\n", " ", "\n\n\n", "   ", "\n\t\t" }) or pick({ " ", "  ", "\t" }) }
		reached = to
	end)
	local new = source_edits.apply(text, edits)
	return flat.read(new, false) and outside.compile(new) == outside.compile(text) and new or text
end

local function condition()
	local width = pick({ 20, 60, 100 })
	local one = pick({
		s.fits(width), s.first_line_fits(width), s.last_opens(width), s.next_fits(width), s.next_spans(width), s.last_spans(width),
		s.ends_with("Function Table"), s.next_is("Table Call"), s.last_is("Function"), s.more_than(random(0, 2), pick({ "items", "args", "body", "key" })), s.only("Name String Number"), s.has_block(),
		s.inside(pick({ "Call", "Table", "Function" })),
	})
	return random(4) == 1 and s.not_(one) or one
end
local function override()
	local inside, after, before = pick(keys):match("^(.-)\t(.-)\t(.*)$")
	local where = s.position_pattern(inside, after, before)
	local kind = random(6)
	local one = kind == 1 and s.depth(where, pick(s.ANSWERS.depth)) or kind == 2 and s.run(s.position_pattern(inside, "_", "_"), pick(s.ANSWERS.run)) or s.gap(where, pick(s.ANSWERS.gap))
	return random(2) == 1 and s.when(condition(), one) or one
end
local function random_style()
	local width, of = pick({ 20, 60, 100, 160 }), {}
	for index = 1, random(0, 3) do
		of[index] = override()
	end
	local own = {
		pieces.comments_stay, pieces.annotations_stay, pieces.blocks(pick({ s.fits(width), s.all_of({ s.not_(s.more_than(1, pieces.BLOCKS)), s.fits(width) }), s.not_(s.broken_at(s.position_pattern("_", ") do repeat then else", pieces.BLOCKS))) })),
		pick({ pieces.author_blanks, pieces.no_blanks, pieces.blanks_around_long(width) }), pick({ pieces.filled_tables(width), pieces.listed_tables(width) }), pieces.filled_lists(width),
		pieces.operators_lead(width), pieces.ternaries_lead(width), pieces.usual_spaces, pieces.indentation, pieces.line_break_groups,
	}
	for _, one in ipairs(own) do
		of[#of + 1] = one
	end
	local names = {}
	for name in pairs(spelling.ANSWERS_BY_CHOICE) do
		names[#names + 1] = name
	end
	table.sort(names)
	for _, name in ipairs(names) do
		if random(3) == 1 then
			of[#of + 1] = s.spelling(name, pick(spelling.ANSWERS_BY_CHOICE[name]))
		end
	end
	of[#of + 1] = pieces.spelled_as_is
	return s.first_match(of)
end

local make = generate(random)
local program
function program()
	local sources = make(random() * 0.3)
	local names = {}
	for name in pairs(sources) do
		names[#names + 1] = name
	end
	table.sort(names)
	local text = sources[pick(names)]
	return flat.read(text, false) and outside.compile(text) and text or program()
end

local plainest = assert(formatter.create_formatter(tools, outside.library("formatting.canonical_style")))
local sound, tried, texts = 0, 0, 0
while sound < count and tried < 40 * count do
	tried = tried + 1
	local style = random_style()
	local format = formatter.create_formatter(tools, style)
	if format then
		sound = sound + 1
		local text = program()
		for _, source in ipairs({ text, spaced(text) }) do
			texts = texts + 1
			local ran, edits, new = pcall(format.list_edits, source)
			if not ran then
				fail("style " .. tried .. ": " .. edits, source)
			elseif not edits then
				fail("style " .. tried .. ": " .. new, source)
			elseif source_edits.apply(source, edits) ~= new then
				fail("style " .. tried .. ": the edits don't make the text", source)
			end
		end
		local bare = text:gsub("%-%-[^\n]*", "")
		if flat.read(bare, false) then
			local _, one = plainest.list_edits(bare)
			local other_edits, other = plainest.list_edits(spaced(bare))
			if not other_edits or one ~= other then
				fail("the plainest style makes two texts of one program:", one, other)
			end
		end
	end
end
if sound < count then
	fail(("only %d of %d styles have no faults"):format(sound, tried))
end

-- Two lists of edits as one.
local function random_edits(text)
	local edits, at = {}, 0
	while true do
		local from = at + random(0, 6)
		local to = from + random(0, 4)
		if to > #text or random(8) == 1 then
			return edits
		end
		edits[#edits + 1], at = { from_byte = from, to_byte = to, replacement = pick({ "", "x", "yz", "uvw\n" }) }, to
	end
end
for _ = 1, 50 * count do
	local text = ("abcdefghijklmnopqrstuvwxyz"):sub(1, random(0, 26))
	local first = random_edits(text)
	local middle = source_edits.apply(text, first)
	local second = random_edits(middle)
	local both = source_edits.compose(text, first, second)
	if not both or source_edits.apply(text, both) ~= source_edits.apply(middle, second) then
		fail("composed edits do something else than one after the other to " .. text)
	end
end

-- Somebody else writes the file right before one of the steps, or a step fails. Nobody's text may be lost, and what `put` says has to be so.
local moments = 0
for _, can_exchange in ipairs({ true, false }) do
	for _, trouble in ipairs({ "another", "failure" }) do
		local step, is_met = 0, true
		while is_met do
			step, is_met = step + 1, false
			local disk, at, is_put = { file = "old" }, 0, false
			local function moment()
				at = at + 1
				if at == step then
					is_met, moments = true, moments + 1
					if trouble == "another" then
						disk.file, is_put = "another's", true
					end
					return trouble == "failure"
				end
			end
			local files = {
				realpath = function(path) return not moment() and path or nil end,
				status = function() return not moment() and { permission_bits = 420 } or nil end,
				is_path_free = function(path) return not moment() and disk[path] == nil end,
				set_permissions = function() return not moment() end,
				read_file = function(path) return not moment() and disk[path] or nil end,
				replace_file = function(path, bytes)
					if moment() then
						return nil, "full"
					end
					disk[path] = bytes
					return true
				end,
				exchange_names = function(one, other)
					if not can_exchange or moment() then
						return nil
					end
					disk[one], disk[other] = disk[other], disk[one]
					return true
				end,
				rename_and_replace = function(one, other)
					if moment() then
						return nil, "no"
					end
					disk[other], disk[one] = disk[one], nil
					return true
				end,
				remove_file_or_link = function(path)
					if not moment() then
						disk[path] = nil
					end
					return true
				end,
			}
			local good = source_edits.write_if_unchanged(files, function(bytes) return "hash of " .. bytes end, "file", "hash of old", "new")
			local has_others = false
			for _, bytes in pairs(disk) do
				has_others = has_others or bytes == "another's"
			end
			-- Between the last look and the rename, only an exchange can tell.
			local is_blind = not can_exchange and trouble == "another" and at == step
			if is_put and not has_others and not is_blind then
				fail(("another's text is lost at step %d, %s exchange"):format(step, can_exchange and "with" or "without"))
			elseif not is_put and good and disk.file ~= "new" or not good and not is_put and disk.file ~= "old" then
				fail(("it says %s, and the file has %s, after a failure at step %d"):format(tostring(good), tostring(disk.file), step))
			end
		end
	end
end

local own = assert(formatter.create_formatter(tools, outside.library("formatting.repository")))
-- Which blocks this repository has on one line: { source, what it becomes }, the same if there is no second.
for _, case in ipairs({
	{ "for _, one in ipairs(all) do if one then return true end end", "for _, one in ipairs(all) do\n\tif one then return true end\nend" },
	{ "while a do for i = 1, 2 do if b then c() end end end", "while a do\n\tfor i = 1, 2 do\n\t\tif b then c() end\n\tend\nend" },
	{ "repeat do a() end until b", "repeat\n\tdo a() end\nuntil b" },
	{ "do repeat a() until b end", "do\n\trepeat a() until b\nend" },
	{ "if a then b() else do c() end end", "if a then\n\tb()\nelse\n\tdo c() end\nend" },
	{ "if a then b(function() c() end) end", "if a then\n\tb(function() c() end)\nend" },
	{ "local f = function() return { a = function() return 1 end } end", "local f = function()\n\treturn { a = function() return 1 end }\nend" },
	-- What is in the condition isn't in the block.
	{ "if any(all, function(one) return one end) then return true end" },
	-- A function that is written as an expression has no block.
	{ "if a then b(x -> x + 1) end" },
	{ "if a then b() else c() end" }, { "for i = 1, 2 do a(i) end" }, { "function a() return 1 end" }, { "a(function() b() end)" },
}) do
	local wanted = (case[2] or case[1]) .. "\n"
	local edits, new = own.list_edits(case[1] .. "\n")
	if not edits or new ~= wanted then
		fail("the repository's style makes this:", new, "and not this:", wanted)
	end
end

local repository_style = outside.library("formatting.repository")
-- Here a condition is only used by a depth. The first program that a formatter gets has to be formatted like any later one.
local formatter_with_deeper_end = assert(formatter.create_formatter(tools, s.first_match({ s.when(s.inside("Chunk"), s.depth(s.position_pattern("While", "body", "end"), "deeper")), repository_style })))
for call = 1, 2 do
	local _, new = formatter_with_deeper_end.list_edits("while a do\n\tif b then c() end\nend\n")
	if new ~= "while a do\n\tif b then c() end\n\tend\n" then fail("call " .. call .. " of a formatter with a deeper `end` makes this:", new) end
end
-- This style puts a block on its own lines if the author has a line break after its `do`, `then` and so on. If that line break is always removed, formatting
-- twice can give another result, unless nothing in the same node asks about it.
local author_line_break_blocks = pieces.blocks(s.not_(s.broken_at(s.position_pattern("_", ") do repeat then else", pieces.BLOCKS))))
local space_after_do, space_before_end = s.gap(s.position_pattern("GenericFor", "do", "body"), "space"), s.gap(s.position_pattern("GenericFor", "body", "end"), "space")
if formatter.create_formatter(tools, s.first_match({ space_after_do, author_line_break_blocks, repository_style })) then fail("no fault is found in a style that removes a line break that it asks about") end
local _, faults = formatter.create_formatter(tools, s.first_match({ space_after_do, space_before_end, author_line_break_blocks, repository_style }))
for _, one in ipairs(faults) do fail("a fault is found in a style that removes a line break that it doesn't ask about: " .. one.message) end

local LONG = 5000
for name, text in pairs({
	concatenation = "return a" .. (" .. a"):rep(LONG), sum = "return a" .. (" + a"):rep(LONG), methods = "return a" .. (":b()"):rep(LONG), calls = "return a" .. ("()"):rep(LONG),
	branches = "if a then b() " .. ("elseif a then b() "):rep(LONG) .. "end", items = "return { " .. ("a, "):rep(LONG) .. "}", statements = ("a() "):rep(LONG),
	blocks = ("do "):rep(190) .. ("end "):rep(190), tables = "return " .. ("{ "):rep(190) .. ("}"):rep(190),
}) do
	-- What LuaJIT itself has no room for isn't of interest.
	if outside.compile(text) then
		local began = outside.clock()
		local edits, why = own.list_edits(text)
		if not edits then
			fail(name .. ": " .. why)
		elseif outside.clock() - began > 5 then
			fail(("%s take %.1f s"):format(name, outside.clock() - began))
		end
	end
end

outside.print(("formatting: %d styles without faults of %d, %d texts, %d moments of putting, %d failures"):format(sound, tried, texts, moments, failures))
return failures == 0

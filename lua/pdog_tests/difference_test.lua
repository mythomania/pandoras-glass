-- What is different between two texts (text.difference).
local handed = require("pdog_tests.handed")
local difference = require("text.difference")
local pieces = require("text.piece_tree")
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)
local eq = support.eq
local T = {}

local EXACT = { ignores_space = false } --: is(EXACT, difference.DifferenceOptions)
local function compared(before, after, how)
	local work = difference.new(pieces.from_text(before), pieces.from_text(after), how or EXACT)
	while not work:run_next_step(50) do end
	return work.regions
end

-- Regions are in order, don't touch, and putting the new lines in place of the old ones makes the new text.
local function check(before, after, regions)
	--: is(before, String); is(after, String); is(regions, List(difference.Region))
	--: returns()
	local out, at_before, at_after = {}, 0, 0
	for i, one in ipairs(regions) do
		assert(i == 1 or one.before_start_byte > at_before or one.after_start_byte > at_after, "they don't touch")
		local same = before:sub(at_before + 1, one.before_start_byte)
		eq(same, after:sub(at_after + 1, one.after_start_byte))
		out[#out + 1], out[#out + 2] = same, after:sub(one.after_start_byte + 1, one.after_end_byte)
		assert(one.before_start_byte == 0 or before:sub(one.before_start_byte, one.before_start_byte) == "\n", "whole lines")
		at_before, at_after = one.before_end_byte, one.after_end_byte
	end
	out[#out + 1] = before:sub(at_before + 1)
	eq(table.concat(out), after)
end

local function shown(before, after, how)
	local out = {}
	for _, one in ipairs(compared(before, after, how)) do
		out[#out + 1] = ("%s>%s"):format(before:sub(one.before_start_byte + 1, one.before_end_byte), (after:sub(one.after_start_byte + 1, one.after_end_byte)))
	end
	return (table.concat(out, "|"):gsub("\n", ";"))
end

function T.lines()
	eq(shown("a\nb\nc\n", "a\nb\nc\n"), "")
	eq(shown("a\nb\nc\n", "a\nx\nc\n"), "b;>x;")
	eq(shown("a\nb\nc\n", "a\nc\n"), "b;>")
	eq(shown("a\nc\n", "a\nb\nc\nd"), ">b;|>d")
	eq(shown("", "a"), ">a") eq(shown("a", ""), "a>")
	eq(shown("a\nb", "a\nb\n"), "b>b;")
	-- A function added after another that ends the same way is added as a whole.
	eq(shown("f\n x\nend\n", "f\n x\nend\ng\n x\nend\n"), ">g; x;end;")
	eq(shown("a\n  b\n", "a\n\tb \n", { ignores_space = true }), "")
end

local seed = 7
local function random(n)
	seed = (seed * 1103515245 + 12345) % 2147483648
	return math.floor(seed / 65536) % n
end
local function some_lines(n, kinds)
	local out = {}
	for i = 1, n do out[i] = ("%d\n"):format(random(kinds)) end
	return table.concat(out) .. (random(3) == 0 and "end" or "")
end

function T.random_texts_become_each_other()
	for _ = 1, 400 do
		local kinds = 2 + random(30)
		local before, after = some_lines(random(40), kinds), some_lines(random(40), kinds)
		check(before, after, compared(before, after))
	end
end

function T.edits_move_what_is_known()
	for _ = 1, 60 do
		local before = some_lines(30, 12)
		local after, regions = pieces.from_text(before), {}
		for _ = 1, 25 do
			local length = after.byte_count
			local from = random(length + 1)
			local to = math.min(length, from + random(8))
			local text = ({ "", "x", "3\n", "\n", "1\n2\n", "4" })[random(6) + 1] or ""
			after = pieces.replace_text_range(after, from, to, text)
			regions = difference.update_regions(regions, pieces.from_text(before), after, from, to, #text, EXACT)
			check(before, pieces.get_text(after), regions)
		end
		-- Back to what it was, nothing is left.
		regions = difference.update_regions(regions, pieces.from_text(before), pieces.from_text(before), 0, after.byte_count, #before, EXACT)
		eq(#regions, 0)
	end
end

function T.long_texts()
	local before, after = {}, {}
	for i = 1, 60000 do
		before[i] = ("line %d of many\n"):format(i % 5000)
		after[i] = i % 100 == 0 and "changed\n" or before[i]
	end
	-- And two with nothing in common but lines that repeat.
	local one, other = some_lines(30000, 3), some_lines(30000, 3)
	local a, b = table.concat(before), table.concat(after)
	local began = support.clock()
	eq(#compared(a, b), 600)
	local took = support.clock() - began
	began = support.clock()
	check(one, other, compared(one, other))
	local worst = support.clock() - began
	assert(took < 1 and worst < 3, ("took %.2f s and %.2f s"):format(took, worst))
end

return T

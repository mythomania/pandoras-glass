-- A text as a tree of pieces (text.piece_tree), against the same edits on a string.
local handed = require("pdog_tests.handed")
local pieces = require("text.piece_tree")
local brackets = require("data.brackets")
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)

local eq = support.eq

local T = {}

local BITS = { "a", "word ", "\n", "\r\n", "\r", "é", "日本", "👩", "\128\191\191\191\191", ("long "):rep(700), ("x\r\n"):rep(500) }

local function deep(all)
	--: is(all, pieces.PieceTree)
	--: returns(Number)
	return math.max(1, all.height)
end

-- From nothing on, and from a string that is long enough to stay one.
local function edited(text)
	local seed = 7
	local function random(n)
		seed = (seed * 1103515245 + 12345) % 2147483648
		return math.floor(seed / 65536) % n
	end
	local all = pieces.from_text(text)
	local states = {}
	for i = 1, 3000 do
		local from = random(#text + 1)
		local to = math.min(#text, from + (random(4) == 0 and random(5000) or random(4)))
		local new = random(5) == 0 and "" or assert(BITS[random(#BITS) + 1])
		text = text:sub(1, from) .. new .. text:sub(to + 1)
		all = pieces.replace_text_range(all, from, to, new)
		if i % 50 == 0 then
			assert(pieces.get_text(all) == text, "after " .. i)
			eq(all.byte_count, #text)
			assert(pieces.is_equal(all, pieces.from_text(text)), "equal, cut otherwise")
			local at = random(#text + 1)
			eq(pieces.get_text_range(all, at, at + 3000), text:sub(at + 1, at + 3000))
			-- Line ends counted in the pieces, and where each starts.
			local starts = { 0 }
			for finish in text:gmatch("\r?\n?()") do
				local one = text:sub(finish - 1, finish - 1)
				if (one == "\n" or one == "\r") and finish - 1 > (starts[#starts] or 0) then starts[#starts + 1] = finish - 1 end
			end
			eq(pieces.get_measured_values(all, pieces.line_and_utf16_measure)[1], #starts - 1)
			local line = random(#starts) + 1
			local start = assert(starts[line])
			eq(pieces.get_line_start(all, line), start)
			eq(pieces.get_measured_values_before(all, start, pieces.line_and_utf16_measure)[1], line - 1)
			states[#states + 1] = { text = text, all = all }
		end
	end
	for _, one in ipairs(states) do assert(pieces.get_text(one.all) == one.text, "older states stay") end
	assert(deep(all) < 2 * math.log(#text / 256 + 2) / math.log(2), "it stays balanced")
	eq(pieces.is_equal(all, pieces.replace_text_range(all, 10, 11, "\1")), false)
	local other = pieces.replace_text_range(pieces.from_text(text .. ("end "):rep(200000)), 300000, 300010, "other")
	local shared = pieces.share_pieces(other, all)
	assert(pieces.get_text(shared) == pieces.get_text(other), "sharing changes nothing")
end
function T.edits_give_what_they_give_on_a_string() edited("") end
function T.edits_of_a_long_string() edited(("é one line\r\nand 👩 another\n"):rep(20000)) end

-- A long string has the same parts and brackets as the same text in short pieces, also after edits.
function T.parts_of_a_long_string()
	local text = "[" .. ('{"id": 1, "of": ["é", [2, 3]]},\n'):rep(9000) .. "4]"
	local long, short = pieces.from_text(text), pieces.from_text("")
	for at = 0, #text - 1, 30000 do short = pieces.replace_text_range(short, at, at, text:sub(at + 1, at + 30000)) end
	for i = 1, 6 do
		local out = {}
		local function go(one)
			local left, right = pieces.get_parts(one)
			if left and right then
				go(left)
				return go(right)
			end
			local from, first, last = pieces.get_backing_string(one)
			assert(last - first < 8192, "parts are small")
			out[#out + 1] = from:sub(first, last)
		end
		go(long)
		assert(table.concat(out) == text, "the parts are the text")
		for _, at in ipairs({ 1, 2, 150000, #text - 3000 }) do
			local a, b = brackets.close(long, at, false), brackets.close(short, at, false)
			eq(a.at, b.at)
			eq(a.count, b.count)
			eq(a.is_plain, b.is_plain)
			eq(brackets.comma(long, at, 200, false), brackets.comma(short, at, 200, false))
		end
		eq(brackets.close(long, 1, false).count, 9000 + i)
		-- Where a line begins, behind what was put in before.
		local at = i * 33 * 1200 + 1 + 2 * (i - 1)
		text = text:sub(1, at) .. "5," .. text:sub(at + 1)
		long, short = pieces.replace_text_range(long, at, at, "5,"), pieces.replace_text_range(short, at, at, "5,")
	end
end

function T.code_points()
	local utf8 = require("unicode.utf8")
	local text = ("a é\n日本語 👩‍👧x"):rep(9000)
	local _, starts = utf8.decode_lossy(text)
	local from, to = assert(starts[5001]), assert(starts[5003])
	local all = pieces.replace_text_range(pieces.from_text(text), from, to, "")
	all = pieces.replace_text_range(all, from, from, text:sub(from + 1, to))
	assert(pieces.get_text(all) == text)
	for i = 1, #starts + 20, 37 do
		local at = assert(starts[math.min(i, #starts)])
		assert(pieces.get_code_point_start(all, i - 1) == at)
		assert(pieces.count_code_points_before(all, at) == math.min(i, #starts) - 1)
	end
	-- Within one: that one.
	assert(pieces.count_code_points_before(all, 3) == 2)
end

return T

-- A text as a tree of pieces (text.pieces), against the same edits on a string.
local pieces = require("text.pieces")
local support = ...

local eq = support.eq

local T = {}

local BITS = { "a", "word ", "\n", "\r\n", "\r", "é", "日本", "👩", "\128\191\191\191\191", ("long "):rep(700), ("x\r\n"):rep(500) }

local function deep(all) return math.max(1, all.height) end

-- From nothing on, and from a string that is long enough to stay one.
local function edited(text)
	local seed = 7
	local function random(n)
		seed = (seed * 1103515245 + 12345) % 2147483648
		return math.floor(seed / 65536) % n
	end
	local all = pieces.of(text)
	local states = {}
	for i = 1, 3000 do
		local from = random(#text + 1)
		local to = math.min(#text, from + (random(4) == 0 and random(5000) or random(4)))
		local new = random(5) == 0 and "" or BITS[random(#BITS) + 1]
		text = text:sub(1, from) .. new .. text:sub(to + 1)
		all = pieces.replaced(all, from, to, new)
		if i % 50 == 0 then
			assert(pieces.whole(all) == text, "after " .. i)
			eq(pieces.length(all), #text)
			assert(pieces.is_equal(all, pieces.of(text)), "equal, cut otherwise")
			local at = random(#text + 1)
			eq(pieces.between(all, at, at + 3000), text:sub(at + 1, at + 3000))
			-- Line ends counted in the pieces, and where each starts.
			local starts = { 0 }
			for finish in text:gmatch("\r?\n?()") do
				local one = text:sub(finish - 1, finish - 1)
				if (one == "\n" or one == "\r") and finish - 1 > (starts[#starts] or 0) then starts[#starts + 1] = finish - 1 end
			end
			eq(pieces.measured(all, pieces.lines)[1], #starts - 1)
			local line = random(#starts) + 1
			eq(pieces.line_start(all, line), starts[line])
			eq(pieces.before(all, starts[line], pieces.lines)[1], line - 1)
			states[#states + 1] = { text = text, all = all }
		end
	end
	for _, one in ipairs(states) do assert(pieces.whole(one.all) == one.text, "older states stay") end
	assert(deep(all) < 2 * math.log(#text / 256 + 2) / math.log(2), "it stays balanced")
	eq(pieces.is_equal(all, pieces.replaced(all, 10, 11, "\1")), false)
	local other = pieces.replaced(pieces.of(text .. ("end "):rep(200000)), 300000, 300010, "other")
	local shared = pieces.sharing(other, all)
	assert(pieces.whole(shared) == pieces.whole(other), "sharing changes nothing")
end
function T.edits_give_what_they_give_on_a_string() edited("") end
function T.edits_of_a_long_string() edited(("é one line\r\nand 👩 another\n"):rep(20000)) end

return T

-- Regular expressions, for people who look for something in a text. The time grows with the length of the text times that of the pattern, whatever both are: a place that was tried in vain isn't tried again.
--
--   pattern.new(source, ignores_case) -> Pattern, or nil and why not
--     pattern.find(text, from, most) -> Match or nil: the first one that begins at the byte `from` or later. text has to be prepared with pattern.seen, and Matches are about the same places in the original.
--       most: about how many steps it may take, one of which is a comparison of a character; nil: any number. Then nil and where to go on mean that it isn't finished. The third result is how many it took. One attempt is never interrupted, but it
--       ends without a match after MOST_TRIED choices, such as how often something is repeated
--     pattern.needs: something that occurs in every match, in small letters if it ignores case; or nil
--   pattern.seen(text, ignores_case) -> the text as `find` wants it. It has as many bytes as before
--   pattern.is_edge(text, at) -> whether the byte `at` isn't in the middle of a word. pattern.after(text, at) -> where the next character begins
--   Match: from, to: the first byte (from 0) and the one after the last. groups: the same for each group, by its number; nil for one that isn't in this match
--
-- What it understands, as in JavaScript: . [a-z] [^a-z] \d \D \w \W \s \S \b \B ^ $ | ( ) (?: ) * + ? {2} {2,} {2,5}, each of these followed by ? for as little as possible, \n \t \r \x41 \u00e9 and \ before a sign.
-- ^ and $ are at each line; . isn't a line break. \w is any letter or digit, also beyond ASCII. Not understood, and said so: (?= ), (?! ), (?<= ), \1.
local char, max, min = string.char, math.max, math.min
local utf8 = require("unicode.utf8")
local casing = require("pages.casing")

local M = {}

-- One character in small letters: by itself, a sigma isn't at the end of a word, so that Σ, σ and ς are the same.
local smalls = { ["\207\130"] = "\207\131" } --: is(smalls, Map(String, String))
local function small_of(one)
	--: is(one, String)
	local small = smalls[one]
	if small then return small end
	small = casing.changed(one, "lowercase", nil, "")
	-- One that has another length in small letters stays, so that all places are the same.
	if #small ~= #one then small = one end
	smalls[one] = small
	return small
end
--: is_function(small_of, { String }, { String })

-- The most times something can be repeated by a number, and the most steps of a program, as each is written out.
local MOST_TIMES, MOST_STEPS = 1000, 20000

--: Span = { from = Number, to = Number }
--: Match = { from = Number, to = Number, groups = Map(Number, Span) }
-- Code points from `from` to `to`, both included.
--: Range = { from = Number, to = Number }
--: Set_ = { is = "set", ranges = List(Range), is_not = Boolean }
--: At = { is = "at", what = String }
--: Several = { is = "several", of = Node, least = Number, most = Number, is_lazy = Boolean }
--: Group = { is = "group", of = Node, number = Number }
--: Row = { is = "row", all = List(Node) }
--: Either = { is = "either", all = List(Node) }
--: Node = OneOf(Set_, At, Several, Group, Row, Either)
-- A step of the program. set: takes one code point. at: a condition. split: to x first, then y. save: where a group begins or ends. jump: to x. match
--: Step = { is = String, set = Optional(Set_), what = Optional(String), x = Number, y = Number }
--: Pattern = { find = Function({ String, Number, Optional(Number) }, { Optional(Match), Optional(Number), Number }), needs = Optional(String), groups = Number }

function M.seen(text, ignores_case)
	--: is(text, String); is(ignores_case, Boolean)
	if not ignores_case then return text end
	text = text:lower()
	if not text:find("[\194-\244]") then return text end
	return (text:gsub("[\194-\244][\128-\191]+", small_of))
end
--: is_function(M.seen, { String, Boolean }, { String })

local function range(from, to)
	--: is(from, Number); is(to, Number)
	return { from = from, to = to }
end
--: is_function(range, { Number, Number }, { Range })
local DIGIT, SPACE = { range(48, 57) }, { range(9, 13), range(32, 32), range(160, 160), range(0x1680, 0x1680), range(0x2000, 0x200a), range(0x2028, 0x2029), range(0x202f, 0x202f), range(0x205f, 0x205f), range(0x3000, 0x3000), range(0xfeff, 0xfeff) }
--: is(DIGIT, List(Range)); is(SPACE, List(Range))
-- Beyond ASCII all are letters but for signs and spaces.
local WORD = { range(48, 57), range(65, 90), range(95, 95), range(97, 122), range(0xaa, 0xaa), range(0xb5, 0xb5), range(0xba, 0xba), range(0xc0, 0xd6), range(0xd8, 0xf6), range(0xf8, 0x1fff), range(0x2070, 0x209f), range(0x2100, 0x214f), range(0x2c00, 0x2dff), range(0x3005, 0x3007), range(0x3031, 0xfdff), range(0xfe70, 0xfefe), range(0xff10, 0xff19), range(0xff21, 0xff3a), range(0xff41, 0xff5a), range(0xff66, 0xffdc), range(0x10000, 0x1efff), range(0x20000, 0x3ffff) }
--: is(WORD, List(Range))

local function outside(ranges)
	--: is(ranges, List(Range))
	local out, next_ = {}, 0 --: is(out, List(Range))
	for _, one in ipairs(ranges) do
		if one.from > next_ then out[#out + 1] = range(next_, one.from - 1) end
		next_ = one.to + 1
	end
	out[#out + 1] = range(next_, 0x10ffff)
	return out
end
--: is_function(outside, { List(Range) }, { List(Range) })

local function holds(ranges, point)
	--: is(ranges, List(Range)); is(point, Number)
	for i = 1, #ranges do
		local one = ranges[i]
		if one and point >= one.from and point <= one.to then return true end
	end
	return false
end
--: is_function(holds, { List(Range), Number }, { Boolean })

-- The code point that begins at the byte at (from 1), and how many bytes it has; nil at the end.
local function point_at(text, at)
	--: is(text, String); is(at, Number)
	local a = text:byte(at)
	if not a then return nil, 0 end
	if a < 0xc2 then return a, 1 end
	local b = text:byte(at + 1) or 0
	if a < 0xe0 then return (a - 0xc0) * 64 + b - 128, 2 end
	local c = text:byte(at + 2) or 0
	if a < 0xf0 then return ((a - 0xe0) * 64 + b - 128) * 64 + c - 128, 3 end
	return (((a - 0xf0) * 64 + b - 128) * 64 + c - 128) * 64 + (text:byte(at + 3) or 0) - 128, 4
end
--: is_function(point_at, { String, Number }, { Optional(Number), Number })

-- Whether a letter or digit is before the byte at (from 1), or begins there.
local function is_word(text, at, is_before)
	--: is(text, String); is(at, Number); is(is_before, Boolean)
	if is_before then
		at = at - 1
		while at > 1 and (text:byte(at) or 0) >= 128 and (text:byte(at) or 0) < 192 do at = at - 1 end
		if at < 1 then return false end
	end
	local point = point_at(text, at)
	return point ~= nil and holds(WORD, point)
end
--: is_function(is_word, { String, Number, Boolean }, { Boolean })
-- Whether a word begins or ends at the byte `at` (from 0), or no word is there: not in the middle of one.
function M.is_edge(text, at)
	--: is(text, String); is(at, Number)
	return not (is_word(text, at + 1, true) and is_word(text, at + 1, false))
end
--: is_function(M.is_edge, { String, Number }, { Boolean })
-- Where the character after the one at the byte `at` (from 0) begins.
function M.after(text, at)
	--: is(text, String); is(at, Number)
	local _, size = point_at(text, at + 1)
	return at + max(1, size)
end
--: is_function(M.after, { String, Number }, { Number })

local CLASSES = { d = DIGIT, s = SPACE, w = WORD, D = outside(DIGIT), S = outside(SPACE), W = outside(WORD) } --: is(CLASSES, Map(String, List(Range)))
local SIGNS = { n = 10, t = 9, r = 13, f = 12, v = 11, ["0"] = 0 } --: is(SIGNS, Map(String, Number))

local function parse(source, ignores_case)
	--: is(source, String); is(ignores_case, Boolean)
	local at, groups, wrong = 1, 0, nil --: is(wrong, Optional(String))
	local function fail(why)
		--: is(why, String)
		wrong = wrong or why
	end
	-- In small letters, as the text is.
	local function lowered(point)
		--: is(point, Number)
		if not ignores_case then return point end
		return (point_at(M.seen(utf8.char(point), true), 1)) or point
	end
	--: is_function(lowered, { Number }, { Number })
	-- After a backslash: a class, or a code point.
	local function escaped()
		local sign = source:sub(at, at)
		if sign == "" then fail("It ends with a backslash.") return nil, 0 end
		at = at + 1
		local class = CLASSES[sign]
		if class then return class, 0 end
		if SIGNS[sign] then return nil, SIGNS[sign] end
		if sign == "x" or sign == "u" then
			local digits = source:match("^%x%x", at)
			if sign == "u" then digits = source:match("^%x%x%x%x", at) end
			local braces = sign == "u" and source:match("^{(%x+)}", at)
			if braces then at = at + #braces + 2 elseif digits then at = at + #digits else fail("There should be a number in hexadecimal after \\" .. sign .. ".") end
			return nil, min(tonumber(braces or digits or "0", 16) or 0, 0x10ffff)
		end
		if sign:find("%d") then fail("Going back to a group (\\" .. sign .. ") isn't supported.") elseif sign:find("%a") then fail("Unknown sign: \\" .. sign) end
		local point, size = point_at(source, at - 1)
		at = at - 1 + max(1, size)
		return nil, point or 0
	end
	--: is_function(escaped, {}, { Optional(List(Range)), Number })

	local function brackets()
		local ranges, is_not = {}, false --: is(ranges, List(Range))
		if source:sub(at, at) == "^" then is_not, at = true, at + 1 end
		local function one_point()
			if source:sub(at, at) == "\\" then
				at = at + 1
				-- Within brackets it is a backspace, not the edge of a word.
				if source:sub(at, at) == "b" then at = at + 1 return nil, 8 end
				return escaped()
			end
			local point, size = point_at(source, at)
			at = at + size
			return nil, point or 0
		end
		--: is_function(one_point, {}, { Optional(List(Range)), Number })
		while not wrong do
			if at > #source then fail("A “[” isn't closed.") break end
			if source:sub(at, at) == "]" then at = at + 1 break end
			local class, from = one_point()
			if class then
				for _, one in ipairs(class) do ranges[#ranges + 1] = one end
			else
				local to = from
				if source:sub(at, at) == "-" and source:sub(at + 1, at + 1) ~= "]" and at < #source then
					at = at + 1
					local other, last = one_point()
					if other or last < from then fail("The range in “[…]” is the wrong way around.") end
					to = last
				end
				ranges[#ranges + 1] = range(from, to)
				if ignores_case then
					-- A to Z are the letters that a range of capitals is about; all others one by one, if there are few.
					if from <= 90 and to >= 65 then ranges[#ranges + 1] = range(max(from, 65) + 32, min(to, 90) + 32) end
					if to >= 192 and to - from < 1000 then for point = max(from, 192), to do ranges[#ranges + 1] = range(lowered(point), lowered(point)) end end
				end
			end
		end
		return { is = "set", ranges = ranges, is_not = is_not }
	end
	--: is_function(brackets, {}, { Set_ })

	local either = nil --: is(either, Optional(Function({}, { Node })))
	local function atom()
		local sign = source:sub(at, at)
		if sign == "(" then
			at = at + 1
			local number = 0
			if source:sub(at, at + 1) == "?:" then at = at + 2
			elseif source:sub(at, at) == "?" then fail("“(" .. source:sub(at, at + 1) .. "” isn't supported.")
			else groups = groups + 1 number = groups end
			local inner = either and either() or { is = "row", all = {} } --: is(inner, Node)
			if source:sub(at, at) ~= ")" then fail("A “(” isn't closed.") end
			at = at + 1
			if number == 0 then return inner end
			return { is = "group", of = inner, number = number }
		elseif sign == "[" then
			at = at + 1
			return brackets()
		elseif sign == "." then
			at = at + 1
			return { is = "set", ranges = { range(10, 10), range(13, 13) }, is_not = true }
		elseif sign == "^" or sign == "$" then
			at = at + 1
			return { is = "at", what = sign }
		elseif sign == "\\" then
			at = at + 1
			local edge = source:match("^[bB]", at)
			if edge then
				at = at + 1
				return { is = "at", what = edge }
			end
			local class, point = escaped()
			return { is = "set", ranges = class or { range(lowered(point), lowered(point)) }, is_not = false }
		elseif sign == "*" or sign == "+" or sign == "?" then
			fail("There is nothing to repeat before “" .. sign .. "”.")
		end
		local point, size = point_at(source, at)
		at = at + max(1, size)
		return { is = "set", ranges = { range(lowered(point or 0), lowered(point or 0)) }, is_not = false }
	end
	--: is_function(atom, {}, { Node })
	local function row()
		local all = {} --: is(all, List(Node))
		while at <= #source and not wrong and not source:find("^[|)]", at) do
			local one = atom() --: is(one, Node)
			while not wrong do
				local sign, least, most = source:sub(at, at), nil, nil --: is(least, Optional(Number)); is(most, Optional(Number))
				if sign == "*" then least, most = 0, math.huge elseif sign == "+" then least, most = 1, math.huge elseif sign == "?" then least, most = 0, 1 end
				local size = 1
				if sign == "{" then
					local whole, a, comma, b = source:match("^({(%d+)(,?)(%d*)})", at)
					if whole and a then
						size, least = #whole, tonumber(a)
						most = comma == "" and least or b ~= "" and tonumber(b) or math.huge
						if (least or 0) > MOST_TIMES or most ~= math.huge and (most or 0) > MOST_TIMES then fail("Something can be repeated at most " .. MOST_TIMES .. " times.") end
						if (most or 0) < (least or 0) then fail("“" .. whole .. "” is the wrong way around.") end
					end
				end
				if not least or not most then break end
				local kind = one.is --: is(kind, String)
				if kind == "at" or kind == "several" then fail("There is nothing to repeat before “" .. sign .. "”.") end
				at = at + size
				local is_lazy = source:sub(at, at) == "?"
				if is_lazy then at = at + 1 end
				one = { is = "several", of = one, least = least, most = most, is_lazy = is_lazy }
			end
			all[#all + 1] = one
		end
		if #all == 1 and all[1] then return all[1] end
		return { is = "row", all = all }
	end
	--: is_function(row, {}, { Node })
	either = function()
		local first = row()
		if source:sub(at, at) ~= "|" then return first end
		local all = { first } --: is(all, List(Node))
		while source:sub(at, at) == "|" and not wrong do
			at = at + 1
			all[#all + 1] = row()
		end
		return { is = "either", all = all }
	end
	local out = either()
	if not wrong and at <= #source then fail("There is a “)” without a “(”.") end
	return out, groups, wrong
end
--: is_function(parse, { String, Boolean }, { Node, Number, Optional(String) })

local function compile(node, steps)
	--: is(node, Node); is(steps, List(Step))
	if #steps > MOST_STEPS then return end
	local function add(is_)
		--: is(is_, String)
		local new = { is = is_, set = nil, what = nil, x = 0, y = 0 } --: is(new, Step)
		steps[#steps + 1] = new
		return new
	end
	--: is_function(add, { String }, { Step })
	if node.is == "set" then add("set").set = node
	elseif node.is == "at" then add("at").what = node.what
	elseif node.is == "group" then
		add("save").x = node.number * 2
		compile(node.of, steps)
		add("save").x = node.number * 2 + 1
	elseif node.is == "row" then for _, one in ipairs(node.all) do compile(one, steps) end
	elseif node.is == "either" then
		local jumps = {} --: is(jumps, List(Step))
		for i, one in ipairs(node.all) do
			if i < #node.all then
				local split = add("split")
				split.x = #steps + 1
				compile(one, steps)
				jumps[#jumps + 1] = add("jump")
				split.y = #steps + 1
			else compile(one, steps) end
		end
		for _, one in ipairs(jumps) do one.x = #steps + 1 end
	else
		for _ = 1, node.least do compile(node.of, steps) end
		local function branch(split, inner, after)
			--: is(split, Step); is(inner, Number); is(after, Number)
			if node.is_lazy then split.x, split.y = after, inner else split.x, split.y = inner, after end
		end
		--: is_function(branch, { Step, Number, Number }, {})
		if node.most == math.huge then
			local split, begin = add("split"), #steps
			compile(node.of, steps)
			add("jump").x = begin
			branch(split, begin + 1, #steps + 1)
		else
			local splits = {} --: is(splits, Map(Number, Step))
			for _ = node.least + 1, node.most do
				local split = add("split")
				splits[#steps] = split
				compile(node.of, steps)
				if #steps > MOST_STEPS then return end
			end
			for index, split in pairs(splits) do branch(split, index + 1, #steps + 1) end
		end
	end
end
--: is_function(compile, { Node, List(Step) }, {})

-- What a node is if it can only be one text; nil otherwise.
local function text_of(node)
	--: is(node, Node)
	if node.is == "set" then
		local one = node.ranges[1]
		return one and #node.ranges == 1 and not node.is_not and one.from == one.to and utf8.char(one.from) or nil
	elseif node.is == "group" then return text_of(node.of) end
	return nil
end
--: is_function(text_of, { Node }, { Optional(String) })
-- The longest text that has to be in each match, as far as that is easy to see.
local function needed(node)
	--: is(node, Node)
	local best, now = "", ""
	for _, one in ipairs(node.is == "row" and node.all or { node }) do
		local text = text_of(one)
		if text then now = now .. text else
			now = ""
			local inner = (one.is == "group" or one.is == "several" and one.least > 0) and needed(one.of) or ""
			if #inner > #best then best = inner end
		end
		if #now > #best then best = now end
	end
	return best
end
--: is_function(needed, { Node }, { String })

-- A pattern of Lua for the bytes that a match can begin with, or nil if it can begin anywhere.
local function beginnings(steps)
	--: is(steps, List(Step))
	local seen, open, bytes = {}, { 1 }, {} --: is(seen, Set(Number)); is(open, List(Number)); is(bytes, Set(Number))
	while #open > 0 do
		local at = table.remove(open) or 1
		local step = steps[at]
		if step and not seen[at] then
			seen[at] = true
			local set = step.set
			if step.is == "match" or step.is == "at" then return nil
			elseif step.is == "split" then open[#open + 1], open[#open + 2] = step.x, step.y
			elseif step.is == "jump" then open[#open + 1] = step.x
			elseif step.is == "save" then open[#open + 1] = at + 1
			elseif set then
				for byte = 0, 127 do if holds(set.ranges, byte) ~= set.is_not then bytes[byte] = true end end
				local is_beyond = set.is_not
				for _, one in ipairs(set.ranges) do is_beyond = is_beyond or one.to >= 128 end
				if is_beyond then for byte = 128, 255 do bytes[byte] = true end end
			end
		end
	end
	local out, count = {}, 0 --: is(out, List(String))
	for byte = 0, 255 do
		if bytes[byte] then
			count = count + 1
			local one = char(byte)
			out[#out + 1] = byte == 0 and "%z" or one:find("[%w\128-\255]") and one or "%" .. one
		end
	end
	return count < 200 and "[" .. table.concat(out) .. "]" or nil
end
--: is_function(beginnings, { List(Step) }, { Optional(String) })

local MOST_TRIED = 1000000

function M.new(source, ignores_case)
	--: is(source, String); is(ignores_case, Boolean)
	local node, groups, wrong = parse(source, ignores_case)
	if wrong then return nil, wrong end
	local steps = {} --: is(steps, List(Step))
	compile(node, steps)
	if #steps > MOST_STEPS then return nil, "It repeats too much." end
	steps[#steps + 1] = { is = "match", set = nil, what = nil, x = 0, y = 0 }
	local begins, needs, count = beginnings(steps), needed(node), #steps

	-- By place and step of the text that was searched last, where it split before. That didn't lead to a match, or it would have been forgotten.
	local tried, many, tried_in, work = {}, 0, "", 0 --: is(tried, Set(Number))
	local function find(text, from, most)
		--: is(text, String); is(from, Number); is(most, Optional(Number))
		if tried_in ~= text then tried, many, tried_in = {}, 0, text end
		local start = from + 1
		work = 0
		while start <= #text + 1 do
			if most and work > most then return nil, start - 1, work end
			if begins then
				local next_ = text:find(begins, start)
				if not next_ then break end
				start = next_
			end
			-- Those from before can go, as nothing before the start is looked at any more.
			if many > MOST_TRIED / 2 then tried, many = {}, 0 end
			-- What is still to be tried: the step, the place, and how much of `undo` was there.
			local open_step, open_at, open_undo, top = {}, {}, {}, 0 --: is(open_step, List(Number)); is(open_at, List(Number)); is(open_undo, List(Number))
			local saved, undo_slot, undo_value, undone = {}, {}, {}, 0 --: is(saved, Map(Number, Number)); is(undo_slot, List(Number)); is(undo_value, List(Number))
			local pc, at, is_open = 1, start, true
			while is_open do
				local step, fails = steps[pc], false
				work = work + 1
				if not step then return nil, nil, work end
				local is_, set = step.is, step.set
				if set then
					local point, size = point_at(text, at)
					if point and holds(set.ranges, point) ~= set.is_not then pc, at = pc + 1, at + size else fails = true end
				elseif is_ == "split" then
					local key = at * count + pc
					if tried[key] then fails = true else
						many = many + 1
						if many > MOST_TRIED then is_open = false end
						tried[key] = true
						top = top + 1
						open_step[top], open_at[top], open_undo[top] = step.y, at, undone
						pc = step.x
					end
				elseif is_ == "jump" then pc = step.x
				elseif is_ == "save" then
					undone = undone + 1
					undo_slot[undone], undo_value[undone] = step.x, saved[step.x] or -1
					saved[step.x], pc = at, pc + 1
				elseif is_ == "at" then
					local what, so = step.what, false
					if what == "^" then so = at == 1 or text:byte(at - 1) == 10 or text:byte(at - 1) == 13 and text:byte(at) ~= 10
					elseif what == "$" then so = at == #text + 1 or text:byte(at) == 13 or text:byte(at) == 10 and text:byte(at - 1) ~= 13
					else so = (is_word(text, at, true) ~= is_word(text, at, false)) == (what == "b") end
					if so then pc = pc + 1 else fails = true end
				else
					local found = {} --: is(found, Map(Number, Span))
					for i = 1, groups do
						local a, b = saved[i * 2] or -1, saved[i * 2 + 1] or -1
						if a > 0 and b >= a then found[i] = { from = a - 1, to = b - 1 } end
					end
					tried, many = {}, 0
					return { from = start - 1, to = at - 1, groups = found }, nil, work
				end
				if fails then
					if top == 0 then is_open = false else
						pc, at = open_step[top] or 1, open_at[top] or 1
						local keep = open_undo[top] or 0
						while undone > keep do
							saved[undo_slot[undone] or 0] = undo_value[undone]
							undone = undone - 1
						end
						top = top - 1
					end
				end
			end
			local _, size = point_at(text, start)
			start = start + max(1, size)
		end
		tried, many, tried_in = {}, 0, ""
		return nil, nil, work
	end
	--: is_function(find, { String, Number, Optional(Number) }, { Optional(Match), Optional(Number), Number })
	return { find = find, needs = needs ~= "" and needs or nil, groups = groups }, nil
end
--: is_function(M.new, { String, Boolean }, { Optional(Pattern), Optional(String) })

return M

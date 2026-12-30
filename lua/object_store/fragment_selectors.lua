-- Where on a thing a part of it is: the notation of the field `where` (docs/store.md, "Parts and large contents"), which is that of fragments of addresses:
-- W3C Media Fragments 1.0 for pictures and films, RFC 5147 for texts.
--
--   places.area(field, { x, y, width, height }) -> where: of a picture, in its pixels
--   places.span(field, from, to) -> where: of a film or a sound, in seconds
--   places.words(field, text, from, to) -> where, quote: of a text, like text:sub(from, to). Both are kept: `where`, `quote`
--   places.read(where) -> { field, area, span, words }: at most one of the last three; none for a notation of a later time
--   places.find(text, where, quote) -> from, to, is_changed: where these words are in the text as it is now; nil if they're lost.
--     is_changed: there are others now between the same surroundings
--   places.overlap(area, other) -> from 0 to 1: how much of both together is in both
local M = {}

-- So many bytes of what is before and after some words are kept with them, without the parts of characters at the ends.
local AROUND = 96
-- Words that are there once more in another text say little if they're short. So many bytes around them have to be the same, or as many as
-- there are, unless the words themselves are at least so long.
local SAME, LONG = 8, 24

--: Area = { x = Number, y = Number, width = Number, height = Number }
-- from, to: characters before the beginning and before the end
--: Words = { from = Number, to = Number, before = String, after = String }
--: Place = { field = String, area = Optional(Area), span = Optional({ from = Number, to = Number }), words = Optional(Words) }

local function escaped(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("[^%w%-%._~]", function(c)
		--: is(c, String)
		return ("%%%02X"):format(c:byte() or 0)
	end))
end

local function unescaped(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("%%(%x%x)", function(two)
		--: is(two, String)
		return string.char(tonumber(two, 16) or 0)
	end))
end

function M.area(field, area)
	--: is(field, String)
	--: is(area, Area)
	--: returns(String)
	return ("%s#xywh=pixel:%d,%d,%d,%d"):format(escaped(field), math.floor(area.x + 0.5), math.floor(area.y + 0.5), math.floor(area.width + 0.5), math.floor(area.height + 0.5))
end

function M.span(field, from, to)
	--: is(field, String)
	--: is(from, Number); is(to, Number)
	--: returns(String)
	return ("%s#t=%s,%s"):format(escaped(field), (("%.3f"):format(from):gsub("%.?0+$", "")), (("%.3f"):format(to):gsub("%.?0+$", "")))
end

local function is_inside_character(text, at)
	--: is(text, String)
	--: is(at, Number)
	--: returns(Boolean)
	local byte = text:byte(at)
	return byte ~= nil and byte >= 128 and byte < 192
end

local function characters(text)
	--: is(text, String)
	--: returns(Number)
	local _, count = text:gsub("[^\128-\191]", "")
	return count
end

function M.create_text_selector(field, text, from, to)
	--: is(field, String); is(text, String)
	--: is(from, Number); is(to, Number)
	--: returns(String, String)
	local first, last = math.max(from - AROUND, 1), math.min(to + AROUND, #text)
	while is_inside_character(text, first) do first = first + 1 end
	while is_inside_character(text, last + 1) do last = last - 1 end
	local start, quote = characters(text:sub(1, from - 1)), text:sub(from, to)
	return ("%s#char=%d,%d&before=%s&after=%s"):format(escaped(field), start, start + characters(quote), escaped(text:sub(first, from - 1)), escaped(text:sub(to + 1, last))), quote
end

function M.read(where)
	--: is(where, String)
	--: returns(Place)
	local field, rest = where:match("^([^#]*)#(.*)$")
	local place = { field = unescaped(field or where), area = nil, span = nil, words = nil }
	--: is(place, Place)
	local parts = {}
	--: is(parts, Map(String, String))
	for name, value in (rest or ""):gmatch("([^&=]+)=([^&]*)") do parts[name] = value end
	local x, y, width, height = (parts.xywh or ""):gsub("^pixel:", ""):match("^(%d+),(%d+),(%d+),(%d+)$")
	if x then place.area = { x = tonumber(x) or 0, y = tonumber(y) or 0, width = tonumber(width) or 0, height = tonumber(height) or 0 } end
	local since, till = (parts.t or ""):match("^([%d%.]+),([%d%.]+)$")
	if since then place.span = { from = tonumber(since) or 0, to = tonumber(till) or 0 } end
	local from, to = (parts.char or ""):match("^(%d+),(%d+)$")
	if from then place.words = { from = tonumber(from) or 0, to = tonumber(to) or 0, before = unescaped(parts.before or ""), after = unescaped(parts.after or "") } end
	return place
end

-- How many bytes before `at` are the end of `wanted`, and how many from `at` on its beginning.
local function same_before(text, at, wanted)
	--: is(text, String); is(wanted, String)
	--: is(at, Number)
	--: returns(Number)
	local count = 0
	while count < #wanted and count < at - 1 and text:byte(at - 1 - count) == wanted:byte(#wanted - count) do count = count + 1 end
	return count
end

local function same_after(text, at, wanted)
	--: is(text, String); is(wanted, String)
	--: is(at, Number)
	--: returns(Number)
	local count = 0
	while count < #wanted and at + count <= #text and text:byte(at + count) == wanted:byte(count + 1) do count = count + 1 end
	return count
end

-- Where a character begins, counted from 0.
local function byte_of(text, character)
	--: is(text, String)
	--: is(character, Number)
	--: returns(Number)
	local at, count = 1, 0
	while count < character and at <= #text do
		at, count = at + 1, count + 1
		while is_inside_character(text, at) do at = at + 1 end
	end
	return at
end

function M.find_text_range(text, where, quote)
	--: is(text, String); is(where, String); is(quote, String)
	--: returns(Optional(Number), Optional(Number), Optional(Boolean))
	local words = M.read(where).words
	if not words or quote == "" then return nil end
	local old, before, after = byte_of(text, words.from), words.before, words.after
	local best, most, distance, at = nil, -1, 0, 1
	--: is(best, Optional(Number))
	while true do
		local found = text:find(quote, at, true)
		if not found then break end
		local same, far = same_before(text, found, before) + same_after(text, found + #quote, after), math.abs(found - old)
		if same > most or same == most and far < distance then best, most, distance = found, same, far end
		at = found + 1
	end
	if best and (#quote >= LONG or most >= math.min(SAME, #before + #after)) then return best, best + #quote - 1, false end
	-- Somebody corrected the words themselves.
	if #before < SAME or #after < SAME then return nil end
	local nearest, first, last = nil, 0, 0
	--: is(nearest, Optional(Number))
	at = 1
	while true do
		local found = text:find(before, at, true)
		if not found then break end
		local from = found + #before
		local next_ = text:find(after, from, true)
		local far = math.abs(from - old)
		if next_ and next_ > from and next_ - from <= 2 * #quote + AROUND and (not nearest or far < nearest) then nearest, first, last = far, from, next_ - 1 end
		at = found + 1
	end
	if nearest then return first, last, true end
	return nil
end

function M.overlap(a, b)
	--: is(a, Area)
	--: is(b, Area)
	--: returns(Number)
	local width = math.min(a.x + a.width, b.x + b.width) - math.max(a.x, b.x)
	local height = math.min(a.y + a.height, b.y + b.height) - math.max(a.y, b.y)
	if width <= 0 or height <= 0 then return 0 end
	return width * height / (a.width * a.height + b.width * b.height - width * height)
end

return M

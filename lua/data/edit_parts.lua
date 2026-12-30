-- What a change of data in a text is made of, whichever language it's in: parts of an edit, and where they go among entries that stand in brackets, with commas between them, as in JSON, and within YAML and TOML.
-- Places are those of data.language. Nothing here says that a text means the right thing afterwards: whoever uses it reads it again.
--
--   parts.part(text, from, to, inserted) -> Part. in_order(parts): those that touch as one, and none that changes nothing. with(text, parts) -> the text then, or nil if two are in one another
--   parts.margin(text, at) -> the space at the beginning of its line, whether nothing else is before it there, and where the line begins. lines_between(text, from, to): from 1, and with `to`
--   parts.step_in(text): how much further in each level is. put_at(source, space, step): a source of several lines, as it's written where a line begins with `space`
--   parts.move(text, a, b): these two, one after the other in the text, in each other's place. It goes by first, to, comma and last, so it's for all languages
--   parts.with_line_ends(content, parts, after) -> the parts with line ends as the first one in the content is, and where `after` is then
--   parts.quoted(text)
--   In brackets: parts.remove(text, inside, gone) -> parts, how many comments go along. gone: by key, also comments
--     parts.add(text, inside, after, sources, space, in_lines). parts.are_in_lines(text, inside)
local edits = require("text.edit")
local language = require("data.language")
local pieces = require("text.piece_tree")

local M = {}

--: local Entry = language.Entry
--: local Listed = language.Listed
--: local Part = edits.TextReplacement

local byte, max, min, sub = string.byte, math.max, math.min, string.sub
local NEWLINE, STEP = 10, "  "

M.NO_CHANGE = "Nothing to change."
M.FAILED = "This change isn't possible in the tree. Edit the file as text."

function M.lines_between(text, from, to)
	--: is(text, String); is(from, Number); is(to, Number)
	--: returns(Number)
	local _, count = sub(text, from, to):gsub("\n", "")
	return count
end

-- In the double quotes that JSON, YAML and TOML have alike.
local ESCAPES = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\t"] = "\\t", ["\r"] = "\\r", ["\b"] = "\\b", ["\f"] = "\\f" } --: is(ESCAPES, Map(String, String))
function M.quoted(text)
	--: is(text, String)
	--: returns(String)
	return '"' .. text:gsub('["\\%z\1-\31]', function(c)
		--: is(c, String)
		return ESCAPES[c] or ("\\u%04x"):format(byte(c) or 0)
	end) .. '"'
end

-- The space at the beginning of the line that a place is in, and whether nothing but space is before it there.
function M.margin(text, at)
	--: is(text, String); is(at, Number)
	--: returns(String, Boolean, Number)
	local from = at
	while from > 0 and byte(text, from) ~= NEWLINE do from = from - 1 end
	local space = text:match("^[ \t]*", from + 1) or ""
	return space, from + #space >= at, from
end

-- How much further in each level is.
function M.step_in(text)
	--: is(text, String)
	--: returns(String)
	return text:match("[{%[][ \t]*\r?\n([ \t]+)") or STEP
end

-- A source with several lines as it's written where a line begins with `space`: its last line, which closes it, begins there, too.
function M.put_at(source, space, step)
	--: is(source, String); is(space, String); is(step, String)
	--: returns(String)
	if not source:find("\n", 1, true) then return source end
	source = source:gsub("\r\n", "\n")
	local base = source:match("\n([ \t]*)[^\n]*$") or ""
	local least = step
	for own in source:gmatch("\n([ \t]+)[^\n]") do
		if #own > #base then
			least = own:sub(#base + 1)
			break
		end
	end
	return (source:gsub("\n([ \t]*)", function(own)
		--: is(own, String)
		if own:sub(1, #base) ~= base then return "\n" .. space end
		own = own:sub(#base + 1)
		local levels = 0
		while own:sub(1, #least) == least do levels, own = levels + 1, own:sub(#least + 1) end
		return "\n" .. space .. step:rep(levels) .. own
	end))
end

-- In the order of the text; those that touch become one, and what changes nothing goes.
function M.in_order(parts)
	--: is(parts, List(Part))
	--: returns(List(Part))
	local all, out = {}, {}
	--: is(all, List({ i = Number, part = Part })); is(out, List(Part))
	for i, one in ipairs(parts) do if one.removed ~= one.inserted then all[#all + 1] = { i = i, part = one } end end
	table.sort(all, function(a, b)
		if a.part.pos ~= b.part.pos then return a.part.pos < b.part.pos end
		return a.i < b.i
	end)
	for _, each in ipairs(all) do
		local one, last = each.part, out[#out]
		if last and last.pos + #last.removed == one.pos then last.removed, last.inserted = last.removed .. one.removed, last.inserted .. one.inserted
		else out[#out + 1] = { pos = one.pos, removed = one.removed, inserted = one.inserted } end
	end
	return out
end

function M.apply_parts(text, parts)
	--: is(text, String); is(parts, List(Part))
	--: returns(Optional(String))
	local pieces, at = {}, 0
	--: is(pieces, List(String))
	for _, one in ipairs(parts) do
		if one.pos < at then return nil end
		pieces[#pieces + 1], pieces[#pieces + 2] = sub(text, at + 1, one.pos), one.inserted
		at = one.pos + #one.removed
	end
	pieces[#pieces + 1] = sub(text, at + 1)
	return table.concat(pieces)
end

function M.with_line_ends(content, made, after)
	--: is(content, pieces.PieceTree); is(made, List(Part)); is(after, Number)
	--: returns(List(Part), Number)
	local first = pieces.search(content, "\n", 0)
	if not first or first == 0 or pieces.get_text_range(content, first - 1, first) ~= "\r" then return made, after end
	local out, by, longer = {}, 0, 0 --: is(out, List(Part))
	for i, one in ipairs(made) do
		local inserted = one.inserted:gsub("\r?\n", "\r\n")
		out[i] = { pos = one.pos, removed = one.removed, inserted = inserted }
		-- `after` is a place in the text as it is with these parts, but with their line ends as they were.
		local begins = one.pos + by
		if begins < after then
			local before = one.inserted:sub(1, after - begins)
			longer = longer + #before:gsub("\r?\n", "\r\n") - #before
		end
		by = by + #one.inserted - #one.removed
	end
	return out, after + longer
end

function M.create_part(text, from, to, inserted)
	--: is(text, String); is(from, Number); is(to, Number); is(inserted, String)
	--: returns(Part)
	return { pos = from, removed = sub(text, from + 1, to), inserted = inserted }
end
local part, margin, lines_between = M.create_part, M.margin, M.lines_between

function M.comments_in(inside)
	--: is(inside, Listed)
	--: returns(Number)
	local count = #inside.items - #inside.entries
	for _, one in ipairs(inside.entries) do if one.trailing_comment then count = count + 1 end end
	return count
end

function M.move(text, a, b)
	--: is(text, String); is(a, Entry); is(b, Entry)
	--: returns(List(Part))
	local function own(one)
		--: is(one, Entry)
		--: returns(String)
		return sub(text, one.first + 1, one.end_byte)
	end
	local function behind(one)
		--: is(one, Entry)
		--: returns(Number, Number, String)
		local from = one.comma and one.comma + 1 or one.end_byte
		return from, one.full_end_byte, sub(text, from + 1, one.full_end_byte)
	end
	local a_from, a_to, a_behind = behind(a)
	local b_from, b_to, b_behind = behind(b)
	return { part(text, a.first, a.end_byte, own(b)), part(text, a_from, a_to, b_behind), part(text, b.first, b.end_byte, own(a)), part(text, b_from, b_to, a_behind) }
end

-- The part that takes these bytes away, with their lines if nothing else is in these.
local function gone_from(text, from, to)
	--: is(text, String); is(from, Number); is(to, Number)
	--: returns(Part)
	local _, is_first, line_from = margin(text, from)
	local rest = text:match("^[ \t]*\r?\n()", to + 1)
	if is_first and rest then return part(text, line_from, rest - 1, "") end
	if is_first and not text:find("[^ \t]", to + 1) then return part(text, max(0, line_from - 1), #text, "") end
	return part(text, from, to, "")
end
M.gone_from = gone_from

-- The comments that go by themselves, and not with an entry that goes as well.
function M.comments_gone(text, inside, gone)
	--: is(text, String); is(inside, Listed); is(gone, Set(String))
	--: returns(List(Part))
	local out = {} --: is(out, List(Part))
	for _, item in ipairs(inside.items) do
		if item.node_type ~= "comment" or not gone[item.key] then continue end
		local goes_along = false
		for _, one in ipairs(inside.entries) do goes_along = goes_along or gone[one.key] and one.first <= item.start_byte and one.full_end_byte >= item.end_byte end
		if not goes_along then out[#out + 1] = gone_from(text, item.start_byte, item.end_byte) end
	end
	return out
end

function M.remove(text, now, gone)
	--: is(text, String); is(now, Listed); is(gone, Set(String))
	--: returns(List(Part), Number)
	local out, count, lost = M.comments_gone(text, now, gone), #now.entries, 0
	lost = #out
	-- The last one that stays: with none after it, it has no comma after it either, unless the last one had one.
	local last_stays = 0
	for i, one in ipairs(now.entries) do if not gone[one.key] then last_stays = i end end
	local last_one, stays = now.entries[count], now.entries[last_stays]
	if last_stays == 0 and M.comments_in(now) == 0 and now.kind ~= "file" then return { part(text, now.at + 1, now.ends, "") }, 0 end
	for i, one in ipairs(now.entries) do
		if not gone[one.key] then continue end
		if one.trailing_comment then lost = lost + 1 end
		for _, item in ipairs(now.items) do if item.node_type == "comment" and item.start_byte >= one.first and item.end_byte <= one.start_byte then lost = lost + 1 end end
		local from, to = one.first, one.full_end_byte
		local _, is_first, line_from = margin(text, from)
		local rest = text:match("^[ \t]*\r?\n()", to + 1)
		if is_first and rest then from, to = line_from, rest - 1
		elseif i < last_stays then to = (text:match("^[ \t]*()", to + 1) or to + 1) - 1
		elseif stays and i == last_stays + 1 and stays.full_end_byte == (stays.comma or 0) + 1 then from = stays.full_end_byte
		elseif is_first and to == #text then from = max(0, line_from - 1) end
		out[#out + 1] = part(text, from, to, "")
	end
	if stays and stays.comma and last_stays < count and last_one and not last_one.comma then out[#out + 1] = part(text, stays.comma, stays.comma + 1, "") end
	return out, lost
end

-- Whether each entry has a line of its own; without any, as others in this text do.
function M.are_in_lines(text, now)
	--: is(text, String); is(now, Listed)
	--: returns(Boolean)
	local first = now.entries[1]
	if not first then return text:find("[{%[,][ \t]*\r?\n") ~= nil or not text:find("%S", now.ends + 2) end
	local _, begins = margin(text, first.first)
	if begins or lines_between(text, now.at + 1, first.first + 1) > 0 then return true end
	for i = 2, min(20, #now.entries) do
		local one = now.entries[i]
		if one then
			local _, is_first = margin(text, one.first)
			if is_first then return true end
		end
	end
	return false
end

function M.add_entries(text, now, after, sources, space, in_lines)
	--: is(text, String); is(now, Listed); is(after, Number); is(sources, List(String)); is(space, String); is(in_lines, Boolean)
	--: returns(List(Part))
	local before, next_, out = now.entries[after], now.entries[after + 1], {}
	--: is(out, List(Part))
	local all = table.concat(sources, "," .. (in_lines and "\n" .. space or " "))
	if before then
		local place, gap = before.full_end_byte, in_lines and "\n" .. space or " "
		if next_ and not in_lines then gap = text:match("^[ \t]*", (before.comma or before.full_end_byte) + 2) or gap end
		if not before.comma then out[1] = part(text, before.end_byte, before.end_byte, ",") end
		out[#out + 1] = part(text, place, place, gap .. all .. (before.comma and "," or ""))
	elseif next_ then out[1] = part(text, next_.first, next_.first, all .. "," .. (in_lines and "\n" .. space or " "))
	elseif #now.items > 0 then
		local last = now.items[#now.items]
		local place = last and last.end_byte or now.ends
		out[1] = part(text, place, place, "\n" .. space .. all .. (lines_between(text, place + 1, now.ends) == 0 and "\n" .. margin(text, now.at) or ""))
	else out[1] = part(text, now.at + 1, now.ends, in_lines and "\n" .. space .. all .. "\n" .. margin(text, now.at) or all) end
	return out
end

return M

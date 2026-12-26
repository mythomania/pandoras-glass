-- JSON (RFC 8259) as a person has it in a file, for looking and changing: also with comments and a comma after the last, as in the files that editors call JSON with Comments, also one value on each line, and also with
-- mistakes. For JSON from strangers, there is web.json.
--
--   json(options) -> a Language (data.language). has_lines: a value on each line. is_loose: a comma after the last one is fine, as it is wherever there are comments
--
-- What is broken goes on at the next comma, line or bracket, so that a mistake takes only the entry that it's in: no text reaches beyond its line, and a bracket that is never closed is known as that.
local edits = require("text.edit")
local json = require("web.json")
local language = require("data.language")
local parts = require("data.parts")

--: local Entry = language.Entry
--: local Inside = language.Inside
--: local Edit = language.Edit
--: local New = language.New
--: local Part = edits.Part
--: Options = { has_lines = Boolean, is_loose = Boolean }
--: Span = { from = Number, to = Number }
-- Those of one list or record that go, by key.
--: Group = { now = Inside, gone = Set(String) }

local byte, find, max, min, sub = string.byte, string.find, math.max, math.min, string.sub

local QUOTE, SLASH, STAR, COMMA, COLON, NEWLINE = 34, 47, 42, 44, 58, 10
local OPENS = { [123] = "record", [91] = "list" } --: is(OPENS, Map(Number, String))
local CLOSES = { [125] = "record", [93] = "list" } --: is(CLOSES, Map(Number, String))
local CLOSER = { record = "}", list = "]" } --: is(CLOSER, Map(String, String))
local WORDS = { ["true"] = "yes or no", ["false"] = "yes or no", null = "nothing" } --: is(WORDS, Map(String, String))
local WHOLE, FAILED = language.WHOLE, parts.FAILED
local part, lines_between, margin, step_in, put_at, in_order, with = parts.part, parts.lines_between, parts.margin, parts.step_in, parts.put_at, parts.in_order, parts.with

-- Reading --------------------------------------------------------------------------------------
-- In here, places are those of Lua: from 1, and the last byte is one of it.

local function is_number(source)
	--: is(source, String)
	local whole, rest = source:match("^%-?(%d+)(.*)$")
	if not whole or not rest or #whole > 1 and byte(whole) == 48 then return false end
	return rest:gsub("^%.%d+", ""):gsub("^[eE][+-]?%d+", "") == ""
end

-- Where a comment that begins at p ends, or nil if none does.
local function comment_end(text, p)
	--: is(text, String); is(p, Number)
	if byte(text, p) ~= SLASH then return nil end
	local next_ = byte(text, p + 1)
	if next_ == SLASH then return (find(text, "\n", p, true) or #text + 1) - 1 end
	if next_ ~= STAR then return nil end
	local _, last = find(text, "*/", p + 2, true)
	return last or #text
end
--: is_function(comment_end, { String, Number }, { Optional(Number) })

-- The next that is neither space nor a comment; the comments on the way go into found.
local function skip(text, p, found)
	--: is(text, String); is(p, Number); is(found, Optional(List(Span)))
	while true do
		p = find(text, "[^ \t\r\n]", p) or #text + 1
		local last = comment_end(text, p)
		if not last then return p end
		if found then found[#found + 1] = { from = p, to = last } end
		p = last + 1
	end
end
--: is_function(skip, { String, Number, Optional(List(Span)) }, { Number })

-- The quote that closes the text at p; or nil and the end of the line.
local function text_end(text, p)
	--: is(text, String); is(p, Number)
	local at = p
	while true do
		local q = find(text, '["\\\n]', at + 1)
		if not q then return nil, #text end
		local c = byte(text, q)
		if c == QUOTE then return q, q end
		if c == NEWLINE or byte(text, q + 1) == NEWLINE then return nil, c == NEWLINE and q - 1 or q end
		at = q + 1
	end
end
--: is_function(text_end, { String, Number }, { Optional(Number), Number })

-- What closes the bracket at p, or nil; and how many are in it.
local function bracket_end(text, p)
	--: is(text, String); is(p, Number)
	local depth, commas, at, is_after_comma = 1, 0, p, true
	if CLOSES[byte(text, skip(text, p + 1, nil)) or 0] then return skip(text, p + 1, nil), 0 end
	while true do
		local q = find(text, '["{}%[%],/]', at + 1)
		if not q then return nil, commas + 1 end
		local c = byte(text, q) or 0
		if c == QUOTE then
			local _, last = text_end(text, q)
			q = last
		elseif c == SLASH then q = comment_end(text, q) or q
		elseif c == COMMA then
			if depth == 1 then
				is_after_comma = CLOSES[byte(text, skip(text, q + 1, nil)) or 0] ~= nil
				if not is_after_comma then commas = commas + 1 end
			end
		elseif OPENS[c] then depth = depth + 1
		else
			depth = depth - 1
			if depth == 0 then return q, commas + 1 end
		end
		at = q
	end
end
--: is_function(bracket_end, { String, Number }, { Optional(Number), Number })

-- What is at p: its kind, its last byte, how many are in it, and what is wrong with it.
local function value_at(text, p)
	--: is(text, String); is(p, Number)
	local c = byte(text, p) or 0
	if c == QUOTE then
		local closed, last = text_end(text, p)
		if not closed then return "mistake", last, 0, "Missing closing quote." end
		if type((json.read(sub(text, p, closed)))) ~= "string" then
			-- Half of a pair is a text to most programs, though nobody can show it.
			local source = sub(text, p, closed)
			if not source:find("[%z\1-\31]") and not source:gsub("\\u%x%x%x%x", ""):gsub('\\["\\/bfnrt]', ""):find("\\", 1, true) then return "text", closed, 0, nil end
			return "mistake", closed, 0, "Invalid escape or control character."
		end
		return "text", closed, 0, nil
	end
	local kind = OPENS[c]
	if kind then
		local closed, count = bracket_end(text, p)
		if not closed then return kind, #text, count, "Missing closing " .. (CLOSER[kind] or "") end
		if CLOSES[byte(text, closed) or 0] ~= kind then return kind, closed, count, "Closed with the wrong bracket: expected " .. (CLOSER[kind] or "") end
		return kind, closed, count, nil
	end
	local last = (find(text, '[%s,{}%[%]":]', p) or #text + 1) - 1
	if last < p then last = p end
	local source = sub(text, p, last)
	local word = WORDS[source]
	if word then return word, last, 0, nil end
	if is_number(source) then return "number", last, 0, nil end
	return "mistake", last, 0, "“" .. (#source > 40 and sub(source, 1, 40):gsub("[\192-\255][\128-\191]*$", "") .. "…" or source) .. "” isn't a valid value. Text needs quotes."
end
--: is_function(value_at, { String, Number }, { String, Number, Number, Optional(String) })

local function step_of(name) return "/" .. name:gsub("~", "~0"):gsub("/", "~1") end
--: is_function(step_of, { String }, { String })


local function read_inside(text, at, key, o)
	--: is(text, String); is(at, Number); is(key, String); is(o, Options)
	local kind = at == WHOLE and "file" or OPENS[byte(text, at + 1) or 0] or "file"
	local items, entries, names, p, comments_seen = {}, {}, {}, at + 2, false
	--: is(items, List(Entry)); is(entries, List(Entry)); is(names, Map(String, Number))
	if kind == "file" then p = 1 end
	local before = nil --: is(before, Optional(Entry))
	-- What comes after the last one, from where a comment behind it could stand.
	while true do
		local found = {} --: is(found, List(Span))
		local start = skip(text, p, found)
		local c = byte(text, start)
		local closes = c and CLOSES[c]
		comments_seen = comments_seen or #found > 0
		-- Those that belong to what comes next: right above it, or before it in its line.
		local attached, next_from = #found + 1, start
		if c and not (closes and kind ~= "file") then
			for i = #found, 1, -1 do
				local one = found[i]
				if not one or lines_between(text, one.to + 1, next_from) > 1 then break end
				attached, next_from = i, one.from
			end
		end
		local first = start
		for i, one in ipairs(found) do
			local is_line, before_now = byte(text, one.from + 1) == SLASH, before
			if i == 1 and before_now and lines_between(text, before_now.last + 1, one.from) == 0 and (is_line or lines_between(text, one.to + 1, start) > 0 or closes) then
				before_now.behind, before_now.last = sub(text, one.from, one.to), one.to
				if attached == 1 then attached = 2 end
			else
				if i >= attached then first = min(first, one.from) end
				items[#items + 1] = { key = key .. "/~c" .. (#items + 1), kind = "comment", name = nil, name_from = one.from - 1, name_to = one.from - 1, value_from = one.from - 1, value_to = one.to, from = one.from - 1, to = one.to, first = one.from - 1, last = one.to, index = 0, count = 0, comma = nil, has_above = false, behind = nil, why = nil, note = nil }
			end
		end
		if not c or closes and kind ~= "file" then
			if before and before.comma and not o.is_loose and not comments_seen and kind ~= "file" then before.why = before.why or "Trailing comma." end
			return { at = at, key = key, kind = kind, items = items, entries = entries, ends = c and start - 1 or #text, is_closed = c ~= nil }
		end
		-- An entry -----------------------------------------------------------------------------------
		local index = #entries + 1
		local name, name_to, value_from, value_to, is, count, why = nil, start - 1, start, start - 1, "mistake", 0, nil
		--: is(name, Optional(String)); is(why, Optional(String)); is(is, String); is(count, Number); is(value_from, Number); is(value_to, Number); is(name_to, Number)
		if c == COMMA then
			value_to, why = start, "Extra comma."
		elseif kind == "file" and closes then
			value_to, why = start, "Unexpected closing bracket."
		elseif kind == "record" then
			local named = false
			if c == QUOTE then
				local closed, last = text_end(text, start)
				name_to = last
				local said = json.read(sub(text, start, last))
				if type(said) == "string" then name = said else name = sub(text, start + 1, closed and last - 1 or last) end
				named = true
				if not closed then why = "Missing closing quote." end
			else
				local last = (find(text, '[%s:,{}%[%]"]', start) or #text + 1) - 1
				if last >= start then name, name_to, named, why = sub(text, start, last), last, true, "Names need quotes." end
			end
			if named then
				local colon = skip(text, name_to + 1, nil)
				if byte(text, colon) == COLON then
					value_from = skip(text, colon + 1, nil)
					local next_ = byte(text, value_from)
					if not next_ or next_ == COMMA or CLOSES[next_] then
						value_from, value_to = colon + 1, colon
						why = why or "Missing value."
					else
						local own = nil --: is(own, Optional(String))
						is, value_to, count, own = value_at(text, value_from)
						why = why or own
					end
				else
					value_from, value_to = name_to + 1, name_to
					why = why or "Missing colon and value."
				end
			else
				local _, last = value_at(text, start)
				value_to, why = last, "Missing name."
			end
		else
			is, value_to, count, why = value_at(text, start)
			if kind == "file" and index > 1 and not o.has_lines then why = why or "Only one top-level value is allowed." end
		end
		local step = kind == "record" and (name or "~n" .. index) or tostring(index - 1)
		local times = (names[step] or 0) + 1
		names[step] = times
		if times > 1 and name then why = why or "Duplicate name. Most programs use the last one." end
		local own_key = key .. step_of(step) .. (times > 1 and "~d" .. times or "")
		local to, comma = value_to, nil
		--: is(comma, Optional(Number))
		if c ~= COMMA then
			local inner = {} --: is(inner, List(Span))
			local after = skip(text, value_to + 1, inner)
			local next_ = byte(text, after)
			local last_inner = inner[#inner]
			if next_ == COMMA then
				if kind == "file" then why = why or "Unexpected comma."
				-- What stands before the comma goes with the value.
				elseif last_inner then to, comments_seen = last_inner.to, true end
				comma = after - 1
			elseif next_ and not (CLOSES[next_] and kind ~= "file") then
				if lines_between(text, value_to + 1, after) > 0 then
					if kind ~= "file" then why = why or "Missing comma." end
				elseif not last_inner then
					value_to = max((find(text, "[,\n}%]]", after) or #text + 1) - 1, after)
					while find(sub(text, value_to, value_to), "%s") do value_to = value_to - 1 end
					to, is, why = value_to, "mistake", why or "Only one value is allowed here."
					local then_ = skip(text, value_to + 1, nil)
					if byte(text, then_) == COMMA then comma = then_ - 1 end
				end
			end
		end
		local entry = { key = own_key, kind = is, name = name, name_from = start - 1, name_to = name_to, value_from = value_from - 1, value_to = value_to, from = start - 1, to = to, first = first - 1, last = comma and comma + 1 or to, index = index, count = count, comma = comma, has_above = first < start, behind = nil, why = why, note = nil }
		--: is(entry, Entry)
		entries[index], items[#items + 1], before = entry, entry, entry
		p = entry.last + 1
	end
end
--: is_function(read_inside, { String, Number, String, Options }, { Inside })

local function is_open_kind(kind) return kind == "record" or kind == "list" end
--: is_function(is_open_kind, { String }, { Boolean })

-- known: what of it has been read already.
local function mistakes_in(text, o, known)
	--: is(text, String); is(o, Options); is(known, Map(Number, Inside))
	local found = {} --: is(found, List(language.Mistake))
	local function look(at, key)
		--: is(at, Number); is(key, String)
		local now = known[at] or read_inside(text, at, key, o)
		for _, one in ipairs(now.entries) do
			local why = one.why
			if why then found[#found + 1] = { at = one.value_from, why = why } end
			if is_open_kind(one.kind) and one.count > 0 then look(one.value_from, one.key) end
		end
	end
	--: is_function(look, { Number, String }, {})
	look(WHOLE, "")
	return found
end
--: is_function(mistakes_in, { String, Options, Map(Number, Inside) }, { List(language.Mistake) })

-- Writing --------------------------------------------------------------------------------------
-- In here, places are those of data.language: from 0, and `to` isn't one of it any more.

local ESCAPES = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\t"] = "\\t", ["\r"] = "\\r", ["\b"] = "\\b", ["\f"] = "\\f" } --: is(ESCAPES, Map(String, String))
local function quoted(text)
	--: is(text, String)
	return '"' .. text:gsub('["\\%z\1-\31]', function(c)
		--: is(c, String)
		return ESCAPES[c] or ("\\u%04x"):format(byte(c) or 0)
	end) .. '"'
end
--: is_function(quoted, { String }, { String })

local function colon_of(text, inside)
	--: is(text, String); is(inside, Inside)
	for _, one in ipairs(inside.entries) do
		local between = one.name and sub(text, one.name_to + 1, one.value_from) or ""
		if between:find("^[ \t]*:[ \t]*$") then return between end
	end
	return text:match('^[^\n]-"([ \t]*:[ \t]*)["%d{%[tfn-]') or text:match('\n[ \t]*"[^"\n]*"([ \t]*:[ \t]*)["%d{%[tfn-]') or ": "
end
--: is_function(colon_of, { String, Inside }, { String })


return function(o)
	--: is(o, Options)

	-- What an entry is, without where it is: its name and its value as they are written.
	--: Meant = { name = String, value = String }
	local function meant_by(text, one)
		--: is(text, String); is(one, Entry)
		return { name = sub(text, one.name_from + 1, one.name_to), value = sub(text, one.value_from + 1, one.value_to) }
	end
	--: is_function(meant_by, { String, Entry }, { Meant })
	-- The edit, if the text then says just that in this list or record, and all around it is as it was. about: which entry it was about, as it's counted then.
	local function done(text, inside, made, wanted, lost, about)
		--: is(text, String); is(inside, Inside); is(made, List(Part)); is(wanted, List(Meant)); is(lost, Number); is(about, Number)
		made = in_order(made)
		local first, last, by = made[1], made[#made], 0
		if not first or not last then return nil, "Nothing to change." end
		for _, one in ipairs(made) do by = by + #one.inserted - #one.removed end
		local new = with(text, made)
		if not new or first.pos <= inside.at or last.pos + #last.removed > inside.ends then return nil, FAILED end
		local now = read_inside(new, inside.at, inside.key, o)
		if now.kind ~= inside.kind or now.is_closed ~= inside.is_closed or now.ends ~= inside.ends + by or #now.entries ~= #wanted or parts.comments_in(now) ~= parts.comments_in(inside) - lost then return nil, FAILED end
		for i, want in ipairs(wanted) do
			local one = now.entries[i]
			local got = one and meant_by(new, one)
			if not got or got.name ~= want.name or got.value ~= want.value then return nil, FAILED end
		end
		local one = now.entries[about]
		return { parts = made, key = one and one.key or nil, after = one and one.value_from or inside.at, lost = lost }, nil
	end
	--: is_function(done, { String, Inside, List(Part), List(Meant), Number, Number }, { Optional(Edit), Optional(String) })

	local function read(text)
		--: is(text, String)
		local known = {} --: is(known, Map(Number, Inside))
		local function inside(at, key)
			--: is(at, Number); is(key, String)
			local there = known[at]
			if not there or there.key ~= key then
				there = read_inside(text, at, key, o)
				known[at] = there
			end
			return there
		end
		--: is_function(inside, { Number, String }, { Inside })
		local function around(place)
			--: is(place, Number)
			local out, now = {}, inside(WHOLE, "")
			--: is(out, List(Entry))
			while true do
				-- The last that begins at or before it.
				local low, high = 1, #now.items
				while low < high do
					local middle = math.floor((low + high + 1) / 2)
					local one = now.items[middle]
					if one and one.from <= place then low = middle else high = middle - 1 end
				end
				local one = now.items[low]
				if not one then return out end
				out[#out + 1] = one
				if not is_open_kind(one.kind) or place <= one.value_from or place >= one.value_to then return out end
				now = inside(one.value_from, one.key)
				if #now.items == 0 then return out end
			end
		end
		--: is_function(around, { Number }, { List(Entry) })
		-- The list or record that an entry is in.
		local function above(entry)
			--: is(entry, Entry)
			local path = around(entry.from)
			for i, one in ipairs(path) do
				if one.key == entry.key then
					local over = path[i - 1]
					return over and inside(over.value_from, over.key) or inside(WHOLE, "")
				end
			end
			return nil
		end
		--: is_function(above, { Entry }, { Optional(Inside) })
		local function wanted_of(now)
			--: is(now, Inside)
			local wanted = {} --: is(wanted, List(Meant))
			for i, one in ipairs(now.entries) do wanted[i] = meant_by(text, one) end
			return wanted
		end
		--: is_function(wanted_of, { Inside }, { List(Meant) })
		local mistakes = nil --: is(mistakes, Optional(List(language.Mistake)))
		local doc = { text = text, inside = inside, around = around, mistakes = function()
			local there = mistakes
			if there then return there end
			local found = mistakes_in(text, o, known)
			mistakes = found
			return found
		end, set = function(entry, source)
			--: is(entry, Entry); is(source, String)
			local now = above(entry)
			if not now then return nil, FAILED end
			source = put_at(source, (margin(text, entry.from)), step_in(text))
			local wanted, made = wanted_of(now), { part(text, entry.value_from, entry.value_to, source) }
			local want = wanted[entry.index]
			if want then want.value = source end
			-- Where a colon or the space after it was missing, too.
			if entry.name and not sub(text, entry.name_to + 1, entry.value_from):find(":", 1, true) then made[1] = part(text, entry.name_to, entry.value_to, colon_of(text, now) .. source)
			elseif entry.name and entry.value_from == entry.value_to and sub(text, entry.value_from, entry.value_from) == ":" then made[1] = part(text, entry.value_from, entry.value_to, (colon_of(text, now):match(":(.*)$") or "") .. source) end
			local edit, why = done(text, now, made, wanted, 0, entry.index)
			if edit or entry.kind ~= "mistake" then return edit, why end
			-- What is broken may become several, or something that is less broken, as long as it's that alone.
			local new = with(text, in_order(made)) or text
			local then_ = read_inside(new, now.at, now.key, o)
			if new == text or then_.is_closed ~= now.is_closed or then_.ends ~= now.ends + #new - #text or #mistakes_in(new, o, {}) > #mistakes_in(text, o, known) then return nil, why end
			local one = then_.entries[entry.index]
			return { parts = in_order(made), key = one and one.key, after = one and one.value_from or now.at, lost = 0 }, nil
		end, rename = function(entry, name)
			--: is(entry, Entry); is(name, String)
			local now = above(entry)
			if not now or now.kind ~= "record" then return nil, "List items have no name." end
			for _, one in ipairs(now.entries) do if one.name == name and one ~= entry then return nil, "“" .. name .. "” already exists." end end
			local wanted, source = wanted_of(now), quoted(name)
			local want = wanted[entry.index]
			if want then want.name = source end
			return done(text, now, { part(text, entry.name_from, entry.name_to, source .. (entry.name and "" or ": ")) }, wanted, 0, entry.index)
		end, move = function(entry, by)
			--: is(entry, Entry); is(by, Number)
			local now = above(entry)
			local other = now and now.entries[entry.index + by]
			if not now or not other then return nil, "Can't move further." end
			local a, b = entry, other
			if by < 0 then a, b = other, entry end
			local wanted = wanted_of(now)
			wanted[a.index], wanted[b.index] = meant_by(text, b), meant_by(text, a)
			return done(text, now, parts.move(text, a, b), wanted, 0, entry.index + by)
		end, remove = function(all)
			--: is(all, List(Entry))
			local made, lost, groups, of = {}, 0, {}, {}
			--: is(made, List(Part)); is(groups, List(Group)); is(of, Map(String, Number))
			for _, entry in ipairs(all) do
				local is_in_another = false
				for _, other in ipairs(all) do is_in_another = is_in_another or other ~= entry and other.from <= entry.from and other.to >= entry.to end
				local now = not is_in_another and above(entry) or nil
				if now then
					local i = of[now.key] or #groups + 1
					local group = groups[i]
					if not group then
						group = { now = now, gone = {} } --: is(group, Group)
					end
					groups[i], of[now.key] = group, i
					group.gone[entry.key] = true
				end
			end
			local key, after = nil, 0 --: is(key, Optional(String)); is(after, Number)
			for _, group in ipairs(groups) do
				local now, gone, wanted, first_gone = group.now, group.gone, {}, #group.now.entries + 1
				--: is(wanted, List(Meant))
				for i, one in ipairs(now.entries) do if gone[one.key] then first_gone = min(first_gone, i) else wanted[#wanted + 1] = meant_by(text, one) end end
				-- Where only comments go, it's about what came after the first of them.
				for i, one in ipairs(now.items) do
					local next_ = gone[one.key] and one.kind == "comment" and now.items[i + 1]
					if next_ and next_.index > 0 then first_gone = min(first_gone, next_.index) end
				end
				local own, own_lost = parts.remove(text, now, gone)
				local edit, why = done(text, now, own, wanted, own_lost, min(first_gone, #wanted))
				if not edit then return nil, why end
				for _, one in ipairs(edit.parts) do made[#made + 1] = one end
				lost = lost + own_lost
				if not key then key, after = edit.key or now.key ~= "" and now.key or nil, edit.after end
			end
			return { parts = in_order(made), key = key, after = after, lost = lost }, nil
		end, add = function(at, key, after, new)
			--: is(at, Number); is(key, String); is(after, Number); is(new, List(New))
			local now = inside(at, key)
			local wanted, names, step, colon = wanted_of(now), {}, step_in(text), colon_of(text, now)
			--: is(names, Set(String))
			if now.kind == "file" and #now.entries + #new > 1 and not o.has_lines then return nil, "Only one top-level value is allowed." end
			for _, one in ipairs(now.entries) do names[one.name or ""] = true end
			local before, next_, sources = now.entries[after], now.entries[after + 1], {}
			--: is(sources, List(String))
			local first, in_lines = now.entries[1], now.kind == "file" or parts.are_in_lines(text, now)
			local space = first and margin(text, (before or first).first) or now.kind ~= "file" and margin(text, now.at) .. step or ""
			if now.kind == "file" then space = "" end
			for i, one in ipairs(new) do
				local name = one.name
				if now.kind == "record" then
					if not name then return nil, "Entries here need a name." end
					local own, n = name, 2
					while names[own] do own, n = name .. " " .. n, n + 1 end
					names[own] = true
					name = quoted(own)
				else name = nil end
				local value = put_at(one.source, space, step)
				table.insert(wanted, after + i, { name = name or "", value = value })
				sources[i] = name and name .. colon .. value or value
			end
			local made = {} --: is(made, List(Part))
			if now.kind == "file" then
				local place = before and before.last or next_ and next_.first or #text
				made[1] = part(text, place, place, (before and "\n" or "") .. table.concat(sources, "\n") .. (next_ and not before and "\n" or ""))
			else made = parts.add(text, now, after, sources, space, in_lines) end
			return done(text, now, made, wanted, 0, after + #new)
		end }
		--: is(doc, language.Doc)
		return doc
	end
	--: is_function(read, { String }, { language.Doc })

	local function whole_of(source)
		--: is(source, String)
		local options = { has_lines = true, is_loose = true } --: is(options, Options)
		return read_inside(source, WHOLE, "", options), #mistakes_in(source, options, {})
	end
	--: is_function(whole_of, { String }, { Inside, Number })
	local own = { read = read, typed_of = function(text, entry)
		--: is(text, String); is(entry, Entry)
		local source = sub(text, entry.value_from + 1, entry.value_to)
		if entry.kind ~= "text" then return source, true end
		local said = json.read(source)
		if type(said) ~= "string" or said:find("[%z\1-\31]") then return source, true end
		return said, false
	end, source_of = function(typed, kind)
		--: is(typed, String); is(kind, String)
		if kind == "text" then return quoted(typed), "text" end
		local bare = typed:match("^%s*(.-)%s*$") or typed
		if kind == "number" then
			if is_number(bare) then return bare, "number" end
			return nil, "“" .. typed .. "” isn't a valid JSON number."
		end
		local found, wrong = whole_of(bare)
		local one = found.entries[1]
		if one and #found.entries == 1 and wrong == 0 and #found.items == 1 and one.why == nil then return bare, one.kind end
		if kind == "mistake" and bare:find('[%[%]{}",:]') then return bare, "mistake" end
		-- What looks like more than a word was meant as more.
		if OPENS[byte(bare) or 0] or byte(bare) == QUOTE then return nil, one and one.why or "Invalid JSON." end
		return quoted(typed), "text"
	end, copied = function(text, all)
		--: is(text, String); is(all, List(Entry))
		local step, lines, have_names = step_in(text), {}, #all > 0
		--: is(lines, List(String))
		for _, one in ipairs(all) do have_names = have_names and one.name ~= nil end
		for i, one in ipairs(all) do
			local name, value = one.name, put_at(sub(text, one.value_from + 1, one.value_to), have_names and step or "", step)
			lines[i] = have_names and name and quoted(name) .. ": " .. value or value
		end
		if not have_names then return table.concat(lines, "\n") end
		local only = lines[1]
		if only and #lines == 1 and not only:find("\n", 1, true) then return "{ " .. only .. " }" end
		return "{\n" .. step .. table.concat(lines, ",\n" .. step) .. "\n}"
	end, pieces = function(pasted, needs_names)
		--: is(pasted, String); is(needs_names, Boolean)
		pasted = pasted:gsub("\r\n", "\n")
		local found, wrong = whole_of(pasted)
		if wrong > 0 or #found.entries == 0 then
			pasted = "{" .. pasted .. "\n}"
			found, wrong = whole_of(pasted)
			if wrong > 0 then return nil, "Can't paste: this isn't JSON." end
		end
		local out = {} --: is(out, List(New))
		for _, one in ipairs(found.entries) do
			if needs_names then
				if one.kind ~= "record" then return nil, "Can't paste here: entries need a name." end
				for _, inner in ipairs(read_inside(pasted, one.value_from, "", o).entries) do out[#out + 1] = { name = inner.name, source = sub(pasted, inner.value_from + 1, inner.value_to) } end
			else out[#out + 1] = { name = nil, source = sub(pasted, one.value_from + 1, one.value_to) } end
		end
		if #out == 0 then return nil, "Nothing to paste." end
		return out, nil
	end } --: is(own, language.Language)
	return own
end

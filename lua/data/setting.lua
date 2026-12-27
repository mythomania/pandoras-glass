-- Values in a file with data by where they are, from the outside in: `{ "all", "opacity" }`. All that isn't meant stays byte by byte.
--
--   setting.put(language, text, names, piece) -> the text with this there, and with all that it has to be in; or nil and why not. piece: a record in any language with one entry, as data.language's `pieces` takes it; its value counts
--   setting.append(language, text, names, pieces) -> the text with these at the end of the list that is there; or nil and why not. pieces: as for put
--   setting.drop(language, text, names) -> the text without it, and without what is empty then; or nil and why not
--   setting.differences(language, before, after) -> what was done to the values, each at the innermost place that says it; nil if one of them can't be read. A list counts as one value
--   setting.join(language, base, mine, theirs) -> theirs with what mine did to base, and what theirs did otherwise at the same places, where it has mine now; or nil if that can't be done
local language = require("data.language")
local parts = require("data.parts")
local edits = require("text.edit")

local M = {}

--: local Doc = language.Doc
--: local Entry = language.Entry
--: local Inside = language.Inside
--: local Language = language.Language
-- piece: nil if it isn't there any more.
--: Difference = { names = List(String), piece = Optional(String) }

local function applied(text, all)
	--: is(text, String); is(all, List(edits.Part))
	local sorted = { unpack(all) } --: is(sorted, List(edits.Part))
	table.sort(sorted, function(a, b) return a.pos > b.pos end)
	for _, one in ipairs(sorted) do text = text:sub(1, one.pos) .. one.inserted .. text:sub(one.pos + #one.removed + 1) end
	return text
end
--: is_function(applied, { String, List(edits.Part) }, { String })

-- What is in the file's one record.
local function top_of(doc)
	--: is(doc, Doc)
	local one = doc.inside(language.WHOLE, "").entry(1)
	return one and one.kind == "record" and doc.inside(one.value_from, one.key) or nil
end
--: is_function(top_of, { Doc }, { Optional(Inside) })

local function named(inside, name)
	--: is(inside, Inside); is(name, String)
	for _, one in ipairs(language.entries(inside)) do if one.name == name then return one end end
	return nil
end
--: is_function(named, { Inside, String }, { Optional(Entry) })

function M.put(spoken, text, names, piece)
	--: is(spoken, Language); is(text, String); is(names, List(String)); is(piece, String)
	local doc = language.read_text(spoken, text)
	local inside = top_of(doc)
	-- An empty file is a record in TOML, but nothing in JSON.
	if not inside and not text:find("%S") then
		text = "{}\n"
		doc = language.read_text(spoken, text)
		inside = top_of(doc)
	end
	if not inside then return nil, parts.FAILED end
	local new, no = spoken.pieces(piece, true)
	local one = new and new[1]
	if not one then return nil, no end
	for i, name in ipairs(names) do
		local there = named(inside, name)
		if there and i < #names and there.kind == "record" then
			inside = doc.inside(there.value_from, there.key)
			continue
		end
		local source = one.source
		-- What is around it is written as JSON, which every language here takes, or as TOML, if the value is a table of that.
		if i < #names then
			local function around(sign)
				--: is(sign, String)
				local out = source
				for j = #names, i, -1 do out = "{ " .. parts.quoted(names[j] or "") .. sign .. out .. " }" end
				return spoken.pieces(out, true)
			end
			--: is_function(around, { String }, { Optional(List(language.New)), Optional(String) })
			local wrapped, why = around(": ")
			if not wrapped then wrapped = around(" = ") end
			local whole = wrapped and wrapped[1]
			if not whole then return nil, why end
			source = whole.source
		end
		local edit, why
		if there then edit, why = doc.set(there, source) else edit, why = doc.add(inside.at, inside.key, inside.count, { { name = name, source = source } }) end
		if not edit then return nil, why end
		return applied(text, edit.parts), nil
	end
	return nil, parts.FAILED
end
--: is_function(M.put, { Language, String, List(String), String }, { Optional(String), Optional(String) })

function M.append(spoken, text, names, pieces)
	--: is(spoken, Language); is(text, String); is(names, List(String)); is(pieces, List(String))
	local doc = language.read_text(spoken, text)
	local inside = top_of(doc)
	for i, name in ipairs(names) do
		local there = inside and named(inside, name)
		if not there or there.kind ~= (i < #names and "record" or "list") then return nil, parts.FAILED end
		inside = doc.inside(there.value_from, there.key)
	end
	if not inside then return nil, parts.FAILED end
	local new = {} --: is(new, List(language.New))
	for i, piece in ipairs(pieces) do
		local read, no = spoken.pieces(piece, true)
		local one = read and read[1]
		if not one then return nil, no end
		new[i] = { name = nil, source = one.source }
	end
	local edit, why = doc.add(inside.at, inside.key, inside.count, new)
	if not edit then return nil, why end
	return applied(text, edit.parts), nil
end
--: is_function(M.append, { Language, String, List(String), List(String) }, { Optional(String), Optional(String) })

function M.drop(spoken, text, names)
	--: is(spoken, Language); is(text, String); is(names, List(String))
	local doc = language.read_text(spoken, text)
	local inside, gone = top_of(doc), nil --: is(gone, Optional(Entry))
	for i, name in ipairs(names) do
		local there = inside and named(inside, name)
		if not there then return text, nil end
		-- The outermost one that has nothing else in it.
		if not gone or inside and inside.size > 1 then gone = there end
		inside = there.kind == "record" and i < #names and doc.inside(there.value_from, there.key) or nil
	end
	if not gone then return text, nil end
	local edit, why = doc.remove({ gone })
	if not edit then return nil, why end
	return applied(text, edit.parts), nil
end
--: is_function(M.drop, { Language, String, List(String) }, { Optional(String), Optional(String) })

function M.differences(spoken, before, after)
	--: is(spoken, Language); is(before, String); is(after, String)
	local a, b = language.read_text(spoken, before), language.read_text(spoken, after)
	local from, to = top_of(a), top_of(b)
	-- As in M.put.
	if not from and not before:find("%S") then
		a = language.read_text(spoken, "{}")
		from = top_of(a)
	end
	if not to and not after:find("%S") then
		b = language.read_text(spoken, "{}")
		to = top_of(b)
	end
	if not from or not to or #a.mistakes(nil) > 0 or #b.mistakes(nil) > 0 then return nil end
	local out = {} --: is(out, List(Difference))
	-- x: nil if there was no such record.
	local function compare(x, y, names)
		--: is(x, Optional(Inside)); is(y, Inside); is(names, List(String))
		local function at(name)
			--: is(name, String)
			local own = { unpack(names) } --: is(own, List(String))
			own[#own + 1] = name
			return own
		end
		--: is_function(at, { String }, { List(String) })
		for _, one in ipairs(x and language.entries(x) or {}) do
			local name = one.name or ""
			if not named(y, name) then out[#out + 1] = { names = at(name), piece = nil } end
		end
		for _, one in ipairs(language.entries(y)) do
			local name = one.name or ""
			local other = x and named(x, name)
			if other and other.kind == "record" and one.kind == "record" then
				compare(a.inside(other.value_from, other.key), b.inside(one.value_from, one.key), at(name))
			elseif not other and one.kind == "record" and one.count > 0 then compare(nil, b.inside(one.value_from, one.key), at(name))
			elseif not other or other.kind ~= one.kind or a.between(other.value_from, other.value_to) ~= b.between(one.value_from, one.value_to) then
				out[#out + 1] = { names = at(name), piece = spoken.copied(b, { one }) }
			end
		end
	end
	--: is_function(compare, { Optional(Inside), Inside, List(String) }, {})
	compare(from, to, {})
	return out
end
--: is_function(M.differences, { Language, String, String }, { Optional(List(Difference)) })

local function is_within(a, b)
	--: is(a, List(String)); is(b, List(String))
	for i = 1, math.min(#a, #b) do if a[i] ~= b[i] then return false end end
	return true
end

function M.join(spoken, base, mine, theirs)
	--: is(spoken, Language); is(base, String); is(mine, String); is(theirs, String)
	local own, others = M.differences(spoken, base, mine), M.differences(spoken, base, theirs)
	if not own or not others then return nil, {} end
	local both, text = {}, theirs --: is(both, List(Difference))
	for _, one in ipairs(own) do
		local is_same = false
		for _, other in ipairs(others) do
			if not is_within(one.names, other.names) then continue end
			is_same = #one.names == #other.names and one.piece == other.piece
			if not is_same then both[#both + 1] = other end
			break
		end
		if is_same then continue end
		local piece = one.piece
		local done = piece and M.put(spoken, text, one.names, piece) or not piece and M.drop(spoken, text, one.names) or nil
		if not done then return nil, both end
		text = done
	end
	return text, both
end
--: is_function(M.join, { Language, String, String, String }, { Optional(String), List(Difference) })

return M

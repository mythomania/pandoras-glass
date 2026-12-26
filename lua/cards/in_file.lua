-- Cards in one file, all together, as programs export them and as calendars are published on the web.
--
--   in_file.of({ folder, name, kind, unix_time }) -> card.Cards. The file is made when the first card is added. kind: "calendar" or "contacts"
--   in_file.only_read(read, kind) -> card.Cards that can't be changed. read(told): the text of all
--
-- What is changed is the lines of that card alone: all others stay byte for byte. If the file isn't such a one, or ends too early, nothing in it is told or changed.
local card = require("cards.card")
local changes = require("finding.changes")
local folders = require("folders.folder")
local keys = require("finding.keys")
local results = require("results")
local text_file = require("kept.text_file")

local M = {}

--: local Card = card.Card
--: local Running = results.Running
--: Kind = OneOf("calendar", "contacts")
--: Options = { folder = folders.Folder, name = String, kind = Kind, unix_time = Function({}, { Number }) }
-- before: the lines that are in no block, such as "VERSION:2.0" of a calendar, with what begins and ends it.
--: Block = { name = String, uid = String, text = String }
--: Whole = { head = String, blocks = List(Block), foot = String }

local HEAD = "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//everything//calendars//EN\r\n"

local function split(text, kind)
	--: is(text, String)
	--: is(kind, Kind)
	local deepest, has_begun = kind == "calendar" and 1 or 0, false
	local head, foot, blocks, depth, current, name, uid, count = {}, {}, {}, 0, {}, "", nil, 0
	--: is(head, List(String)); is(foot, List(String)); is(blocks, List(Block)); is(current, List(String)); is(uid, Optional(String))
	for line, stop in (text .. ((text == "" or text:find("\n$")) and "" or "\r\n")):gmatch("([^\r\n]*)(\r?\n)") do
		--: is(line, String)
		local begins, ends = line:match("^[Bb][Ee][Gg][Ii][Nn]:%s*([%w-]+)"), line:match("^[Ee][Nn][Dd]:%s*([%w-]+)")
		if begins then
			if depth == deepest then current, name, uid = {}, begins:upper(), nil end
			depth, has_begun = depth + 1, true
		end
		if depth > deepest then
			current[#current + 1] = line .. stop
			if depth == deepest + 1 then uid = uid or line:match("^[Uu][Ii][Dd][^:]*:%s*(.-)%s*$") end
		-- Several calendars in one file have several heads: they become one.
		elseif #blocks == 0 and not ends then head[#head + 1] = line .. stop
		elseif ends and #foot == 0 then foot[1] = line .. stop end
		if ends then
			depth = depth - 1
			if depth == deepest then
				count = count + 1
				blocks[#blocks + 1] = { name = name, uid = uid or name .. " " .. count, text = table.concat(current) }
			end
		end
	end
	if depth ~= 0 or not has_begun and text:find("%S") then return nil end
	return { head = table.concat(head), blocks = blocks, foot = table.concat(foot) }
end
--: is_function(split, { String, Kind }, { Optional(Whole) })
local function not_whole(kind)
	--: is(kind, Kind)
	return kind == "calendar" and "the file isn't a whole calendar" or "the file isn't a whole list of contacts"
end
--: is_function(not_whole, { Kind }, { String })

-- The cards by their keys, and the keys in order.
local function cards_in(whole, kind)
	--: is(whole, Whole)
	--: is(kind, Kind)
	local texts, order, zones = {}, {}, {}
	--: is(texts, Map(String, String)); is(order, List(String)); is(zones, List(String))
	for _, one in ipairs(whole.blocks) do
		if one.name == "VTIMEZONE" then zones[#zones + 1] = one.text
		else
			local own = texts[one.uid]
			if not own then order[#order + 1] = one.uid end
			texts[one.uid] = (own or "") .. one.text
		end
	end
	if kind == "contacts" then return texts, order end
	local all_zones = table.concat(zones)
	for uid, text in pairs(texts) do texts[uid] = whole.head .. (text:find("TZID", 1, true) and all_zones or "") .. text .. "END:VCALENDAR\r\n" end
	return texts, order
end
--: is_function(cards_in, { Whole, Kind }, { Map(String, String), List(String) })

-- The text with this card in the place of the one with this uid; nil: none.
local function with(whole, uid, new, kind)
	--: is(whole, Whole)
	--: is(uid, String)
	--: is(new, Optional(String))
	--: is(kind, Kind)
	local parts, zones, is_there = {}, {}, false
	--: is(parts, List(String)); is(zones, Set(String))
	for _, one in ipairs(whole.blocks) do if one.name == "VTIMEZONE" then zones[one.text:match("TZID:%s*([^\r\n]*)") or ""] = true end end
	local own = {}
	--: is(own, List(String))
	local new_whole = new and split(new, kind)
	for _, one in ipairs(new_whole and new_whole.blocks or {}) do
		if one.name ~= "VTIMEZONE" then own[#own + 1] = one.text
		elseif not zones[one.text:match("TZID:%s*([^\r\n]*)") or ""] then parts[#parts + 1] = one.text end
	end
	for _, one in ipairs(whole.blocks) do
		if one.uid ~= uid or one.name == "VTIMEZONE" then parts[#parts + 1] = one.text
		elseif not is_there then
			is_there = true
			parts[#parts + 1] = table.concat(own)
		end
	end
	if not is_there then parts[#parts + 1] = table.concat(own) end
	local is_calendar = kind == "calendar"
	return (is_calendar and whole.head == "" and HEAD or whole.head) .. table.concat(parts) .. (is_calendar and "END:VCALENDAR\r\n" or "")
end
--: is_function(with, { Whole, String, Optional(String), Kind }, { String })

-- list and find_one of what is in the text that read tells.
local function reading(read, kind, make)
	--: is(read, Function({ results.Told(String) }, { Running })); is(kind, Kind); is(make, Function({ String, String }, { Card }))
	local function look(told, next_)
		--: is(told, Function({ results.Trouble }, {})); is(next_, Function({ Map(String, String), List(String) }, {}))
		return read(function(result)
			if result.is ~= "done" then return told(result) end
			local whole = split(result.value, kind)
			if not whole then return told(results.failed(not_whole(kind))) end
			next_(cards_in(whole, kind))
		end)
	end
	--: is_function(look, { Function({ results.Trouble }, {}), Function({ Map(String, String), List(String) }, {}) }, { Running })
	return { list = function(_, told)
		return look(told, function(texts, order)
			local all = {}
			--: is(all, List(Card))
			for i, uid in ipairs(order) do all[i] = make(uid, texts[uid] or "") end
			told(results.done(all))
		end)
	end, list_changes = function(known, told)
		local steps = results.steps()
		steps.now(look(told, function(texts, order)
			local all = {}
			--: is(all, List(changes.Changed(Card)))
			for i, uid in ipairs(order) do
				local text = texts[uid] or ""
				all[i] = { key = uid, stamp = keys.of_content({ text }), thing = make(uid, text) }
			end
			steps.now(changes.of_all(all, known, told))
		end))
		return steps.running
	end, find_one = function(key, told)
		return look(told, function(texts)
			local text = texts[key]
			told(results.done(text and make(key, text)))
		end)
	end }
end
--: is_function(reading, { Function({ results.Told(String) }, { Running }), Kind, Function({ String, String }, { Card }) }, { card.Cards })

function M.only_read(read, kind)
	--: is(read, Function({ results.Told(String) }, { Running }))
	--: is(kind, Kind)
	return reading(read, kind, function(uid, text) return { key = uid, text = text } end)
end
--: is_function(M.only_read, { Function({ results.Told(String) }, { Running }), Kind }, { card.Cards })

function M.of(options)
	--: is(options, Options)
	local file, kind = text_file.open(options.folder, options.name), options.kind
	local make
	-- before: the text that is to be replaced, or nil if there has to be none. new: nil: none is left
	local function change(uid, before, new, told)
		--: is(uid, String)
		--: is(before, Optional(String))
		--: is(new, Optional(String))
		--: is(told, results.Told(String))
		return file.change(function(text)
			local whole = split(text, kind)
			if not whole then return nil, not_whole(kind) end
			if cards_in(whole, kind)[uid] ~= before then return nil, before and "it has changed since it was loaded" or "it already exists" end
			return with(whole, uid, new, kind), nil
		end, told)
	end
	--: is_function(change, { String, Optional(String), Optional(String), results.Told(String) }, { Running })
	-- Its zones and its head are those of the whole file, so what it is then is read from that.
	local function tell(uid, told)
		--: is(uid, String)
		--: is(told, results.Told(Card))
		return function(result)
			--: is(result, results.Result(String))
			if result.is ~= "done" then return told(result) end
			local whole = split(result.value, kind)
			told(results.done(make(uid, whole and cards_in(whole, kind)[uid] or "")))
		end
	end
	--: is_function(tell, { String, results.Told(Card) }, { results.Told(String) })
	make = function(uid, text)
		--: is(uid, String)
		--: is(text, String)
		return { key = uid, text = text, replace = function(new, told) return change(uid, text, new, tell(uid, told)) end,
			remove = function(told) return change(uid, text, nil, function(result) if result.is == "done" then told(results.nothing) else told(result) end end) end }
	end
	--: is_function(make, { String, String }, { Card })

	local own = reading(file.read, kind, make)
	local compare = own.list_changes
	own.list_changes = function(known, told)
		local steps = results.steps()
		steps.now(options.folder.find_one(options.name, function(found)
			if found.is ~= "done" then return told(found) end
			local placed = found.value
			local token = placed and placed.is == "file" and changes.stamp(placed.file, options.unix_time()) or ""
			if token ~= "" and token == known.token then
				local none = changes.none(false) --: is(none, changes.Changes(Card))
				none.token = token
				return told(results.done(none))
			end
			steps.now(compare(known, function(new)
				-- What was written in between comes the next time.
				if new.is ~= "done" then return told(new) end
				new.value.token = token
				told(new)
			end))
		end))
		return steps.running
	end
	own.add, own.remove_all = function(new, told) return change(new.uid, nil, new.text, tell(new.uid, told)) end, file.remove
	return own
end
--: is_function(M.of, { Options }, { card.Cards })

return M

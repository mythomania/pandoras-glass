-- Cards in one file, all together, as programs export them and as calendars are published on the web.
--
--   in_file.of({ tools, folder, name, kind }) -> card.Cards. The file is made when the first card is added. kind: "calendar" or "contacts"
--   in_file.only_read(read, kind) -> card.Cards that can't be changed. read(told): the text of all
--
-- What is changed is the lines of that card alone: all others stay byte for byte.
local card = require("cards.card")
local folders = require("folders.folder")
local results = require("results")

local M = {}

--: local Card = card.Card
--: local Running = results.Running
--: Kind = OneOf("calendar", "contacts")
--: Options = { tools = results.Tools, folder = folders.Folder, name = String, kind = Kind }
-- before: the lines that are in no block, such as "VERSION:2.0" of a calendar, with what begins and ends it.
--: Block = { name = String, uid = String, text = String }
--: Whole = { head = String, blocks = List(Block), foot = String }

local HEAD = "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//everything//calendars//EN\r\n"

local function split(text, kind)
	--: is(text, String)
	--: is(kind, Kind)
	local deepest = kind == "calendar" and 1 or 0
	local head, foot, blocks, depth, current, name, uid, count = {}, {}, {}, 0, {}, "", nil, 0
	--: is(head, List(String)); is(foot, List(String)); is(blocks, List(Block)); is(current, List(String)); is(uid, Optional(String))
	for line, stop in (text .. ((text == "" or text:find("\n$")) and "" or "\r\n")):gmatch("([^\r\n]*)(\r?\n)") do
		--: is(line, String)
		local begins, ends = line:match("^[Bb][Ee][Gg][Ii][Nn]:%s*([%w-]+)"), line:match("^[Ee][Nn][Dd]:%s*([%w-]+)")
		if begins then
			if depth == deepest then current, name, uid = {}, begins:upper(), nil end
			depth = depth + 1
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
	return { head = table.concat(head), blocks = blocks, foot = table.concat(foot) }
end
--: is_function(split, { String, Kind }, { Whole })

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
	for _, one in ipairs(new and split(new, kind).blocks or {}) do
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

function M.only_read(read, kind)
	--: is(read, Function({ results.Told(String) }, { Running }))
	--: is(kind, Kind)
	return { list = function(_, told)
		return read(function(result)
			if result.is ~= "done" then return told(result) end
			local texts, order = cards_in(split(result.value, kind), kind)
			local all = {}
			--: is(all, List(Card))
			for i, uid in ipairs(order) do all[i] = { key = uid, text = texts[uid] or "" } end
			told(results.done(all))
		end)
	end }
end
--: is_function(M.only_read, { Function({ results.Told(String) }, { Running }), Kind }, { card.Cards })

function M.of(options)
	--: is(options, Options)
	local folder, name, kind = options.folder, options.name, options.kind
	-- The file and what is in it; nil, "": there is none yet.
	local function look(steps, fail, next_)
		--: is(steps, results.Steps)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Optional(folders.File), String }, {}))
		steps.now(results.list_all(folder.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.is ~= "done" then return fail(listed) end
			for _, one in ipairs(listed.value) do
				if one.name == name then
					if one.is ~= "file" then return fail(results.failed(name .. " isn't a file")) end
					local file = one
					return steps.now(file.read(function(read) if read.is == "done" then next_(file, read.value) else fail(read) end end))
				end
			end
			next_(nil, "")
		end))
	end
	--: is_function(look, { results.Steps, Function({ results.Trouble }, {}), Function({ Optional(folders.File), String }, {}) }, {})

	local make
	-- before: the text that is to be replaced, or nil if there has to be none. new: nil: none is left
	local function change(uid, before, new, fail, next_)
		--: is(uid, String)
		--: is(before, Optional(String))
		--: is(new, Optional(String))
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		local steps = results.steps()
		look(steps, fail, function(file, text)
			local whole = split(text, kind)
			local now = cards_in(whole, kind)[uid]
			if now ~= before then return fail(results.failed(before and "it was changed since" or "there is one already")) end
			local content = with(whole, uid, new, kind)
			local function written(result)
				--: is(result, results.Result(folders.File))
				if result.is == "done" then next_() else fail(result) end
			end
			steps.now(file and file.replace(content, written) or folder.add_file({ name = name, content = content }, written))
		end)
		return steps.running
	end
	--: is_function(change, { String, Optional(String), Optional(String), Function({ results.Trouble }, {}), Function({}, {}) }, { Running })
	-- As list would tell it.
	local function told_text(uid, new)
		--: is(uid, String)
		--: is(new, String)
		return cards_in(split(new, kind), kind)[uid] or new
	end
	make = function(uid, text)
		--: is(uid, String)
		--: is(text, String)
		return { key = uid, text = text, replace = function(new, told)
			-- Its zones and its head are those of the whole file, so what it is then has to be read.
			local steps = results.steps()
			steps.now(change(uid, text, new, told, function()
				look(steps, function(trouble) told({ is = "unclear", why = results.why(trouble) }) end, function(_, all) told(results.done(make(uid, cards_in(split(all, kind), kind)[uid] or told_text(uid, new)))) end)
			end))
			return steps.running
		end, remove = function(told) return change(uid, text, nil, told, function() told(results.nothing) end) end }
	end
	--: is_function(make, { String, String }, { Card })

	return { list = function(_, told)
		local steps = results.steps()
		look(steps, told, function(_, text)
			local texts, order = cards_in(split(text, kind), kind)
			local all = {}
			--: is(all, List(Card))
			for i, uid in ipairs(order) do all[i] = make(uid, texts[uid] or "") end
			told(results.done(all))
		end)
		return steps.running
	end, add = function(new, told)
		local steps = results.steps()
		steps.now(change(new.uid, nil, new.text, told, function()
			look(steps, function(trouble) told({ is = "unclear", why = results.why(trouble) }) end, function(_, all) told(results.done(make(new.uid, cards_in(split(all, kind), kind)[new.uid] or new.text))) end)
		end))
		return steps.running
	end, remove_all = function(told)
		local steps = results.steps()
		look(steps, told, function(file) if file then steps.now(file.remove(told)) else told(results.nothing) end end)
		return steps.running
	end }
end
--: is_function(M.of, { Options }, { card.Cards })

return M

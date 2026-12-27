-- Shows one row of a list that isn't a folder (finding.listing) as its properties, label and value. They are converted to JSON, which the Way for data files displays, as
-- everything.ways.metadata does for images. Any kind of list is shown by this; what differs between kinds is in `of`.
--
--   row(of) -> a Way. of: id: of the Way. shows: the type of the rows. kind: the list's (everything.arranging): a property that is a part of it has the part's label and is
--     written as in the part's column; the others come after those, under their own names. gone: what is said of a row that is no longer in the list, as the reason of an
--     error ("no longer running"). data: everything.ways.data's Way
--
-- The row's address is the list's with its key (everything.ways.list), without a hash, so it is the row as it is now. The window follows the list for as long as it's open:
-- a listing may measure only while it's followed, and the changes carry the whole row, so nothing is asked again. A row that is gone shows nothing and says so.
local arranging = require("everything.arranging")
local json = require("web.json")
local results = require("results")
local thing = require("everything.thing")
local values = require("web.values")
local way = require("everything.way")
local words = require("everything.words")

--: local Json = json.Json
--: Of = {
--:   id = String,
--:   shows = String,
--:   kind = arranging.Kind,
--:   gone = String,
--:   data = way.Way,
--: }

local EMPTY = "{}\n"
local TIME = "_unix_seconds"

-- The row's properties as the text of a JSON object, label to written value; nil: it isn't a row.
local function write(kind, written, row)
	--: is(kind, arranging.Kind); is(written, Optional(arranging.Written)); is(row, Json)
	if type(row) ~= "table" or row.is ~= "object" then return nil end
	local named, names, is_time = {}, {}, {} --: is(named, Map(String, OneOf(String, Number))); is(names, List(String)); is(is_time, Set(String))
	for _, one in ipairs(values.is_list(row.fields.properties) and values.items(row.fields.properties) or {}) do
		local own = type(one) == "table" and one.is == "object" and one.fields or nil
		local called = own and own.name
		if not own or type(called) ~= "string" then continue end
		local text, number, time, is_so = own.text, own.number, own.unix_seconds, own.is_so
		if own.is == "text" and type(text) == "string" then named[called] = text
		elseif own.is == "number" and type(number) == "number" then named[called] = number
		elseif own.is == "time" and type(time) == "number" then named[called], is_time[called] = time, true
		elseif own.is == "yes or no" and type(is_so) == "boolean" then named[called] = is_so and "Yes" or "No"
		else continue end
		names[#names + 1] = called
	end
	local lines, has = {}, {} --: is(lines, List(String)); is(has, Set(String))
	-- name: as everything.words reads it, with the unit at its end.
	local function add(label, name, value)
		--: is(label, String); is(name, String); is(value, OneOf(String, Number))
		if has[label] then label = name end
		has[label] = true
		lines[#lines + 1] = "\t" .. json.text(label) .. ": " .. json.text(written and written(name, value) or tostring(value))
	end
	--: is_function(add, { String, String, OneOf(String, Number) }, {})
	for _, part in ipairs(kind.parts) do
		local value = named[part.id]
		if value == nil then continue end
		add(part.label, part.name, value)
		named[part.id] = nil
	end
	for _, name in ipairs(names) do
		local value = named[name]
		if value ~= nil then add(words.label(name), is_time[name] and name:sub(-#TIME) ~= TIME and name .. TIME or name, value) end
	end
	if #lines == 0 then return EMPTY end
	return "{\n" .. table.concat(lines, ",\n") .. "\n}\n"
end
--: is_function(write, { arranging.Kind, Optional(arranging.Written), Json }, { Optional(String) })

return function(of)
	--: is(of, Of)
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		local reach, at = around.reach, around.at()
		local list_at, key = thing.place_of(at)
		if not list_at or not key then return told(nil) end
		-- text: what the window shows, or is to show next. read: what it was last given.
		local text, read, is_gone, is_closed = EMPTY, EMPTY, false, false --: is(text, String); is(read, String)
		local shown = nil --: is(shown, Optional(way.View))
		local function show()
			local view = shown
			if view and text ~= read then view.looked() end
		end
		--: is_function(show, {}, {})
		-- Whether it's a row. What can be done with it is another thing from time to time (a paused program can't be paused), so the window's thing gets the row's functions.
		local function take(row)
			--: is(row, Json)
			local new = write(of.kind, around.written, row)
			if not new or type(row) ~= "table" or row.is ~= "object" then return false end
			local can = {} --: is(can, Set(String))
			for _, one in ipairs(values.is_list(row.fields.can) and values.items(row.fields.can) or {}) do if type(one) == "string" then can[one] = true end end
			text, is_gone, around.thing.can = new, false, can
			return true
		end
		--: is_function(take, { Json }, { Boolean })
		local function miss()
			local none = {} --: is(none, Set(String))
			text, is_gone, around.thing.can = EMPTY, true, none
		end
		--: is_function(miss, {}, {})
		-- The row as the list has it now.
		local function look(done)
			--: is(done, Function({}, {}))
			reach.find(at, function(found)
				if is_closed then return end
				local row = found.is == "done" and found.value.value or nil
				if row == nil or not take(row) then miss() end
				done()
			end)
		end
		--: is_function(look, { Function({}, {}) }, {})
		local following = reach.follow(list_at, "follow_changes", function(event)
			if is_closed then return end
			if event.is == "started" then
				if event.can_have_missed_some and shown then look(show) end
				return
			end
			if event.is ~= "heard" then return end
			local changes = json.read_any(event.value)
			if type(changes) ~= "table" or changes.is ~= "object" then return end
			for _, row in ipairs(values.is_list(changes.fields.rows) and values.items(changes.fields.rows) or {}) do
				local fields = type(row) == "table" and row.is == "object" and row.fields or nil
				if fields and fields.key == key then take(row) end
			end
			for _, one in ipairs(values.is_list(changes.fields.gone) and values.items(changes.fields.gone) or {}) do
				if one == key then miss() end
			end
			show()
		end)
		look(function()
			if is_gone then
				following.stop()
				around.refuse("Can't open “" .. around.thing.name .. "”: " .. of.gone .. ".")
				return told(nil)
			end
			local function hear_text(hear)
				--: is(hear, results.Told(String))
				read = text
				hear(results.done(text))
			end
			--: is_function(hear_text, { results.Told(String) }, {})
			local saved = around.saved --: is(saved, Optional(json.Json))
			if saved == nil then saved = { is = "object", fields = { as = "tree" } } end
			local function part_of(one)
				--: is(one, thing.Thing)
				return { at = one.at, seen = one.seen, type = one.type, name = one.name .. ".json", value = {}, can = {} }
			end
			--: is_function(part_of, { thing.Thing }, { thing.Thing })
			local derived = { is_draft = false, is_derived = true, timers = around.timers, tried_background = around.tried_background, click = around.click, drag_of = around.drag_of, refuse = around.refuse, clock = around.clock, opens = around.opens, link_to = around.link_to, frame = around.frame, applied = nil, thing = part_of(around.thing), part = part_of(around.part), saved = saved, reach = around.reach, types = around.types, person = around.person, kept = around.kept, now_ms = around.now_ms,
				log = around.log, say = around.say, begins = function(hear) hear(results.done(text:sub(1, way.BEGINS))) end, read = hear_text, read_again = hear_text,
				replace = function(_, hear) hear(results.failed("Properties can't be edited.")) end, note = around.note, label = around.label, key = around.key, at = around.at, follow = around.follow, add = around.add, put_in_trash = around.put_in_trash, seen = around.seen, small = around.small, small_again = around.small_again,
				did = around.did, keep = around.keep, copy = around.copy, copied = around.copied, edited = around.edited, run = around.run } --: is(derived, way.Around)
			of.data.open(derived, function(view)
				if not view then
					following.stop()
					return told(nil)
				end
				local close, reload = view.close, view.reload
				local said = of.gone:sub(1, 1):upper() .. of.gone:sub(2)
				view.says = function() return is_gone and said or nil end
				view.reload = function(done)
					look(function()
						if reload then reload(done) else done(nil) end
					end)
				end
				view.close = function(done)
					is_closed = true
					following.stop()
					close(done)
				end
				shown = view
				told(view)
				show()
			end)
		end)
	end
	--: is_function(open, { way.Around, Function({ Optional(way.View) }, {}) }, {})
	local own = { id = of.id, shows = of.shows, open = open } --: is(own, way.Way)
	return own
end

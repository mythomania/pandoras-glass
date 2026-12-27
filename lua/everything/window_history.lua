-- What a window tells the record of everything.history about its steps: its own changes (way.Change) and the steps of what it shows (way.History), in the one
-- order in which Undo and Redo take them, each with when it was done.
--
--   window_history.new(o) -> Past
--     record: everything.history's, or nil where there is none: then nothing is kept and nothing is told
--     name(), at(): the thing that the window shows
--     lists() -> done, undone: the window's own changes, as it keeps them: the one that Undo or Redo takes next is the last
--     history(): the view's own, or nil. failed(): the change that couldn't be taken back or done again, or nil
--     saved() -> done, undone: what `kept` gave for those lists before the program started, each a list in the order of its changes, to take the times from; nil until
--       the lists are restored
--     step(is_forth): as Undo (false) or Redo does
--   Past:
--     did(change): it was made just now. troubled(change, why): it couldn't be undone or redone. changed(): the lists are others. close()
--     kept(change, told) -> told with the time of the change in it, for after a restart
--
-- The order of a window's steps is that of Undo: a view's own steps come before the window's, whenever each was made.
local histories = require("everything.history")
local json = require("web.json")
local values = require("web.values")
local way = require("everything.way")
local weak = require("web.weak")

local M = {}

--: local Json = json.Json
--: local Change = way.Change
--: Options = {
--:   record = Optional(histories.Record),
--:   name = Function({}, { String }),
--:   at = Function({}, { String }),
--:   lists = Function({}, { List(Change), List(Change) }),
--:   history = Function({}, { Optional(way.History) }),
--:   failed = Function({}, { Optional(Change) }),
--:   saved = Function({}, { Optional(Json), Optional(Json) }),
--:   step = Function({ Boolean }, {}),
--: }
--: Past = {
--:   did = Function({ Change }, {}),
--:   troubled = Function({ Change, String }, {}),
--:   changed = Function({}, {}),
--:   close = Function({}, {}),
--:   kept = Function({ Change, Json }, { Json }),
--: }
--: Stamp = {
--:   id = Number,
--:   time = Optional(Number),
--:   order = Number,
--:   trouble = Optional(String),
--: }

-- The field of a kept change that has its time, in seconds since 1970.
local TIME = "done_at_unix_seconds"
-- A step whose time nobody knows was made before the window opened: so many seconds before, and then by its number, so many seconds apart.
local BEFORE, APART = 1000000, 0.001

function M.new(o)
	--: is(o, Options)
	local record = o.record
	local stamps = weak.create() --: is(stamps, weak.Weak(Change, Stamp))
	local count, last_order, is_restored = 0, 0, false
	local opened_at = record and record.unix_time() or 0
	-- The id of the step that was the last one done before the last jump.
	local left = nil --: is(left, Optional(String))

	local function stamp(change, time)
		--: is(change, Change); is(time, Optional(Number))
		local own = stamps.get(change)
		if own then return own end
		count = count + 1
		local order = time or opened_at - BEFORE + count * APART
		-- Two changes of one moment stay in the order in which they were made.
		if order <= last_order then order = last_order + APART end
		last_order = order
		local new = { id = count, time = time, order = order, trouble = nil } --: is(new, Stamp)
		stamps.set(change, new)
		return new
	end
	--: is_function(stamp, { Change, Optional(Number) }, { Stamp })

	-- The restored changes are the first of each list, in the order in which they were kept.
	local function restore()
		if is_restored then return end
		local saved_done, saved_undone = o.saved()
		if saved_done == nil and saved_undone == nil then return end
		is_restored = true
		local done, undone = o.lists()
		local function take(change, saved, i)
			--: is(change, Optional(Change)); is(saved, Optional(Json)); is(i, Number)
			local item = values.is_list(saved) and values.items(saved)[i] or nil
			local time = item ~= nil and values.fields(item)[TIME] or nil
			if change then stamp(change, type(time) == "number" and time or nil) end
		end
		--: is_function(take, { Optional(Change), Optional(Json), Number }, {})
		for i = 1, #done do take(done[i], saved_done, i) end
		-- The one that was undone last was done first.
		for i = #undone, 1, -1 do take(undone[i], saved_undone, i) end
	end

	local function steps()
		restore()
		local out = {} --: is(out, List(histories.Step))
		if not record then return out end
		local done, undone = o.lists()
		local history, failed = o.history(), o.failed()
		local list = history and history.steps
		local own_done, own_undone = {}, {} --: is(own_done, List(way.OwnStep)); is(own_undone, List(way.OwnStep))
		if list then own_done, own_undone = list() end
		local function add_change(change, is_undone)
			--: is(change, Change); is(is_undone, Boolean)
			local own = stamp(change, nil)
			local id = "c" .. own.id
			out[#out + 1] = { id = id, text = change.text, order = own.order, time = own.time, is_undone = is_undone, trouble = failed == change and own.trouble or nil, is_left = id == left }
		end
		--: is_function(add_change, { Change, Boolean }, {})
		local function add_own(one, is_undone)
			--: is(one, way.OwnStep); is(is_undone, Boolean)
			local number, time = record.known(one.of)
			local id = "e" .. number
			out[#out + 1] = { id = id, text = one.text, order = time or opened_at - BEFORE + number * APART, time = time, is_undone = is_undone, trouble = nil, is_left = id == left }
		end
		--: is_function(add_own, { way.OwnStep, Boolean }, {})
		for _, change in ipairs(done) do add_change(change, false) end
		for _, one in ipairs(own_done) do add_own(one, false) end
		for i = #own_undone, 1, -1 do
			local one = own_undone[i]
			if one then add_own(one, true) end
		end
		for i = #undone, 1, -1 do
			local change = undone[i]
			if change then add_change(change, true) end
		end
		return out
	end
	--: is_function(steps, {}, { List(histories.Step) })

	local handle = record and record.add({ name = o.name, at = o.at, steps = steps, go = function(id, is_after, told)
		--: is(id, String); is(is_after, Boolean); is(told, Function({ Optional(String) }, {}))
		local all, at, done_count = steps(), nil, 0 --: is(at, Optional(Number))
		for i, step in ipairs(all) do
			if step.id == id then at = i end
			if not step.is_undone then done_count = i end
		end
		if not at then return told("the step is no longer in the history") end
		local by = (is_after and at or at - 1) - done_count
		local current = all[done_count]
		if by ~= 0 then left = current and current.id or nil end
		-- Each step waits for the one before it, and one that fails ends the rest: the window says so, and the step's row does.
		for _ = 1, math.abs(by) do o.step(by > 0) end
		told(nil)
	end }) or nil

	local function changed()
		if handle then handle.changed() end
	end

	local own = { did = function(change)
		--: is(change, Change)
		-- Before the restored ones are looked for: the window has it in its list already.
		stamp(change, record and record.unix_time() or nil)
		restore()
		left = nil
		changed()
	end, troubled = function(change, why)
		--: is(change, Change); is(why, String)
		stamp(change, nil).trouble = why
	end, changed = changed, close = function()
		if handle then handle.close() end
		handle = nil
	end, kept = function(change, told)
		--: is(change, Change); is(told, Json)
		local own_stamp = stamps.get(change)
		local time = own_stamp and own_stamp.time
		if not time or type(told) ~= "table" or told.is ~= "object" then return told end
		local fields = {} --: is(fields, Map(String, Json))
		for name, one in pairs(told.fields) do fields[name] = one end
		fields[TIME] = time
		return { is = "object", fields = fields }
	end } --: is(own, Past)
	return own
end
--: is_function(M.new, { Options }, { Past })

return M

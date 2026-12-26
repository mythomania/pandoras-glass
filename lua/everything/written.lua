-- Keeps the edited texts of each thing, including unsaved changes and undo steps, so that they're restored when the thing is opened again, even after its window was closed. The things' own files are only changed by "Save".
--
--   written.new({ journal, saved, unix_time, now_ms, wake, changed, trouble }) -> Written_
--     saved: an earlier out(), or nil. changed(): out() has changed. trouble(why): writing failed
--     In all functions, key is the location of the thing. Things that weren't opened for DAYS are forgotten, unless they have unsaved changes
--     texts(key) -> its texts, by field, with their undo steps
--     heard(key, name, how, edit, field): an edit, as reported by ui.kept. It's written when the next step begins, or after LATEST_MS
--     adopt(key, name, saved): adds a text from elsewhere
--     unsaved() -> the keys of the things whose texts aren't saved, as far as is known here: one in a window can have been saved since. is_unsaved(key): whether it's one of them
--     before(key) -> the view's state from when the window was closed, as JSON, or nil
--     closed(key, how, is_unsaved, is_wanted): the window was closed. how: the view's state. is_wanted: keep that state even if there are no texts
--     settle(): writes pending edits
--     moved(after): after(key) -> the thing's new location, or nil if it hasn't moved
--     out() -> JSON
local edits = require("text.edit")
local fields = require("ui.field")
local journals = require("everything.journal")
local json = require("web.json")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: extends(edits.Saved, fields.Saved)
--: Entry = { texts = Map(String, Number), how = Optional(Json), is_unsaved = Boolean, seen = Number }
-- A long text that is still being written. steps: the edits since. before: the number of the file that it replaces. failed(): called if writing fails, so that the next edit starts again.
--: Begun = { number = Number, go_on = journals.GoOn, before = Optional(Number), steps = List(journals.Step), failed = Function({}, {}) }
-- A text that was edited since the program started. waiting: the part of its last step that isn't written yet. since: when that began.
--: Live = { key = String, name = String, number = Optional(Number), waiting = Optional(OneOf(journals.New, journals.More)), since = Number }
--: Options = { journal = journals.Journal, saved = Optional(Json), unix_time = Function({}, { Number }), now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), changed = Function({}, {}), trouble = Function({ String }, {}) }
--: Written_ = { unsaved = Function({}, { List(String) }), is_unsaved = Function({ String }, { Boolean }), texts = Function({ String }, { Map(String, fields.Saved) }), heard = Function({ String, String, String, edits.Edit, fields.Field }, {}), adopt = Function({ String, String, fields.Saved }, {}), before = Function({ String }, { Optional(Json) }), closed = Function({ String, Json, Boolean, Boolean }, {}), settle = Function({}, {}), moved = Function({ Function({ String }, { Optional(String) }) }, {}), out = Function({}, { Json }) }

local DAYS = 60
-- The most that can be lost if the program or computer crashes (ms).
local LATEST_MS = 1000
-- For how long a long text is written without a pause.
local AT_ONCE_MS = 8

local function object(fields_)
	--: is(fields_, Map(String, Json))
	return { is = "object", fields = fields_ }
end
--: is_function(object, { Map(String, Json) }, { Json })

function M.new(o)
	--: is(o, Options)
	local journal, all, live, begun, is_failing = o.journal, {}, {}, {}, false
	--: is(all, Map(String, Entry)); is(live, Map(String, Live)); is(begun, List(Begun)); is(is_failing, Boolean)
	local function entry_of(key)
		--: is(key, String)
		local one = all[key] or { texts = {}, how = nil, is_unsaved = false, seen = o.unix_time() }
		--: is(one, Entry)
		all[key] = one
		return one
	end
	--: is_function(entry_of, { String }, { Entry })

	attempt(function()
		for key, one in pairs(values.fields(o.saved)) do
			attempt(function()
				local f, texts = values.fields(one), {} --: is(texts, Map(String, Number))
				for name, number in pairs(values.fields(f.texts)) do texts[name] = values.number(number) end
				all[key] = { texts = texts, how = f.how, is_unsaved = values.boolean(f.is_unsaved), seen = values.number(f.seen) }
				return true
			end)
		end
		return true
	end)
	local known = {} --: is(known, Set(Number))
	for _, one in pairs(all) do for _, number in pairs(one.texts) do known[number] = true end end
	for _, one in ipairs(journal:others(known)) do
		local entry = entry_of(one.of)
		local before = entry.texts[one.name]
		-- The later one started with everything from the earlier one.
		if before and before > one.number then journal:forget(one.number)
		else
			if before then journal:forget(before) end
			entry.texts[one.name], entry.is_unsaved = one.number, true
		end
	end
	for key, one in pairs(all) do
		if not one.is_unsaved and one.seen < o.unix_time() - DAYS * 86400 then
			for _, number in pairs(one.texts) do journal:forget(number) end
			all[key] = nil
		end
	end

	local function check(ok, why)
		--: is(ok, Boolean); is(why, Optional(String))
		if not ok and not is_failing then o.trouble(why or "") end
		is_failing = not ok
	end
	local function begun_as(number)
		--: is(number, Optional(Number))
		for i, one in ipairs(begun) do if one.number == number then return one, i end end
		return nil, 0
	end
	--: is_function(begun_as, { Optional(Number) }, { Optional(Begun), Number })
	-- The next part of a long one.
	local function go_on(now)
		--: is(now, Begun)
		local ok, why, is_all = now.go_on()
		check(ok, why)
		if ok and not is_all then return end
		local _, i = begun_as(now.number)
		table.remove(begun, i)
		if not ok then return now.failed() end
		for _, step in ipairs(now.steps) do check(journal:add(now.number, step)) end
		local before = now.before
		if before then journal:forget(before) end
		o.changed()
	end
	--: is_function(go_on, { Begun }, {})
	local function finish(number)
		--: is(number, Optional(Number))
		local now = begun_as(number)
		while now do
			go_on(now)
			now = begun_as(number)
		end
	end
	--: is_function(finish, { Optional(Number) }, {})
	local function begin_more()
		local now = begun[1]
		if not now then return end
		local until_ms = o.now_ms() + AT_ONCE_MS
		repeat go_on(now) until begun[1] ~= now or o.now_ms() >= until_ms
		if #begun > 0 then o.wake(begin_more, o.now_ms() + 1) end
	end
	local function begin(one, saved)
		--: is(one, Live); is(saved, edits.Saved)
		local entry = entry_of(one.key)
		finish(entry.texts[one.name])
		local number, why, rest = journal:begin(one.key, one.name, saved)
		check(number ~= nil, why)
		if not number then return end
		local before = entry.texts[one.name]
		one.number, entry.texts[one.name], entry.is_unsaved = number, number, true
		if rest then
			begun[#begun + 1] = { number = number, go_on = rest, before = before, steps = {}, failed = function()
				journal:forget(number)
				entry.texts[one.name] = before
				if one.number == number then one.number = nil end
			end }
			if #begun == 1 then o.wake(begin_more, o.now_ms() + 1) end
			return
		end
		if before then journal:forget(before) end
		o.changed()
	end
	--: is_function(begin, { Live, edits.Saved }, {})
	local function write(one, step)
		--: is(one, Live); is(step, journals.Step)
		local number = one.number
		local now = begun_as(number)
		if now then
			now.steps[#now.steps + 1] = step
		elseif number then check(journal:add(number, step)) end
	end
	--: is_function(write, { Live, journals.Step }, {})
	local function settle_one(one)
		--: is(one, Live)
		local waiting = one.waiting
		one.waiting = nil
		if waiting then write(one, waiting) end
	end
	--: is_function(settle_one, { Live }, {})
	local function wait(one, step)
		--: is(one, Live); is(step, OneOf(journals.New, journals.More))
		one.since, one.waiting = o.now_ms(), step
	end
	--: is_function(wait, { Live, OneOf(journals.New, journals.More) }, {})
	local is_waiting = false
	local function look()
		is_waiting = false
		local least = nil --: is(least, Optional(Number))
		for _, one in pairs(live) do
			if one.waiting then
				if o.now_ms() >= one.since + LATEST_MS then settle_one(one) else least = math.min(least or math.huge, one.since + LATEST_MS) end
			end
		end
		if least then
			is_waiting = true
			o.wake(look, least)
		end
	end
	--: is_function(look, {}, {})

	local out = {
		texts = function(key)
			local found, entry = {}, all[key] --: is(found, Map(String, fields.Saved))
			if entry then
				entry.seen = o.unix_time()
				for name, number in pairs(entry.texts) do
					finish(number)
					local one = journal:text(number)
					if one then found[name] = one.saved end
				end
			end
			return found
		end,
		adopt = function(key, name, saved)
			local one = { key = key, name = name, number = nil, waiting = nil, since = 0 } --: is(one, Live)
			live[key .. "\n" .. name] = one
			begin(one, { text = saved.text, anchor = saved.anchor, caret = saved.caret, affinity = saved.affinity, done = saved.done, undone = saved.undone })
		end,
		heard = function(key, name, how, edit, field)
			local one = live[key .. "\n" .. name]
			if not one then
				local new = { key = key, name = name, number = nil, waiting = nil, since = 0 } --: is(new, Live)
				live[key .. "\n" .. name], one = new, new
			end
			if how == "anew" then
				one.waiting = nil
				local saved = one.number and field.on:out()
				if saved then begin(one, saved) end
				return
			end
			if not one.number then
				local saved = field.on:out()
				if not saved then return end
				if how == "new" then
					-- Save the state from before this step.
					table.remove(saved.done)
					saved.text = edits.taken_back(saved.text, edit)
					local before = edit.before[#edit.before]
					if before then saved.anchor, saved.caret = before.anchor, before.caret end
					wait(one, { is = "new", edit = edit })
				end
				begin(one, saved)
			elseif how == "new" then
				settle_one(one)
				wait(one, { is = "new", edit = edit })
			elseif how == "more" then
				-- Both contain the complete step.
				local waiting = one.waiting
				if not waiting then wait(one, { is = "more", edit = edit })
				elseif waiting.is == "new" then one.waiting = { is = "new", edit = edit }
				else one.waiting = { is = "more", edit = edit } end
			else
				settle_one(one)
				if how == "undo" then write(one, { is = "undo" }) else write(one, { is = "redo" }) end
			end
			if one.waiting and not is_waiting then
				is_waiting = true
				o.wake(look, one.since + LATEST_MS)
			end
		end,
		before = function(key) return all[key] and all[key].how end,
		unsaved = function()
			local out = {} --: is(out, List(String))
			for key, one in pairs(all) do if one.is_unsaved then out[#out + 1] = key end end
			return out
		end,
		is_unsaved = function(key) return all[key] ~= nil and all[key].is_unsaved end,
		closed = function(key, how, is_unsaved, is_wanted)
			for name, one in pairs(live) do if one.key == key then
				settle_one(one)
				live[name] = nil
			end end
			if not is_wanted and not all[key] then return end
			local entry = entry_of(key)
			entry.how, entry.is_unsaved, entry.seen = how, is_unsaved, o.unix_time()
			o.changed()
		end,
		settle = function()
			for _, one in pairs(live) do settle_one(one) end
			while begun[1] do go_on(begun[1]) end
		end,
		moved = function(after)
			local new = {} --: is(new, Map(String, Entry))
			for key, one in pairs(all) do new[after(key) or key] = one end
			all = new
			local moved = {} --: is(moved, Map(String, Live))
			for _, one in pairs(live) do
				one.key = after(one.key) or one.key
				moved[one.key .. "\n" .. one.name] = one
			end
			live = moved
			o.changed()
		end,
		out = function()
			local by_key = {} --: is(by_key, Map(String, Json))
			for key, one in pairs(all) do
				local texts = {} --: is(texts, Map(String, Json))
				for name, number in pairs(one.texts) do
					-- Until all of it is there, the one before holds.
					local now = begun_as(number)
					if now then texts[name] = now.before else texts[name] = number end
				end
				by_key[key] = object({ texts = object(texts), how = one.how, is_unsaved = one.is_unsaved, seen = one.seen })
			end
			return object(by_key)
		end,
	} --: is(out, Written_)
	return out
end
--: is_function(M.new, { Options }, { Written_ })

return M

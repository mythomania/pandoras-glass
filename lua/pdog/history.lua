-- The record of what was done in the program's windows and can be undone: every window tells it where its steps are, and it gives them as one list
-- (pdog.history_rows). It keeps no steps itself: a window's own lists and a text's own edits stay the only place where a step is. docs/history.md
--
--   history.new({ tools, now_unix_seconds }) -> Record. now_unix_seconds(): seconds since 1970
--   Record:
--     add(source) -> Handle: a window with steps. changed(): its steps, or what it shows, may be others now. close(): the window is gone, and its rows with it
--     edited(edit, how, at): the text of the thing at this address was edited, as text.edit's `on_edit_history_changed` says it; the time of a new or extended edit is kept for as
--       long as the edit is
--     known(edit) -> id, time: what tells this edit from every other one, and when it was made; nil: before the program started
--     listing() -> the history_rows Listing. now_unix_seconds(): as it was given. at, title: the address of that list, and what its window is called
--   Source:
--     name(), at(): what its window shows, and that thing's address
--     steps(): all its steps, in the order in which Redo would do them again from the beginning: those that are done first, then those that are undone
--     go(id, is_after, told): makes the step with this id the last one that is done (is_after), or the first one that is undone. told(nil), or told(why)
--   Step: id: letters and digits, the same for the same step as long as its window is open. text: as way.Change's. order: as history_rows has it.
--     time: unix seconds, nil: unknown. trouble: why it couldn't be undone, or redone if it is undone. is_left: it was the last step done before the last `go`
--
-- Nothing is read while nobody lists or follows. While somebody follows, a change reads the steps of the windows that said `changed`, once for all that
-- happened in the same turn of the program, and tells the rows that are others than before.
local edits = require("text.edit")
local history_rows = require("pdog.history_rows")
local property = require("search.property")
local results = require("results")
local weak = require("web.weak_map")

local M = {}

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: local Row = history_rows.Row
--: local Changes = history_rows.Changes
--: local Listing = history_rows.Listing
--: Step = {
--:   id = String,
--:   text = String,
--:   order = Number,
--:   time = Optional(Number),
--:   is_undone = Boolean,
--:   trouble = Optional(String),
--:   is_left = Boolean,
--: }
local Source = {} --: is_interface(Source)
function Source.name()
	--: returns(String)
end
function Source.at()
	--: returns(String)
end
function Source.steps()
	--: returns(List(Step))
end
function Source.go(step_id, is_after_step, on_step_reached)
	--: is(step_id, String); is(is_after_step, Boolean); is(on_step_reached, Function({ Optional(String) }, {}))
	--: returns()
end
--: Handle = {
--:   changed = Function({}, {}),
--:   close = Function({}, {}),
--: }
--: Record = {
--:   add = Function({ Source }, { Handle }),
--:   edited = Function({ edits.Edit, String, String }, {}),
--:   known = Function({ edits.Edit }, { Number, Optional(Number) }),
--:   listing = Function({}, { Listing }),
--:   now_unix_seconds = Function({}, { Number }),
--:   at = String,
--:   title = String,
--: }
--: Options = {
--:   tools = results.EventLoop,
--:   now_unix_seconds = Function({}, { Number }),
--: }
--: is_data_type(Options)
--: KnownEdit = {
--:   id = Number,
--:   time = Optional(Number),
--: }
-- sign: another one when the row is another.
--: Told = {
--:   row = Row,
--:   sign = String,
--: }
--: Entry = {
--:   number = Number,
--:   source = Source,
--:   rows = Map(String, Told),
--: }

-- How many rows are told or listed at once, as each is written for who follows from afar.
local PART = 32
-- The address of the list, and what its window is called.
M.AT, M.TITLE = "history", "History"

local function text(name, value)
	--: is(name, String); is(value, String)
	--: returns(property.TextProperty)
	local own = { discriminator = "text", name = name, text = value } --: is(own, property.TextProperty)
	return own
end

function M.new(o)
	--: is(o, Options)
	--: returns(Record)
	local tools = o.tools
	local known_edits = weak.create() --: is(known_edits, weak.WeakTable(edits.Edit, KnownEdit))
	local edit_count, source_count = 0, 0
	local entries = {} --: is(entries, List(Entry))
	local followers = {} --: is(followers, List(results.EventListener(Changes)))
	-- The sources whose steps have to be read again; is_all_stale: every one.
	local stale, is_all_stale, is_waiting = {}, false, false --: is(stale, Set(Entry))

	local function know(edit)
		--: is(edit, edits.Edit)
		--: returns(KnownEdit)
		local own = known_edits.get(edit)
		if own then return own end
		edit_count = edit_count + 1
		local new = { id = edit_count, time = nil } --: is(new, KnownEdit)
		known_edits.set(edit, new)
		return new
	end

	local function going(source, id, is_after)
		--: is(source, Source); is(id, String); is(is_after, Boolean)
		--: returns(Function({ results.ResultCallback(Nothing) }, { Running }))
		return function(told)
			--: is(told, results.ResultCallback(Nothing))
			local is_over = false
			source.go(id, is_after, function(why)
				if is_over then return end
				is_over = true
				if why then told(results.failed(why)) else told(results.success_without_value) end
			end)
			return { cancel = function()
				if is_over then return end
				is_over = true
				told({ discriminator = "stopped" })
			end }
		end
	end

	local function rows_of(entry)
		--: is(entry, Entry)
		--: returns(List(Told))
		local source = entry.source
		local steps, thing_name, last_done = source.steps(), source.name(), 0
		for i, step in ipairs(steps) do if not step.is_undone then last_done = i end end
		local found = {} --: is(found, List(Told))
		for i, step in ipairs(steps) do
			local trouble = step.trouble
			local state = trouble and "failed" or step.is_undone and "undone" or "done"
			local note = trouble and (step.is_undone and "Can't redo: " or "Can't undo: ") .. trouble or i == last_done and "Current state" or step.is_left and "Current state before the last jump" or nil
			local title = (step.text:gsub("^%l", string.upper))
			local all = { property.create_title_property(title), text("thing", thing_name), text("state", state), { discriminator = "number", name = "order", number = step.order } } --: is(all, List(property.Property))
			local time = step.time
			if time then all[#all + 1] = { discriminator = "time", name = "done_at", unix_seconds = time } end
			if note then all[#all + 1] = property.create_note_property(note) end
			local can_go = i ~= last_done
			local row = { key = entry.number .. "." .. step.id, name = title, properties = all, go_to_step = can_go and going(source, step.id, true) or nil, undo_from_step = not step.is_undone and going(source, step.id, false) or nil } --: is(row, Row)
			found[#found + 1] = { row = row, sign = table.concat({ title, thing_name, state, tostring(step.order), tostring(time), note or "", can_go and "1" or "0" }, "\n") }
		end
		return found
	end

	local function tell(changes)
		--: is(changes, Changes)
		--: returns()
		if #changes.changed_rows == 0 and #changes.removed_keys == 0 then return end
		for from = 1, math.max(#changes.changed_rows, 1), PART do
			local part = { changed_rows = {}, removed_keys = from == 1 and changes.removed_keys or {} } --: is(part, Changes)
			for i = from, math.min(from + PART - 1, #changes.changed_rows) do part.changed_rows[#part.changed_rows + 1] = changes.changed_rows[i] end
			for _, follower in ipairs({ unpack(followers) }) do follower.on_event(part) end
		end
	end

	-- Reads the steps of this source again, and adds what is different to `changes`.
	local function read(entry, changes)
		--: is(entry, Entry); is(changes, Changes)
		--: returns()
		local new = {} --: is(new, Map(String, Told))
		for _, one in ipairs(rows_of(entry)) do
			local before = entry.rows[one.row.key]
			-- The row that was told stays the one that is found, so that its functions are the ones that were handed out.
			if before and before.sign == one.sign then one = before else changes.changed_rows[#changes.changed_rows + 1] = one.row end
			new[one.row.key] = one
		end
		for key in pairs(entry.rows) do if not new[key] then changes.removed_keys[#changes.removed_keys + 1] = key end end
		entry.rows = new
	end

	local function read_stale()
		local changes = { changed_rows = {}, removed_keys = {} } --: is(changes, Changes)
		for _, entry in ipairs(entries) do if is_all_stale or stale[entry] then read(entry, changes) end end
		stale, is_all_stale = {}, false
		tell(changes)
	end

	-- Nothing is read for a change while nobody follows: whoever lists reads everything.
	local function read_soon()
		if is_waiting or #followers == 0 then return end
		is_waiting = true
		tools.schedule(function()
			is_waiting = false
			if #followers > 0 then read_stale() end
		end, tools.now_ms())
	end

	local function entry_of(key)
		--: is(key, String)
		--: returns(Optional(Entry))
		local number = tonumber(key:match("^(%d+)%."))
		for _, entry in ipairs(entries) do if entry.number == number then return entry end end
		return nil
	end

	local listing = { list = function(told)
		--: is(told, results.ResultCallback(results.ListPage(Row)))
		is_all_stale = true
		read_stale()
		local found = {} --: is(found, List(Row))
		for _, entry in ipairs(entries) do for _, one in pairs(entry.rows) do found[#found + 1] = one.row end end
		local function part(from)
			--: is(from, Number)
			--: returns(results.Success(results.ListPage(Row)))
			local items = {} --: is(items, List(Row))
			for i = from, math.min(from + PART - 1, #found) do items[#items + 1] = found[i] end
			local more = nil --: is(more, Optional(Function({ results.ResultCallback(results.ListPage(Row)) }, { Running })))
			if from + PART <= #found then more = function(hear) return results.deliver_later(tools, hear, part(from + PART)) end end
			return results.success_with_list_page(items, more, {})
		end
		return results.deliver_later(tools, told, part(1))
	end, find_row_by_key = function(key, told)
		--: is(key, String)
		--: is(told, results.ResultCallback(Optional(Row)))
		local entry = entry_of(key)
		if entry then
			local changes = { changed_rows = {}, removed_keys = {} } --: is(changes, Changes)
			read(entry, changes)
			stale[entry] = nil
			tell(changes)
		end
		local one = entry and entry.rows[key]
		return results.deliver_later(tools, told, results.success(one and one.row or nil))
	end, subscribe_to_changes = function(follower)
		--: is(follower, results.EventListener(Changes))
		followers[#followers + 1] = follower
		follower.on_started({ can_have_missed_events = false })
		return { cancel = function()
			for i, one in ipairs(followers) do
				if one == follower then
					table.remove(followers, i)
					break
				end
			end
		end }
	end } --: is(listing, Listing)

	local own = { add = function(source)
		--: is(source, Source)
		source_count = source_count + 1
		local entry = { number = source_count, source = source, rows = {} } --: is(entry, Entry)
		entries[#entries + 1] = entry
		return { changed = function()
			stale[entry] = true
			read_soon()
		end, close = function()
			for i, one in ipairs(entries) do
				if one == entry then
					table.remove(entries, i)
					break
				end
			end
			stale[entry] = nil
			local changes = { changed_rows = {}, removed_keys = {} } --: is(changes, Changes)
			for key in pairs(entry.rows) do changes.removed_keys[#changes.removed_keys + 1] = key end
			entry.rows = {}
			if #followers > 0 then tell(changes) end
		end }
	end, edited = function(edit, how, at)
		--: is(edit, edits.Edit); is(how, String); is(at, String)
		if how == "new" or how == "more" then know(edit).time = o.now_unix_seconds() end
		if #followers == 0 then return end
		-- Every window of a text shows the same edits.
		for _, entry in ipairs(entries) do if entry.source.at() == at then stale[entry] = true end end
		read_soon()
	end, known = function(edit)
		--: is(edit, edits.Edit)
		local one = know(edit)
		return one.id, one.time
	end, listing = function() return listing end, now_unix_seconds = o.now_unix_seconds, at = M.AT, title = M.TITLE } --: is(own, Record)
	return own
end

return M

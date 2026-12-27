-- The person's settings: one file, settings.toml, which nothing else reads or writes. docs/settings.md says what is in it. It's read again whenever it changes. Changes made in the program apply immediately. They're written after a pause
-- (SAVE_MS), or when the window with the settings is saved or closed. Only the affected lines are edited.
--
--   settings.new({ description, now, others, read, write, problem, told, now_ms, wake }) -> Settings
--     description: what can be in it. now(where, name) -> what an old name in that table is called now, or nil, for messages. others: outermost names whose insides somebody else checks for unknown names
--     read() -> the file's bytes, or nil. write(bytes, done): done(ok, why); from then on, read() gives these bytes, unless it failed. Before: not
--     problem() -> why the file can't be written, or nil. told(why): the file can't be read, so the previous settings stay, or it contains invalid values, which are ignored
--   Settings:
--     add(f) -> stop: f(fields) takes what it needs of the settings, now and after any change. It gives back what it ignores, for the person. A name that isn't there isn't set
--     fields(): the same
--     change(before, after) -> why it isn't possible, or nil. Both are fields: what is different between them is changed in the file
--     set(names, value) -> the same. names: from the outside in. value nil: it isn't set any more
--     again(): the file may have changed
--     applied: for the window that shows the file (everything.way)
--     flush(): writes pending changes
--     out(), restore(kept), changed(f): keep pending changes in the program's state. f() is called when they change
--   settings.differences(before, after) -> what change does, as List(Change)
--   settings.text_of(fields) -> a file with them
local descriptions = require("data.description")
local json = require("web.json")
local languages = require("data.languages")
local parts = require("data.parts")
local selections = require("window.selections")
local setting = require("data.setting")
local types = require("net.types")
local data_value = require("data.value")
local values = require("web.values")
local way = require("everything.way")

local M = {}

--: local Json = json.Json
--: Fields = Map(String, Json)
--: Take = Function({ Fields }, { List(String) })
--: Options = { description = descriptions.Description, now = Function({ String, String }, { Optional(String) }), others = Set(String), read = Function({}, { Optional(String) }), write = Function({ String, Function({ Boolean, String }, {}) }, {}), problem = Function({}, { Optional(String) }), told = Function({ String }, {}), now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}) }
--: Settings = { add = Function({ Take }, { Function({}, {}) }), fields = Function({}, { Fields }), change = Function({ Fields, Fields }, { Optional(String) }), set = Function({ List(String), Optional(Json) }, { Optional(String) }), again = Function({}, {}), applied = way.Applied, flush = Function({}, {}), out = Function({}, { Optional(Json) }), restore = Function({ Json }, {}), changed = Function({ Function({}, {}) }, {}) }
-- added: the value is what was there with these at the end, so the list keeps its comments.
--: Change = { names = List(String), value = Optional(Json), added = Optional(List(Json)) }

-- The pause after the last change (ms), because changes often come in groups.
local SAVE_MS = 3000
M.NAME = "settings.toml"
local spoken = assert(languages.of(M.NAME)).language

local function object(fields)
	--: is(fields, Fields)
	return { is = "object", fields = fields }
end
--: is_function(object, { Fields }, { Json })

-- As data.setting takes it. What isn't a record comes first, so that TOML can have the others as tables below it.
local function in_a_line(value)
	--: is(value, Json)
	if type(value) ~= "table" then return json.write(value) end
	if value.is == "list" then
		local out = {} --: is(out, List(String))
		for i, one in ipairs(value.items) do out[i] = in_a_line(one) end
		return "[" .. table.concat(out, ", ") .. "]"
	elseif value.is ~= "object" then return json.write(value) end
	local names, out = {}, {} --: is(names, List(String)); is(out, List(String))
	local function is_table(name)
		--: is(name, String)
		local one = value.fields[name]
		return type(one) == "table" and one.is == "object" and next(one.fields) ~= nil
	end
	--: is_function(is_table, { String }, { Boolean })
	for name in pairs(value.fields) do names[#names + 1] = name end
	table.sort(names, function(a, b)
		local x, y = is_table(a), is_table(b)
		if x ~= y then return y end
		return a < b
	end)
	for i, name in ipairs(names) do
		local one = value.fields[name]
		if one ~= nil then out[i] = json.text(name) .. ": " .. in_a_line(one) end
	end
	return #out == 0 and "{}" or "{ " .. table.concat(out, ", ") .. " }"
end
--: is_function(in_a_line, { Json }, { String })

-- What `after` has more at its end, if it's otherwise the same list; or nil.
local function added(before, after)
	--: is(before, Optional(Json)); is(after, Optional(Json))
	if type(before) ~= "table" or before.is ~= "list" or type(after) ~= "table" or after.is ~= "list" then return nil end
	local from, to, out = before.items, after.items, {} --: is(out, List(Json))
	if #from == 0 or #to <= #from then return nil end
	for i, one in ipairs(to) do
		local other = from[i]
		if other == nil then out[#out + 1] = one elseif in_a_line(other) ~= in_a_line(one) then return nil end
	end
	return out
end
--: is_function(added, { Optional(Json), Optional(Json) }, { Optional(List(Json)) })

-- Removed objects are emptied instead, so that unknown fields in them are preserved.
local function between(before, after, names, out)
	--: is(before, Fields); is(after, Fields); is(names, List(String)); is(out, List(Change))
	local all = {} --: is(all, List(String))
	for name in pairs(before) do all[#all + 1] = name end
	for name in pairs(after) do if before[name] == nil then all[#all + 1] = name end end
	table.sort(all)
	for _, name in ipairs(all) do
		local own, one, other = { unpack(names) }, before[name], after[name] --: is(own, List(String))
		own[#own + 1] = name
		local from = type(one) == "table" and one.is == "object" and one.fields or nil
		local to = type(other) == "table" and other.is == "object" and other.fields or nil
		if from and next(from) and to and not next(to) then out[#out + 1] = { names = own, value = other }
		elseif from and (to or other == nil and next(from)) then between(from, to or {}, own, out)
		elseif one ~= other and not (type(one) == "table" and type(other) == "table" and in_a_line(one) == in_a_line(other)) then out[#out + 1] = { names = own, value = other, added = added(one, other) } end
	end
end
--: is_function(between, { Fields, Fields, List(String), List(Change) }, {})

function M.differences(before, after)
	--: is(before, Fields); is(after, Fields)
	local out = {} --: is(out, List(Change))
	between(before, after, {}, out)
	return out
end
--: is_function(M.differences, { Fields, Fields }, { List(Change) })

local function changed_text(text, all)
	--: is(text, String); is(all, List(Change))
	for _, one in ipairs(all) do
		local value, more = one.value, one.added
		local now, no
		if more then
			local pieces = {} --: is(pieces, List(String))
			for i, each in ipairs(more) do pieces[i] = "{ \"value\": " .. in_a_line(each) .. " }" end
			now = setting.append(spoken, text, one.names, pieces)
		end
		if now then no = nil elseif value == nil then now, no = setting.drop(spoken, text, one.names)
		else
			local piece = "{ \"value\": " .. in_a_line(value) .. " }"
			now, no = setting.put(spoken, text, one.names, piece)
			if not now then
				-- A table of TOML has lines in several places, so it's taken out as a whole before another value comes there.
				local without = setting.drop(spoken, text, one.names)
				if without and without ~= text then now, no = setting.put(spoken, without, one.names, piece) end
			end
		end
		if not now then return nil, no or parts.FAILED end
		text = now
	end
	return text, nil
end
--: is_function(changed_text, { String, List(Change) }, { Optional(String), Optional(String) })

function M.text_of(fields)
	--: is(fields, Fields)
	return changed_text("", M.differences({}, fields))
end
--: is_function(M.text_of, { Fields }, { Optional(String), Optional(String) })

function M.new(o)
	--: is(o, Options)
	-- given: the file's content, "" if there is none. held: the newer content that isn't written yet. shown: the window that shows the file, whose text applies while it's open.
	local given, held, shown, changed = nil, nil, nil, nil
	--: is(given, Optional(String)); is(held, Optional(String)); is(shown, Optional(way.Shown)); is(changed, Optional(Function({}, {})))
	local takers, fields = {}, {} --: is(takers, List(Take)); is(fields, Fields)
	local function find_unknown(type_, own, where, faults)
		--: is(type_, types.Type); is(own, Fields); is(where, String); is(faults, List(String))
		if type_.is ~= "record" then return end
		local known = {} --: is(known, Map(String, types.Type))
		for _, one in ipairs(type_.fields) do known[one.name] = one.type end
		for name, value in pairs(own) do
			local at, inner = where == "" and name or where .. "." .. name, known[name] or type_.others
			if not inner then
				local now = o.now(where, name)
				faults[#faults + 1] = at .. (now and " is now called " .. now or " is unknown")
				continue
			end
			local inside = type(value) == "table" and value.is == "object" and value.fields
			if inside and not o.others[at] then find_unknown(inner, inside, at, faults) end
		end
	end
	--: is_function(find_unknown, { types.Type, Fields, String, List(String) }, {})
	local function text_now() return shown and shown.text() or held or given or "" end
	--: is_function(text_now, {}, { String })
	local function tell_ignored(faults)
		--: is(faults, List(String))
		if #faults > 0 then o.told("Mistake in " .. M.NAME .. ": " .. table.concat(faults, "; ") .. ".") end
	end
	-- is_told: whether to tell the user about problems.
	local function apply(is_told)
		--: is(is_told, Boolean)
		local new, why = data_value.read(spoken, text_now())
		if not new then
			if is_told then o.told("Can't read " .. M.NAME .. ", so the settings are unchanged: " .. tostring(why)) end
			return
		end
		fields = new
		local faults = {} --: is(faults, List(String))
		find_unknown(o.description.type, new, "", faults)
		table.sort(faults)
		for _, take in ipairs({ unpack(takers) }) do for _, one in ipairs(take(new)) do faults[#faults + 1] = one end end
		if is_told then tell_ignored(faults) end
	end
	--: is_function(apply, { Boolean }, {})
	local function is_readable(text)
		--: is(text, String)
		return data_value.read(spoken, text) ~= nil
	end
	local function tell() if changed then changed() end end
	-- base: the last readable content of the file, so that pending changes survive a syntax error in it.
	-- is_restored: what isn't saved is from an earlier run, which has told why.
	local base, is_said, is_writing, is_restored = "", false, false, false
	local function again()
		local text = o.read() or ""
		if text == given then return end
		given = text
		-- A window that shows the file reports the problem itself.
		if not is_readable(text) then return apply(not shown) end
		local before, mine = base, held
		base = text
		if mine and not shown then
			local joined, both = setting.join(spoken, before, mine, text)
			if joined then held = joined ~= text and joined or nil end
			local first = both[1]
			if first then o.told(M.NAME .. " was also changed by another program. Your change to “" .. table.concat(first.names, ".") .. "” is kept.") end
			tell()
		end
		apply(not shown)
	end
	local function not_saved(why)
		--: is(why, String)
		if not is_said and not is_restored then
			is_said = true
			o.told(why)
		end
		tell()
	end
	local flush
	function flush()
		if not held or shown or is_writing then return end
		again()
		local text = held
		if not text then return end
		if not is_readable(given or "") then return not_saved("Can't read " .. M.NAME .. ", so your changes aren't saved.") end
		is_writing, given, base, held = true, text, text, nil
		o.write(text, function(ok, why)
			is_writing = false
			if ok then
				is_said = false
				if held then o.wake(flush, o.now_ms() + SAVE_MS) end
				return tell()
			end
			given = o.read() or ""
			base, held = given, held or text
			not_saved(why)
		end)
		tell()
	end
	--: is_function(flush, {}, {})
	local function hold(text)
		--: is(text, String)
		local window = shown
		if window then return window.set(text) end
		held, is_restored = text ~= given and text or nil, false
		apply(false)
		tell()
		o.wake(flush, o.now_ms() + SAVE_MS)
	end
	--: is_function(hold, { String }, {})
	local function write(all)
		--: is(all, List(Change))
		local text = text_now()
		local _, no = data_value.read(spoken, text)
		if no then return "Can't read " .. M.NAME .. ": " .. no end
		local new, why = changed_text(text, all)
		if not new then return why end
		if new ~= text then hold(new) end
		return nil
	end
	--: is_function(write, { List(Change) }, { Optional(String) })
	local applied = { description = o.description, problem = o.problem, open = function(window)
		--: is(window, way.Shown)
		local before = held
		shown, held = window, nil
		tell()
		return { held = before, changed = function() if shown == window then apply(false) end end, save = function(text, done)
			--: is(text, String); is(done, Function({ Boolean, String }, {}))
			o.write(text, function(ok, why)
				if ok then
					given = text
					if is_readable(text) then base = text end
				end
				done(ok, why)
			end)
		end, close = function(is_handed)
			--: is(is_handed, Boolean)
			if shown ~= window then return false end
			local text = window.text()
			shown = nil
			is_handed = is_handed and is_readable(text)
			if is_handed and text ~= given then
				held = text
				flush()
			end
			apply(false)
			return is_handed
		end }
	end, copied = function(from, to)
		--: is(from, String); is(to, String)
		local a, b = data_value.read(spoken, from), data_value.read(spoken, to)
		if not a or not b then return nil, {} end
		local new, gone = {}, {} --: is(new, List(Change)); is(gone, List(String))
		for _, one in ipairs(M.differences(a, b)) do if one.value == nil then gone[#gone + 1] = table.concat(one.names, ".") else new[#new + 1] = one end end
		local text = changed_text("", new)
		return text and selections.text(text) or nil, gone
	end } --: is(applied, way.Applied)
	again()
	return { add = function(take)
		takers[#takers + 1] = take
		tell_ignored(take(fields))
		return function() for i, one in ipairs(takers) do if one == take then table.remove(takers, i) break end end end
	end, fields = function() return fields end, change = function(before, after) return write(M.differences(before, after)) end, set = function(names, value) return write({ { names = names, value = value } }) end,
		again = again, applied = applied, flush = flush, changed = function(f) changed = f end, out = function()
			return held and object({ held = held, base = base }) or nil
		end, restore = function(kept)
			attempt(function()
				local f = values.fields(kept)
				held, base, given = values.text(f.held), values.text(f.base), nil
				return true
			end)
			again()
			is_restored = held ~= nil
			if held then o.wake(flush, o.now_ms() + SAVE_MS) end
		end }
end
--: is_function(M.new, { Options }, { Settings })

return M

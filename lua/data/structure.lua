-- What is in a file with data, as a tree that somebody looks at and changes, whatever shows it. The text is the only truth: the tree is read from it, and all that is done is an edit of it. So the text has the
-- undo of both, and either can be shown.
--
--   structure.new({ field, language, choice, asking, name, now_ms, say, opened, only_looked }) -> Structure. choice, asking: from ui.kept. opened: what out() gave some time. say(text): to the person. key(id): what runs an action, or nil.
--     only_looked(): somebody wants to change something while that isn't allowed
--   Structure: list: for ui.things; its items are lines
--     line(key) -> Line; whoever asks while drawing is told when it's another one. title(entry) -> what a person calls it
--     let_change(so), can_change(). typing() -> what is being typed, or nil: for a field in the place of what it's for, whose `done` is done(how). give_up() -> whether something was being typed, which is as before now
--     active() -> the entry that is meant. path() -> where that is, as people write it. chosen() -> all that are meant
--     shown(entry): a value as it's seen in a line, a text only in quotes where it could be taken for something else. can_be(entry, kind): whether make(kind) can do it. typed_of(entry): as the language has it. to_text(): the caret of the text goes to where one is here. from_text(): the other way. toggle(key): opens or closes it. press(key): as Enter does there. source(entry): as it's written
--     change(what): the "name" or the "value" is typed; yes becomes no. make(kind): "text" or "number" of what is there. add(), move(by), find(text), next_mistake(). remove(), removing(): what that does, in
--     words, or nil if there's nothing to remove
--     mistakes() -> how many there are, or nil if that would take long; wrong() -> what is wrong with the file as a whole, or nil
local asking = require("ui.asking")
local changes = require("things.changes")
local choices = require("ui.choice")
local controls = require("ui.control")
local fields = require("ui.field")
local language = require("data.language")
local lists = require("ui.list")

local M = {}

--: local Entry = language.Entry
--: local Doc = language.Doc
--: local Edit = language.Edit
--: Options = { field = fields.Field, language = language.Language, choice = choices.Choice, asking = asking.Asking, name = String, now_ms = Function({}, { Number }), say = Function({ String }, {}), key = Function({ String }, { Optional(String) }), opened = Optional(List(String)), only_looked = Function({}, {}) }
-- count: how many are beside it, with it. is_open: nil if it can't be. in_at, in_key: of what it is in.
--: Line = { entry = Entry, level = Number, count = Number, is_open = Optional(Boolean), in_at = Number, in_key = String }
-- What is being typed: the name or the value of the one at key. of it: is_new: it isn't in the text yet, and comes behind `after` others into what begins at in_at.
--: Typing = { key = String, what = String, field = fields.Field, entry = Optional(Entry), new = Optional(Draft) }
--: Draft = { in_at = Number, in_key = String, after = Number, name = Optional(String), needs_name = Boolean, level = Number }

-- What is seen at once of a small file, in lines, so that nobody has to open what would fit anyway; only looked at up to so many bytes.
local ALL_OPEN, SMALL_BYTES = 30, 16384
-- Up to so many bytes, mistakes are looked for by itself after each change; that took 0.2 s for a megabyte.
local MOST_FOR_MISTAKES = 2 ^ 19
-- The key of what isn't in the text yet; no key of an entry begins so.
local NEW = "new"

-- So many bytes of a value are seen; all of it where it's typed.
local LONG, SHORT = 400, 32

local function begin_of(text, most)
	--: is(text, String); is(most, Number)
	return #text > most and text:sub(1, most):gsub("[\192-\255]?[\128-\191]*$", "") .. "…" or text
end
--: is_function(begin_of, { String, Number }, { String })

local function holds_others(one)
	--: is(one, Entry)
	return one.kind == "record" or one.kind == "list"
end

function M.new(o)
	--: is(o, Options)
	local field, choice, noted = o.field, o.choice, changes.new()
	local doc = o.language.read(field.on.text)
	local lines, by_key, order = {}, {}, {}
	--: is(lines, List(Line)); is(by_key, Map(String, Number)); is(order, List(String))
	-- Where what is open begins, which goes along with what is typed before it; and by key, what is to be open once the text is read again.
	local opened, to_open = {}, {}
	--: is(opened, Set(Number)); is(to_open, Set(String))
	local is_read, can_change, is_all_open = false, false, false
	local typing = nil --: is(typing, Optional(Typing))
	local list = nil --: is(list, Optional(lists.ListBox))
	for _, key in ipairs(o.opened or {}) do to_open[key] = true end
	is_all_open = o.opened == nil and #doc.text <= SMALL_BYTES

	-- The lines -----------------------------------------------------------------------------------

	-- The one value of the file isn't a line of its own if others are in it.
	local function top_of(now)
		--: is(now, Doc)
		local whole = now.inside(language.WHOLE, "")
		local one = whole.entries[1]
		return whole, #whole.entries == 1 and one and holds_others(one) and one or nil
	end
	--: is_function(top_of, { Doc }, { language.Inside, Optional(Entry) })
	local function read_lines()
		local whole, top = top_of(doc)
		lines, by_key, order = {}, {}, {}
		local now_open = {} --: is(now_open, Set(Number))
		local draft = typing and typing.new
		local function put(line)
			--: is(line, Line)
			lines[#lines + 1] = line
			by_key[line.entry.key], order[#order + 1] = #lines, line.entry.key
		end
		local function put_new(inside, level)
			--: is(inside, language.Inside); is(level, Number)
			local entry = { key = NEW, kind = "nothing", name = draft and draft.name, name_from = 0, name_to = 0, value_from = 0, value_to = 0, from = 0, to = 0, first = 0, last = 0, index = 0, count = 0, comma = nil, has_above = false, behind = nil, why = nil, note = nil } --: is(entry, Entry)
			put({ entry = entry, level = level, count = #inside.entries + 1, is_open = nil, in_at = inside.at, in_key = inside.key })
		end
		local function all_in(inside, level)
			--: is(inside, language.Inside); is(level, Number)
			local is_here = draft and draft.in_at == inside.at
			if is_here and draft and draft.after == 0 then put_new(inside, level) end
			for _, one in ipairs(inside.items) do
				if one == top then
					all_in(doc.inside(one.value_from, one.key), level)
					continue
				end
				local is_open = nil --: is(is_open, Optional(Boolean))
				if holds_others(one) then is_open = opened[one.value_from] == true or to_open[one.key] == true or is_all_open end
				put({ entry = one, level = level, count = #inside.entries, is_open = is_open, in_at = inside.at, in_key = inside.key })
				if is_open then
					now_open[one.value_from] = true
					all_in(doc.inside(one.value_from, one.key), level + 1)
				end
				if is_here and draft and draft.after == one.index and one.index > 0 then put_new(inside, level) end
			end
		end
		--: is_function(all_in, { language.Inside, Number }, {})
		all_in(whole, 1)
		if is_all_open and #lines > ALL_OPEN then
			is_all_open = false
			return read_lines()
		end
		-- What is open in something that is closed stays so for when that opens.
		for at in pairs(now_open) do opened[at] = true end
		is_all_open, to_open, is_read = false, {}, true
	end
	--: is_function(read_lines, {}, {})
	local function up_to_date()
		noted:read("lines")
		field:shown()
		if field.on.text ~= doc.text then doc, is_read = o.language.read(field.on.text), false end
		if not is_read then read_lines() end
	end
	local function again()
		is_read = false
		noted:wrote("lines")
	end
	field.on:follow(function(a, b, s)
		local by, then_ = #s - (b - a), {}
		--: is(then_, Set(Number))
		for at in pairs(opened) do
			if at < a then then_[at] = true elseif at >= b then then_[at + by] = true end
		end
		opened = then_
	end)
	local function line_of(key)
		--: is(key, String)
		up_to_date()
		return lines[by_key[key] or 0]
	end
	--: is_function(line_of, { String }, { Optional(Line) })

	local last_index = 1
	local source = { count = function()
		up_to_date()
		return #order
	end, key_at = function(i)
		up_to_date()
		return order[i]
	end, index_of = function(key)
		up_to_date()
		local index = by_key[key]
		if index then
			last_index = index
			return index, true
		end
		return last_index, false
	end, name = function(key)
		local line = line_of(key)
		if not line then return "" end
		local one = line.entry
		if one.name then return one.name end
		if one.kind == "comment" or not holds_others(one) then return (o.language.typed_of(doc.text, one)) end
		return tostring(one.index - 1)
	end } --: is(source, controls.Source)

	local function title(one)
		--: is(one, Entry)
		if one.kind == "comment" then return "comment" end
		return one.name and "“" .. one.name .. "”" or "item " .. one.index - 1
	end
	--: is_function(title, { Entry }, { String })
	local function only_as_text(done)
		--: is(done, String)
		local key = o.key("as_text")
		return "Comments can only be " .. done .. " in the text view" .. (key and " (" .. key .. ")" or "")
	end
	--: is_function(only_as_text, { String }, { String })

	-- What is meant -------------------------------------------------------------------------------

	local function active()
		local key = choice.active
		local line = key and line_of(key) or nil
		if line then return line end
		local there = key and order[math.min((source.index_of(key)) or 1, #order)]
		return there and line_of(there) or nil
	end
	--: is_function(active, {}, { Optional(Line) })
	local function chosen()
		local out, now = {}, list
		--: is(out, List(Entry))
		for _, key in ipairs(now and now:chosen() or {}) do
			local line = line_of(key)
			if line and line.entry.key ~= NEW then out[#out + 1] = line.entry end
		end
		if #out == 0 then
			local line = active()
			if line and line.entry.key ~= NEW then out[1] = line.entry end
		end
		return out
	end
	--: is_function(chosen, {}, { List(Entry) })
	local function choose(key)
		--: is(key, Optional(String))
		if not key or not line_of(key) then return end
		choice:only({ key })
	end
	-- Opens all that a byte is in, and goes there.
	local function reveal(at)
		--: is(at, Number)
		up_to_date()
		local path, _, top = doc.around(at), top_of(doc)
		for i, one in ipairs(path) do if i < #path and one ~= top then opened[one.value_from] = true end end
		again()
		local last = path[#path]
		if last and last ~= top then choose(last.key) end
	end
	--: is_function(reveal, { Number }, {})
	local function to_text()
		local line = active()
		if not line or line.entry.key == NEW then return end
		local one, caret = line.entry, field.on.caret
		if caret < one.from or caret > one.to or holds_others(one) and caret > one.value_from then field.on:select(one.value_from, one.value_from) end
	end

	-- Changing ------------------------------------------------------------------------------------

	local function ask_list() if list then list:ask() end end
	local function may()
		if can_change then return true end
		o.only_looked()
		return false
	end
	-- kind: what was done, for the undo. now_open: what is to be open then, by key, besides what stays where it is.
	local function apply(edit, why, kind, now_open)
		--: is(edit, Optional(Edit)); is(why, Optional(String)); is(kind, String); is(now_open, Optional(Set(String)))
		if not edit then
			o.say(why or "")
			return false
		end
		to_text()
		if now_open then to_open = now_open end
		field.on:change(edit.parts, kind, { { anchor = edit.after, caret = edit.after } })
		field:touched()
		again()
		if edit.key then
			reveal(edit.after)
			choose(edit.key)
		end
		return true
	end
	--: is_function(apply, { Optional(Edit), Optional(String), String, Optional(Set(String)) }, { Boolean })
	local function stop_typing()
		typing = nil
		noted:wrote("typing")
		again()
	end
	local function type_at(key, what, text, entry, new)
		--: is(key, String); is(what, String); is(text, String); is(entry, Optional(Entry)); is(new, Optional(Draft))
		local own = fields.new({ text = text, now_ms = o.now_ms }, nil)
		own.on:select(0, #text)
		own:ask()
		typing = { key = key, what = what, field = own, entry = entry, new = new }
		noted:wrote("typing")
		again()
		choice:only({ key })
	end
	--: is_function(type_at, { String, String, String, Optional(Entry), Optional(Draft) }, {})
	local function toggle(line, is_open)
		--: is(line, Line); is(is_open, Boolean)
		opened[line.entry.value_from] = is_open or nil
		again()
	end
	local function change(what)
		--: is(what, String)
		local line = active()
		if not line or line.entry.key == NEW or not may() then return end
		local one = line.entry
		if one.kind == "comment" then return o.say(only_as_text("edited")) end
		if what == "name" then
			local name = one.name
			if not name then return o.say("List items have no name.") end
			return type_at(one.key, "name", name, one, nil)
		end
		if holds_others(one) then return toggle(line, not line.is_open) end
		if one.kind == "yes or no" then
			local said = o.language.typed_of(doc.text, one)
			local edit, why = doc.set(one, said:lower() == "true" and "false" or "true")
			apply(edit, why, "edit " .. title(one), nil)
			return
		end
		local said = o.language.typed_of(doc.text, one)
		if one.kind == "same" then o.say("Replaces the reference " .. said .. " here only.") end
		type_at(one.key, "value", said, one, nil)
	end
	--: is_function(change, { String }, {})

	-- Whether what was typed is in the text; if not, why is said.
	local function commit(now)
		--: is(now, Typing)
		local text, one, new = now.field:text(), now.entry, now.new
		if new then
			local typed_source, why = o.language.source_of(text, "")
			if not typed_source then
				o.say(why or "")
				return false
			end
			local edit, no = doc.add(new.in_at, new.in_key, new.after, { { name = new.name, source = typed_source } })
			return apply(edit, no, "add " .. (new.name and "“" .. new.name .. "”" or "an item"), nil)
		end
		if not one then return true end
		if now.what == "name" then
			if text == one.name then return true end
			local edit, no = doc.rename(one, text)
			return apply(edit, no, "rename " .. title(one), nil)
		end
		local said, is_source = o.language.typed_of(doc.text, one)
		if text == said then return true end
		local typed_source, why = o.language.source_of(text, one.kind == "text" and is_source and "" or one.kind)
		if not typed_source then
			o.say(why or "")
			return false
		end
		local edit, no = doc.set(one, typed_source)
		return apply(edit, no, "edit " .. title(one), nil)
	end
	--: is_function(commit, { Typing }, { Boolean })
	local function done(how)
		--: is(how, String)
		local now = typing
		if not now then return end
		local new, text = now.new, now.field:text()
		if how == "escape" then
			stop_typing()
			if new then choice:activate(order[math.min(last_index, #order)]) end
			return ask_list()
		end
		if new and now.what == "name" then
			-- Somebody went elsewhere before there was anything.
			if how == "left" then return stop_typing() end
			for _, other in ipairs(doc.inside(new.in_at, new.in_key).entries) do
				if other.name == text then
					o.say("“" .. text .. "” already exists.")
					now.field:ask()
					return again()
				end
			end
			new.name = text
			return type_at(NEW, "value", "", nil, new)
		end
		if how == "left" and new and text == "" then return stop_typing() end
		if commit(now) or how == "left" then
			stop_typing()
			if how ~= "left" then ask_list() end
		else
			now.field:ask()
			again()
		end
	end
	--: is_function(done, { String }, {})

	-- Where something new goes: into what is open or empty, else behind the one that is meant.
	local function place()
		local line = active()
		if line then
			local one, inside = line.entry, doc.inside(line.in_at, line.in_key)
			if holds_others(one) and (line.is_open or one.count == 0) then
				opened[one.value_from] = true
				inside = doc.inside(one.value_from, one.key)
				return inside, #inside.entries, line.level + 1
			end
			if one.index > 0 then return inside, one.index, line.level end
			local before = 0
			for _, other in ipairs(inside.entries) do if other.from < one.from then before = other.index end end
			return inside, before, line.level
		end
		local whole, top = top_of(doc)
		if top then return doc.inside(top.value_from, top.key), 0, 1 end
		return whole, 0, 1
	end
	--: is_function(place, {}, { language.Inside, Number, Number })
	local function add()
		if not may() then return end
		if typing then done("left") end
		local inside, after, level = place()
		local new = { in_at = inside.at, in_key = inside.key, after = after, name = nil, needs_name = inside.kind == "record", level = level } --: is(new, Draft)
		type_at(NEW, new.needs_name and "name" or "value", "", nil, new)
	end
	local function paste(text)
		--: is(text, String)
		if not may() then return end
		local inside, after = place()
		local pieces, why = o.language.pieces(text, inside.kind == "record")
		if not pieces then return o.say(why or "") end
		local edit, no = doc.add(inside.at, inside.key, after, pieces)
		apply(edit, no, "paste entries", nil)
	end
	local function names_of(all)
		--: is(all, List(Entry))
		local first = all[1]
		return #all == 1 and first and title(first) or #all .. " entries"
	end
	--: is_function(names_of, { List(Entry) }, { String })
	-- What a removal does, in words.
	local function removal(all, lost)
		--: is(all, List(Entry)); is(lost, Number)
		for _, one in ipairs(all) do if one.kind == "comment" then lost = lost - 1 end end
		return names_of(all) .. (lost <= 0 and "" or " and " .. (#all == 1 and "its " or "their ") .. (lost == 1 and "comment" or lost .. " comments"))
	end
	--: is_function(removal, { List(Entry), Number }, { String })
	local function remove(all)
		--: is(all, List(Entry))
		if not may() then return nil end
		if #all == 0 then return nil end
		local edit, why = doc.remove(all)
		local said = removal(all, edit and edit.lost or 0)
		if not apply(edit, why, "delete " .. names_of(all), nil) then return nil end
		return said
	end
	--: is_function(remove, { List(Entry) }, { Optional(String) })
	local function delete()
		local said, key = remove(chosen()), o.key("undo")
		if said then o.say("Deleted " .. said .. (key and " · " .. key .. ": undo" or "")) end
	end
	local function move(by)
		--: is(by, Number)
		local line = active()
		if not line or line.entry.key == NEW or not may() then return end
		local one, inside = line.entry, doc.inside(line.in_at, line.in_key)
		if one.kind == "comment" then return o.say(only_as_text("moved")) end
		local other = inside.entries[one.index + by]
		if not other then return end
		local now_open = {} --: is(now_open, Set(String))
		for _, each in ipairs(lines) do
			if not each.is_open then continue end
			local key = each.entry.key
			for _, pair in ipairs({ { one.key, other.key }, { other.key, one.key } }) do
				local from, to = pair[1] or "", pair[2] or ""
				if key == from or key:sub(1, #from + 1) == from .. "/" then now_open[one.name and key or to .. key:sub(#from + 1)] = true end
			end
		end
		local edit, why = doc.move(one, by)
		apply(edit, why, "move " .. title(one), now_open)
	end
	--: is_function(move, { Number }, {})
	local function make(kind)
		--: is(kind, String)
		local line = active()
		if not line or line.entry.key == NEW or not may() then return end
		local one = line.entry
		local said = o.language.typed_of(doc.text, one)
		local new_source, why = o.language.source_of(said, kind)
		if not new_source then return o.say(why or "") end
		local edit, no = doc.set(one, new_source)
		apply(edit, no, "edit " .. title(one), nil)
	end
	--: is_function(make, { String }, {})

	-- The list -------------------------------------------------------------------------------------

	local function first_key(e)
		--: is(e, controls.Key)
		-- What a field has no use for is for nobody else either, but for going to the next.
		if typing then return e.key ~= "tab" and not (e.ctrl or e.super) end
		if e.ctrl or e.super or e.shift then return false end
		local key, line = e.key, active()
		if e.alt then
			if key ~= "up" and key ~= "down" then return false end
			move(key == "up" and -1 or 1)
			return true
		end
		if key == "delete" then if not e.again then delete() end
		elseif key == "insert" then add()
		elseif not line then return false
		elseif key == "right" then
			if line.is_open == false and line.entry.count > 0 then toggle(line, true)
			elseif line.is_open then choose(order[(by_key[line.entry.key] or 0) + 1]) end
		elseif key == "left" then
			if line.is_open then toggle(line, false) else
				for i = (by_key[line.entry.key] or 1) - 1, 1, -1 do
					local other = lines[i]
					if other and other.level < line.level then
						choose(other.entry.key)
						break
					end
				end
			end
		elseif key == "f2" or key == "enter" then
			if not e.again then
				if holds_others(line.entry) then toggle(line, not line.is_open) else change("value") end
			end
		elseif e.text == " " and line.entry.kind == "yes or no" and can_change then change("value")
		else return false end
		return true
	end
	--: is_function(first_key, { controls.Key }, { Boolean })
	local KEPT = { enter = true, f2 = true, delete = true, insert = true } --: is(KEPT, Set(String))
	local made = lists.new({ name = o.name, source = source, asked = o.asking:of(source), choice = choice, open = function(keys)
		local key = keys[1]
		local line = key and line_of(key)
		if not line then return end
		if holds_others(line.entry) then toggle(line, not line.is_open) else change("value") end
	end, first = first_key, keeps = function(e)
		if e.ctrl or e.super or e.shift then return false end
		if e.alt then return e.key == "up" or e.key == "down" end
		return KEPT[e.key or ""] == true
	end, copy = function(cut)
		local all = {} --: is(all, List(Entry))
		for _, one in ipairs(chosen()) do if one.kind ~= "comment" then all[#all + 1] = one end end
		if #all == 0 then return nil end
		local text = o.language.copied(doc.text, all)
		local said = names_of(all)
		if cut then
			local gone = remove(all)
			if not gone then return nil end
			said = gone
		end
		o.say((cut and "Cut " or "Copied ") .. said)
		return text
	end, paste = paste, level = function(key)
		local line = line_of(key)
		if not line then return nil, nil end
		local level, is_open = { level = line.level, index = math.max(1, line.entry.index), count = line.count }, line.is_open --: is(level, controls.Level)
		if line.entry.count == 0 then is_open = nil end
		return level, is_open
	end, pressed = nil })
	list = made

	return { list = made, line = line_of, title = title, let_change = function(so)
		--: is(so, Boolean)
		if not so and typing then done("left") end
		can_change = so
		again()
	end, can_change = function()
		noted:read("lines")
		return can_change
	end, typing = function()
		noted:read("typing")
		return typing
	end, done = done, give_up = function()
		if not typing then return false end
		done("escape")
		return true
	end, toggle = function(key)
		--: is(key, String)
		local line = line_of(key)
		if line and holds_others(line.entry) then toggle(line, not line.is_open) end
	end, press = function(key)
		--: is(key, String)
		choose(key)
		change("value")
	end, active = function()
		local line = active()
		return line and line.entry.key ~= NEW and line.entry or nil
	end, chosen = chosen, path = function()
		up_to_date()
		choice:the_active()
		local line = active()
		if not line or line.entry.key == NEW then return "" end
		local out, path, _, top = "", doc.around(line.entry.from), top_of(doc)
		for _, one in ipairs(path) do
			local name = one.name
			if one == top or one.kind == "comment" then continue end
			if not name then out = out .. "[" .. one.index - 1 .. "]"
			elseif name:find("^[%a_][%w_%-]*$") then out = out .. (out ~= "" and "." or "") .. name
			else out = out .. '["' .. name .. '"]' end
			if one.key == line.entry.key then break end
		end
		return out
	end, to_text = to_text, from_text = function()
		reveal(field.on.caret)
		ask_list()
	end, change = change, make = make, add = add, remove = delete, move = move, removing = function()
		local all = chosen()
		if #all == 0 then return nil end
		local edit = doc.remove(all)
		return "Delete " .. removal(all, edit and edit.lost or 0)
	end, find = function(text)
		--: is(text, String)
		if text == "" then return end
		local line, all, wanted = active(), doc.text:lower(), text:lower()
		local from = line and line.entry.key ~= NEW and (holds_others(line.entry) and line.entry.value_from or line.entry.to) or 0
		local at = all:find(wanted, from + 1, true) or all:find(wanted, 1, true)
		if not at then return o.say("“" .. text .. "” not found.") end
		reveal(at - 1)
	end, next_mistake = function()
		up_to_date()
		local line, all, _, top = active(), {}, top_of(doc)
		--: is(all, List(language.Mistake))
		-- What is wrong with the whole is said by wrong(), and has no line to go to.
		for _, one in ipairs(doc.mistakes()) do if not top or one.at ~= top.value_from then all[#all + 1] = one end end
		local from, first = line and line.entry.value_from or -1, all[1]
		if not first then
			return o.say(top and top.why or "No errors.")
		end
		for _, one in ipairs(all) do
			if one.at > from then
				first = one
				break
			end
		end
		reveal(first.at)
		o.say(first.why)
	end, mistakes = function()
		up_to_date()
		if #doc.text > MOST_FOR_MISTAKES then return nil end
		return #doc.mistakes()
	end, wrong = function()
		up_to_date()
		local _, top = top_of(doc)
		return top and top.why
	end, typed_of = function(one)
		--: is(one, Entry)
		return o.language.typed_of(doc.text, one)
	end, can_be = function(one, kind)
		--: is(one, Entry); is(kind, String)
		return o.language.source_of((o.language.typed_of(doc.text, one)), kind) ~= nil
	end, shown = function(one)
		--: is(one, Entry)
		if holds_others(one) then return begin_of(o.language.glimpse(doc.text, one), SHORT) end
		local source = begin_of(doc.text:sub(one.value_from + 1, one.value_to), LONG)
		if one.kind ~= "text" then return source end
		local said, is_source, lines = o.language.typed_of(doc.text, one)
		if lines and not lines:find("[%z\1-\8\11-\31]") then return begin_of(lines:gsub("\n+$", ""), LONG) end
		if is_source or said == "" or said:find("^%s") or said:find("%s$") then return source end
		local _, would_be = o.language.source_of(said, "")
		return would_be == "text" and begin_of(said, LONG) or source
	end, out = function()
		up_to_date()
		local out = {} --: is(out, List(String))
		for _, line in ipairs(lines) do if line.is_open then out[#out + 1] = line.entry.key end end
		return out
	end }
end

return M

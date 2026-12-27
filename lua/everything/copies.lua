-- The clipboard history in the program: the list of copies to pick from, "Paste as…", and what can be done with a copy that is shown somewhere. What is remembered is decided in lua/clipboard/history.lua.
--
--   copies.new(options) -> Copies; options:
--     history: for `special`, copies.special has to be given to it. reach, path_of, shown, read_file, file_with: as in everything.program
--     open_list(listed) -> the finder with this list. open(at, name): a window. confirm(asked): asks first (everything.confirm). settings(): opens the settings. say(text): next to the window in front
--     front(): the path of what the window in front shows, or nil. place_of(path): whether it's on an encrypted or a removable disk
--     mark: a type that only this run of the program offers. others: whether copies from other programs are remembered: is_on(), set(is_on). needs_x11(): whether that only works through XWayland here. uses_x11(): whether it's doing that now. leaves_out(id): whether nothing from this program is remembered; leave_out(id, is_so). name_of(id): what people call it. The two that change something say themselves what goes wrong; nil: this system can't tell
--     switch: of the whole history: is_on(), set(is_on), which says itself what goes wrong. days(): how many days what is copied now is kept, or nil if that's not in days
--     clear_clipboard(). small(at): how the thing at an address looks in a list, or nil. time_text(unix_time): such as "14:05" or "December 24, 14:05". now_ms, wake, unix_time
--   Copies:
--     tools: for every window: "clipboard_history" and "paste_as"
--     heard(offered) -> what to offer: something was copied in one of our windows
--     known(things) -> the copies in the history that these things are, or nothing if one isn't. offered_of(copy): what it gives on the clipboard
--     offered(things) -> what a copy in the history gives when it's copied or dragged, or nil if it isn't one
--     actions_of(things, done) -> what can be done with copies, or nothing if one of them isn't a copy
--     restore(when_used): after a start: puts the last copy back on the clipboard if that is empty. when_used: as of ui.window
--     is_on(), set_on(is_on): the whole history. clear(): deletes all copies, after asking
--     introduction(shortcut): what a person has to know about it before it remembers anything, or nil while it's off. shortcut: the keys that show the history, or nil
--     watch(desktop, is_start): hears of copies in other programs from this clipboard.system_clipboard, and puts the last copy back when the clipboard becomes empty. Takes the place of restore. is_start: what is on the clipboard already counts as copied now; otherwise only what comes after it
--   copies.PLACE: the address of the folder with all copies (clipboard.history_folder)
local cells = require("tables.copied")
local confirms = require("everything.confirm")
local doing = require("everything.doing")
local finders = require("everything.finder")
local formats = require("clipboard.formats")
local handed = require("everything.handed")
local histories = require("clipboard.history")
local indexed = require("finding.indexed")
local invoking = require("actions.invoking")
local json = require("web.json")
local palettes = require("ui.palette")
local reaching = require("everything.reach")
local rules = require("clipboard.rules")
local selections = require("window.selections")
local shelves = require("clipboard.shelf")
local thing = require("everything.thing")
local ui_windows = require("ui.window")
local system_clipboard = require("clipboard.system_clipboard")
local windows = require("window.window")

local M = {}

--: local Copy = shelves.Copy
--: local Json = json.Json
--: Tool = { id = String, run = Function({ ui_windows.Inside }, {}) }
-- show: the clipboard history, without a window to paste into.
--: Switch = { is_on = Function({}, { Boolean }), set = Function({ Boolean }, {}), days = Function({}, { Optional(Number) }) }
--: Others = { is_on = Function({}, { Boolean }), uses_x11 = Function({}, { Boolean }), needs_x11 = Function({}, { Boolean }), set = Function({ Boolean }, {}), name_of = Function({ String }, { String }), leaves_out = Function({ String }, { Boolean }), leave_out = Function({ String, Boolean }, {}) }
--: Options = { history = histories.History, reach = reaching.Reach, path_of = Function({ String }, { Optional(String) }), shown = Function({ String }, { String }), read_file = Function({ String }, { Optional(String), Optional(String) }), file_with = Function({ String, String }, { Optional(String) }),
--:   open_list = Function({ finders.Listed }, { Optional(finders.Finder) }), open = Function({ String, String }, {}), confirm = Function({ confirms.Asked }, {}), settings = Function({}, {}), say = Function({ String }, {}), front = Function({}, { Optional(String) }), place_of = Function({ String }, { indexed.Place }),
--:   mark = String, switch = Switch, others = Optional(Others), clear_clipboard = Function({}, {}), small = Function({ String }, { Optional(palettes.Small) }), time_text = Function({ Number }, { String }), now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), unix_time = Function({}, { Number }) }
--: Copies = { known = Function({ List(thing.Thing) }, { List(Copy) }), offered_of = Function({ Copy }, { selections.Offered }), tools = List(Tool), show = Function({}, {}), is_on = Function({}, { Boolean }), set_on = Function({ Boolean }, {}), clear = Function({}, {}), introduction = Function({ Optional(String) }, { Optional(String) }), heard = Function({ selections.Offered }, { selections.Offered }), watch = Function({ system_clipboard.SystemClipboard, Boolean }, {}), offered = Function({ List(thing.Thing) }, { Optional(selections.Offered) }), actions_of = Function({ List(thing.Thing), doing.Done }, { List(invoking.Action) }), restore = Function({ Function({ Function({ windows.Window }, {}) }, {}) }, {}) }

M.PLACE = "copies"
local TITLE = "Clipboard history"
local MINUTE = 60
-- How long the clipboard has to be empty before a copy is put back. Another clipboard manager may be doing the same.
local EMPTY_MS = 500
-- How long pasting waits until its window has the focus again.
local PATIENCE_MS = 1000

local function names_of(addresses)
	--: is(addresses, List(String))
	local out = {} --: is(out, List(String))
	for i, one in ipairs(addresses) do
		local _, name = thing.place_of(thing.place(one))
		out[i] = name or "Item"
	end
	return out
end
--: is_function(names_of, { List(String) }, { List(String) })

-- For history.new: files that were cut are remembered as copied, since pasting an old entry shouldn't move anything. Which version of a file it was isn't kept either.
M.special = {
	[handed.OWN] = function(bytes)
		local _, seen = handed.read(bytes)
		if #seen == 0 then return nil end
		local at, names = {}, names_of(seen) --: is(at, List(Json))
		for i, one in ipairs(seen) do at[i] = thing.place(one) end
		local title = #names == 1 and names[1] or #names .. " files: " .. table.concat(names, ", ")
		return { bytes = json.write_any({ is = "object", fields = { verb = "copy", at = { is = "list", items = at } } }), title = formats.line(title or "", 200) or "Files", name = formats.file_name(title or "", ".txt") }
	end,
	[cells.OWN] = function(bytes, text)
		local rows = cells.read(bytes)
		local first = rows and rows[1]
		if not rows or not first then return nil end
		local title = ("Table, %d × %d: %s"):format(#rows, #first, formats.line((text or ""):gsub("\t", "  "), 100) or "")
		return { bytes = bytes, title = title, name = formats.file_name(formats.line(text or "", 40) or "Table", ".tsv") }
	end,
} --: is(M.special, histories.Special)

local function all_of(format)
	--: is(format, shelves.Format)
	return (format.read(0, format.size))
end
--: is_function(all_of, { shelves.Format }, { Optional(String) })

function M.new(o)
	--: is(o, Options)
	local history = o.history
	local function later(fn)
		--: is(fn, Function({}, {}))
		o.wake(fn, o.now_ms())
	end

	-- What the copy gives on the clipboard: its own formats, and those that weren't kept because they can be produced from them.
	local function offered_of(copy)
		--: is(copy, Copy)
		local by_type, types, text = {}, {}, copy.text
		--: is(by_type, Map(String, shelves.Format)); is(types, List(String))
		for _, one in ipairs(copy.formats) do by_type[one.type] = one end
		local own, own_cells, as_text = by_type[handed.OWN], by_type[cells.OWN], by_type[formats.TEXT]
		if as_text then text = all_of(as_text) end
		if own then
			local all = {} --: is(all, List(thing.Thing))
			local _, addresses = handed.read(all_of(own) or "")
			for i, name in ipairs(names_of(addresses)) do all[i] = { at = addresses[i] or "", seen = addresses[i] or "", type = "", name = name, value = {}, can = {} } end
			local offered = handed.offer(all, "copy", o.path_of, o.shown, o.read_file)
			for _, one in ipairs(copy.formats) do if formats.is_picture(one.type) then
				-- It was copied as it's shown, such as a part of it.
				offered = handed.instead(offered, { name = copy.name:gsub("%.txt$", "") .. formats.ending(one.type), type = one.type, write = function(give) give(all_of(one)) end }, o.file_with)
			end end
			return offered
		end
		for _, one in ipairs(copy.formats) do if one.type ~= formats.TEXT then types[#types + 1] = one.type end end
		if own_cells and not by_type["text/html"] then types[#types + 1] = "text/html" end
		local as_texts = text and selections.text(text) or nil
		for _, one in ipairs(as_texts and as_texts.types or {}) do types[#types + 1] = one end
		local keeps = {} --: is(keeps, List(String))
		for i, one in ipairs(copy.formats) do keeps[i] = one.type end
		if text and not as_text then keeps[#keeps + 1] = formats.TEXT end
		return { types = types, keeps = keeps, write = function(type_, give)
			local format = by_type[type_]
			if format then return give(all_of(format)) end
			if type_ == "text/html" and own_cells then
				local rows = cells.read(all_of(own_cells) or "")
				return give(rows and cells.html(rows) or nil)
			end
			if as_texts and formats.is_text(type_) then return as_texts.write(type_, give) end
			give(nil)
		end }
	end
	--: is_function(offered_of, { Copy }, { selections.Offered })

	local first_copy = nil --: is(first_copy, Optional(Copy))
	-- changed: counts what the desktop reports. was_put_back: only once until something is copied again, so that who empties the clipboard on purpose gets it empty
	local changed, was_put_back, is_watching = 0, false, false --: is(changed, Number)
	-- The copies that these things are, by the names that were told last.
	local known = {} --: is(known, Map(String, Copy))
	local function copies_of(all)
		--: is(all, List(thing.Thing))
		local out = {} --: is(out, List(Copy))
		for i, one in ipairs(all) do
			local folder_at, name = thing.place_of(one.at)
			local copy = folder_at == M.PLACE and name and known[name] or nil
			if not copy then return {} end
			out[i] = copy
		end
		return out
	end
	--: is_function(copies_of, { List(thing.Thing) }, { List(Copy) })
	local function learn(name)
		--: is(name, Optional(String))
		if name then return history.one(name, function(copy) known[name] = copy end) end
		history.find("", function(all)
			known = {}
			for _, one in ipairs(all) do known[one.name] = one end
		end)
	end
	history.follow(learn)
	learn(nil)

	local function called(copies)
		--: is(copies, List(Copy))
		local first = copies[1]
		return #copies == 1 and first and "“" .. (formats.line(first.title, 40) or "") .. "”" or #copies .. " copies"
	end
	--: is_function(called, { List(Copy) }, { String })
	local function erase(copies, told)
		--: is(copies, List(Copy)); is(told, Function({ String }, {}))
		o.confirm({ is_destructive = true, question = #copies == 1 and "Delete this copy permanently?" or "Delete " .. #copies .. " copies permanently?", about = called(copies) .. " will be removed from the clipboard history. This can't be undone.", yes = "Delete", run = function()
			local last = history.last()
			for _, one in ipairs(copies) do if last and one.id == last.id then o.clear_clipboard() end end
			history.erase(copies, function(why) told(why and "Can't delete: " .. why or "Deleted permanently") end)
		end })
	end
	--: is_function(erase, { List(Copy), Function({ String }, {}) }, {})

	local function pause_text()
		local till = history.paused()
		if not till then return nil end
		return till == math.huge and "The clipboard history is paused" or "The clipboard history is paused until " .. o.time_text(till)
	end
	--: is_function(pause_text, {}, { Optional(String) })
	local function item(key, label, words, run)
		--: is(key, String); is(label, String); is(words, String); is(run, Function({}, {}))
		return { key = "do " .. key, is_last = true, label = label, words = words, note = "", hint = nil, small = nil, run = run }
	end
	--: is_function(item, { String, String, String, Function({}, {}) }, { palettes.Item })
	-- The last copy that was chosen from the list. It keeps where it came from.
	local picked = nil --: is(picked, Optional({ copy = Copy, offered = selections.Offered }))
	-- For the note of a copy.
	local function source_of(copy)
		--: is(copy, Copy)
		local id, others = copy.program, o.others
		if not id then return "" end
		return (copy.is_guess and ", probably " or ", ") .. (others and others.name_of(id) or id)
	end
	--: is_function(source_of, { Copy }, { String })
	-- The id of the program, or nil if it isn't the same one for all of these copies, or not known.
	local function program_of(copies)
		--: is(copies, List(Copy))
		local id = copies[1] and copies[1].program
		for _, one in ipairs(copies) do if one.program ~= id then return nil end end
		return id
	end
	--: is_function(program_of, { List(Copy) }, { Optional(String) })
	local function leave_out(id, is_guess)
		--: is(id, String); is(is_guess, Boolean)
		local others = o.others
		if not others then return end
		local name = others.name_of(id)
		o.confirm({ question = "Don't remember copies from " .. name .. "?", about = "Copies that are already in the history stay there." .. (is_guess and " This desktop doesn't say which program copied something, so the one whose window has the focus counts. If " .. name .. " copies something in the background, it may still be remembered." or ""),
			yes = "Don't remember", run = function() others.leave_out(id, true) end })
	end
	--: is_function(leave_out, { String, Boolean }, {})
	-- For the programs of these copies.
	local function about_programs(found, words)
		--: is(found, List(Copy)); is(words, String)
		local out, seen, others = {}, {}, o.others --: is(out, List(palettes.Item)); is(seen, Set(String))
		if not others then return out end
		for i, one in ipairs(found) do
			local id = one.program
			-- Without words, only for the last copy, so that the list stays short.
			if not id or seen[id] or words == "" and i > 1 and not others.leaves_out(id) then continue end
			seen[id] = true
			local name = others.name_of(id)
			if others.leaves_out(id) then
				out[#out + 1] = item("program " .. id, "Remember copies from " .. name .. " again", "include program application " .. id:gsub("%p", " "), function() others.leave_out(id, false) end)
			else
				out[#out + 1] = item("program " .. id, "Don't remember copies from " .. name .. "…", "exclude ignore block program application " .. id:gsub("%p", " "), function() leave_out(id, one.is_guess) end)
			end
		end
		return out
	end
	--: is_function(about_programs, { List(Copy), String }, { List(palettes.Item) })
	local function set_on(is_on)
		--: is(is_on, Boolean)
		o.switch.set(is_on)
		if o.switch.is_on() ~= is_on then return end
		o.say(is_on and "The clipboard history is on" or "The clipboard history is off, and nothing you copy is remembered.\nEarlier copies stay until they expire. To delete them now, search for “Clear clipboard history”.")
	end
	--: is_function(set_on, { Boolean }, {})
	local function clear()
		o.confirm({ is_destructive = true, question = "Clear the clipboard history?", about = "All copies will be deleted permanently, except for what is on the shelf. This can't be undone.", yes = "Clear", run = function()
			if history.last() then o.clear_clipboard() end
			history.erase_all(function(why) o.say(why and "Can't clear the clipboard history: " .. why or "The clipboard history was cleared") end)
		end })
	end
	local function introduction(shortcut)
		--: is(shortcut, Optional(String))
		if not o.switch.is_on() then return nil end
		local others, days = o.others, o.switch.days()
		local has_others = others ~= nil and others.is_on()
		return "Everything is also a clipboard manager.\nWhile it's running, what you copy" .. (has_others and " in any program" or " in it") .. " is remembered" .. (days and (" for %g days"):format(days) or "")
			.. ".\nPasswords that are marked as secret aren't." .. (shortcut and "\n" .. shortcut .. " shows the clipboard history." or "") .. (has_others and others ~= nil and others.uses_x11() and "\nOn this desktop, that keeps XWayland running, which takes about 50 MB of memory." or "")
			.. "\nTo turn it off, search for “Turn off clipboard history”."
	end
	--: is_function(introduction, { Optional(String) }, { Optional(String) })
	local function commands()
		local out = {} --: is(out, List(palettes.Item))
		local function pause(seconds)
			--: is(seconds, Optional(Number))
			return function()
				history.pause(seconds)
				o.say(pause_text() or "The clipboard history is on")
			end
		end
		--: is_function(pause, { Optional(Number) }, { Function({}, {}) })
		local is_on = o.switch.is_on()
		if not is_on then
			local on = item("on", "Turn on clipboard history", "remember start enable", function() set_on(true) end)
			on.is_first, on.is_last, on.note = true, nil, "The clipboard history is off"
			out[1] = on
		elseif history.paused() then
			local resume = item("resume", "Resume clipboard history", "pause continue remember", pause(0))
			resume.is_first, resume.is_last, resume.note = true, nil, (pause_text() or "")
			out[1] = resume
		else
			out[1] = item("pause 10", "Pause for 10 minutes", "stop private incognito", pause(10 * MINUTE))
			out[2] = item("pause 60", "Pause for 1 hour", "stop private incognito", pause(60 * MINUTE))
			out[3] = item("pause", "Pause until resumed", "stop private incognito", pause(nil))
		end
		out[#out + 1] = item("manage", "Open as folder", "manage delete tag save window", function() o.open(M.PLACE, TITLE) end)
		out[#out + 1] = item("clear", "Clear clipboard history…", "delete remove erase all permanently", clear)
		local others = is_on and o.others or nil
		if others and others.is_on() then
			out[#out + 1] = item("others", "Stop remembering copies from other programs", "all applications system desktop off", function() others.set(false) end)
		elseif others then
			out[#out + 1] = item("others", "Remember copies from other programs…", "all applications system desktop on", function()
				o.confirm({ question = "Remember copies from other programs?", about = "Whatever you copy in any program will be saved in the clipboard history, without encryption. Passwords are only left out if the program marks them as secret." .. (others.needs_x11() and " On this desktop, XWayland will also keep running, which takes about 50 MB of memory." or ""),
					yes = "Remember", run = function() others.set(true) end })
			end)
		end
		if is_on then out[#out + 1] = item("off", "Turn off clipboard history", "stop disable remember", function() set_on(false) end) end
		out[#out + 1] = item("settings", "Clipboard settings…", "rules days size programs passwords", o.settings)
		return out
	end
	--: is_function(commands, {}, { List(palettes.Item) })

	local function show_history(inside)
		--: is(inside, Optional(ui_windows.Inside))
		local finder = nil --: is(finder, Optional(finders.Finder))
		finder = o.open_list({ title = TITLE, help = "Text in a copy, or the name of a file", nothing = function(words) return words == "" and "Nothing has been copied yet" or "No copies with “" .. words .. "”" end, ask = function(words, add)
			local all = commands()
			history.find("", function(every)
			for _, one in ipairs(about_programs(every, words)) do all[#all + 1] = one end
			history.find(words, function(found)
				local out = {} --: is(out, List(palettes.Item))
				-- What is on the shelf comes first.
				local ordered = {} --: is(ordered, List(Copy))
				for _, one in ipairs(found) do if one.is_on_shelf then ordered[#ordered + 1] = one end end
				for _, one in ipairs(found) do if not one.is_on_shelf then ordered[#ordered + 1] = one end end
				for _, one in ipairs(ordered) do
					local first, at = one.formats[1], thing.in_folder(o.reach, M.PLACE, one.name)
					if first and first.type == handed.OWN then
						-- A single file looks like itself, and not like a text with its path.
						local _, addresses = handed.read(all_of(first) or "")
						if #addresses == 1 then at = addresses[1] or at end
					end
					out[#out + 1] = { key = one.id, label = one.title, note = (one.is_on_shelf and "On the shelf · " or "") .. o.time_text(one.copied) .. source_of(one), hint = nil,
						small = function() return o.small(at) end, run = function()
							local now, offered = finder, offered_of(one)
							picked = { copy = one, offered = offered }
							if now then now.copy(offered) end
							-- Where text can be typed, it's pasted right away. Everywhere else the user decides where it goes.
							if not inside or not inside.input:paste(selections.from_here(offered, later)) then o.say("Copied: " .. (formats.line(one.title, 60) or "")) end
						end }
				end
				for _, one in ipairs(all) do
					local is_wanted = true
					for word in words:lower():gmatch("%S+") do is_wanted = is_wanted and (" " .. one.label .. " " .. (one.words or "")):lower():find(" " .. word, 1, true) ~= nil end
					if is_wanted then out[#out + 1] = one end
				end
				add(out)
			end)
			end)
			return nil
		end })
	end
	--: is_function(show_history, { Optional(ui_windows.Inside) }, {})

	-- Compositors invalidate what a window knows of the clipboard while another one has the focus, so it can only be read once the list is gone.
	local function when_focused(inside, go_on)
		--: is(inside, ui_windows.Inside); is(go_on, Function({}, {}))
		local last = o.now_ms() + PATIENCE_MS
		local function look()
			if inside.ui.hub.active or o.now_ms() > last then return go_on() end
			o.wake(look, o.now_ms() + 10)
		end
		look()
	end
	--: is_function(when_focused, { ui_windows.Inside, Function({}, {}) }, {})

	local function paste_as(inside)
		--: is(inside, ui_windows.Inside)
		local first = inside.win:given("clipboard")
		if not first then return o.say("The clipboard is empty") end
		local types, labels, items = {}, {}, {} --: is(types, List(String)); is(labels, Set(String)); is(items, List(palettes.Item))
		for type_ in pairs(first.types) do types[#types + 1] = type_ end
		table.sort(types)
		for _, type_ in ipairs(formats.chosen(types)) do
			local label = formats.label(type_)
			if not label or labels[label] then continue end
			labels[label] = true
			items[#items + 1] = { key = type_, label = label, words = type_, note = "", hint = nil, small = nil, run = function()
				when_focused(inside, function()
					local given = inside.win:given("clipboard")
					if not given then return end
					local only = {} --: is(only, Map(String, Boolean))
					if formats.is_text(type_) then for one in pairs(given.types) do if formats.is_text(one) then only[one] = true end end else only[type_] = true end
					-- A field takes only text, and the markup is text as well.
					local as_text = type_ == "text/html" and { types = { [formats.TEXT] = true }, read = function(_, fn) given.read(type_, fn) end, take = given.take, done = given.done } or nil --: is(as_text, Optional(selections.Given))
					local own = { types = only, read = given.read, take = given.take, done = given.done } --: is(own, selections.Given)
					if not inside.paste(own) and not (as_text and inside.paste(as_text)) then o.say("This can't be pasted here as " .. label:lower()) end
				end)
			end }
		end
		if #items == 0 then return o.say("The clipboard has nothing that can be pasted here") end
		o.open_list({ title = "Paste as", help = "Format", nothing = function(words) return "No format with “" .. words .. "”" end, ask = function(words, add)
			local out = {} --: is(out, List(palettes.Item))
			for _, one in ipairs(items) do if (one.label .. " " .. (one.words or "")):lower():find(words:lower(), 1, true) then out[#out + 1] = one end end
			add(out)
			return nil
		end })
	end
	--: is_function(paste_as, { ui_windows.Inside }, {})

	return { known = copies_of, offered_of = offered_of, is_on = o.switch.is_on, set_on = set_on, clear = clear, introduction = introduction, show = function() show_history(nil) end, tools = { { id = "clipboard_history", run = show_history }, { id = "paste_as", run = paste_as } }, heard = function(offered)
		first_copy, was_put_back = nil, false
		local again = picked and picked.offered == offered and picked.copy or nil
		if again and again.origin == rules.ANOTHER and not (o.others and o.others.is_on()) then
			history.put_back(again)
			return offered
		end
		local path = o.front()
		local place = path and o.place_of(path) or nil
		local given = selections.from_here(offered, later)
		history.heard({ types = offered.types, keeps = offered.keeps, origin = again and again.origin or rules.THIS, program = again and again.program, is_guess = again ~= nil and again.is_guess, is_encrypted = place ~= nil and place.is_encrypted == true, is_removable = place ~= nil and place.is_removable == true, read = function(type_, fn)
			if type_ == formats.TEXT then selections.read_text(given, fn) else given.read(type_, fn) end
		end })
		return is_watching and system_clipboard.marked(offered, o.mark) or offered
	end, watch = function(desktop, is_start)
		--: is(is_start, Boolean)
		is_watching = true
		local is_first = not is_start
		desktop.follow(function(change)
			changed = changed + 1
			local mine, given = changed, change.given
			if is_first then
				is_first = false
				return
			end
			if given then
				if given.types[o.mark] then return end
				first_copy, was_put_back = nil, false
				local types = {} --: is(types, List(String))
				for type_ in pairs(given.types) do types[#types + 1] = type_ end
				table.sort(types)
				local function heard(program, is_guess)
					--: is(program, Optional(String)); is(is_guess, Boolean)
					-- What has been replaced since then can't be read anymore.
					if mine ~= changed then return end
					history.heard({ types = types, keeps = nil, origin = rules.ANOTHER, program = program, is_guess = is_guess, is_encrypted = false, is_removable = false, read = function(type_, fn)
						if type_ == formats.TEXT then selections.read_text(given, fn) else given.read(type_, fn) end
					end })
				end
				--: is_function(heard, { Optional(String), Boolean }, {})
				-- While these copies aren't remembered, nobody has to be asked.
				if not (o.switch.is_on() and o.others and o.others.is_on()) then return heard(nil, false) end
				return change.find_program(heard)
			end
			if was_put_back or not o.switch.is_on() then return end
			o.wake(function()
				local copy = history.last() or first_copy
				if mine ~= changed or not copy or not o.switch.is_on() then return end
				was_put_back = true
				desktop.offer(system_clipboard.marked(offered_of(copy), o.mark))
				history.put_back(copy)
			end, o.now_ms() + EMPTY_MS)
		end)
	end, offered = function(all)
		local copies = copies_of(all)
		local first = copies[1]
		return #copies == 1 and first and offered_of(first) or nil
	end, actions_of = function(all, done)
		local copies = copies_of(all)
		if #copies == 0 then return {} end
		local others, id = o.others, program_of(copies)
		local out = { { id = "delete_copy", needs = {}, run = function(_, context)
			history.hide(copies, true, function(why)
				if why then done(nil, "Can't delete: " .. why) else
					local function hide(is_hidden)
						--: is(is_hidden, Boolean)
						return function(told) history.hide(copies, is_hidden, function(trouble) told(trouble) end) end
					end
					--: is_function(hide, { Boolean }, { Function({ Function({ Optional(String) }, {}) }, {}) })
					done({ text = "delete " .. called(copies), back = hide(false), forth = hide(true) }, "")
				end
				context.finish()
			end)
		end }, { id = "erase_copy", needs = {}, run = function(_, context)
			erase(copies, o.say)
			context.finish()
		end } } --: is(out, List(invoking.Action))
		if others and id and not others.leaves_out(id) then
			out[3] = { id = "leave_out_program", needs = {}, run = function(_, context)
				leave_out(id, copies[1] ~= nil and copies[1].is_guess)
				context.finish()
			end }
		end
		return out
	end, restore = function(when_used)
		o.wake(function()
			when_used(function(win)
				-- Its own clipboard says nothing before it has the focus, and with a key or a press it has.
				if win:given("clipboard") then return end
				local copy = first_copy
				if not copy or history.last() or is_watching or not o.switch.is_on() then return end
				win:offer("clipboard", offered_of(copy))
				history.put_back(copy)
			end)
		end, o.now_ms() + EMPTY_MS)
		history.last_from_before(function(copy) first_copy = copy end)
	end }
end
--: is_function(M.new, { Options }, { Copies })

return M

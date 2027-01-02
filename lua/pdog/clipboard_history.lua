-- The clipboard history in the app: the list of clipboard items to pick from, "Paste as…", and the actions for an item that is shown somewhere. What is remembered is decided in lua/clipboard/history.lua.
--
--   copies.new(options) -> Copies; options:
--     history: for `special`, copies.special has to be given to it. reach, path_of, shown, read_file, file_with: as in pdog.program
--     open_list(listed) -> the finder with this list. open(at, name): a window. confirm(asked): asks first (pdog.confirmation_dialog). settings(): opens the settings. say(text): next to the window in front
--     front(): the path of what the window in front shows, or nil. place_of(path): whether it's on an encrypted or a removable disk
--     mark: a type that only this run of the app offers. others: whether clipboard items from other apps are remembered: is_on(), set(is_on). needs_x11(): whether that only works through XWayland here. uses_x11(): whether it's doing that now. leaves_out(id): whether nothing from this app is remembered; leave_out(id, is_so). name_of(id): the app's name. The two that change something say themselves what goes wrong; nil: this system can't tell
--     switch: of the whole history: is_on(), set(is_on), which says itself what goes wrong. days(): how many days what is copied now is kept, or nil if that's not in days
--     clear_clipboard(). small(at): how the thing at an address looks in a list, or nil. time_text(now_unix_seconds): such as "14:05" or "December 24, 14:05". now_ms, wake, now_unix_seconds
--   Copies:
--     tools: for every window: "clipboard_history" and "paste_as"
--     heard(offered) -> what to offer: something was copied in one of our windows
--     known(things) -> the copies in the history that these things are, or nothing if one isn't. offered_of(copy): what it gives on the clipboard
--     offered(things) -> what a copy in the history gives when it's copied or dragged, or nil if it isn't one
--     actions_of(things, done) -> what can be done with copies, or nothing if one of them isn't a copy
--     restore(when_used): after a start: puts the last copy back on the clipboard if that is empty. when_used: as of ui.window
--     is_on(), set_on(is_on): the whole history. clear(): deletes all copies, after asking
--     introduction(shortcut): what a person has to know about it before it remembers anything, or nil while it's off. shortcut: the keys that show the history, or nil
--     watch(desktop, is_start): hears of what other apps copy from this clipboard.system_clipboard, and puts the last copy back when the clipboard becomes empty. Takes the place of restore. is_start: what is on the clipboard already counts as copied now; otherwise only what comes after it
--   copies.PLACE: the address of the folder with all copies (clipboard.history_folder)
local cells = require("tables.clipboard_cells")
local confirms = require("pdog.confirmation_dialog")
local doing = require("pdog.undoable_actions")
local finders = require("pdog.command_palette")
local formats = require("clipboard.formats")
local handed = require("pdog.item_transfer")
local histories = require("clipboard.history")
local indexed = require("search.indexed_source")
local invoking = require("actions.action")
local json = require("web.json")
local palettes = require("ui.palette")
local reaching = require("pdog.resource_client")
local rules = require("clipboard.rules")
local selections = require("window.data_exchange")
local shelves = require("clipboard.clipboard_history_store")
local thing = require("pdog.resource")
local ui_windows = require("ui.window")
local system_clipboard = require("clipboard.system_clipboard")
local windows = require("window.window")

local M = {}

--: local Copy = shelves.Copy
--: local Json = json.Json
--: Tool = { id = String, run = Function({ ui_windows.WindowContext }, {}) }
-- show: the clipboard history, without a window to paste into.
local Switch = {} --: is_interface(Switch)
function Switch.is_on()
	--: returns(Boolean)
end
function Switch.set(is_clipboard_history_on)
	--: is(is_clipboard_history_on, Boolean)
	--: returns()
end
function Switch.days()
	--: returns(Optional(Number))
end
local Others = {} --: is_interface(Others)
function Others.is_on()
	--: returns(Boolean)
end
function Others.uses_x11()
	--: returns(Boolean)
end
function Others.needs_x11()
	--: returns(Boolean)
end
function Others.set(is_remembering_other_programs)
	--: is(is_remembering_other_programs, Boolean)
	--: returns()
end
function Others.name_of(application_id)
	--: is(application_id, String)
	--: returns(String)
end
function Others.leaves_out(application_id)
	--: is(application_id, String)
	--: returns(Boolean)
end
function Others.leave_out(application_id, is_application_excluded)
	--: is(application_id, String); is(is_application_excluded, Boolean)
	--: returns()
end
--: Options = { history = histories.History, reach = reaching.ResourceClient, path_of = Function({ String }, { Optional(String) }), shown = Function({ String }, { String }), read_file = Function({ String }, { Optional(String), Optional(String) }), file_with = Function({ String, String }, { Optional(String) }),
--:   open_list = Function({ finders.SearchableList }, { Optional(finders.Finder) }), open = Function({ String, String }, {}), confirm = Function({ confirms.Asked }, {}), settings = Function({}, {}), say = Function({ String }, {}), front = Function({}, { Optional(String) }), place_of = Function({ String }, { indexed.StorageProperties }),
--:   mark = String, switch = Switch, others = Optional(Others), clear_clipboard = Function({}, {}), small = Function({ String }, { Optional(palettes.ItemThumbnail) }), time_text = Function({ Number }, { String }), now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }) }
--: is_data_type(Options)
--: Copies = { known = Function({ List(thing.Resource) }, { List(Copy) }), offered_of = Function({ Copy }, { selections.DataSource }), tools = List(Tool), show = Function({}, {}), is_on = Function({}, { Boolean }), set_on = Function({ Boolean }, {}), clear = Function({}, {}), introduction = Function({ Optional(String) }, { Optional(String) }), heard = Function({ selections.DataSource }, { selections.DataSource }), watch = Function({ system_clipboard.SystemClipboard, Boolean }, {}), offered = Function({ List(thing.Resource) }, { Optional(selections.DataSource) }), actions_of = Function({ List(thing.Resource), doing.Done }, { List(invoking.Action) }), restore = Function({ Function({ Function({ windows.Window }, {}) }, {}) }, {}) }

M.PLACE = "copies"
local TITLE = "Clipboard history"
local MINUTE = 60
-- How long the clipboard has to be empty before a copy is put back. Another clipboard manager may be doing the same.
local EMPTY_MS = 500
-- How long pasting waits until its window has the focus again.
local PATIENCE_MS = 1000

local function names_of(addresses)
	--: is(addresses, List(String))
	--: returns(List(String))
	local out = {} --: is(out, List(String))
	for i, one in ipairs(addresses) do
		local _, name = thing.split_entry_address(thing.strip_version(one))
		out[i] = name or "Item"
	end
	return out
end

-- For history.new: files that were cut are remembered as copied, since pasting an old entry shouldn't move anything. Which version of a file it was isn't kept either.
M.special = {
	[handed.OWN] = function(bytes)
		local _, seen = handed.read(bytes)
		if #seen == 0 then return nil end
		local at, names = {}, names_of(seen) --: is(at, List(Json))
		for i, one in ipairs(seen) do at[i] = thing.strip_version(one) end
		local title = #names == 1 and names[1] or #names .. " files: " .. table.concat(names, ", ")
		return { bytes = json.serialize_surrogateescape({ discriminator = "object", fields = { verb = "copy", at = { discriminator = "list", items = at } } }), title = formats.line(title or "", 200) or "Files", name = formats.file_name(title or "", ".txt") }
	end,
	[cells.OWN] = function(bytes, text)
		local rows = cells.read(bytes)
		local first = rows and rows[1]
		if not rows or not first then return nil end
		local title = ("Table, %d × %d: %s"):format(#rows, #first, formats.line((text or ""):gsub("\t", "  "), 100) or "")
		return { bytes = bytes, title = title, name = formats.file_name(formats.line(text or "", 40) or "Table", ".tsv") }
	end,
} --: is(M.special, histories.AppTypeConverters)

local function all_of(format)
	--: is(format, shelves.Format)
	--: returns(Optional(String))
	return (format.read(0, format.size))
end

function M.new(o)
	--: is(o, Options)
	--: returns(Copies)
	local history = o.history
	local function later(fn)
		--: is(fn, Function({}, {}))
		--: returns()
		o.wake(fn, o.now_ms())
	end

	-- What the copy gives on the clipboard: its own formats, and those that weren't kept because they can be produced from them.
	local function offered_of(copy)
		--: is(copy, Copy)
		--: returns(selections.DataSource)
		local by_type, types, text = {}, {}, copy.text
		--: is(by_type, Map(String, shelves.Format)); is(types, List(String))
		for _, one in ipairs(copy.formats) do by_type[one.media_type] = one end
		local own, own_cells, as_text = by_type[handed.OWN], by_type[cells.OWN], by_type[formats.TEXT]
		if as_text then text = all_of(as_text) end
		if own then
			local all = {} --: is(all, List(thing.Resource))
			local _, addresses = handed.read(all_of(own) or "")
			for i, name in ipairs(names_of(addresses)) do all[i] = { address = addresses[i] or "", versioned_address = addresses[i] or "", type_name = "", name = name, value = {}, can = {} } end
			local offered = handed.offer(all, "copy", o.path_of, o.shown, o.read_file)
			for _, one in ipairs(copy.formats) do if formats.is_picture(one.media_type) then
				-- It was copied as it's shown, such as a part of it.
				offered = handed.instead(offered, { name = copy.name:gsub("%.txt$", "") .. formats.file_extension_from_media_type(one.media_type), type = one.media_type, write = function(give) give(all_of(one)) end }, o.file_with)
			end end
			return offered
		end
		for _, one in ipairs(copy.formats) do if one.media_type ~= formats.TEXT then types[#types + 1] = one.media_type end end
		if own_cells and not by_type["text/html"] then types[#types + 1] = "text/html" end
		local as_texts = text and selections.create_text_source(text) or nil
		for _, one in ipairs(as_texts and as_texts.media_types or {}) do types[#types + 1] = one end
		local keeps = {} --: is(keeps, List(String))
		for i, one in ipairs(copy.formats) do keeps[i] = one.media_type end
		if text and not as_text then keeps[#keeps + 1] = formats.TEXT end
		return { media_types = types, media_types_to_store = keeps, provide_data = function(type_, give)
			local format = by_type[type_]
			if format then return give(all_of(format)) end
			if type_ == "text/html" and own_cells then
				local rows = cells.read(all_of(own_cells) or "")
				return give(rows and cells.html(rows) or nil)
			end
			if as_texts and formats.is_text(type_) then return as_texts.provide_data(type_, give) end
			give(nil)
		end }
	end

	local first_copy = nil --: is(first_copy, Optional(Copy))
	-- changed: counts what the desktop reports. was_put_back: only once until something is copied again, so that who empties the clipboard on purpose gets it empty
	local changed, was_put_back, is_watching = 0, false, false --: is(changed, Number)
	-- The copies that these things are, by the names that were told last.
	local known = {} --: is(known, Map(String, Copy))
	local function copies_of(all)
		--: is(all, List(thing.Resource))
		--: returns(List(Copy))
		local out = {} --: is(out, List(Copy))
		for i, one in ipairs(all) do
			local folder_at, name = thing.split_entry_address(one.address)
			local copy = folder_at == M.PLACE and name and known[name] or nil
			if not copy then return {} end
			out[i] = copy
		end
		return out
	end
	local function learn(name)
		--: is(name, Optional(String))
		--: returns()
		if name then return history.find_copy_by_name(name, function(copy) known[name] = copy end) end
		history.find_copies("", function(all)
			known = {}
			for _, one in ipairs(all) do known[one.name] = one end
		end)
	end
	history.follow(learn)
	learn(nil)

	local function called(copies)
		--: is(copies, List(Copy))
		--: returns(String)
		local first = copies[1]
		return #copies == 1 and first and "“" .. (formats.line(first.title, 40) or "") .. "”" or #copies .. " clipboard items"
	end
	local function erase(copies, told)
		--: is(copies, List(Copy)); is(told, Function({ String }, {}))
		--: returns()
		o.confirm({ is_destructive = true, question = #copies == 1 and "Delete this clipboard item permanently?" or "Delete " .. #copies .. " clipboard items permanently?", description = called(copies) .. " will be removed from the clipboard history. This can't be undone.", yes = "Delete", run = function()
			local last = history.get_current_copy()
			for _, one in ipairs(copies) do if last and one.id == last.id then o.clear_clipboard() end end
			history.erase(copies, function(why) told(why and "Can't delete: " .. why or "Deleted permanently") end)
		end })
	end

	local function pause_text()
		--: returns(Optional(String))
		local till = history.paused()
		if not till then return nil end
		return till == math.huge and "Clipboard history paused" or "Clipboard history paused until " .. o.time_text(till)
	end
	local function item(key, label, words, run)
		--: is(key, String); is(label, String); is(words, String); is(run, Function({}, {}))
		--: returns(palettes.PaletteItem)
		return { key = "do " .. key, is_last = true, label = label, search_terms = words, secondary_text = "", shortcut_text = nil, get_thumbnail = nil, run = run }
	end
	-- The last copy that was chosen from the list. It keeps where it came from.
	local picked = nil --: is(picked, Optional({ copy = Copy, offered = selections.DataSource }))
	-- For the note of a copy.
	local function source_of(copy)
		--: is(copy, Copy)
		--: returns(String)
		local id, others = copy.program, o.others
		if not id then return "" end
		return (copy.is_guess and ", probably " or ", ") .. (others and others.name_of(id) or id)
	end
	-- The id of the program, or nil if it isn't the same one for all of these copies, or not known.
	local function program_of(copies)
		--: is(copies, List(Copy))
		--: returns(Optional(String))
		local id = copies[1] and copies[1].program
		for _, one in ipairs(copies) do if one.program ~= id then return nil end end
		return id
	end
	local function leave_out(id, is_guess)
		--: is(id, String); is(is_guess, Boolean)
		--: returns()
		local others = o.others
		if not others then return end
		local name = others.name_of(id)
		o.confirm({ question = "Don't remember clipboard items from " .. name .. "?", description = "Items already in the history stay." .. (is_guess and " The app is guessed from the focused window: an item that " .. name .. " copies in the background is still remembered." or ""),
			yes = "Don't remember", run = function() others.leave_out(id, true) end })
	end
	-- For the programs of these copies.
	local function about_programs(found, words)
		--: is(found, List(Copy)); is(words, String)
		--: returns(List(palettes.PaletteItem))
		local out, seen, others = {}, {}, o.others --: is(out, List(palettes.PaletteItem)); is(seen, Set(String))
		if not others then return out end
		for i, one in ipairs(found) do
			local id = one.program
			-- Without words, only for the last copy, so that the list stays short.
			if not id or seen[id] or words == "" and i > 1 and not others.leaves_out(id) then continue end
			seen[id] = true
			local name = others.name_of(id)
			if others.leaves_out(id) then
				out[#out + 1] = item("program " .. id, "Remember clipboard items from " .. name .. " again", "include app program application " .. id:gsub("%p", " "), function() others.leave_out(id, false) end)
			else
				out[#out + 1] = item("program " .. id, "Don't remember clipboard items from " .. name .. "…", "exclude ignore block app program application " .. id:gsub("%p", " "), function() leave_out(id, one.is_guess) end)
			end
		end
		return out
	end
	local function set_on(is_on)
		--: is(is_on, Boolean)
		--: returns()
		o.switch.set(is_on)
		if o.switch.is_on() ~= is_on then return end
		o.say(is_on and "Clipboard history on" or "Clipboard history off.\nEarlier items stay until they expire. To delete them now: “Clear clipboard history”.")
	end
	local function clear()
		o.confirm({ is_destructive = true, question = "Clear the clipboard history?", description = "All clipboard items are deleted permanently, except those on the shelf. This can't be undone.", yes = "Clear", run = function()
			if history.get_current_copy() then o.clear_clipboard() end
			history.erase_all(function(why) o.say(why and "Can't clear the clipboard history: " .. why or "Clipboard history cleared") end)
		end })
	end
	local function introduction(shortcut)
		--: is(shortcut, Optional(String))
		--: returns(Optional(String))
		if not o.switch.is_on() then return nil end
		local others, days = o.others, o.switch.days()
		local has_others = others ~= nil and others.is_on()
		return "Clipboard history is on.\nItems" .. (has_others and " from any app" or " from this app") .. " are kept" .. (days and (days == 1 and " for 1 day" or (" for %g days"):format(days)) or "")
			.. ".\nPasswords marked as secret aren't kept." .. (shortcut and "\n" .. shortcut .. " shows the clipboard history." or "") .. (has_others and others ~= nil and others.uses_x11() and "\nXWayland keeps running for it (about 50 MiB of memory)." or "")
			.. "\nTo turn it off: “Turn off clipboard history”."
	end
	local function commands()
		--: returns(List(palettes.PaletteItem))
		local out = {} --: is(out, List(palettes.PaletteItem))
		local function pause(seconds)
			--: is(seconds, Optional(Number))
			--: returns(Function({}, {}))
			return function()
				history.pause(seconds)
				o.say(pause_text() or "Clipboard history on")
			end
		end
		local is_on = o.switch.is_on()
		if not is_on then
			local on = item("on", "Turn on clipboard history", "remember start enable", function() set_on(true) end)
			on.is_first, on.is_last, on.secondary_text = true, nil, "Clipboard history off"
			out[1] = on
		elseif history.paused() then
			local resume = item("resume", "Resume clipboard history", "pause continue remember", pause(0))
			resume.is_first, resume.is_last, resume.secondary_text = true, nil, (pause_text() or "")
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
			out[#out + 1] = item("others", "Don't remember clipboard items from other apps", "all applications programs system desktop off stop", function() others.set(false) end)
		elseif others then
			out[#out + 1] = item("others", "Remember clipboard items from other apps…", "all applications programs system desktop on", function()
				o.confirm({ question = "Remember clipboard items from other apps?", description = "Everything you copy in any app is saved in the clipboard history, unencrypted. Passwords are left out only if the app marks them as secret." .. (others.needs_x11() and " XWayland also keeps running (about 50 MiB of memory)." or ""),
					yes = "Remember", run = function() others.set(true) end })
			end)
		end
		if is_on then out[#out + 1] = item("off", "Turn off clipboard history", "stop disable remember", function() set_on(false) end) end
		out[#out + 1] = item("settings", "Clipboard settings…", "rules days size programs passwords", o.settings)
		return out
	end

	local function show_history(inside)
		--: is(inside, Optional(ui_windows.WindowContext))
		--: returns()
		local finder = nil --: is(finder, Optional(finders.Finder))
		finder = o.open_list({ title = TITLE, help = "Copied text or file name", nothing = function(words) return words == "" and "No clipboard items yet" or "No clipboard items with “" .. words .. "”" end, ask = function(words, add)
			local all = commands()
			history.find_copies("", function(every)
			for _, one in ipairs(about_programs(every, words)) do all[#all + 1] = one end
			history.find_copies(words, function(found)
				local out = {} --: is(out, List(palettes.PaletteItem))
				-- What is on the shelf comes first.
				local ordered = {} --: is(ordered, List(Copy))
				for _, one in ipairs(found) do if one.is_on_shelf then ordered[#ordered + 1] = one end end
				for _, one in ipairs(found) do if not one.is_on_shelf then ordered[#ordered + 1] = one end end
				for _, one in ipairs(ordered) do
					local first, at = one.formats[1], thing.in_folder(o.reach, M.PLACE, one.name)
					if first and first.media_type == handed.OWN then
						-- A single file looks like itself, and not like a text with its path.
						local _, addresses = handed.read(all_of(first) or "")
						if #addresses == 1 then at = addresses[1] or at end
					end
					out[#out + 1] = { key = one.id, label = one.title, secondary_text = (one.is_on_shelf and "On the shelf · " or "") .. o.time_text(one.copied_at_unix_seconds) .. source_of(one), shortcut_text = nil,
						get_thumbnail = function() return o.small(at) end, run = function()
							local now, offered = finder, offered_of(one)
							picked = { copy = one, offered = offered }
							if now then now.copy(offered) end
							-- Where text can be typed, it's pasted right away. Everywhere else the user decides where it goes.
							if not inside or not inside.input:paste_data_offer(selections.create_local_offer(offered, later)) then o.say("Copied: " .. (formats.line(one.title, 60) or "")) end
						end }
				end
				for _, one in ipairs(all) do
					local is_wanted = true
					for word in words:lower():gmatch("%S+") do is_wanted = is_wanted and (" " .. one.label .. " " .. (one.search_terms or "")):lower():find(" " .. word, 1, true) ~= nil end
					if is_wanted then out[#out + 1] = one end
				end
				add(out)
			end)
			end)
			return nil
		end })
	end

	-- Compositors invalidate what a window knows of the clipboard while another one has the focus, so it can only be read once the list is gone.
	local function when_focused(inside, go_on)
		--: is(inside, ui_windows.WindowContext); is(go_on, Function({}, {}))
		--: returns()
		local last = o.now_ms() + PATIENCE_MS
		local function look()
			if inside.ui.tree_state.is_window_active or o.now_ms() > last then return go_on() end
			o.wake(look, o.now_ms() + 10)
		end
		look()
	end

	local function paste_as(inside)
		--: is(inside, ui_windows.WindowContext)
		--: returns()
		local first = inside.window:get_data_offer("clipboard")
		if not first then return o.say("The clipboard is empty") end
		local types, labels, items = {}, {}, {} --: is(types, List(String)); is(labels, Set(String)); is(items, List(palettes.PaletteItem))
		for type_ in pairs(first.media_types) do types[#types + 1] = type_ end
		table.sort(types)
		for _, type_ in ipairs(formats.select_media_types_to_read(types)) do
			local label = formats.label(type_)
			if not label or labels[label] then continue end
			labels[label] = true
			items[#items + 1] = { key = type_, label = label, search_terms = type_, secondary_text = "", shortcut_text = nil, get_thumbnail = nil, run = function()
				when_focused(inside, function()
					local given = inside.window:get_data_offer("clipboard")
					if not given then return end
					local only = {} --: is(only, Map(String, Boolean))
					if formats.is_text(type_) then for one in pairs(given.media_types) do if formats.is_text(one) then only[one] = true end end else only[type_] = true end
					-- A field takes only text, and the markup is text as well.
					local as_text = type_ == "text/html" and { media_types = { [formats.TEXT] = true }, read = function(_, fn) given.read(type_, fn) end, set_accepted_type = given.set_accepted_type, finish_reading = given.finish_reading } or nil --: is(as_text, Optional(selections.DataOffer))
					local own = { media_types = only, read = given.read, set_accepted_type = given.set_accepted_type, finish_reading = given.finish_reading } --: is(own, selections.DataOffer)
					if not inside.paste_data_offer(own) and not (as_text and inside.paste_data_offer(as_text)) then o.say("Can't paste here as " .. label:lower()) end
				end)
			end }
		end
		if #items == 0 then return o.say("Nothing on the clipboard can be pasted here") end
		o.open_list({ title = "Paste as", help = "Format", nothing = function(words) return "No format with “" .. words .. "”" end, ask = function(words, add)
			local out = {} --: is(out, List(palettes.PaletteItem))
			for _, one in ipairs(items) do if (one.label .. " " .. (one.search_terms or "")):lower():find(words:lower(), 1, true) then out[#out + 1] = one end end
			add(out)
			return nil
		end })
	end

	return { known = copies_of, offered_of = offered_of, is_on = o.switch.is_on, set_on = set_on, clear = clear, introduction = introduction, show = function() show_history(nil) end, tools = { { id = "clipboard_history", run = show_history }, { id = "paste_as", run = paste_as } }, heard = function(offered)
		first_copy, was_put_back = nil, false
		local again = picked and picked.offered == offered and picked.copy or nil
		if again and again.origin == rules.ANOTHER and not (o.others and o.others.is_on()) then
			history.mark_as_current_copy(again)
			return offered
		end
		local path = o.front()
		local place = path and o.place_of(path) or nil
		local given = selections.create_local_offer(offered, later)
		history.record_copy({ types = offered.media_types, types_to_store = offered.media_types_to_store, origin = again and again.origin or rules.THIS, program = again and again.program, is_guess = again ~= nil and again.is_guess, is_encrypted = place ~= nil and place.is_encrypted == true, is_removable = place ~= nil and place.is_removable == true, read = function(type_, fn)
			if type_ == formats.TEXT then selections.read_text(given, fn) else given.read(type_, fn) end
		end })
		return is_watching and system_clipboard.with_marker_type(offered, o.mark) or offered
	end, watch = function(desktop, is_start)
		--: is(is_start, Boolean)
		is_watching = true
		local is_first = not is_start
		desktop.follow(function(change)
			changed = changed + 1
			local mine, given = changed, change.clipboard_content
			if is_first then
				is_first = false
				return
			end
			if given then
				if given.media_types[o.mark] then return end
				first_copy, was_put_back = nil, false
				local types = {} --: is(types, List(String))
				for type_ in pairs(given.media_types) do types[#types + 1] = type_ end
				table.sort(types)
				local function heard(program, is_guess)
					--: is(program, Optional(String)); is(is_guess, Boolean)
					--: returns()
					-- What has been replaced since then can't be read anymore.
					if mine ~= changed then return end
					history.record_copy({ types = types, types_to_store = nil, origin = rules.ANOTHER, program = program, is_guess = is_guess, is_encrypted = false, is_removable = false, read = function(type_, fn)
						if type_ == formats.TEXT then selections.read_text(given, fn) else given.read(type_, fn) end
					end })
				end
				-- While these copies aren't remembered, nobody has to be asked.
				if not (o.switch.is_on() and o.others and o.others.is_on()) then return heard(nil, false) end
				return change.find_program(heard)
			end
			if was_put_back or not o.switch.is_on() then return end
			o.wake(function()
				local copy = history.get_current_copy() or first_copy
				if mine ~= changed or not copy or not o.switch.is_on() then return end
				was_put_back = true
				desktop.offer(system_clipboard.with_marker_type(offered_of(copy), o.mark))
				history.mark_as_current_copy(copy)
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
		local out = { { id = "delete_copy", required_parameters = {}, run = function(_, context)
			history.hide(copies, true, function(why)
				if why then done(nil, "Can't delete: " .. why) else
					local function hide(is_hidden)
						--: is(is_hidden, Boolean)
						--: returns(Function({ Function({ Optional(String) }, {}) }, {}))
						return function(told) history.hide(copies, is_hidden, function(trouble) told(trouble) end) end
					end
					done({ text = "delete " .. called(copies), back = hide(false), forth = hide(true) }, "")
				end
				context.finish()
			end)
		end }, { id = "erase_copy", required_parameters = {}, run = function(_, context)
			erase(copies, o.say)
			context.finish()
		end } } --: is(out, List(invoking.Action))
		if others and id and not others.leaves_out(id) then
			out[3] = { id = "leave_out_program", required_parameters = {}, run = function(_, context)
				leave_out(id, copies[1] ~= nil and copies[1].is_guess)
				context.finish()
			end }
		end
		return out
	end, restore = function(when_used)
		o.wake(function()
			when_used(function(win)
				-- Its own clipboard says nothing before it has the focus, and with a key or a press it has.
				if win:get_data_offer("clipboard") then return end
				local copy = first_copy
				if not copy or history.get_current_copy() or is_watching or not o.switch.is_on() then return end
				win:set_data_source("clipboard", offered_of(copy))
				history.mark_as_current_copy(copy)
			end)
		end, o.now_ms() + EMPTY_MS)
		history.find_previous_session_copy(function(copy) first_copy = copy end)
	end }
end

return M

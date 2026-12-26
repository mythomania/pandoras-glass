-- Finding and doing, by typing: the palette over what can be done with the thing that somebody comes from, over what was open, and over all that is in the places that they have opened. It's a
-- window of its own above the others, and goes away when something is picked.
--
--   finder.open(options) -> Finder, or nil and why. options:
--     words: what is typed there already. quit(): ends the program
--     list: a Listed: shows this list instead, which searches by itself. nil: files and actions
--     wants: "all"; or "folder": one is to be picked, and nothing else is there. actions(): what can be done, of the thing it was called from. recent(): what was open, the last first
--     look: as everything.looking has it. complete(path, told): what begins with that path. home: the path of one's own folder. at_home: its address
--     open(at, name), new_text(name). picked(at): only for "folder"; nil: none
--     take(given, is_read): it's to go away once that was read, as it's given to this window. small(at): how something looks. closed(lost)
--   Finder: close(). copy(offered): to the clipboard; also while one of its items runs
local bindings = require("ui.bindings")
local controls = require("ui.control")
local edged = require("ui.edged")
local elements = require("ui.elements")
local keeping = require("ui.kept")
local looking = require("everything.looking")
local seens = require("everything.seen")
local paints = require("draw.paint")
local palettes = require("ui.palette")
local results = require("results")
local selections = require("window.selections")
local shown = require("ui.shown")
local ui_windows = require("ui.window")

local M = {}

--: Known = { at = String, name = String, is_folder = Boolean, note = String }
-- title: of the window. help: what can be typed. nothing(words): said if there is nothing. ask: as of ui.palette
--: Listed = { title = String, help = String, nothing = Function({ String }, { String }), ask = palettes.Ask }
--: Options = { list = Optional(Listed), wants = String, words = String, quit = Function({}, {}), actions = Function({}, { List(palettes.Item) }), recent = Function({}, { List(Known) }), look = looking.Look, complete = Function({ String, Function({ List(Known) }, {}) }, {}), at_home = String, open = Function({ String, String }, {}), new_text = Function({ String }, {}), picked = Function({ Optional(String) }, {}), small = Function({ String }, { Optional(palettes.Small) }),
--:   seen = Function({}, { seens.Seen }), blurs = Function({ Boolean }, {}), blank = paints.Image, bindings = bindings.Bound, windows = ui_windows.Windows, person = elements.Person, now_ms = Function({}, { Number }), log = Function({ String }, {}), takes = Function({ selections.Given }, { Optional(String) }), take = Function({ selections.Given, Function({}, {}) }, {}), closed = Function({ Optional(String) }, {}) }
--: Finder = { words = Function({}, { Optional(String) }), close = Function({}, {}), copy = Function({ selections.Offered }, {}) }

local WIDE, HIGH = 620, 440

-- Of what can be done only the beginnings of words count, so that “move” isn't “Remove”.
local function begins(text, words)
	--: is(text, String)
	--: is(words, String)
	text = " " .. text:lower()
	for word in words:lower():gmatch("%S+") do if not text:find(" " .. word, 1, true) then return false end end
	return true
end
--: is_function(begins, { String, String }, { Boolean })
local function matches(text, words)
	--: is(text, String)
	--: is(words, String)
	text = text:lower()
	for word in words:lower():gmatch("%S+") do if not text:find(word, 1, true) then return false end end
	return true
end
--: is_function(matches, { String, String }, { Boolean })

function M.open(o)
	--: is(o, Options)
	local kept, opened, is_over, wants_folder = keeping.new(nil), nil, false, o.wants == "folder"
	--: is(opened, Optional(ui_windows.Opened))
	local function finish(at)
		--: is(at, Optional(String))
		if is_over then return end
		is_over = true
		if opened then opened.close() end
		if wants_folder then o.picked(at) end
	end
	local function item_of(one, is_first)
		--: is(one, Known)
		--: is(is_first, Boolean)
		return { is_first = is_first, key = one.at, label = one.name, note = one.note, hint = nil, small = function() return o.small(one.at) end, run = function()
			if wants_folder then return o.picked(one.at) end
			o.open(one.at, one.name)
		end }
	end
	--: is_function(item_of, { Known, Boolean }, { palettes.Item })
	local list = o.list
	local title = list and list.title or wants_folder and "Choose a folder" or "Search files and actions"
	local palette = palettes.new({ kept = kept, now_ms = o.now_ms, label = title, help = list and list.help or wants_folder and "Folder name, or a path such as ~/Documents" or "File name, text, action, or a path such as ~/Documents", look = function() return o.seen().palette end, blank = o.blank, close = function()
		-- What was picked says so itself.
		is_over = true
		local window = opened
		if window then
			window.pass_on()
			window.close()
		end
	end, nothing = function(words) return list and list.nothing(words) or words == "" and "No recent items" or "No results for “" .. words .. "”" end, ask = function(words, add)
		if list then return list.ask(words, add) end
		if words:find("^[~/]") then
			o.complete(words, function(all)
				local out = {} --: is(out, List(palettes.Item))
				for _, one in ipairs(all) do if one.is_folder or not wants_folder then out[#out + 1] = item_of(one, true) end end
				add(out)
			end)
			return nil
		end
		local out = {} --: is(out, List(palettes.Item))
		local last = {} --: is(last, List(palettes.Item))
		if not wants_folder then for _, one in ipairs(o.actions()) do if begins(one.label .. " " .. (one.words or ""), words) then
			if one.is_last and words == "" then last[#last + 1] = one
			else
				one.is_first = true
				out[#out + 1] = one
			end
		end end end
		for _, one in ipairs(o.recent()) do if matches(one.name, words) and (one.is_folder or not wants_folder) then out[#out + 1] = item_of(one, true) end end
		if begins("Home folder", words) then out[#out + 1] = item_of({ at = o.at_home, name = "Home folder", is_folder = true, note = "" }, true) end
		for _, one in ipairs(last) do out[#out + 1] = one end
		add(out)
		if not words:find("%S") then return nil end
		local running = nil --: is(running, Optional(results.Running))
		running = o.look(words, function(found)
			local more = {} --: is(more, List(palettes.Item))
			for _, one in ipairs(found) do
				local is_folder = one.thing.type == "folders.folder.Subfolder"
				if is_folder or not wants_folder then more[#more + 1] = item_of({ at = one.thing.at, name = one.thing.name, is_folder = is_folder, note = one.line or table.concat(one.places, " / ") }, matches(one.thing.name, words)) end
			end
			add(more)
		end, function()
			if wants_folder then return end
			local name = words:match("^%s*(.-)%s*$") or words
			add({ { key = "new text", label = "New text file “" .. name .. "”", note = "", hint = nil, small = nil, run = function() o.new_text(name) end } })
		end)
		return running
	end })
	if o.words ~= "" then palette.set_text(o.words) end
	local commands = palette.commands()
	commands.quit = bindings.does(o.quit)
	commands["palette close"] = bindings.does(function() finish(nil) end)
	local window, why = o.windows:open({ title = title, person = o.person, kept = kept, bare = true, floats = true, size = function() return WIDE, HIGH end, min_w = 240, min_h = 160,
		edge = edged(function()
			local seen = o.seen()
			return seen.line, seen.round.window
		end), behind = function(can, is_free)
			o.blurs(can)
			if not o.seen().blurs.finder then return nil end
			return is_free and o.seen().round.window or 0
		end, frame = function(root) return root end, paused = function() end, log = o.log, root = shown.new({ person = o.person, kept = kept, page = palette.page, pictures = palette.pictures }),
		passing = { lifted = function() return nil, nil end, copied = function() return nil end, takes = function(given) return not list and o.takes(given) or nil end, over = function() end, take = function(given)
			o.take(given, function() finish(nil) end)
		end },
		with = function(inside)
			commands["put beside"] = { run = function()
				local given = inside.win:given("clipboard")
				if not given or wants_folder or list or selections.text_type(given.types) or not o.takes(given) then return false end
				o.take(given, function() finish(nil) end)
				return true
			end }
			return { event = function(e)
				if e.type ~= "key" then return false end
				local name = bindings.of_key({ key = e.key, text = e.text, shift = e.shift, ctrl = e.ctrl, alt = e.alt, super = e.super, again = e["repeat"] or false, time = e.time })
				return name ~= nil and bindings.run(o.bindings, commands, "palette", name, true, { x = nil, y = nil, is_held = false, on = nil })
			end, after = function() end, show = function() end, is_drawn = function() return true end, next_ms = function() return nil end, close = function() end, field = function() return nil, 0, 0, nil end }
		end, closed = function(lost)
			palette.stop()
			-- It was closed from outside.
			if not is_over and wants_folder then o.picked(nil) end
			is_over = true
			o.closed(lost)
		end })
	if not window then return nil, why end
	opened = window
	return { copy = window.copy, close = function() finish(nil) end, words = function()
		if is_over or list or wants_folder then return nil end
		return palette.text()
	end }, nil
end
--: is_function(M.open, { Options }, { Optional(Finder), Optional(String) })

return M

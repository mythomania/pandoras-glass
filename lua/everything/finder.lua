-- The command palette: searches the actions of the current thing, recently opened things, and the files in recently opened folders. It's shown above the windows, and closes when
-- something is picked.
--
--   finder.open(options) -> Finder, or nil and why. options:
--     show: everything.presentation's open_palette. words: the initial text. quit(): ends the program; nil: that can't be done here
--     list: a Listed: shows this list instead, which does its own searching. nil: files and actions
--     wants: "all"; or "folder": only for choosing a folder. actions(): the actions of the thing it was opened from. recent(): recently opened things, the latest first
--     look: as in everything.looking. complete(path, told): the paths that begin with this one; nil: files have no paths here. home: the folder to begin with, such as the user's home folder
--     open(at, name). new_text(name): creates a text file; nil: that can't be done here. picked(at): only for "folder"; nil: canceled
--     take(given, is_read): something was pasted into this window. It closes once is_read is called. small(at): the preview of a thing. closed(lost)
--   Finder: close(). copy(offered): to the clipboard; also works while one of its items runs
local bindings = require("ui.bindings")
local keeping = require("ui.kept")
local looking = require("everything.looking")
local seens = require("everything.seen")
local paints = require("draw.paint")
local presentations = require("everything.presentation")
local palettes = require("ui.palette")
local results = require("results")
local selections = require("window.selections")
local texts = require("unicode.texts")

local M = {}

--: Known = { at = String, name = String, is_folder = Boolean, note = String }
-- title: of the window. help: what can be typed. nothing(words): said if there is nothing. ask: as of ui.palette
--: Listed = { title = String, help = String, nothing = Function({ String }, { String }), ask = palettes.Ask }
--: Options = { list = Optional(Listed), wants = String, words = String, show = Function({ presentations.PaletteOptions }, { Optional(presentations.PaletteWindow), Optional(String) }), quit = Optional(Function({}, {})), actions = Function({}, { List(palettes.Item) }), recent = Function({}, { List(Known) }), look = looking.Look, complete = Optional(Function({ String, Function({ List(Known) }, {}) }, {})), home = Known, open = Function({ String, String }, {}), new_text = Optional(Function({ String }, {})), picked = Function({ Optional(String) }, {}), small = Function({ String }, { Optional(palettes.Small) }),
--:   seen = Function({}, { seens.Seen }), blank = paints.Image, now_ms = Function({}, { Number }), takes = Function({ selections.Given }, { Optional(String) }), take = Function({ selections.Given, Function({}, {}) }, {}), closed = Function({ Optional(String) }, {}) }
--: Finder = { words = Function({}, { Optional(String) }), close = Function({}, {}), copy = Function({ selections.Offered }, {}) }

-- Actions are only matched from the start of their words, so that “move” doesn't find “Remove”.
local function begins(text, words)
	--: is(text, String)
	--: is(words, String)
	text = " " .. texts.fold(text)
	for word in texts.fold(words):gmatch("%S+") do if not text:find(" " .. word, 1, true) then return false end end
	return true
end
--: is_function(begins, { String, String }, { Boolean })
local function matches(text, words)
	--: is(text, String)
	--: is(words, String)
	text = texts.fold(text)
	for word in texts.fold(words):gmatch("%S+") do if not text:find(word, 1, true) then return false end end
	return true
end
--: is_function(matches, { String, String }, { Boolean })
M.matches = matches

function M.open(o)
	--: is(o, Options)
	local kept, opened, is_over, wants_folder, is_searching = keeping.new(nil), nil, false, o.wants == "folder", false --: is(is_searching, Boolean)
	--: is(opened, Optional(presentations.PaletteWindow))
	-- Once the user has asked for contents, all searches until the palette closes include them.
	local reads_all, again = false, nil --: is(reads_all, Boolean); is(again, Optional(Function({}, {})))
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
	local palette = palettes.new({ kept = kept, now_ms = o.now_ms, label = title, help = list and list.help or (wants_folder and "Folder name" or o.complete and "File name, text, action, camera:, taken: or prompt:" or "File name, text or action") .. (o.complete and ", or a path such as ~/Documents" or ""), look = function() return o.seen().palette end, blank = o.blank, close = function()
		-- `picked` or `open` has been called already.
		is_over = true
		local window = opened
		if window then
			window.pass_on()
			window.close()
		end
	end, nothing = function(words) return list and list.nothing(words) or words == "" and "No recent items" or is_searching and "Searching…" or "No results for “" .. words .. "”" end, ask = function(words, add)
		if list then return list.ask(words, add) end
		local complete = o.complete
		if complete and words:find("^[~/]") then
			complete(words, function(all)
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
		if begins(o.home.name, words) then out[#out + 1] = item_of(o.home, true) end
		for _, one in ipairs(last) do out[#out + 1] = one end
		is_searching = words:find("%S") ~= nil
		if #out > 0 or not is_searching then add(out) end
		if not is_searching then return nil end
		local running = nil --: is(running, Optional(results.Running))
		running = o.look(words, function(found)
			local more = {} --: is(more, List(palettes.Item))
			for _, one in ipairs(found) do
				local is_folder = one.thing.type == "folders.folder.Subfolder"
				if is_folder or not wants_folder then
					local item = item_of({ at = one.thing.at, name = one.thing.name, is_folder = is_folder, note = one.line or table.concat(one.places, " / ") }, false)
					item.rank = one.rank
					more[#more + 1] = item
				end
			end
			if #more > 0 or #found == 0 then add(more) end
		end, function(is_left_out)
			local new_text, name = o.new_text, words:match("^%s*(.-)%s*$") or words
			is_searching = false
			if wants_folder then return add({}) end
			if is_left_out then
				add({ { is_offer = true, stays = true, key = "contents", label = "Search file contents for “" .. name .. "”", note = "", hint = nil, small = nil, run = function()
					reads_all = true
					if again then again() end
				end } })
			end
			if not new_text then return add({}) end
			add({ { is_offer = true, key = "new text", label = "New text file “" .. name .. "”", note = "", hint = nil, small = nil, run = function() new_text(name) end } })
		end, wants_folder and "names" or reads_all and "all" or "indexed")
		return running
	end })
	again = palette.again
	if o.words ~= "" then palette.set_text(o.words) end
	local commands = palette.commands()
	local quit = o.quit
	if quit then commands.quit = bindings.does(quit) end
	commands["palette close"] = bindings.does(function() finish(nil) end)
	local window, why = o.show({ title = title, kept = kept, page = palette.page, pictures = palette.pictures, commands = commands, seen = o.seen, takes = function(given)
		return not (wants_folder or list) and o.takes(given) or nil
	end, take = function(given)
		o.take(given, function() finish(nil) end)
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

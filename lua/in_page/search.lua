-- The search window of a page (everything.finder), and what is searched in it: actions, open windows, what was open before, and what only the computer can search (everything.search).
--
--   search.new(options) -> { find, set_there }
--     find(from, got, list, into): opens it. from: the window it's for. got(address): a folder is wanted. list: only what is in it. into(address): what is picked is given to this instead of being opened
--     set_there(search): the computer's, once it's known; until then, only what the page has itself is searched
--     options: windows(): the open ones, the last used last. recent(): addresses, the last used first. begins: the address that the page began with
--       known(at): what the page knows about it. small_of(at): its small version. go(at, from): opens it; from: the window that the search was opened for, where a folder can go on
--       look: in_page.look_here's. show: opens a palette. seen, blank, now_ms, wake, log: as elsewhere in the page
local finders = require("everything.finder")
local look_here = require("in_page.look_here")
local paints = require("draw.paint")
local palettes = require("ui.palette")
local presentations = require("everything.presentation")
local recently_closed = require("everything.recently_closed")
local results = require("results")
local searches = require("everything.search")
local seens = require("everything.seen")
local shipped = require("everything.shipped")
local sources = require("everything.sources")
local thing_windows = require("everything.thing_window")

local M = {}

--: local Own = thing_windows.Own
--: Found = { at = String, name = String, is_folder = Boolean, note = String }
--: Options = { windows = Function({}, { List(Own) }), recent = Function({}, { List(String) }), closed = recently_closed.Closed, reopen = Function({ recently_closed.Entry }, {}), unix_time = Function({}, { Number }), begins = String, known = Function({ String }, { Found }), small_of = Function({ String }, { Optional(palettes.Small) }), go = Function({ String, Optional(Own) }, {}), look = look_here.Look, show = Function({ presentations.PaletteOptions }, { Optional(presentations.PaletteWindow), Optional(String) }), seen = Function({}, { seens.Seen }), blank = paints.Image, now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), log = Function({ String }, {}) }
--: Search = { find = Function({ Optional(Own), Optional(Function({ Optional(String) }, {})), Optional(finders.Listed), Optional(Function({ String }, {})) }, {}), set_there = Function({ searches.Search }, {}) }

function M.new(o)
	--: is(o, Options)
	local search, finder = nil, nil --: is(search, Optional(searches.Search)); is(finder, Optional(finders.Finder))
	-- As everything.looking does on the computer. ended(whether there are contents that "all" would search besides)
	local function look_for(words, add, ended, reads)
		--: is(words, String); is(add, Function({ List(searches.Match) }, {})); is(ended, Function({ Boolean }, {})); is(reads, String)
		local steps = results.steps()
		local function hear(result)
			--: is(result, results.Result(results.Part(searches.Match)))
			if result.is ~= "done" then return ended(false) end
			local is_left_out, list_more = false, result.value.list_more
			add(result.value.items)
			if list_more then return steps.now(list_more(hear)) end
			for _, loss in ipairs(result.value.losses) do is_left_out = is_left_out or loss.what == "contents" end
			ended(is_left_out)
		end
		--: is(hear, results.Told(results.Part(searches.Match)))
		if search then steps.now(search.find({ words = words, reads = reads }, hear)) else ended(false) end
		return steps.running
	end
	--: is_function(look_for, { String, Function({ List(searches.Match) }, {}), Function({ Boolean }, {}), String }, { results.Running })

	-- Asks a source of the search window that only the computer has.
	local function ask_there(source, words, copy, add, ended)
		--: is(source, String); is(words, String); is(copy, Function({ String }, {})); is(add, Function({ List(sources.Entry) }, {})); is(ended, Function({ Optional(String) }, {}))
		local there = search
		if not there or not words:find("%S") then
			ended(nil)
			return nil
		end
		local steps = results.steps()
		local function hear(result)
			--: is(result, results.Result(results.Part(searches.Row)))
			if result.is ~= "done" then return ended(results.why(result)) end
			local rows, list_more = {}, result.value.list_more --: is(rows, List(sources.Entry))
			for _, row in ipairs(result.value.items) do
				local opens, copies, small = row.opens, row.copies, nil --: is(small, Optional(Function({}, { Optional(palettes.Small) })))
				if opens then small = function() return o.small_of(opens) end end
				-- A note is the file it opens, so it and that file among the files are one row: here a file is known by its address.
				rows[#rows + 1] = { fit = row.fit, item = { key = source == "notes" and opens or row.key, label = row.label, note = row.note, is_first = row.is_first or nil, small = small, run = function()
					if opens then o.go(opens) elseif copies then copy(copies) end
				end } }
			end
			if #rows > 0 then add(rows) end
			if list_more then steps.now(list_more(hear)) else ended(nil) end
		end
		--: is(hear, results.Told(results.Part(searches.Row)))
		steps.now(there.ask({ source = source, words = words }, hear))
		return steps.running
	end
	--: is_function(ask_there, { String, String, Function({ String }, {}), Function({ List(sources.Entry) }, {}), Function({ Optional(String) }, {}) }, { Optional(results.Running) })

	-- got(address): a folder is wanted. list: only what is in it.
	local function find(from, got, list, into)
		--: is(from, Optional(Own)); is(got, Optional(Function({ Optional(String) }, {}))); is(list, Optional(finders.Listed)); is(into, Optional(Function({ String }, {})))
		-- Opens what was picked.
		local function go(at)
			--: is(at, String)
			if into then into(at) else o.go(at, not list and from or nil) end
		end
		if finder then finder.close() end
		local function item_of(one, is_first)
			--: is(one, Found); is(is_first, Boolean)
			return { is_first = is_first, key = one.at, label = one.name, note = one.note, small = function() return o.small_of(one.at) end, run = function()
				if got then got(one.at) else go(one.at) end
			end }
		end
		--: is_function(item_of, { Found, Boolean }, { palettes.Item })
		-- As everything.program has them on the computer.
		local searched = {} --: is(searched, List(sources.Source))
		local function add_source(id, is_at_once, begin)
			--: is(id, String); is(is_at_once, Boolean); is(begin, Function({ sources.Tools }, { sources.Ask }))
			local said = shipped.sources[id]
			searched[#searched + 1] = { id = id, label = said and said.label or id, scope = said and said.scope or {}, asked = "always", is_at_once = is_at_once, open = function(tools) return { ask = begin(tools) }, nil end }
		end
		if not got then
			add_source("actions", true, function() return function(typed, add, ended)
				local out = {} --: is(out, List(sources.Entry))
				local function offer(one)
					--: is(one, palettes.Item)
					if not finders.begins(one.label .. " " .. (one.words or ""), typed) then return end
					if typed == "" then one.is_first = not one.is_last else one.is_last = nil end
					out[#out + 1] = { item = one }
				end
				for _, one in ipairs(from and from.actions() or {}) do offer(one) end
				if o.look.has_any() then offer({ key = "do reset_look", label = "Reset appearance in this browser", words = "look colors dark light opacity sort default", note = "", run = o.look.reset }) end
				add(out)
				ended(nil)
				return nil
			end end)
			add_source("windows", true, function() return function(typed, add, ended)
				local out = {} --: is(out, List(sources.Entry))
				local windows = o.windows()
				for i = #windows, 1, -1 do
					local own = windows[i]
					if own and typed:find("%S") and own ~= from and finders.matches(own.thing.name, typed) then
						local at, name = own.thing.at, own.thing.name
						local note = o.known(at).note
						out[#out + 1] = { item = { key = at, label = name, note = (note ~= "" and note .. " · " or "") .. "Open window" .. (own.is_unsaved() and " · Unsaved" or ""), run = function() o.go(at) end } }
					end
				end
				add(out)
				ended(nil)
				return nil
			end end)
			add_source("closed", true, function() return function(typed, add, ended)
				local out = {} --: is(out, List(sources.Entry))
				for i, one in ipairs(o.closed.all()) do
					if finders.matches(one.name, typed) then
						local note = o.known(one.at).note
						out[#out + 1] = { item = { key = "closed " .. i, label = one.name, note = (note ~= "" and note .. " · " or "") .. "Closed " .. recently_closed.since(one, o.unix_time()), small = function() return o.small_of(one.at) end, run = function() o.reopen(one) end } }
					end
				end
				add(out)
				ended(nil)
				return nil
			end end)
		end
		add_source("recent", true, function() return function(typed, add, ended)
			local out, is_in = {}, {} --: is(out, List(sources.Entry)); is(is_in, Set(String))
			local function offer(at)
				--: is(at, String)
				local one = o.known(at)
				if is_in[at] or not finders.matches(one.name, typed) or got and not one.is_folder then return end
				is_in[at] = true
				out[#out + 1] = { item = item_of(one, typed == "") }
			end
			for _, at in ipairs(o.recent()) do offer(at) end
			local home = o.known(o.begins)
			if finders.begins(home.name, typed) then out[#out + 1] = { item = item_of(home, typed == "") } end
			add(out)
			ended(nil)
			return nil
		end end)
		-- Once somebody has asked for contents, all searches until this closes include them.
		local reads_all = false
		add_source("files", false, function() return function(typed, add, ended, again)
			if not typed:find("%S") then
				ended(nil)
				return nil
			end
			return look_for(typed, function(found)
				local out = {} --: is(out, List(sources.Entry))
				for _, one in ipairs(found) do
					if one.is_folder or not got then
						out[#out + 1] = { item = item_of({ at = one.at, name = one.name, is_folder = one.is_folder, note = table.concat(one.places, " / ") .. (one.line and " · " .. one.line or "") }, false), fit = one.rank >= 4 and one.rank or nil }
					end
				end
				add(out)
			end, function(is_left_out)
				if is_left_out and not got then
					add({ { item = { is_offer = true, stays = true, key = "contents", label = "Search file contents for “" .. (typed:match("^%s*(.-)%s*$") or typed) .. "”", note = "", run = function()
						reads_all = true
						again()
					end } } })
				end
				ended(nil)
			end, got and "names" or reads_all and "all" or "indexed")
		end end)
		for _, id in ipairs(search and not got and search.sources or {}) do
			add_source(id, false, function(tools) return function(typed, add, ended) return ask_there(id, typed, tools.copy, add, ended) end end)
		end
		local mine, why = finders.open({ list = list, show = o.show, wants = got and "folder" or "all", words = "", sources = searched, open = go, picked = function(at) if got then got(at) end end, small = o.small_of,
			seen = o.seen, blank = o.blank, now_ms = o.now_ms, wake = o.wake, takes = function() return nil end, take = function() end, closed = function() finder = nil end })
		if not mine then o.log(why or "") end
		finder = mine
	end
	--: is_function(find, { Optional(Own), Optional(Function({ Optional(String) }, {})), Optional(finders.Listed), Optional(Function({ String }, {})) }, {})

	return { find = find, set_there = function(there) search = there end }
end
--: is_function(M.new, { Options }, { Search })

return M

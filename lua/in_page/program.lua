-- The program in a browser: the windows of things (everything.thing_window), shown by page/everything/page_presentation.js. What things are, and what can be seen of them, comes from the computer; everything else is done here.
-- page/everything/start.js starts it, and hands it what is still written in JavaScript.
--
-- The address of the page says which window is active: after "?" is the address of its thing, as web.reaching has it. So each has a link of its own, and the browser goes back and forth between them.
-- What belongs only to the UI, such as how far somebody has scrolled, is kept for each thing, also after its window was closed.
local arounds = require("everything.around")
local arranging = require("everything.arranging")
local bindings = require("ui.bindings")
local browsers = require("web.browser")
local carried = require("web.carried")
local described = require("web.described")
local doing = require("everything.doing")
local fields = require("ui.field")
local file_carried = require("files.file_carried")
local file_types = require("files.file_types")
local files = require("files.file")
local files_there = require("everything.files_there")
local finders = require("everything.finder")
local folder_types = require("folders.folder_types")
local following = require("everything.following")
local handed = require("everything.handed")
local in_page = require("in_page.parts")
local json = require("web.json")
local links = require("everything.links")
local look_here = require("in_page.look_here")
local looking = require("everything.look_layers")
local looks = require("ui.looks")
local offering = require("in_page.offering")
local offered = require("everything.offered")
local palettes = require("ui.palette")
local page_presentations = require("in_page.presentation")
local page_reach = require("in_page.reach")
local pasting = require("everything.pasting")
local results = require("results")
local search_carried = require("everything.search_carried")
local searches = require("everything.search")
local selections = require("window.selections")
local shipped = require("everything.shipped")
local slots = require("actions.slots")
local smalls_of = require("everything.smalls")
local sources = require("everything.sources")
local symbols = require("everything.symbols")
local text = require("everything.ways.text")
local texts = require("unicode.texts")
local thing = require("everything.thing")
local thing_windows = require("everything.thing_window")
local unsaved_texts = require("in_page.unsaved")
local usages = require("actions.usage")
local views = require("in_page.views")
local values = require("web.values")
local way = require("everything.way")

--: local Json = json.Json
--: local Own = thing_windows.Own
--: local Thing = thing.Thing
--: local Above = in_page.Above
--: local Parts = in_page.Parts

-- How large thumbnails are (device pixels), and how many windows there are at most where only one is seen at a time.
local SMALL, MOST_HIDDEN = 320, 8
-- How long after typing it's kept, and how long an error stays (ms).
local KEEP_MS, ERROR_MS = 300, 5000
-- So many links are followed one after the other, as they can lead to each other.
local MOST_LINKS = 10
-- Where the computer gives out the folder that is shared, what does things with its files, and what was moved to the trash from here (everything.web_page).
local SHARED, REMOTE_FILES, REMOVED = "shared", "files", "removed"

-- What the computer says in the page. look: the appearance settings of the computer, as JSON (everything.web_page). begins: the address of what the page shows if its own says nothing. name: what the outermost folder is called.
-- can_change: this device can change files; can_arrange: also add, move and remove them. has_models: the computer draws 3D models.
--: First = { look = Optional(String), begins = String, name = String, can_change = Boolean, can_arrange = Boolean, has_models = Boolean }

--: Open = { id = String, own = Own }
--: Found = { at = String, name = String, is_folder = Boolean, note = String }

local function field_of(value, name)
	--: is(value, Optional(Json))
	if type(value) == "table" and value.is == "object" then return value.fields[name] end
	return nil
end
--: is_function(field_of, { Optional(Json), String }, { Optional(Json) })
local function text_in(value, name)
	local one = field_of(value, name)
	return type(one) == "string" and one or nil
end
--: is_function(text_in, { Optional(Json), String }, { Optional(String) })
local function texts_in(value, name)
	local all, out = field_of(value, name), {} --: is(out, List(String))
	if type(all) ~= "table" or all.is ~= "list" then return out end
	for _, one in ipairs(all.items) do if type(one) == "string" then out[#out + 1] = one end end
	return out
end
--: is_function(texts_in, { Optional(Json), String }, { List(String) })

local function first_of(browser)
	--: is(browser, browsers.Window)
	local node = browser.document.querySelector('head > script[type="application/json"]')
	local said = json.read(node and node.textContent or "{}")
	return { look = text_in(said, "look"), begins = text_in(said, "begins") or SHARED, name = text_in(said, "name") or "", can_change = field_of(said, "can_change") == true, can_arrange = field_of(said, "can_arrange") == true,
		has_models = field_of(said, "has_models") == true }
end
--: is_function(first_of, { browsers.Window }, { First })

-- Each function has one time; another one replaces it, and none takes it away.
local function waking(browser)
	--: is(browser, browsers.Window)
	local timers = {} --: is(timers, Map(Function({}, {}), browsers.Timer))
	return function(act, time)
		--: is(act, Function({}, {}))
		browser.clearTimeout(timers[act])
		timers[act] = nil
		if not time then return end
		timers[act] = browser.setTimeout(function()
			timers[act] = nil
			act()
		end, time - browser.performance.now())
	end
end
--: is_function(waking, { browsers.Window }, { Function({ Function({}, {}), Optional(Number) }, {}) })

-- As words.of in lua/everything/words.lua, in the browser's language.
local function writing(browser)
	--: is(browser, browsers.Window)
	local bytes, units = {}, { "byte", "kilobyte", "megabyte", "gigabyte", "terabyte" } --: is(bytes, List(browsers.Format))
	for i, unit in ipairs(units) do
		bytes[i] = browser.Intl.NumberFormat.new(nil, { style = "unit", unit = unit, unitDisplay = i == 1 and "long" or "short", maximumFractionDigits = i == 1 and 0 or 1 })
	end
	local numbers, times = browser.Intl.NumberFormat.new(), browser.Intl.DateTimeFormat.new(nil, { dateStyle = "medium", timeStyle = "short" })
	return function(name, value)
		--: is(name, String); is(value, Optional(Json))
		if type(value) == "string" then return value end
		if type(value) ~= "number" then return nil end
		if name:find("_unix_seconds$") then return times.format(value * 1000) end
		if not name:find("_bytes$") then return numbers.format(value) end
		local step = 1
		while step < #bytes and value >= 1000 ^ step do step = step + 1 end
		local unit = bytes[step]
		return unit and unit.format(value / 1000 ^ (step - 1))
	end
end
--: is_function(writing, { browsers.Window }, { arranging.Written })

local function two(number) return (number < 10 and "0" or "") .. number end
--: is_function(two, { Number }, { String })

return function(browser, parts)
	--: is(browser, browsers.Window); is(parts, Parts)
	local document, location, history, storage = browser.document, browser.location, browser.history, browser.sessionStorage
	local first = first_of(browser)
	local side = parts.side()
	local function log(message)
		--: is(message, String)
		browser.console.warn(message)
	end
	local function now_ms() return browser.performance.now() end
	local wake = waking(browser)

	local types = described.with({}, { folder_types, file_types })
	local reach = page_reach.new(side, types)
	local follow = following.new({ reach = reach, path_of = function() return nil end, now_ms = now_ms, wake = wake })

	local blank = parts.picture_of('<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>', 1, 1)

	-- Where the address leads that is written in the thing at `from`. What begins at the root does so at what is shared.
	local function linked(from, address)
		--: is(from, String); is(address, String)
		local names, is_rooted = links.names(address)
		local at = is_rooted and first.begins or thing.place_of(from) --: is(at, Optional(String))
		for _, one in ipairs(names or {}) do
			if not at then break end
			if one == ".." then at = thing.place_of(at) else at = thing.in_folder(reach, at, one) end
		end
		return names and at or nil
	end
	--: is_function(linked, { String, String }, { Optional(String) })
	local file_kind = file_carried.File(side)
	local function file_of(part)
		--: is(part, Thing)
		return file_kind.read({ is = "object", fields = part.value })
	end
	--: is_function(file_of, { Thing }, { files.File })

	-- Look ---------------------------------------------------------------------------------------------------------------

	-- On a desktop, whether anything is blurred is also up to the desktop, which a page doesn't know. So it only blurs if the settings say so.
	shipped.look.all.blur = false
	local look, computer = looking.new(shipped.look), looking.empty()
	local own_look = first.look
	if own_look then
		local faults = {} --: is(faults, List(String))
		local read, why = attempt(function() return looking.read(values.fields(json.read(own_look)), faults) end)
		if read then computer = read else log("Can't read the settings, so the usual appearance is shown. " .. (why or "")) end
		if #faults > 0 then log("Ignored in the settings: " .. table.concat(faults, "; ")) end
	end
	-- All browsers can.
	look.blurs(true)
	local seen = look.seen
	-- What is behind the windows, and what a page of one is on. A look can be transparent, for the desktop behind a window; here it's this.
	local function dress()
		local style = document.documentElement.style
		style.background = looks.hex(0xff000000 + seen(nil, nil).colors.fill % 2 ^ 24)
		style.colorScheme = look.is_dark() and "dark" or "light"
	end
	local is_dark = browser.matchMedia("(prefers-color-scheme: dark)")
	look.by_desktop(is_dark.matches)
	is_dark.listen.change(function()
		look.by_desktop(is_dark.matches)
		dress()
	end)
	local here = look_here.new({ browser = browser, log = log, look = look, computer = computer, share = first.name, changed = dress })

	-- These keys are the browser's: its zoom also enlarges the menus, and it reloads the page.
	local bound = bindings.bind(shipped.bindings, { larger = {}, smaller = {}, reset_zoom = {}, reload = {} })
	-- What isn't there in a page yet, and what this device isn't allowed to do.
	local without = { quit = true, edit_look = true, behind_picture = true } --: is(without, Set(String))
	for _, id in ipairs(first.can_change and {} or { "save", "edit", "crop" }) do without[id] = true end
	for _, id in ipairs(first.can_arrange and {} or { "take", "put", "upload", "save_copy", "save_without_metadata" }) do without[id] = true end
	local people = {} --: is(people, Map(String, shipped.Person))
	for id, one in pairs(shipped.people) do
		if (first.can_change or not one.of_interface) and not without[id] then people[id] = one end
	end

	local function link_to(at)
		--: is(at, String)
		return "?" .. browser.encodeURI(at)
	end
	local function wanted()
		local at = location.search:match("^%?(.+)$")
		return at and browser.decodeURIComponent(at) or first.begins
	end
	--: is_function(wanted, {}, { String })

	-- Windows ------------------------------------------------------------------------------------------------------------

	-- The active one is the last. id: what the window is called for the presentation. What it shows can be moved, so its address is only known from itself.
	local windows, count = {}, 0 --: is(windows, List(Open))
	local function find_window(id)
		--: is(id, Optional(String))
		for _, one in ipairs(windows) do if one.id == id then return one.own end end
		return nil
	end
	--: is_function(find_window, { Optional(String) }, { Optional(Own) })
	local function window_at(at)
		--: is(at, String)
		for _, one in ipairs(windows) do if one.own.thing.at == at then return one end end
		return nil
	end
	--: is_function(window_at, { String }, { Optional(Open) })

	-- What each had, with those that are gone, by the address of the thing; and these addresses, the first one first.
	local kept, order = {}, {} --: is(kept, Map(String, Json)); is(order, List(String))
	-- Each connection has a path of its own, and all of them share the storage.
	local stored = "windows " .. location.pathname
	local before = json.read(storage.getItem(stored) or "null")
	local were_open, kept_before = texts_in(before, "open"), field_of(before, "kept")
	for _, at in ipairs(texts_in(before, "order")) do
		local one = field_of(kept_before, at)
		if one ~= nil then
			kept[at] = one
			order[#order + 1] = at
		end
	end
	local not_saved = unsaved_texts.new({ storage = browser.localStorage, share = first.name, log = log })
	-- The fields that somebody has typed in, by their names.
	local typed_in = {} --: is(typed_in, Map(Own, Map(String, fields.Field)))
	-- Those that had something to save.
	local had_unsaved = {} --: is(had_unsaved, Set(Own))
	local is_told = false
	local function keep(own)
		--: is(own, Own)
		local at, out, typed = own.thing.at, own.out(), typed_in[own]
		if kept[at] == nil then order[#order + 1] = at end
		kept[at] = out
		-- It stays unsaved until the computer has confirmed that the file has it. If it isn't when the window opens, what is kept may belong to something that isn't shown, such as a table.
		if not own.is_unsaved() then
			if not typed and not had_unsaved[own] then return end
			typed_in[own], had_unsaved[own] = nil, nil
			not_saved.drop(at)
			return
		end
		had_unsaved[own] = true
		if not typed then return end
		local now = {} --: is(now, Map(String, String))
		for name, field in pairs(typed) do now[name] = field:text() end
		if not_saved.keep(at, out, now) or is_told then return end
		is_told = true
		own.say("This browser can't keep unsaved changes. Save them before you close the page.")
	end
	--: is_function(keep, { Own }, {})
	local function save()
		local open_now, all = {}, {} --: is(open_now, List(Json)); is(all, List(Json))
		for _, one in ipairs(windows) do
			keep(one.own)
			open_now[#open_now + 1] = one.own.thing.at
		end
		for _, at in ipairs(order) do all[#all + 1] = at end
		local value = { is = "object", fields = { open = { is = "list", items = open_now }, order = { is = "list", items = all }, kept = { is = "object", fields = kept } } } --: is(value, Json)
		storage.setItem(stored, json.write(value))
	end
	browser.listen.pagehide(save)

	local function name_of(at)
		--: is(at, String)
		local there = window_at(at)
		local _, name = thing.place_of(at)
		return there and there.own.thing.name or name or first.name
	end
	--: is_function(name_of, { String }, { String })
	local function is_removed(at)
		--: is(at, String)
		return texts.starts(at, REMOVED .. "/")
	end
	-- The folders that it's in, the outermost first.
	local function above(at)
		--: is(at, String)
		local out = {} --: is(out, List(Above))
		if is_removed(at) then return out end
		local place = thing.place_of(at)
		while place do
			table.insert(out, 1, { name = name_of(place), to = link_to(place) })
			place = thing.place_of(place)
		end
		return out
	end
	--: is_function(above, { String }, { List(Above) })

	local open_at = nil --: is(open_at, Optional(Function({ String, Optional(Function({ Optional(Own), String }, {})), Number }, {})))
	-- Has the window of what is at that address in front, and makes it if there is none.
	local function open(at, told)
		--: is(at, String); is(told, Optional(Function({ Optional(Own), String }, {})))
		if open_at then open_at(at, told, 0) end
	end
	local function go(at)
		--: is(at, String)
		if at ~= wanted() then history.pushState(nil, "", link_to(at)) end
		open(at, nil)
	end

	local shown = page_presentations.new(browser, parts.bridge, { log = log, bindings = bound, activated = function(id)
		dress()
		if not id then
			go(first.begins)
			return
		end
		for i, one in ipairs(windows) do
			if one.id == id then
				table.remove(windows, i)
				windows[#windows + 1] = one
				local at = one.own.thing.at
				document.title = one.own.thing.name
				if at ~= wanted() then history.replaceState(nil, "", link_to(at)) end
				return
			end
		end
	end })

	local ways = {} --: is(ways, List(way.Way))
	local usage = usages.new({}, function() end)
	local smalls = smalls_of({ reach = reach, types = types, ways = ways, side = function() return SMALL end, most_bytes = 0,
		-- Where a link leads isn't known here, so it has no thumbnail of that.
		target_of = function(at) return at end,
		-- The computer draws a model's preview with its own settings; a change there isn't heard of here.
		looked = function() return "" end, follow_look = function() return function() end end })
	local function small_of(at)
		--: is(at, String)
		local small = smalls.small_at(at)
		return small and { picture = small.picture, text = small.text }
	end
	--: is_function(small_of, { String }, { Optional(palettes.Small) })

	-- Files --------------------------------------------------------------------------------------------------------------

	-- Those that show what is at that address.
	local function looked(at)
		--: is(at, String)
		for _, one in ipairs(windows) do if one.own.thing.at == at then one.own.looked() end end
	end
	local work = doing.new({ reach = reach, types = types, files = files_there(reach, REMOTE_FILES, REMOVED), is_wanted = function(name)
		local one = people[name]
		return one ~= nil and one.of_interface == true
	end, changed = looked, moved = function(from, to, name)
		-- The new address of something that was at `at`.
		local function after(at)
			--: is(at, String)
			if at == from then return to end
			local rest = texts.after(at, from .. "/")
			return rest and to .. "/" .. rest
		end
		--: is_function(after, { String }, { Optional(String) })
		local new_order = {} --: is(new_order, List(String))
		for _, at in ipairs(order) do
			local now, out = after(at), kept[at]
			new_order[#new_order + 1] = now or at
			if now and out ~= nil then
				kept[at] = nil
				kept[now] = out
				not_saved.move(at, now)
			end
		end
		order = new_order
		here.moved(after)
		local from_folder, old = thing.place_of(from)
		local to_folder = thing.place_of(to)
		for _, one in ipairs(windows) do
			local own = one.own
			local at, own_name = own.thing.at, own.thing.name
			local now = after(at)
			if now then own.moved(now, at == from and name or own_name) end
			if at == from_folder and at == to_folder and old then own.renamed(old, name) end
		end
		local own = find_window(shown.active())
		if own and own.thing.at ~= wanted() then
			document.title = own.thing.name
			history.replaceState(nil, "", link_to(own.thing.at))
		end
		save()
	end, another = function(at)
		looked(at)
		local folder_at = thing.place_of(at)
		if folder_at then looked(folder_at) end
	end })
	local pasted = pasting.new({ is_inside = function() return false end, reach = reach, types = types, work = work, key = function(at) return at end, cancel_key = function() return bindings.shown(bound, "cancel") end, busy = function() end, log = log, wake = wake, now_ms = now_ms,
		own_folder = function(told) told(SHARED, "") end, open = function(at, _, told) open(at, told) end })
	local uploads = parts.uploading({ reach = reach, doing = work, now_ms = now_ms })
	local downloads = parts.downloading({ types = types, file_of = file_of, now_ms = now_ms })
	local function take(given, to, from)
		--: is(given, selections.Given); is(to, Optional(Thing)); is(from, Optional(Own))
		-- Beside a file whose window it is.
		local folder_at = to and to.seen
		local beside = from and thing.place_of(from.thing.at)
		if given.types[handed.OWN] then
			given.read(handed.OWN, function(own) if own then pasted.put(own, folder_at, from) end end)
		elseif not (from and uploads.add_from(given, folder_at or beside or SHARED, from)) then
			selections.read_text(given, function(content)
				if not content or content == "" then return end
				local now = browser.Date.new()
				local stamp = now.getFullYear() .. "-" .. two(now.getMonth() + 1) .. "-" .. two(now.getDate()) .. " " .. two(now.getHours()) .. "." .. two(now.getMinutes()) .. "." .. two(now.getSeconds())
				pasted.add("Text " .. stamp .. ".txt", content, folder_at, from)
			end)
		end
	end
	--: is_function(take, { selections.Given, Optional(Thing), Optional(Own) }, {})

	-- Search -------------------------------------------------------------------------------------------------------------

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
				if opens then small = function() return small_of(opens) end end
				-- A note is the file it opens, so it and that file among the files are one row: here a file is known by its address.
				rows[#rows + 1] = { fit = row.fit, item = { key = source == "notes" and opens or row.key, label = row.label, note = row.note, is_first = row.is_first or nil, small = small, run = function()
					if opens then go(opens) elseif copies then copy(copies) end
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
	local function find(from, got, list)
		--: is(from, Optional(Own)); is(got, Optional(Function({ Optional(String) }, {}))); is(list, Optional(finders.Listed))
		if finder then finder.close() end
		local function known(at)
			--: is(at, String)
			local there, names = window_at(at), {} --: is(names, List(String))
			for _, one in ipairs(above(at)) do names[#names + 1] = one.name end
			return { at = at, name = name_of(at), is_folder = at == SHARED or there ~= nil and there.own.folder() ~= nil, note = table.concat(names, " / ") }
		end
		--: is_function(known, { String }, { Found })
		local function item_of(one, is_first)
			--: is(one, Found); is(is_first, Boolean)
			return { is_first = is_first, key = one.at, label = one.name, note = one.note, small = function() return small_of(one.at) end, run = function()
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
				if here.has_any() then offer({ key = "do reset_look", label = "Reset the appearance in this browser", words = "look colors dark light opacity sort default", note = "", run = here.reset }) end
				add(out)
				ended(nil)
				return nil
			end end)
			add_source("windows", true, function() return function(typed, add, ended)
				local out = {} --: is(out, List(sources.Entry))
				for i = #windows, 1, -1 do
					local one = windows[i]
					local own = one and one.own
					if own and typed:find("%S") and own ~= from and finders.matches(own.thing.name, typed) then
						local at, name = own.thing.at, own.thing.name
						local note = known(at).note
						out[#out + 1] = { item = { key = at, label = name, note = (note ~= "" and note .. " · " or "") .. "Open window" .. (own.is_unsaved() and " · Unsaved" or ""), run = function() go(at) end } }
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
				local one = known(at)
				if is_in[at] or not finders.matches(one.name, typed) or got and not one.is_folder then return end
				is_in[at] = true
				out[#out + 1] = { item = item_of(one, typed == "") }
			end
			for i = #windows, 1, -1 do
				local one = windows[i]
				if one and kept[one.own.thing.at] == nil then offer(one.own.thing.at) end
			end
			for i = #order, 1, -1 do
				local at = order[i]
				if at then offer(at) end
			end
			local home = known(first.begins)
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
						out[#out + 1] = { item = item_of({ at = one.at, name = one.name, is_folder = one.is_folder, note = one.line or table.concat(one.places, " / ") }, false), fit = one.rank >= 4 and one.rank or nil }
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
		local mine, why = finders.open({ list = list, show = shown.own.open_palette, wants = got and "folder" or "all", words = "", sources = searched, open = function(at) go(at) end, picked = function(at) if got then got(at) end end, small = small_of,
			seen = function() return seen(nil, nil) end, blank = blank, now_ms = now_ms, wake = wake, takes = function() return nil end, take = function() end, closed = function() finder = nil end })
		if not mine then log(why or "") end
		finder = mine
	end
	--: is_function(find, { Optional(Own), Optional(Function({ Optional(String) }, {})), Optional(finders.Listed) }, {})

	-- What windows can ask for -------------------------------------------------------------------------------------------

	local groups = {} --: is(groups, List(offered.Group))
	for _, one in ipairs(shipped.groups) do groups[#groups + 1] = { label = one.label, ids = one.ids } end
	local program = { reach = reach, types = types, ways = ways, people = people, bindings = bound, follow = follow,
		-- What windows on the desktop can do besides. Of this computer only, or not possible in a browser: another version of the program, being the one that opens files, sharing, what is dragged from other programs (only read when it's dropped).
		restart = nil, open_with = nil, share = nil, held = nil, file_with = nil,
		-- What is shared can only be moved to the trash from another device.
		delete = nil,
		-- What a page doesn't have yet: where a file is from on the web, search in files, picking a color, the next file in the same window.
		origin_of = nil, open_link = nil, download_from = nil, find_around = nil, pick_color = nil, switch = nil,
		-- Folders are listed with what the computer sends about each thing (listed.list). Reading only their names has to be on the computer that has them.
		list = nil,
		-- Copying out of an archive is only built for the computer that has the files (docs/archives.md).
		unpack = nil,
		look = { seen = seen, is_dark = look.is_dark, by = here.by, again_from = function() return nil end, clearer = here.clearer, set_editor = here.set_editor, has_own = here.has_own, said = here.said, change = here.change, change_all = here.change_all, for_type = here.for_type, for_all = here.for_all, usual = here.usual, for_folders = here.for_folders },
		follow_link = function(from, address, say)
			if links.is_web(address) then
				browser.open(address, "_blank", "noopener,noreferrer")
				return
			end
			local at = linked(from, address)
			if at then go(at) else say("This link can't be opened: " .. address) end
		end,
		link_to = function(one) return link_to(one.at) end, applied = function() return nil end, path_of = function() return nil end, says_of = function(at) return is_removed(at) and "In the trash" or nil end, files_at = function() return nil end, indexing_of = function() return nil end,
		confirm = function(asked)
			local about = asked.about
			local more = type(about) == "string" and about or type(about) == "function" and about() or ""
			if browser.confirm(asked.question .. "\n\n" .. (more ~= "" and more .. "\n\n" or "") .. "“OK” means “" .. asked.yes .. "”.") then asked.run() end
		end, clock = function()
			-- In seconds since 1970, with the midnight of this device.
			local now = browser.Date.new()
			return { now = now.getTime() / 1000, midnight = browser.Date.new(now.getFullYear(), now.getMonth(), now.getDate()).getTime() / 1000 }
		end, written = writing(browser), cut = pasted.cut, move = pasted.move, stop_copying = function(own) return uploads.stop(own) or downloads.stop(own) or pasted.stop_copying(own) end,
		add = function(name, content, folder_at, own, said) pasted.add(name, content, folder_at, own, nil, said) end, kept_at_once = keep, edited = function(own, name, _, _, field)
			local typed = typed_in[own] or {} --: is(typed, Map(String, fields.Field))
			typed[name] = field
			typed_in[own] = typed
			wake(save, now_ms() + KEEP_MS)
		end, texts = function(at)
			local one, out = not_saved.find(at), {} --: is(out, Map(String, fields.Saved))
			for name, content in pairs(one and one.texts or {}) do out[name] = { content = fields.version(content), anchor = 0, caret = 0, affinity = "down", done = {}, undone = {} } end
			return out
		end, adopt = function() end, open_look = function() end, open_as = function() end, buttons = { signs = shipped.signs, most = shipped.most_buttons, changes = shipped.changes, offers = shipped.offers, groups = groups, keeps_more = true }, first_slots = shipped.slots, layout = arounds.nothing,
		doing = work, small = smalls.small, small_again = smalls.again, usage = usage, slots = slots.new({ is_apart = function(id)
			local one = people[id]
			return one ~= nil and one.is_apart == true
		end, count = 8, usage = usage, state = {}, changed = function() end }), windows = shown.own,
		person_of = parts.person_of, now_ms = now_ms, log = log, save = save, open = function(one) go(one.at) end, find = function(from) find(from, nil, nil) end, go_to_symbol = function(from)
			local field = from.text()
			local list = field and symbols.listed(field, function(place) field:show_place(place) end)
			return list and function() find(from, nil, list) end
		end, pick_folder = function(from, got) find(from, got, nil) end, choose = function(from, list) find(from, nil, list) end, folders = function()
			local many = 0
			for _, one in ipairs(windows) do if one.own.folder() then many = many + 1 end end
			return many
		end, asked = nil, download = downloads.add, take = take, offer = function(things, verb) return offering.offer(things, verb, parts.dragged(types, things)) end, takes = function(given)
			if not first.can_arrange then return nil end
			return given.types[handed.OWN] and handed.OWN or given.types[parts.FILES] and parts.FILES or selections.text_type(given.types)
		end, gone = function(own)
			keep(own)
			typed_in[own], had_unsaved[own] = nil, nil
			for i, one in ipairs(windows) do
				if one.own == own then
					table.remove(windows, i)
					break
				end
			end
			save()
			return true
		end, quit = function() end, left = function() end, restored = function() end, came_forward = function() end } --: is_whole(program, thing_windows.Program)

	-- Opening ------------------------------------------------------------------------------------------------------------

	-- Those that are being opened.
	local opening = {} --: is(opening, Set(String))
	-- Where a link leads, or nil if that isn't in what is shared: the computer doesn't say it then.
	local function target_of(at, leads_to)
		--: is(at, String); is(leads_to, String)
		local to = thing.place_of(at)
		if leads_to == "" then return nil end
		for part in leads_to:gmatch("[^/]+") do
			if not to then return nil end
			if part == ".." then to = thing.place_of(to) elseif part ~= "." then to = thing.in_folder(reach, to, part) end
		end
		return to
	end
	--: is_function(target_of, { String, String }, { Optional(String) })
	open_at = function(at, told, links)
		local there = window_at(at)
		if there then
			shown.activate(there.id)
			if told then told(there.own, "") end
			return
		end
		if opening[at] then return end
		opening[at] = true
		local name = name_of(at)
		local function fail(why)
			--: is(why, String)
			opening[at] = nil
			local message = name .. ": " .. why
			log(message)
			local node = document.createElement("p")
			node.role, node.textContent = "alert", message
			document.body.append(node)
			browser.setTimeout(function() node.remove() end, ERROR_MS)
			if told then told(nil, why) end
		end
		reach.find(at, function(found)
			if found.is ~= "done" then return fail(results.why(found)) end
			local one = thing.read(types, found.value.type, found.value.value)
			if not one then return fail("unsupported type.") end
			if one.type == thing.LINK then
				local leads_to = one.value.leads_to
				local to = type(leads_to) == "string" and target_of(at, leads_to) or nil
				if not to then return fail("this link leads to something that isn't shared with this device.") end
				if links >= MOST_LINKS then return fail("this link leads to too many other links.") end
				opening[at] = nil
				if open_at then open_at(to, told, links + 1) end
				return
			end
			count = count + 1
			local own_name, id = one.name ~= "" and one.name or name, tostring(count)
			shown.name({ id = id, above = function()
				local own = find_window(id)
				return above(own and own.thing.at or at)
			end, takes_files = first.can_arrange and thing.part(types, one, "folders.folder.Folder") ~= nil })
			local unsaved, out = not_saved.find(at), kept[at]
			if out == nil and unsaved then out = unsaved.out end
			thing_windows.open(program, { at = at, seen = found.value.at, type = one.type, name = own_name, value = one.value, can = one.can }, out, function(own, why)
				if not own then return fail(why) end
				opening[at] = nil
				windows[#windows + 1] = { id = id, own = own }
				-- Where only one is seen, the others are there so that going back takes no time.
				local oldest = windows[1]
				if shown.is_single() and #windows > MOST_HIDDEN and oldest then oldest.own.close() end
				save()
				if told then told(own, "") end
			end)
		end)
	end

	-- What the computer does for the views -------------------------------------------------------------------------------

	carried.ask(side, "search", "", "reads", nil, search_carried.Search(side), function(found) if found.is == "done" then search = found.value else log(results.why(found)) end end)
	views.new({ browser = browser, parts = parts, side = side, reach = reach, file_of = file_of, seen = seen, blank = blank, can_change = first.can_change, has_models = first.has_models, linked = linked, view_of = function(format) return computer.views[format] end, types = types, now_ms = now_ms, log = log }, function(all_ways, why)
		if not all_ways then
			local node = document.createElement("p")
			node.textContent = why
			document.body.append(node)
			return
		end
		for _, one in ipairs(all_ways) do ways[#ways + 1] = one end
		-- One after the other, so that they lie as they did. Opening the others changes the address.
		local active, all = wanted(), {} --: is(all, List(String))
		for _, at in ipairs(shown.is_single() and {} or were_open) do if at ~= active then all[#all + 1] = at end end
		local function next_one(i)
			--: is(i, Number)
			local at = all[i]
			if at then open(at, function() next_one(i + 1) end) else open(active, nil) end
		end
		next_one(1)
	end)
	browser.listen.popstate(function() open(wanted(), nil) end)

	-- A link to a thing is opened here, unless the person wants it elsewhere.
	document.listen.click(function(e)
		local target = browser.Element.of(e.target)
		local link = target and target.closest("a")
		local to = link and link.getAttribute("href")
		local at = to and to:match("^%?(.*)$")
		if not at or e.defaultPrevented or e.ctrlKey or e.metaKey or e.shiftKey or e.altKey then return end
		e.preventDefault()
		go(browser.decodeURIComponent(at))
	end)
end

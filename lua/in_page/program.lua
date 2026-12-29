-- The program in a browser: the windows of things (everything.thing_window), shown by in_page.presentation. What things are, and what can be seen of them, comes from the computer; everything else is done here.
-- page/everything/start.js starts it, and hands it what is still written in JavaScript.
--
-- The address of the page says which window is active: after "?" is the address of its thing, as web.reaching has it. So each has a link of its own, and the browser goes back and forth between them.
-- A folder that is opened from a folder is shown in the same window (everything.travel). Each such step is one of the browser's history, so its Back and Forward do what the window's do
-- if that is where they lead; the window's own Back and Forward add no step there.
-- What belongs only to the UI, such as how far somebody has scrolled, is kept for each thing, also after its window was closed.
local arounds = require("everything.around")
local asking = require("in_page.asking")
local arranging = require("everything.arranging")
local bindings = require("ui.bindings")
local browsers = require("web.browser")
local carried = require("web.carried")
local described = require("web.described")
local declared = require("data.declared")
local declared_settings = require("everything.declared_settings")
local contents = require("in_page.contents")
local doing = require("everything.doing")
local fields = require("ui.field")
local file_carried = require("files.file_carried")
local file_types = require("files.file_types")
local files = require("files.file")
local files_there = require("everything.files_there")
local folder_types = require("folders.folder_types")
local following = require("everything.following")
local going = require("in_page.going")
local dropping = require("everything.dropping")
local handed = require("everything.handed")
local in_page = require("in_page.parts")
local json = require("web.json")
local links = require("everything.links")
local link_files = require("files.link_files")
local look_here = require("in_page.look_here")
local looking = require("everything.look_layers")
local looks = require("ui.looks")
local offering = require("in_page.offering")
local offered = require("everything.offered")
local palettes = require("ui.palette")
local page_presentations = require("in_page.presentation")
local page_reach = require("in_page.reach")
local pasting = require("everything.pasting")
local presentations = require("everything.presentation")
local results = require("results")
local search = require("in_page.search")
local recently_closed = require("everything.recently_closed")
local search_carried = require("everything.search_carried")
local selections = require("window.selections")
local shipped = require("everything.shipped")
local slots = require("actions.slots")
local smalls_of = require("everything.smalls")
local symbols = require("everything.symbols")
local text = require("everything.ways.text")
local texts = require("unicode.texts")
local thing = require("everything.thing")
local thing_windows = require("everything.thing_window")
local tolds = require("in_page.told")
local transfer = require("in_page.transfer")
local unsaved_texts = require("in_page.unsaved")
local uploading = require("in_page.uploading")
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
--: local How = going.How

-- What things can be. Made here, as the program's function is at LuaJIT's limit of 60 upvalues.
local TYPES = described.with({}, { folder_types, file_types })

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
	local asker = asking.new(browser, tolds.new(browser), parts.bytes, parts.is_old_wanted)
	local side = asker.side
	local function log(message)
		--: is(message, String)
		browser.console.warn(message)
	end
	local function now_ms() return browser.performance.now() end
	local wake = waking(browser)

	local types = TYPES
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
	local no_effects = {} --: is(no_effects, List(json.Json))
	local look = looking.new(declared.applied(shipped.look, { { names = { "default", "backdrop_effects", "default" }, value = { is = "list", items = no_effects } } }))
	local own_look = first.look
	local read, why = attempt(function() return own_look and values.fields(json.read(own_look)) or {} end)
	if not read then log("Can't read the settings, so the usual appearance is shown. " .. (why or "")) end
	local computer = read or {} --: is(computer, declared.Fields)
	local settings = declared.read(declared_settings.read, { computer }, {}, nil, nil) --: is(settings, declared_settings.Settings)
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
	local here = look_here.new({ browser = browser, log = log, look = look, computer = declared.fields_at(computer, { "appearance" }), share = first.name, changed = dress })

	-- These keys are the browser's: its zoom also enlarges the menus, it reloads the page, and Ctrl+N, Ctrl+Tab and Ctrl+Page Down are for its own windows and tabs, which a page never hears of.
	local bound = bindings.bind(shipped.bindings, { larger = {}, smaller = {}, reset_zoom = {}, reload = {}, reopen_closed = {}, new_tab = {}, next_tab = {}, previous_tab = {} })
	-- What isn't there in a page yet, and what this device isn't allowed to do.
	local without = { quit = true, edit_look = true, behind_picture = true, click_through = true, not_click_through = true } --: is(without, Set(String))
	for _, id in ipairs(first.can_change and {} or { "save", "edit", "crop" }) do without[id] = true end
	for _, id in ipairs(first.can_arrange and {} or { "take", "put", "upload", "save_as", "save_without_metadata" }) do without[id] = true end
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

	-- Those of the active window are the last. id: what the window is called for the presentation: its tabs have the same. What it shows can be moved, so its address is only known from itself.
	local windows, count = {}, 0 --: is(windows, List(Open))
	-- in_page.going, once things can be opened.
	local moves_now = nil --: is(moves_now, Optional(going.Going))
	-- What that window shows: of its tabs, the one in front.
	local function find_window(id)
		--: is(id, Optional(String))
		local found = nil --: is(found, Optional(Own))
		for _, one in ipairs(windows) do if one.id == id and (not found or one.own.is_shown_tab()) then found = one.own end end
		return found
	end
	--: is_function(find_window, { Optional(String) }, { Optional(Own) })
	-- as: the Way that was asked for (way.Way.asked), as "Show as card" does; nil: the window of the thing itself.
	local function window_at(at, as)
		--: is(at, String); is(as, Optional(String))
		for _, one in ipairs(windows) do if one.own.thing.at == at and one.own.as == as then return one end end
		return nil
	end
	--: is_function(window_at, { String, Optional(String) }, { Optional(Open) })
	local function id_of(own)
		--: is(own, Own)
		for _, one in ipairs(windows) do if one.own == own then return one.id end end
		return nil
	end
	--: is_function(id_of, { Own }, { Optional(String) })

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
	local function unix_time() return browser.Date.new().getTime() / 1000 end
	--: is_function(unix_time, {}, { Number })
	-- Of each it has only the address: what the window was like is in `kept`.
	-- is_passing: those that close to save memory, without the person. is_replaced: those whose changes are in the file that is shown instead now (save_as).
	local closed = { list = recently_closed.new({ saved = field_of(before, "closed"), unix_time = unix_time }), is_passing = {}, last = function() return nil end, is_replaced = {} } --: is(closed, { is_replaced = Set(Own), list = recently_closed.Closed, is_passing = Set(Own), last = Function({}, { Optional(recently_closed.Last) }) })
	local not_saved = unsaved_texts.new({ storage = browser.localStorage, share = first.name, log = log })
	-- The fields that somebody has typed in, by their names.
	local typed_in = {} --: is(typed_in, Map(Own, Map(String, fields.Field)))
	-- Those that had something to save.
	local had_unsaved = {} --: is(had_unsaved, Set(Own))
	local is_told = false
	local function keep(own)
		--: is(own, Own)
		-- What is kept belongs to the window of the thing itself.
		if own.as then return end
		local at, out, typed, moves = own.thing.at, own.out(), typed_in[own], moves_now
		if moves then out = moves.state(own, out) end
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
			if not one.own.as then open_now[#open_now + 1] = one.own.thing.at end
		end
		for _, at in ipairs(order) do all[#all + 1] = at end
		local value = { is = "object", fields = { open = { is = "list", items = open_now }, order = { is = "list", items = all }, kept = { is = "object", fields = kept }, closed = closed.list.out() } } --: is(value, Json)
		storage.setItem(stored, json.write(value))
	end
	browser.listen.pagehide(save)
	-- A window has closed. -> whether what it showed is let go
	local function ended(own)
		--: is(own, Own)
		if not closed.is_replaced[own] then keep(own) end
		closed.is_replaced[own] = nil
		local moves = moves_now
		if moves then moves.left(own) end
		-- Where somebody was before goes on with the window, or is of no use any more: only what the person closes is opened again with it.
		local left = closed.is_passing[own] and not own.as and field_of(kept[own.thing.at], "visits") ~= nil and kept[own.thing.at]
		if type(left) == "table" and left.is == "object" then
			local fields = {} --: is(fields, Map(String, Json))
			for name, one in pairs(left.fields) do if name ~= "visits" then fields[name] = one end end
			kept[own.thing.at] = { is = "object", fields = fields }
		else end
		if not closed.is_passing[own] then closed.list.add({ at = own.thing.at, name = own.thing.name, as = own.as, state = { is = "object", fields = {} } }) end
		closed.is_passing[own] = nil
		typed_in[own], had_unsaved[own] = nil, nil
		for i, one in ipairs(windows) do
			if one.own == own then
				table.remove(windows, i)
				break
			end
		end
		save()
		return true
	end
	--: is_function(ended, { Own }, { Boolean })

	local function name_of(at)
		--: is(at, String)
		local there = window_at(at, nil)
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

	local open_at = nil --: is(open_at, Optional(Function({ String, Optional(String), Optional(Function({ Optional(Own), String }, {})), Number, Optional(How) }, {})))
	-- Has the window of what is at that address in front, and makes it if there is none.
	local function open(at, told)
		--: is(at, String); is(told, Optional(Function({ Optional(Own), String }, {})))
		if open_at then open_at(at, nil, told, 0) end
	end
	local function go(at)
		--: is(at, String)
		if at ~= wanted() then history.pushState(nil, "", link_to(at)) end
		open(at, nil)
	end
	-- The same from a window: a folder, and what is shown as one, goes on in a window that shows such a place (everything.travel), unless a window shows it already.
	local go_from = function(at, from)
		--: is(at, String); is(from, Optional(Own))
		go(at)
	end

	local shown = page_presentations.new(browser, parts.bridge, { log = log, bindings = bound, activated = function(id)
		dress()
		if not id then
			go(first.begins)
			return
		end
		local others, its = {}, {} --: is(others, List(Open)); is(its, List(Open))
		for _, one in ipairs(windows) do
			local to = one.id == id and its or others
			to[#to + 1] = one
		end
		windows = others
		for _, one in ipairs(its) do windows[#windows + 1] = one end
		local own = find_window(id)
		if not own then return end
		document.title = own.thing.name
		if own.thing.at ~= wanted() then history.replaceState(nil, "", link_to(own.thing.at)) end
	end, tabs_above = function() return settings.tabs.strip_position.value == "above_controls" end })

	local ways = {} --: is(ways, List(way.Way))
	local usage = usages.new({}, function() end)
	local smalls = smalls_of({ kept = nil, reach = reach, types = types, ways = ways, side = function() return SMALL end, most_bytes = 0,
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
		here.changes.moved(after)
		closed.list.moved(function(at) return after(at), at == from and name or nil end)
		local from_folder, old = thing.place_of(from)
		local to_folder = thing.place_of(to)
		for _, one in ipairs(windows) do
			local own = one.own
			local at, own_name = own.thing.at, own.thing.name
			local now = after(at)
			if now then own.moved(now, at == from and name or own_name) end
			local been = own.visits
			if been then been.moved(function(there) return after(there), there == from and name or nil end) end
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
	local pasted = pasting.new({ reach = reach, types = types, work = work, key = function(at) return at end, cancel_key = function() return bindings.shown(bound, "cancel") end, busy = function() end, log = log, wake = wake, now_ms = now_ms,
		own_folder = function(told) told(SHARED, "") end, open = function(at, _, told) open(at, told) end })
	local uploads = uploading.new({ browser = browser, bytes = parts.bytes, reach = reach, doing = work, now_ms = now_ms })
	local drops = dropping.new({ keys = shipped.drops, can_link = false })
	local function stamp()
		local now = browser.Date.new()
		return now.getFullYear() .. "-" .. two(now.getMonth() + 1) .. "-" .. two(now.getDate()) .. " " .. two(now.getHours()) .. "." .. two(now.getMinutes()) .. "." .. two(now.getSeconds())
	end
	--: is_function(stamp, {}, { String })
	local function take(given, to, from)
		--: is(given, selections.Given); is(to, Optional(Thing)); is(from, Optional(Own))
		-- Beside a file whose window it is.
		local folder_at = to and to.seen
		local does = drops.verb(given, to)
		local beside = from and thing.place_of(from.thing.at)
		if given.types[handed.OWN] then
			given.read(handed.OWN, function(own) if own then pasted.put(own, folder_at, from, nil, does) end end)
		elseif not (from and uploads.add_from(given, folder_at or beside or SHARED, from, "Image " .. stamp())) then
			selections.read_text(given, function(content)
				if not content or content == "" then return end
				local link = link_files.address_of(content)
				if link then return pasted.add(link_files.name(link, nil), link_files.content(link), folder_at, from) end
				pasted.add("Text " .. stamp() .. ".txt", content, folder_at, from)
			end)
		end
	end
	--: is_function(take, { selections.Given, Optional(Thing), Optional(Own) }, {})

	-- Search -------------------------------------------------------------------------------------------------------------

	local function known(at)
		--: is(at, String)
		local there, names = window_at(at), {} --: is(names, List(String))
		for _, one in ipairs(above(at)) do names[#names + 1] = one.name end
		return { at = at, name = name_of(at), is_folder = at == SHARED or there ~= nil and there.own.folder() ~= nil, note = table.concat(names, " / ") }
	end
	--: is_function(known, { String }, { search.Found })
	-- Opens the thing there as it was before a reload, or when it was closed: as a tab of the window that it was one of, if that is there. done(): after that.
	local open_kept = nil --: is(open_kept, Optional(Function({ String, Function({}, {}) }, {})))
	local function reopen(entry)
		--: is(entry, recently_closed.Entry)
		closed.list.take(entry)
		if open_kept and not entry.as then open_kept(entry.at, function() end) elseif open_at then open_at(entry.at, entry.as, nil, 0, { is_back = true }) end
	end
	--: is_function(reopen, { recently_closed.Entry }, {})
	-- As everything.program has it.
	local function save_as(own, name, content, folder_at, taken, finished)
		--: is(own, Own); is(name, String); is(content, way.Content); is(folder_at, String); is(taken, Function({ Boolean }, {})); is(finished, Function({}, {}))
		local function failed(why)
			--: is(why, String)
			taken(false)
			own.say("Not saved: " .. why)
			finished()
		end
		--: is_function(failed, { String }, {})
		work.add(name, content, folder_at, function(change, why, at)
			local go_on = open_at
			if not change or not go_on then return failed(why) end
			local from, to = own.thing.at, thing.place(at)
			taken(true)
			kept[to] = own.out()
			order[#order + 1] = to
			go_on(to, nil, function(new, trouble)
				if not new then return failed(trouble) end
				closed.is_passing[own], closed.is_replaced[own] = true, true
				own.close()
				kept[from] = nil
				not_saved.drop(from)
				history.replaceState(nil, "", link_to(to))
				save()
				new.say("Saved as “" .. new.thing.name .. "”")
				finished()
			end, 0)
		end)
	end
	--: is_function(save_as, { Own, String, way.Content, String, Function({ Boolean }, {}), Function({}, {}) }, {})
	closed.last = function()
		local last = closed.list.all()[1]
		if not last then return nil end
		return { name = last.name, run = function() reopen(last) end }
	end
	local searching = search.new({ closed = closed.list, reopen = reopen, unix_time = unix_time, windows = function()
		local out = {} --: is(out, List(Own))
		for i, one in ipairs(windows) do out[i] = one.own end
		return out
	end, recent = function()
		local out = {} --: is(out, List(String))
		for i = #windows, 1, -1 do
			local one = windows[i]
			if one and kept[one.own.thing.at] == nil then out[#out + 1] = one.own.thing.at end
		end
		for i = #order, 1, -1 do out[#out + 1] = order[i] end
		return out
	end, begins = first.begins, known = known, small_of = small_of, go = function(at, from) go_from(at, from) end, look = here, show = shown.own.open_palette, seen = function() return seen(nil, nil) end, blank = blank, now_ms = now_ms, wake = wake, log = log })
	local find = searching.find

	-- The functions of a thing without those that change something: a page has one window for each file, which alone keeps what is typed.
	local function only_read(value)
		--: is(value, Json)
		if type(value) ~= "table" or value.is ~= "object" then return value end
		local out = {} --: is(out, Map(String, Json))
		for name, one in pairs(value.fields) do
			if name == "can" and type(one) == "table" and one.is == "list" then
				local items = {} --: is(items, List(Json))
				for _, each in ipairs(one.items) do if type(each) == "string" and texts.starts(each, "read") then items[#items + 1] = each end end
				out[name] = { is = "list", items = items }
			else out[name] = only_read(one) end
		end
		return { is = "object", fields = out }
	end
	--: is_function(only_read, { Json }, { Json })
	local for_inside = nil --: is(for_inside, Optional(thing_windows.Program))
	local function open_inside(one, place, told)
		--: is(one, Thing); is(place, presentations.Presentation); is(told, Function({ Optional(Own), String }, {}))
		reach.find(one.at, function(found)
			local now = for_inside
			if found.is ~= "done" then return told(nil, results.why(found)) end
			local new = thing.read(types, found.value.type, only_read(found.value.value))
			if not new or not now then return told(nil, "unsupported type.") end
			if new.type == thing.LINK then return told(nil, "Open the link to see its target.") end
			thing_windows.open(now, { at = one.at, seen = found.value.at, type = new.type, name = new.name ~= "" and new.name or one.name, value = new.value, can = new.can }, nil, told, nil, nil,
				{ is_read_only = true, windows = place, gone = function() return true end, left = function() end, restored = function() end, came_forward = function() end })
		end)
	end
	--: is_function(open_inside, { Thing, presentations.Presentation, Function({ Optional(Own), String }, {}) }, {})

	-- What windows can ask for -------------------------------------------------------------------------------------------

	local groups = {} --: is(groups, List(offered.Group))
	for _, one in ipairs(shipped.groups) do groups[#groups + 1] = { label = one.label, ids = one.ids } end
	local program = { trash = nil --[[ a device isn't handed the computer's trash ]], revisit_text = nil --[[ no Helper here tells places ]], travel = nil --[[ set below, once things can be opened ]], steps_in = nil --[[ nothing goes to a thing's neighbors in its window ]], tabs = nil --[[ set below as well ]], is_read_only = nil --[[ only what is shown in another window ]], change_files = nil, go_to_location = nil --[[ what a page shows has no path on a disk here ]], place_actions = nil --[[ a page reaches no other machines ]], measure = nil --[[ a page measures through the folders' lists ]], is_draft = function() return false end, reach = reach, types = types, ways = ways, people = people, bindings = bound, follow = follow,
		-- What windows on the desktop can do besides. Of this computer only, or not possible in a browser: the shelf, another version of the program, being the one that opens files, sharing, what is dragged from other programs (only read when it's dropped).
		can_cut = nil, is_missing = nil, empty_text_of = nil, restart = nil, reopen_closed = closed.last, save_as = save_as, open_with = nil, share = nil, held = nil, file_with = nil,
		-- Other programs ask through the program on the desktop (docs/asking.md).
		asking = nil, closing = nil,
		-- What a page keeps is in the browser's storage, not in the program's folders.
		loses = nil,
		-- The things of a folder are all there anyway (everything.many).
		many = nil, sample = nil,
		-- Drives are this computer's (docs/lists.md): a page has neither their list nor "Mount" for a disk image.
		lead = nil, mount_image = nil,
		-- A page's fields can't show the text of another one yet.
		compare = nil,
		-- A file has one window in a page. A place gets another one.
		open_again = function(one, by, _, view)
			local there = window_at(one.at, nil)
			if there and by and there.own == by and not by.is_place() then return by.say("A file has only one window in a web page.") end
			if one.at ~= wanted() then history.pushState(nil, "", link_to(one.at)) end
			if open_at then open_at(one.at, nil, nil, 0, { is_again = true, wanted = view and { view = view } or nil }) end
		end,
		views_of = nil,
		view_setting = nil,
		open_inside = open_inside,
		-- What is shared can only be moved to the trash from another device.
		delete = nil,
		-- What a page doesn't have yet: where a file is from on the web, search in files, the next file in the same window.
		origin_of = nil, open_link = nil, download_from = nil, find_around = nil, switch = nil,
		-- Folders are listed with what the computer sends about each thing (listed.list). Reading only their names has to be on the computer that has them.
		list = nil,
		-- What a page remembers of its windows is its own (in_page.writing).
		kept_view = nil, keep_view = nil,
		-- Copying out of an archive is only built for the computer that has the files (docs/archives.md).
		unpack = nil, pack = nil, pack_formats = nil,
		-- A place for something new is asked in folder windows of the desktop (actions.places).
		places = nil,
		palette = shipped.palette, color_dialog = shown.colors.dialog, pick_color = shown.colors.pick_color,
		look = { seen = seen, is_dark = look.is_dark, changes = here.changes },
		follow_link = function(from, address, say)
			if links.is_web(address) then
				browser.open(address, "_blank", "noopener,noreferrer")
				return
			end
			local at = linked(from, address)
			if at then go(at) else say("Can't open the link: " .. address) end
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
		end, written = writing(browser), cut = pasted.cut, move = pasted.move, stop_copying = function(own) return uploads.stop(own) or pasted.stop_copying(own) end,
		add = function(name, content, folder_at, own, said) pasted.add(name, content, folder_at, own, nil, said) end, kept_at_once = keep, edited = function(own, name, _, _, field)
			local typed = typed_in[own] or {} --: is(typed, Map(String, fields.Field))
			typed[name] = field
			typed_in[own] = typed
			wake(save, now_ms() + KEEP_MS)
		end, texts = function(at)
			local one, out = not_saved.find(at), {} --: is(out, Map(String, fields.Saved))
			for name, content in pairs(one and one.texts or {}) do out[name] = { content = fields.version(content), anchor = 0, caret = 0, affinity = "down", done = {}, undone = {} } end
			return out
		end, adopt = function() end, open_look = function() end, open_licenses = nil, history = nil --[[ a page's windows are not in the record of steps ]], open_history = nil, open_as = function(one, as) if open_at then open_at(one.at, as, nil, 0) end end, buttons = { most = shipped.most_buttons, changes = shipped.changes, offers = shipped.offers, groups = groups, keeps_more = true }, first_slots = shipped.slots, layout = arounds.nothing,
		doing = work, small = smalls.small, small_again = smalls.again, usage = usage, slots = slots.new({ is_apart = function(id)
			local one = people[id]
			return one ~= nil and one.is_apart == true
		end, group = function(id)
			local one = people[id]
			return one and one.slot_group
		end, count = 8, usage = usage, state = {}, changed = function() end }), windows = shown.own,
		person_of = parts.person_of, now_ms = now_ms, log = log, save = save, open = function(one) go(one.at) end, find = function(from) find(from, nil, nil, nil) end, go_to_symbol = function(from)
			local field = from.text()
			local list = field and symbols.listed(field, function(place) field:show_place(place) end)
			return list and function() find(from, nil, list, nil) end
		end, pick_folder = function(from, got) find(from, got, nil, nil) end, choose = function(from, list) find(from, nil, list, nil) end, folders = function()
			local many = 0
			for _, one in ipairs(windows) do if one.own.folder() then many = many + 1 end end
			return many
		end, asked = nil, download = function(things) contents.download(browser, types, things) end, take = take, drops = drops, offer = function(things, verb)
			if verb == "carry" then drops.carry(things, "move", true) end
			return offering.offer(things, verb, contents.dragged(browser, types, things))
		end, takes = function(given)
			if not first.can_arrange then return nil end
			return given.types[handed.OWN] and handed.OWN or given.types[transfer.FILES] and transfer.FILES or selections.text_type(given.types)
		end, gone = ended, quit = function() end, left = function() end, restored = function() end, came_forward = function() end } --: is_whole(program, thing_windows.Program)
	for_inside = program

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
	open_at = function(at, as, told, links, how)
		local into, from, wanted_as = how and how.into, how and how.from, how and how.wanted
		local apart = wanted_as and wanted_as.apart
		local there, key = window_at(at, as), as and at .. "?" .. as or at
		-- What goes on in a window is shown there whatever else shows it, and a place can have several windows. A file has one.
		local is_another = there ~= nil and there.own.is_place() and (into ~= nil or how ~= nil and how.is_again == true)
		if there and not is_another then
			there.own.come_forward()
			if told then told(there.own, "") end
			return
		end
		-- The window that it goes on in says itself what it's waiting for (everything.travel).
		if not from then
			if opening[key] then return end
			opening[key] = true
		end
		local name = name_of(at)
		local function fail(why)
			--: is(why, String)
			if not from then opening[key] = nil end
			local message = name .. ": " .. why
			log(message)
			-- The window that it would have gone on in says it.
			if not into then
				local node = document.createElement("p")
				node.role, node.textContent = "alert", message
				document.body.append(node)
				browser.setTimeout(function() node.remove() end, ERROR_MS)
			end
			if told then told(nil, why) end
		end
		reach.find(at, function(found)
			if found.is ~= "done" then return fail(results.why(found)) end
			local one = thing.read(types, found.value.type, found.value.value)
			if not one then return fail("unsupported type.") end
			if one.type == thing.LINK then
				local leads_to = one.value.leads_to
				local to = type(leads_to) == "string" and target_of(at, leads_to) or nil
				if not to then return fail("the link's target isn't shared with this device.") end
				if links >= MOST_LINKS then return fail("too many levels of links.") end
				if not from then opening[key] = nil end
				if open_at then open_at(to, as, told, links + 1, how) end
				return
			end
			count = count + 1
			local own_name, new_id = one.name ~= "" and one.name or name, tostring(count)
			-- Its id becomes that of another window on the desk, if it goes on there or is a tab of it.
			local named = { docked = nil, id = new_id, above = function() return above(at) end, takes_files = first.can_arrange and thing.part(types, one, "folders.folder.Folder") ~= nil } --: is(named, in_page.Named)
			shown.name(named)
			-- own_state: what the page kept of the thing itself.
			local out, own_state = how and how.state, nil --: is(out, Optional(Json)); is(own_state, Optional(Json))
			if not as then
				local unsaved = not_saved.find(at)
				own_state = kept[at]
				if own_state == nil and unsaved then own_state = unsaved.out end
			end
			if out == nil then out = own_state end
			local asked = wanted_as --: is(asked, Optional(thing_windows.Wanted))
			if wanted_as and apart then asked = { view = wanted_as.view, views = wanted_as.views, apart = { saved = own_state, into = apart.into, opened = nil } } end
			thing_windows.open(program, { at = at, seen = found.value.at, type = one.type, name = own_name, value = one.value, can = one.can }, out, function(own, why)
				if not own then return fail(why) end
				if not from then opening[key] = nil end
				local id, moves = named.id, moves_now
				-- What is moved has another address by then.
				named.above = function() return above(own.thing.at) end
				windows[#windows + 1] = { id = id, own = own }
				if how and how.is_back and moves then moves.restore(own, out) end
				local opened = apart and apart.opened
				if opened and not own.is_place() then opened(own) end
				-- Where only one is seen, the others are there so that going back takes no time.
				local oldest = windows[1]
				if id == new_id and shown.is_single() and #windows > MOST_HIDDEN and oldest then
					closed.is_passing[oldest.own] = true
					oldest.own.close()
				end
				if not as then closed.list.returned(at) end
				save()
				if told then told(own, "") end
			end, as, nil, nil, into, asked)
		end)
	end

	-- From place to place in one window ----------------------------------------------------------------------------------

	local moves = going.new({ browser = browser, reach = reach, types = types, open = function(at, told, how) if open_at then open_at(at, nil, told, 0, how) else told(nil, "") end end, go = go, kept = function(at) return kept[at] end,
		quietly = function(own, is_quiet) closed.is_passing[own] = is_quiet or nil end, is_removed = is_removed, name_of = name_of, link_to = link_to, wanted = wanted, shows = function(at) return window_at(at, nil) ~= nil end,
		is_open = function(own) return id_of(own) ~= nil end, own_of = function(id)
			for _, one in ipairs(windows) do if one.own.id == id then return one.own end end
			return nil
		end, count = function() return #windows end, find = function(own, got) find(own, nil, nil, got) end, opens_in = function(one, as_place)
			local now = settings.tabs
			return (as_place or thing.part(types, one, "folders.folder.Folder")) and now.open_folder_in.value or now.open_file_in.value
		end, changed = save })
	moves_now, program.travel, program.tabs = moves, moves.travel, moves.tabs
	go_from = function(at, from) if not moves.from(at, from) then go(at) end end
	open_kept = function(at, done)
		moves.open_kept(kept[at], function(into, opened)
			local many, go_on = #windows, open_at
			if not go_on then return done() end
			go_on(at, nil, function(own)
				-- One that was there already is no tab of that window.
				opened(#windows > many and own or nil)
				done()
			end, 0, { into = into, is_back = true })
		end)
	end

	-- What the computer does for the views -------------------------------------------------------------------------------

	carried.ask(side, "search", "", "reads", nil, search_carried.Search(side), function(found) if found.is == "done" then searching.set_there(found.value) else log(results.why(found)) end end)
	views.new({ browser = browser, parts = parts, side = side, buffers = asker.buffers, reach = reach, file_of = file_of, seen = seen, blank = blank, can_change = first.can_change, has_models = first.has_models, linked = linked, sound = { first_volume = function() return settings.sound.default_volume_percent.value / 100 end, after = function() return settings.sound.after_playing.value end,
		master = function() return settings.sound.master_volume_percent.value / 100 end, display = function()
			local now = settings.sound
			return { kind = now.visualization.value, shape = now.spectrum_shape.value, bars = now.spectrum_bars.value, scale = now.spectrum_scale.value, fall_ms = now.spectrum_fall_ms.value, hold_ms = now.spectrum_hold_ms.value }
		end }, view_of = function(format)
		local one = settings.default_view[format]
		return one and one.value or nil
	end, types = types, now_ms = now_ms, log = log }, function(all_ways, why)
		if not all_ways then
			local node = document.createElement("p")
			node.textContent = why
			document.body.append(node)
			return
		end
		for _, one in ipairs(all_ways) do ways[#ways + 1] = one end
		-- One after the other, so that they lie as they did. Opening the others changes the address.
		local active, all = wanted(), {} --: is(all, List(String))
		local was_active = false
		for _, at in ipairs(were_open) do was_active = was_active or at == active end
		for _, at in ipairs(shown.is_single() and {} or were_open) do if at ~= active then all[#all + 1] = at end end
		-- Each as it was, with where somebody was before in it, and as a tab of the window that it was one of.
		local function next_one(i)
			--: is(i, Number)
			local at, go_on = all[i], open_kept
			if not go_on then return end
			if at then go_on(at, function() next_one(i + 1) end) elseif was_active then go_on(active, function() end) else open(active, nil) end
		end
		next_one(1)
	end)
	browser.listen.popstate(function()
		local at = wanted()
		-- The browser's Back and Forward are the window's, if they lead to where the window's do and no window shows that.
		if not moves.back_to(at, find_window(shown.active())) then open(at, nil) end
	end)

	-- A link to a thing is opened here, unless the person wants it elsewhere.
	document.listen.click(function(e)
		local target = browser.Element.of(e.target)
		local link = target and target.closest("a")
		local to = link and link.getAttribute("href")
		local at = to and to:match("^%?(.*)$")
		if not at or not link or e.defaultPrevented or e.ctrlKey or e.metaKey or e.shiftKey or e.altKey then return end
		e.preventDefault()
		go_from(browser.decodeURIComponent(at), find_window(shown.owner_of(link)))
	end)
end

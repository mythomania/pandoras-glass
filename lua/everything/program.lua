-- The program: its windows, what was opened in it, and all that has to be there again after a new start. It has nothing of the computer but what it's handed.
--
--   program.new(options) -> Program_; options:
--     reach, begins, words: as everything.window has them; windows: ui.window's; person, frame: as those take them
--     saved: what was kept, as JSON, or nil. keep(text): keeps it. now_ms, wake: as linux.system has them. log(message)
--   Program_: start() -> whether there is a window: those that were left, or a first one. open(): one more, as somebody has started the program again. finish(): keeps what isn't kept yet
--
-- A window that a person closes is gone. The last one isn't: it's there again at the next start, as closing it is how the program is ended.
local elements = require("ui.elements")
local forms = require("everything.form")
local described = require("web.described")
local json = require("web.json")
local keeping_open = require("ui.window")
local places = require("everything.places")
local reaching = require("everything.reach")
local shown = require("ui.shown")
local values = require("web.values")
local windows = require("everything.window")
local words = require("everything.words")

local M = {}

--: local Json = json.Json
--: Options = { reach = reaching.Reach, begins = Map(String, String), words = words.Words, windows = keeping_open.Windows, person = elements.Person, frame = Function({ elements.Element, Function({}, {}), String }, { elements.Element }), saved = Optional(Json), keep = Function({ String }, {}), now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), log = Function({ String }, {}) }
--: Program = { start = Function({}, { Boolean }), open = Function({}, {}), finish = Function({}, {}) }
--: One = { window = windows.Window, opened = Optional(keeping_open.Opened) }

-- So long after a change it's kept.
local KEEP_MS = 500

function M.new(o)
	--: is(o, Options)
	local opened, orders, all, is_due, is_ending = {}, {}, {}, false, false
	--: is(opened, List(windows.Opened)); is(orders, Map(String, String)); is(all, List(One))
	-- As the last window was when it was closed.
	local last = nil --: is(last, Optional(Json))
	local left = {} --: is(left, List(Json))
	-- Those that couldn't be shown this time, as without a compositor, and are to be there the next time.
	local not_shown = {} --: is(not_shown, List(Json))

	local saved = o.saved
	attempt(function()
		if saved == nil then return true end
		local own = values.fields(saved)
		for _, one in ipairs(values.items(own.opened)) do
			local f = values.fields(one)
			local place = places.read(f.place)
			if place then opened[#opened + 1] = { place = place, type = values.text(f.type) } end
		end
		for name, by in pairs(values.fields(own.orders)) do orders[name] = values.text(by) end
		left = values.items(own.windows)
		return true
	end)

	local function keep()
		local lines, by, open = {}, {}, {}
		--: is(lines, List(Json)); is(by, Map(String, Json)); is(open, List(Json))
		for i, one in ipairs(opened) do lines[i] = { is = "object", fields = { place = places.write(one.place), type = one.type } } end
		for name, label in pairs(orders) do by[name] = label end
		for i, one in ipairs(all) do open[i] = one.window.out() end
		if #open == 0 and last ~= nil then open[1] = last end
		for _, one in ipairs(not_shown) do open[#open + 1] = one end
		local text, why = attempt(function()
			return json.write_any({ is = "object", fields = { opened = { is = "list", items = lines }, orders = { is = "object", fields = by }, windows = { is = "list", items = open } } })
		end)
		if text then o.keep(text) else o.log("what is open couldn't be kept: " .. (why or "")) end
	end
	local function keep_now()
		if not is_due then return end
		is_due = false
		keep()
	end
	local function save()
		if is_due or is_ending then return end
		is_due = true
		o.wake(keep_now, o.now_ms() + KEEP_MS)
	end

	local function changed(root)
		--: is(root, String)
		for _, one in ipairs({ unpack(all) }) do one.window.refresh(root) end
	end

	local show = nil --: is(show, Optional(Function({ places.Place, Optional(Json) }, {})))
	local program = { reach = o.reach, begins = o.begins, words = o.words, now_ms = o.now_ms, wake = o.wake, log = o.log, save = save, changed = changed,
		opened = function() return opened end,
		add = function(new)
			for _, one in ipairs(opened) do if places.key(one.place) == places.key(new.place) then return end end
			opened[#opened + 1] = new
			save()
		end,
		take_off = function(place)
			for i, one in ipairs(opened) do
				if places.key(one.place) == places.key(place) then
					table.remove(opened, i)
					break
				end
			end
			for _, one in ipairs({ unpack(all) }) do one.window.refresh("open/") end
			save()
		end,
		open_window = function(place) if show then show(place, nil) end end,
		order = function(type_) return orders[type_] end,
		set_order = function(type_, label)
			orders[type_] = label
			save()
		end,
		find_known = function(wanted)
			local out, seen = {}, {}
			--: is(out, List(forms.Known)); is(seen, Map(String, Boolean))
			local function add(one)
				--: is(one, forms.Known)
				if seen[one.at] or not described.fits(o.reach.types, one.type, wanted) then return end
				seen[one.at], out[#out + 1] = true, one
			end
			for _, one in ipairs(opened) do
				local names = places.crumbs(one.place, o.reach.types, o.begins)
				local name = names[#names]
				add({ at = one.place.at, text = name and name.text or one.place.at, type = one.type })
			end
			for _, one in ipairs(all) do for _, known in ipairs(one.window.known()) do add(known) end end
			return out
		end } --: is(program, windows.Program)

	local function open_window(place, before)
		--: is(place, places.Place)
		--: is(before, Optional(Json))
		local one = nil --: is(one, Optional(One))
		local name = "Everything"
		local window = windows.new({ program = program, place = place, saved = before, titled = function(text)
			name = text
			local now = one and one.opened
			if now then now.set_title(text) end
		end, close = function()
			local now = one and one.opened
			if now then now.close() end
		end })
		local own = { window = window, opened = nil } --: is(own, One)
		one = own
		all[#all + 1] = own
		local new, why = o.windows:open({ title = name, person = o.person, kept = window.kept, frame = o.frame, paused = keep_now, used = save, log = o.log,
			root = shown.new({ person = o.person, kept = window.kept, page = window.page }),
			closed = function(lost)
				-- When the compositor goes, so do all windows, and nobody has closed them.
				if lost and not is_ending then
					keep()
					is_ending = true
				end
				if #all == 1 then last = window.out() end
				for i, other in ipairs(all) do if other == own then table.remove(all, i) break end end
				window.closed()
				save()
			end })
		if not new then
			table.remove(all)
			not_shown[#not_shown + 1] = before
			window.closed()
			return o.log(why or "there is no window")
		end
		own.opened = new
		new.set_title(window.title())
	end
	--: is_function(open_window, { places.Place, Optional(Json) }, {})
	show = open_window

	return { start = function()
		for _, one in ipairs(left) do open_window(places.start, one) end
		if #left == 0 then open_window(places.start, nil) end
		return #all > 0
	end, open = function() open_window(places.start, nil) end, finish = function()
		if not is_ending then keep() end
	end }
end
--: is_function(M.new, { Options }, { Program })

return M

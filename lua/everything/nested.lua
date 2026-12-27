-- A thing shown by its Way in a part of another thing's window: a presentation (everything.presentation) whose Window is that part, for everything.thing_window. The preview beside a folder is one; several can be in one window.
--
--   nested.new({ person, is_quiet, window, close }) -> Nested
--     person: as for the presentation of the window. is_quiet: it only gets the focus through the user. window(): the window that it's in, nil while there is none
--     close(): something was done in it that closes its window
--   Nested: presentation: for the `inside` of thing_window.open, for one thing
--     element() -> what shows it, nil until it's open. Whoever describes it is told when that changes. It takes the room it's given; clipping it is up to whoever does
--     has_focus(). use(): the user does something in it other than by pressing it, so it gets the focus once it asks. close(is_lost): also if it's still opening
--   nested.route(options, all) -> the Options of the window that they are in: input goes to the one that it's about, and otherwise to the window's thing. all(): those that there are now
--     What one says and asks, its toolbar, and the buttons for editing and saving appear at or below the lower edge of its part, instead of the window's own of that kind. Of several, that of the one with the focus
local changes = require("things.changes")
local controls = require("ui.control")
local elements = require("ui.elements")
local presentations = require("everything.presentation")
local selections = require("window.selections")
local shown = require("ui.shown")
local texts = require("unicode.texts")
local way = require("everything.way")
local bindings = require("ui.bindings")

local M = {}

--: local Control = presentations.Control
--: Options = { person = elements.Person, is_quiet = Boolean, window = Function({}, { Optional(presentations.Window) }), close = Function({}, {}) }
-- within(path): the path in it, "" for all of it, or nil if that is outside. box(): in the window.
--: Nested = { presentation = presentations.Presentation, element = Function({}, { Optional(elements.Element) }), has_focus = Function({}, { Boolean }), use = Function({}, {}), close = Function({ Boolean }, {}), given = Function({}, { Optional(presentations.Options) }), within = Function({ String }, { Optional(String) }), outside = Function({ String }, { String }), box = Function({}, { Optional(presentations.Box) }), controls = Function({}, { List(Control) }) }

local count = 0

function M.new(o)
	--: is(o, Options)
	count = count + 1
	local key, noted, is_over = "nested " .. count, changes.new(), false
	local given, guest, element, chooser = nil, nil, nil, nil
	--: is(given, Optional(presentations.Options)); is(guest, Optional(elements.Guest)); is(element, Optional(elements.Element)); is(chooser, Optional(String))
	local function within(path)
		--: is(path, String)
		local at = guest and guest.at
		if not at then return nil end
		if path == at then return "" end
		return texts.starts(path, at .. "/") and path:sub(#at + 1) or nil
	end
	--: is_function(within, { String }, { Optional(String) })
	local function box_of(is_it)
		--: is(is_it, Function({ String }, { Boolean }))
		local window = o.window()
		return window and window.box(function(path)
			local inner = within(path)
			return inner ~= nil and is_it(inner)
		end)
	end
	--: is_function(box_of, { Function({ String }, { Boolean }) }, { Optional(presentations.Box) })
	local function box() return box_of(function(path) return path == "" end) end
	--: is_function(box, {}, { Optional(presentations.Box) })
	local function open(options)
		--: is(options, presentations.Options)
		if is_over then return nil, "it isn't wanted any more" end
		local view = options.view
		local new = elements.part(key, shown.new({ person = options.person or o.person, kept = options.kept, page = options.page, large = view.large, pictures = view.pictures, documents = view.documents }))
		local own = options.kept:guest(o.is_quiet)
		new.guest = own
		given, guest, element = options, own, new
		noted:wrote("element")
		return { close = o.close, forget = way.nothing, go_to = function()
			local window = o.window()
			if window then window.go_to() end
		end, come_forward = function()
			local window = o.window()
			if window then window.come_forward() end
		end, set_title = way.nothing, size = function()
			local now = box()
			if not now then return 0, 0 end
			return now.w, now.h
		end, reshape = function(_, cannot) cannot() end, copy = function(offered)
			local window = o.window()
			if window then window.copy(offered) end
		end, copied = function(hear)
			local window = o.window()
			if window then window.copied(hear) end
		end, clipboard = function()
			local window = o.window()
			return window and window.clipboard()
		end, at = function(x, y)
			local window, out = o.window(), {} --: is(out, List(String))
			for _, path in ipairs(window and window.at(x, y) or {}) do
				local inner = within(path)
				if inner and inner ~= "" then out[#out + 1] = inner end
			end
			return out
		end, box = box_of, open_menu = function(x, y, is_held, items, others, chosen)
			local window = o.window()
			if window then window.open_menu(x, y, is_held, items, others, chosen) end
		end, open_chooser = function(id)
			local window = o.window()
			chooser = id
			if window then window.open_chooser(key .. " " .. id) end
		end, pan = function(is_on)
			local window = o.window()
			local pan = window and window.pan
			return pan ~= nil and pan(is_on)
		end, hide_controls = function()
			local window = o.window()
			return window ~= nil and window.hide_controls()
		end, move = function()
			local window = o.window()
			return window ~= nil and window.move()
		end, drag = function(offered)
			local window = o.window()
			return window ~= nil and window.drag(offered, nil)
		end, tools = {} }, nil
	end
	--: is_function(open, { presentations.Options }, { Optional(presentations.Window), Optional(String) })
	return { presentation = { preview_beside = nil, REMEMBERED = {}, open = open, open_palette = function() return nil, "there is no room for it here" end }, element = function()
		noted:read("element")
		return element
	end, has_focus = function()
		local is_in = guest ~= nil and guest.state.at ~= nil
		if is_in and guest then guest.is_quiet = o.is_quiet end
		return is_in
	end, use = function() if guest then guest.is_quiet = false end end, close = function(is_lost)
		if is_over then return end
		is_over = true
		local options = given
		given, element = nil, nil
		noted:wrote("element")
		if options then options.closed(is_lost) end
	end, given = function() return given end, within = within, outside = function(path) return (guest and guest.at or "") .. path end, box = box, controls = function()
		local out, at = {}, box() --: is(out, List(Control))
		if not given or not at then return out end
		for _, one in ipairs(given.controls()) do
			local is_chooser = one.chooser ~= nil and one.id == chooser
			if one.id == "name" and one.is_kept then
				out[#out + 1] = { id = "said", label = one.label .. (one.lines[1] and " · " .. table.concat(one.lines, " · ") or ""), lines = {}, is_kept = true, at = at }
			elseif one.id == "said" or one.id == "typed" or one.id == "changes" or one.id == "tools" or one.toolbar or is_chooser then
				out[#out + 1] = { id = is_chooser and key .. " " .. one.id or one.id, label = one.label, lines = one.lines, is_kept = one.is_kept, at = one.at or at, is_wide = one.is_wide, field = one.field, done = one.done, offer_ends = one.offer_ends, buttons = one.buttons, toolbar = one.toolbar, run = one.run, chooser = one.chooser }
			end
		end
		return out
	end }
end
--: is_function(M.new, { Options }, { Nested })

function M.route(options, all)
	--: is(options, presentations.Options); is(all, Function({}, { List(Nested) }))
	-- The one that what lies there is in, from the inside out, and the same paths in it.
	local function in_one(paths)
		--: is(paths, List(String))
		for _, one in ipairs(all()) do
			local inner = {} --: is(inner, List(String))
			for _, path in ipairs(paths) do
				local there = one.within(path)
				if there and there ~= "" then inner[#inner + 1] = there end
				if there and one.given() and (there == "" or #inner == #paths) then return one, inner end
			end
		end
		return nil, paths
	end
	--: is_function(in_one, { List(String) }, { Optional(Nested), List(String) })
	-- held: what is dragged over the window is over this one. taker: the one that was asked last whether it takes something.
	local held, taker = nil, nil --: is(held, Optional(Nested)); is(taker, Optional(Nested))
	local own = options.passing
	local function passing_of(one)
		--: is(one, Optional(Nested))
		local there = one and one.given()
		return there and there.passing or own
	end
	--: is_function(passing_of, { Optional(Nested) }, { presentations.Passing })
	return {
		drop_beside = options.drop_beside,
		spot = options.spot,
		person = options.person,
		title = options.title,
		kept = options.kept,
		view = options.view,
		first = options.first,
		page = options.page,
		seen = options.seen,
		around = options.around,
		remembered = options.remembered,
		remember = options.remember,
		restored = options.restored,
		came_forward = options.came_forward,
		move_refused = options.move_refused,
		used = options.used,
		controls = function()
			local out, has = {}, {} --: is(out, List(Control)); is(has, Set(String))
			local ones = {} --: is(ones, List(Nested))
			for _, one in ipairs(all()) do if one.has_focus() then ones[1] = one end end
			for _, one in ipairs(all()) do if one ~= ones[1] then ones[#ones + 1] = one end end
			for _, one in ipairs(ones) do
				for _, each in ipairs(one.controls()) do if not has[each.id] then out[#out + 1], has[each.id] = each, true end end
			end
			for _, each in ipairs(options.controls()) do if not has[each.id] then out[#out + 1] = each end end
			return out
		end,
		-- While the focus is in one, a key is its own first, then its content's, and only then the window's: Ctrl+F in a text searches the text, and doesn't filter the folder around it.
		press = function(name, is_in_text, event)
			--: is(name, String); is(is_in_text, Boolean); is(event, bindings.Event)
			local is_inside = false
			for _, one in ipairs(all()) do
				local there, box = one.given(), one.box()
				if not there or not box then continue end
				local x, y, is_asking, is_on = event.x, event.y, false, false
				for _, each in ipairs(one.controls()) do
					is_asking = is_asking or each.id == "typed"
					is_on = is_on or each.id == event.on
					for _, part in ipairs(each.toolbar and each.toolbar.parts() or {}) do is_on = is_on or part.id == event.on end
				end
				if event.on then
					if is_on then return there.press(name, is_in_text, event) end
				elseif x and y then
					if x >= box.x and y >= box.y and x < box.x + box.w and y < box.y + box.h then return there.press(name, is_in_text, event) end
				else
					if (is_asking or one.has_focus()) and there.press(name, is_in_text, event) then return true end
					is_inside = is_inside or one.has_focus()
				end
			end
			if not is_inside then return options.press(name, is_in_text, event) end
			if not event.is_unused then return false end
			if options.press(name, is_in_text, event) then return true end
			event.is_unused = false
			local is_taken = options.press(name, is_in_text, event)
			event.is_unused = true
			return is_taken
		end,
		picks = function(paths)
			local one, inner = in_one(paths)
			local there = one and one.given()
			if there then return there.picks(inner) end
			return options.picks(paths)
		end,
		hover = function(paths)
			local one, inner = in_one(paths)
			local there = one and one.given() or options
			local ask = there.hover
			return ask and ask(one and inner or paths) or nil
		end,
		passing = { under = function(paths, x, y)
			local one, inner = in_one(paths)
			if one ~= held then passing_of(held).over(false) end
			held = one
			local under = passing_of(one).under
			if under then under(inner, x, y) end
		end, lifted = function(paths)
			local one, inner = in_one(paths)
			local offered, where = passing_of(one).lifted(inner)
			return offered, where and one and one.outside(where) or where
		end, copied = own.copied, takes = function(given, is_dragged)
			taker = is_dragged and held or nil
			return passing_of(taker).takes(given, is_dragged)
		end, over = function(is_over)
			passing_of(held).over(is_over)
			if not is_over then held = nil end
		end, take = function(given, spot)
			-- It has left the window by then.
			if taker then taker.use() end
			passing_of(taker).take(given, spot)
		end },
		closed = function(is_lost)
			for _, one in ipairs(all()) do one.close(is_lost) end
			options.closed(is_lost)
		end,
	}
end
--: is_function(M.route, { presentations.Options, Function({}, { List(Nested) }) }, { presentations.Options })

return M

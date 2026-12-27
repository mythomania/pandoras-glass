-- The preview beside what a folder's window shows: what is chosen there, shown by its own Way (everything.nested). Hidden, it does nothing.
--
--   It's an everything.presentation's preview_beside.
local changes = require("things.changes")
local elements = require("ui.elements")
local keeping = require("ui.kept")
local nested = require("everything.nested")
local presentations = require("everything.presentation")
local shown = require("ui.shown")
local thing = require("everything.thing")
local timers = require("ui.timer")
local controls = require("ui.control")

--: local Thing = thing.Thing

-- What is chosen has to stay so for this long until it's opened (ms), so that moving through a folder with the arrow keys opens nothing on the way.
local SETTLED_MS = 120
-- Logical pixels. EDGE: how wide what is dragged between the two is.
local LEAST, EDGE = 80, 7

local function line(list, w, h, args, status) list:fill(status.hovered and w / 2 - 1.5 or w / 2 - 0.5, 0, status.hovered and 3 or 1, h, args[1] or 0) end
--: is(line, elements.Draw)

local FULL = { widths = function() return 0, 0 end, place = function(children, room)
	for i = 1, children.count do
		children.at(i):measure(room.w, room.h)
		children.at(i):put(0, 0)
	end
	return room.w, room.h or 0
end } --: is(FULL, elements.Arrange)

return function(o)
	--: is(o, presentations.Beside)
	local options, side, noted = o.options, o.side, changes.new()
	local all_timers = options.kept:timers()
	local dragged = nil --: is(dragged, Optional(Number))
	local current, current_at = nil, nil --: is(current, Optional(nested.Nested)); is(current_at, Optional(String))
	-- wanted: what is chosen now, and is shown soon.
	local wanted, wanted_at, waiting = nil, nil, nil --: is(wanted, Optional(Thing)); is(wanted_at, Optional(String)); is(waiting, Optional(timers.Timer))
	local says = "" --: is(says, String)
	local function tell(text)
		--: is(text, String)
		if text == says then return end
		says = text
		noted:wrote("says")
	end
	local function let_go()
		local old = current
		current, current_at = nil, nil
		if old then old.close(false) end
	end
	local function follow()
		waiting = nil
		local one = wanted
		if wanted_at == current_at then return end
		let_go()
		noted:wrote("current")
		if not one then return end
		local new = nested.new({ person = o.person, is_quiet = true, window = o.window, close = o.close })
		current, current_at = new, one.at
		tell("")
		o.open(one, new.presentation, function(is_open, why) if not is_open and current == new then tell(why) end end)
	end
	local function want(one)
		--: is(one, Optional(Thing))
		local at = one and one.at
		wanted = one
		if at == wanted_at then return end
		wanted_at = at
		if waiting then all_timers:stop(waiting) end
		waiting = all_timers:after(SETTLED_MS, follow)
	end
	--: is_function(want, { Optional(Thing) }, {})

	-- The window grows by the width of the preview, and gives that back afterwards if nobody has changed its size.
	local was_shown, grown = side.wide() ~= nil, nil --: is(grown, Optional({ w = Number, by = Number }))
	local function resize(by)
		--: is(by, Number)
		local window = o.window()
		if not window then return end
		local before_w, before_h = window.size()
		local last = grown
		grown = nil
		if by < 0 then
			if not last or math.abs(last.w - before_w) > 1 then return end
			by = -last.by
		end
		window.reshape(function(room)
			local w = by < 0 and before_w + by or math.max(before_w, math.min(before_w + by, room.w))
			if w == before_w then return nil end
			if by > 0 then grown = { w = w, by = w - before_w } end
			return { x = by > 0 and math.min(0, math.max(room.x, room.x + room.w - w)) or 0, y = 0, w = w, h = before_h }
		end, function() end)
	end

	local ground = shown.new({ person = o.person, kept = keeping.new(nil), page = function()
		noted:read("says")
		return { title = "", look = options.seen().unknown, top = {}, main = { kind = "text", key = "says", text = says } }
	end })
	local function pane()
		noted:read("current")
		local chosen = o.things.chosen()
		want(#chosen == 1 and chosen[1] or nil)
		if #chosen ~= 1 then tell(#chosen == 0 and "Select a file to preview it" or "Several items are selected") end
		local inside = current and current.element()
		return { kind = "group", arrange = FULL, clip = { border = 0, round = 0 }, children = { inside or elements.part("says", ground) } }
	end
	--: is_function(pane, { String }, { elements.Element })
	local function width_in(w)
		--: is(w, Number)
		return math.floor(math.max(math.min(LEAST, w / 2), math.min(dragged or side.wide() or 0, w - EDGE - math.min(LEAST, w / 2))))
	end
	--: is_function(width_in, { Number }, { Number })
	local arrange = { widths = function() return 0, 0 end, place = function(children, room)
		local w, h, wide = room.w, room.h or 0, 0
		local content, edge, preview = children.at(1), children.count > 1 and children.at(2) or nil, children.count > 2 and children.at(3) or nil
		if edge and preview then
			wide = width_in(w)
			preview:measure(wide, h)
			preview:put(room.rtl and 0 or w - wide, 0)
			edge:measure(EDGE, h)
			edge:put(room.rtl and wide or w - wide - EDGE, 0)
			wide = wide + EDGE
		end
		content:measure(w - wide, h)
		content:put(room.rtl and wide or 0, 0)
		return w, h
	end } --: is(arrange, elements.Arrange)
	-- Another one for another width, as only that has it arranged again.
	local function arrange_now()
		return { widths = arrange.widths, place = arrange.place }
	end
	--: is_function(arrange_now, {}, { elements.Arrange })
	local held_x = 0
	-- Its own box moves along while it's dragged, so the pointer is where that is now, and as far from its left edge as it was pressed.
	local function drag(d)
		--: is(d, controls.Drag)
		local window = o.window()
		if not window then return end
		if d.start then held_x = d.x end
		local box = window.box(function(path) return path:match("[^/]*$") == "side_preview_edge" end)
		if not box then return end
		local w, x = (window.size()), box.x + d.x - held_x
		local wide = math.floor(math.max(LEAST, math.min(w - EDGE - LEAST, o.person.rtl and x or w - x - EDGE)) + 0.5)
		if d.ends then
			dragged = nil
			if not d.start then side.set_wide(wide) end
		else dragged = wide end
		noted:wrote("wide")
	end
	--: is_function(drag, { controls.Drag }, {})
	local function around(root)
		--: is(root, Function({ String }, { elements.Element }))
		local content = elements.part("content", root)
		content.key = nil
		return function()
			noted:read("wide")
			local wide = side.wide()
			if (wide ~= nil) ~= was_shown then
				was_shown = wide ~= nil
				all_timers:after(0, function() resize(wide or -1) end)
			end
			local children = { content } --: is(children, List(elements.Element))
			if wide then
				children[2] = { kind = "group", key = "side_preview_edge", arrange = FULL, is = { role = "separator", name = "Width of the preview", cursor = "col_resize", stays = true, drag = drag }, children = { { kind = "drawing", w = 0, h = 0, draw = line, args = { options.seen().colors.line } } } }
				children[3] = elements.part("side_preview", pane)
			elseif current or wanted_at then
				wanted, wanted_at = nil, nil
				if waiting then all_timers:stop(waiting) end
				waiting = all_timers:after(0, follow)
			end
			return { kind = "group", arrange = arrange_now(), children = children }
		end
	end
	--: is_function(around, { Function({ String }, { elements.Element }) }, { Function({ String }, { elements.Element }) })
	local out = nested.route(options, function() return { current } end)
	out.around = { root = around, is_part = function(path)
		local last = path:match("[^/]*$")
		return last == "side_preview" or last == "side_preview_edge"
	end }
	return out
end

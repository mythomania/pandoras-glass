-- Documents that the program draws itself (ui.things' `document`), each on the <canvas> that ui.markup has for it. Or it fills a <div> with elements. What it is and does is said as in a window (ui.control's Is): `point` hears the pointer and
-- the wheel, and `zoom` Ctrl and the wheel. Two fingers move what is seen and make it larger, as a middle button and the wheel do.
--
--   drawn.new({ browser, matcher, root, find, settle, signal }) -> update(), which brings all of them up to date. find(name) -> the Surface of a document, or nil. settle(): called after something was done
--   Surface: is(): with the role "document" it isn't drawn: it puts elements into a <div>, which scrolls, and `point`, `zoom` and `wants` aren't called. put(node): it's there from now on. wants(w, h): it has this size, in device pixels
local browsers = require("web.browser")
local controls = require("ui.control")
local matching = require("in_page.matching")

local M = {}

--: local Element = browsers.Element
--: local PointerEvent = browsers.PointerEvent
--: Surface = { is = Function({}, { controls.Is }), put = Function({ Element }, {}), wants = Function({ Number, Number }, {}) }
--: Options = { browser = browsers.Window, matcher = matching.Matcher, root = Element, find = Function({ String }, { Optional(Surface) }), settle = Function({}, {}), signal = browsers.AbortSignal }
--: One = { node = Element, surface = Surface, is_canvas = Boolean }
--: Held = { one = One, x = Number, y = Number }
-- How far two fingers are apart, and where their middle is.
--: Pinch = { apart = Number, x = Number, y = Number }
-- What is told of a pointer: where it is in the browser's window, and how it was pressed.
--: Told = { x = Number, y = Number, count = Number, shift = Boolean, ctrl = Boolean, device = String }

local BUTTONS = { "left", "middle", "right" } --: is(BUTTONS, List(String))
-- Of WheelEvent.deltaMode, and how high a line counts (CSS pixels).
local IN_LINES, LINE = 1, 16

local function told_of(e)
	--: is(e, PointerEvent)
	return { x = e.clientX, y = e.clientY, count = e.detail == 0 and 1 or e.detail, shift = e.shiftKey, ctrl = e.ctrlKey or e.metaKey, device = e.pointerType }
end
--: is_function(told_of, { PointerEvent }, { Told })

function M.new(o)
	--: is(o, Options)
	local browser, root, settle, signal = o.browser, o.root, o.settle, o.signal
	local all = {} --: is(all, List(One))

	local function measure()
		for _, one in ipairs(all) do
			local box = one.node.getBoundingClientRect()
			if one.is_canvas and box.width > 0 and box.height > 0 then
				local density = browser.devicePixelRatio
				one.surface.wants(math.floor(box.width * density + 0.5), math.floor(box.height * density + 0.5))
			end
		end
	end
	local sizes = browser.ResizeObserver.new(measure)
	signal.listen.abort(function() sizes.disconnect() end)

	local function at(target)
		--: is(target, Optional(browsers.EventTarget))
		local node = browser.Element.of(target)
		for _, one in ipairs(all) do if one.is_canvas and one.node == node then return one end end
		return nil
	end
	--: is_function(at, { Optional(browsers.EventTarget) }, { Optional(One) })

	-- held: what has taken the pointer, and where that was last. down: those that are down on a canvas.
	local held, pinch, down = nil, nil, {} --: is(held, Optional(Held)); is(pinch, Optional(Pinch)); is(down, List(PointerEvent))
	local function tell(one, is, button, e)
		--: is(one, One); is(is, controls.PointingKind); is(button, Optional(String)); is(e, Told)
		local box, point = one.node.getBoundingClientRect(), one.surface.is().point
		local x, y, before = e.x - box.left, e.y - box.top, held
		local takes = point ~= nil and point({ is = is, button = button, x = x, y = y, w = box.width, h = box.height, dx = before and x - before.x or 0, dy = before and y - before.y or 0, count = e.count, shift = e.shift, ctrl = e.ctrl, device = e.device })
		if is == "press" and takes then held = { one = one, x = x, y = y } elseif is == "release" then held = nil elseif before then before.x, before.y = x, y end
		if is ~= "move" or takes then settle() end
		return takes
	end
	--: is_function(tell, { One, controls.PointingKind, Optional(String), Told }, { Boolean })
	local function between()
		local a, b = down[1], down[2]
		if not a or not b then return nil end
		local across, along = a.clientX - b.clientX, a.clientY - b.clientY
		return { apart = math.max(1, math.sqrt(across * across + along * along)), x = (a.clientX + b.clientX) / 2, y = (a.clientY + b.clientY) / 2 }
	end
	--: is_function(between, {}, { Optional(Pinch) })
	local function told_of_two(two)
		--: is(two, Pinch)
		return { x = two.x, y = two.y, count = 1, shift = false, ctrl = false, device = "touch" }
	end
	--: is_function(told_of_two, { Pinch }, { Told })
	local function index_of(e)
		--: is(e, PointerEvent)
		for i, one in ipairs(down) do if one.pointerId == e.pointerId then return i end end
		return nil
	end
	--: is_function(index_of, { PointerEvent }, { Optional(Number) })
	local function release(e)
		--: is(e, PointerEvent)
		if held then tell(held.one, "release", nil, told_of(e)) end
	end
	local function lift(e)
		--: is(e, PointerEvent)
		local index = index_of(e)
		if not index then return end
		table.remove(down, index)
		release(e)
		pinch = nil
	end
	root.listen.pointerdown(function(e)
		local one = at(e.target)
		if not one then return end
		if e.pointerType ~= "touch" then down = {} end
		release(e)
		local before = index_of(e)
		if before then table.remove(down, before) end
		down[#down + 1] = e
		pinch = #down == 2 and between() or nil
		local takes = false
		if pinch then takes = tell(one, "press", "middle", told_of_two(pinch)) elseif #down == 1 then takes = tell(one, "press", BUTTONS[e.button + 1], told_of(e)) end
		if takes then one.node.setPointerCapture(e.pointerId) end
	end, { signal = signal })
	root.listen.pointermove(function(e)
		if #down == 0 then
			-- As in a window: a view hears of the pointer before anything is pressed, and so how large it is, which `zoom` doesn't say.
			local over = at(e.target)
			if over then tell(over, "move", nil, told_of(e)) end
			return
		end
		local index, own = index_of(e), held
		if not index or not own then return end
		local moved = {} --: is(moved, List(PointerEvent))
		for i, one in ipairs(down) do moved[i] = i == index and e or one end
		down = moved
		local one, before = own.one, pinch
		local two = before and between()
		if not before or not two then
			tell(one, "move", nil, told_of(e))
			return
		end
		tell(one, "move", nil, told_of_two(two))
		local box, zoom = one.node.getBoundingClientRect(), one.surface.is().zoom
		-- `zoom` has 1 % for each.
		if zoom then zoom(-math.log(two.apart / before.apart) / math.log(1.01), two.x - box.left, two.y - box.top) end
		pinch = two
		settle()
	end, { signal = signal })
	root.listen.pointerup(lift, { signal = signal })
	root.listen.pointercancel(lift, { signal = signal })
	-- The middle button would scroll the page.
	root.listen.mousedown(function(e) if e.button == 1 and at(e.target) then e.preventDefault() end end, { signal = signal })
	root.listen.wheel(function(e)
		local one = at(e.target)
		if not one then return end
		local box, is, by = one.node.getBoundingClientRect(), one.surface.is(), e.deltaMode == IN_LINES and LINE or 1
		local x, y, dx, dy, zoom, point = e.clientX - box.left, e.clientY - box.top, e.deltaX * by, e.deltaY * by, is.zoom, is.point
		if e.ctrlKey then
			if zoom then zoom(dy, x, y) end
		-- Without a use for it, the page scrolls.
		elseif not point or not point({ is = "wheel", button = nil, x = x, y = y, w = box.width, h = box.height, dx = dx, dy = dy, count = 1, shift = e.shiftKey, ctrl = e.metaKey, device = "mouse" }) then return end
		e.preventDefault()
		settle()
	end, { capture = true, passive = false, signal = signal })

	return function()
		for i = #all, 1, -1 do
			local one = all[i]
			if one and not one.node.isConnected then
				sizes.unobserve(one.node)
				table.remove(all, i)
			end
		end
		local nodes = root.querySelectorAll("canvas, div[role=document]")
		for i = 0, nodes.length - 1 do
			local node = nodes.item(i)
			local origin = node and o.matcher.origin(node)
			local from = origin and origin.from
			local surface = nil --: is(surface, Optional(Surface))
			if from and from.is == "thing" then
				local thing = from.thing
				if thing.kind == "document" then surface = o.find(thing.document) else end
			else end
			if node and surface then
				local known = nil --: is(known, Optional(One))
				for _, one in ipairs(all) do if one.node == node then known = one end end
				if not known or known.surface ~= surface then
					local is_canvas = node.localName == "canvas"
					if known then known.surface = surface else all[#all + 1] = { node = node, surface = surface, is_canvas = is_canvas } end
					surface.put(node)
					if is_canvas then
						if known then measure() else sizes.observe(node) end
					end
				end
				local is = surface.is()
				local focused = is.focused
				if is.asks then
					node.focus({ preventScroll = true })
					if focused then focused(true, false) end
				end
			end
		end
	end
end
--: is_function(M.new, { Options }, { Function({}, {}) })

return M

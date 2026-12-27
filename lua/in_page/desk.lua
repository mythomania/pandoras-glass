-- Where the windows in a page are: each is an element with a place that window.stack says, and is moved and resized with the pointer. Where two don't fit beside each other, the active one fills the page, which the browser then scrolls as any other.
--
--   desk.new(browser, activated) -> a Desk. activated(id): another window is active, or none
--     desk.add(id, root, w, h, at) -> an Entry. at: where it was the last time, or nil. entry.keep() is called before another window becomes active, and entry.moved() when the person has put it elsewhere, so set these
--     desk.remove(id) -> whether it was active; then another one is now
--     desk.activate(id): brings it to the front. desk.active() -> its id, or nil
--     desk.is_single(): only one is shown at a time
--     desk.stands(id): window.stack's One, or nil: its own place and size, also while it fills the page
--     desk.place(): shows what has changed, after windows were removed. desk.focus(): the active one gets the keyboard focus
--     desk.fill(id): whether it fills the page is turned around
--     desk.move(id, e): from now on that pointer moves the window -> whether that is possible. desk.drag(e): it has moved since it was pressed
local browsers = require("web.browser")
local stacks = require("window.stack")

local M = {}

-- Logical pixels: how far outside of a window it's still resized.
local EDGE = 10

--: Entry = { root = browsers.Element, keep = Function({}, {}), moved = Function({}, {}), y = Number, is_shown = Boolean }
--: At = { x = Number, y = Number, is_filling = Boolean }
--: Held = { pointer = Number, x = Number, y = Number, by = Function({ Number, Number }, {}), done = Function({}, {}) }
--: Edge = { id = String, at = stacks.Placed, across = Number, down = Number }
--: Desk = { add = Function({ String, browsers.Element, Number, Number, Optional(At) }, { Entry }), remove = Function({ String }, { Boolean }), activate = Function({ String }, {}), active = Function({}, { Optional(String) }), is_single = Function({}, { Boolean }), stands = Function({ String }, { Optional(stacks.One) }), fill = Function({ String }, {}), move = Function({ String, browsers.PointerEvent }, { Boolean }), drag = Function({ browsers.PointerEvent }, {}), place = Function({}, {}), focus = Function({}, {}) }

function M.new(browser, activated)
	--: is(browser, browsers.Window); is(activated, Function({ Optional(String) }, {}))
	local document = browser.document
	local page, node = document.documentElement, document.createElement("main")
	node.className = "desk"
	document.body.replaceChildren(node)
	local stack = stacks.new(browser.innerWidth, browser.innerHeight)
	local all = {} --: is(all, Map(String, Entry))
	local held = nil --: is(held, Optional(Held))

	-- Has every window where the stack says it is.
	local function place()
		local is_single, active = stack:is_single(), stack:active()
		-- A window that fills the page is scrolled with it, and that place belongs to the document.
		if not node.classList.contains("overlaps") then
			for _, one in pairs(all) do if one.is_shown then one.y = page.scrollTop end end
		end
		node.classList.toggle("overlaps", not is_single)
		for id, one in pairs(all) do
			local at, root = stack:placed(id), one.root
			if at then
				local style = root.style
				local function put(name, value)
					--: is(name, String); is(value, String)
					if is_single then style.removeProperty(name) else style.setProperty(name, value) end
				end
				root.hidden = not at.is_shown
				root.classList.toggle("active", id == active)
				root.classList.toggle("filling", at.is_filling)
				put("left", at.x .. "px")
				put("top", at.y .. "px")
				put("width", at.w .. "px")
				put("height", at.h .. "px")
				put("z-index", tostring(at.order))
				if is_single and at.is_shown and not one.is_shown then page.scrollTop = one.y end
				one.is_shown = is_single and at.is_shown
			end
		end
	end

	local function activate(id)
		--: is(id, String)
		local own = all[id]
		if not own then return end
		if stack:active() ~= id then
			for _, one in pairs(all) do one.keep() end
			stack:raise(id)
			place()
			activated(id)
		end
		if not own.root.contains(document.activeElement) then own.root.focus({ preventScroll = true }) end
	end

	browser.listen.resize(function()
		stack:fit(page.clientWidth, browser.innerHeight)
		place()
	end)

	-- Resizing, by what is just outside of the edges, so that nothing in a window is covered: the highest window whose edge is there, and which of its edges: -1 for the left or upper one, 1 for the others.
	local function edge_at(e)
		--: is(e, browsers.PointerEvent)
		if browser.Element.of(e.target) ~= node or stack:is_single() then return nil end
		local x, y, found = e.clientX, e.clientY, nil --: is(found, Optional(Edge))
		for id in pairs(all) do
			local at = stack:placed(id)
			if at and not at.is_filling and not (found and found.at.order > at.order) and x >= at.x - EDGE and x <= at.x + at.w + EDGE and y >= at.y - EDGE and y <= at.y + at.h + EDGE then
				found = { id = id, at = at, across = x < at.x and -1 or x > at.x + at.w and 1 or 0, down = y < at.y and -1 or y > at.y + at.h and 1 or 0 }
			end
		end
		return found
	end
	--: is_function(edge_at, { browsers.PointerEvent }, { Optional(Edge) })
	local function hold(e, by, done)
		--: is(e, browsers.PointerEvent); is(by, Function({ Number, Number }, {})); is(done, Function({}, {}))
		node.setPointerCapture(e.pointerId)
		held = { pointer = e.pointerId, x = e.clientX, y = e.clientY, by = by, done = done }
	end
	local function drag(e)
		--: is(e, browsers.PointerEvent)
		if not held then return end
		held.by(e.clientX - held.x, e.clientY - held.y)
		place()
	end
	node.listen.pointerdown(function(e)
		local edge = nil --: is(edge, Optional(Edge))
		if e.button == 0 then edge = edge_at(e) end
		if not edge then return end
		local id, at, across, down = edge.id, edge.at, edge.across, edge.down
		activate(id)
		hold(e, function(dx, dy) stack:resize(id, across < 0 and at.x + dx or at.x, down < 0 and at.y + dy or at.y, at.w + across * dx, at.h + down * dy) end, function()
			local own = all[id]
			if own then own.moved() end
		end)
	end)
	node.listen.pointermove(function(e)
		if held and held.pointer == e.pointerId then return drag(e) end
		local edge = edge_at(e)
		local across, down = edge and edge.across or 0, edge and edge.down or 0
		if across == 0 and down == 0 then return node.style.removeProperty("cursor") end
		node.style.setProperty("cursor", down == 0 and "ew-resize" or across == 0 and "ns-resize" or across == down and "nwse-resize" or "nesw-resize")
	end)
	local function let_go()
		local was = held
		held = nil
		if was then was.done() end
	end
	node.listen.pointerup(function(e)
		drag(e)
		let_go()
	end)
	node.listen.pointercancel(let_go)

	return { add = function(id, root, w, h, at)
		for _, one in pairs(all) do one.keep() end
		stack:add(id, w, h)
		if at then
			stack:move(id, at.x, at.y)
			stack:fill(id, at.is_filling)
		end
		node.append(root)
		local own = { root = root, keep = function() end, moved = function() end, y = 0, is_shown = false } --: is(own, Entry)
		all[id] = own
		place()
		return own
	end, remove = function(id)
		local own, was_active = all[id], stack:active() == id
		stack:remove(id)
		all[id] = nil
		if own then own.root.remove() end
		return was_active
	end, place = place, activate = activate, active = function() return stack:active() end, is_single = function() return stack:is_single() end, focus = function()
		local id = stack:active()
		local own = id and all[id]
		if own then own.root.focus({ preventScroll = true }) end
	end, stands = function(id)
		local one = stack:find(id)
		return one
	end, fill = function(id)
		local at, own = stack:placed(id), all[id]
		if not at or not own then return end
		stack:fill(id, not at.is_filling)
		place()
		own.moved()
	end, move = function(id, e)
		local at, own = stack:placed(id), all[id]
		if not at or not own or at.is_filling then return false end
		hold(e, function(dx, dy) stack:move(id, at.x + dx, at.y + dy) end, function() own.moved() end)
		return true
	end, drag = drag }
end
--: is_function(M.new, { browsers.Window, Function({ Optional(String) }, {}) }, { Desk })

return M

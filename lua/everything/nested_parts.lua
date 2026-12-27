-- Things shown by their own Ways in parts of a window's view, such as the files on a board (everything.nested). The view places them (way.Around's nest); here they are opened and get the window's input.
--
--   It's an everything.presentation's nest_in.
--   Only the one with the focus counts for everything.nested's route: what it says, its toolbar and its buttons for editing and saving take the place of the window's own while the focus is in it, and of no other.
local nested = require("everything.nested")
local presentations = require("everything.presentation")
local thing = require("everything.thing")
local way = require("everything.way")

return function(o)
	--: is(o, presentations.NestIn)
	local all, state = {}, o.options.kept:state() --: is(all, List(nested.Nested))
	-- Read while something is described, that is described again when the focus enters or leaves it.
	local function holds(one)
		--: is(one, nested.Nested)
		local at = one.outside("")
		return at ~= "" and state:holds(at)
	end
	--: is_function(holds, { nested.Nested }, { Boolean })
	local routed = nested.route(o.options, function()
		local out = {} --: is(out, List(nested.Nested))
		for _, one in ipairs(all) do if holds(one) then out[#out + 1] = one end end
		return out
	end)
	local closed = routed.closed
	routed.closed = function(is_lost)
		local ones = all
		all = {}
		for _, one in ipairs(ones) do one.close(is_lost) end
		closed(is_lost)
	end
	-- The window as what is nested sees it: Escape in it doesn't hide the window's controls, so that it's left for the view to leave it.
	local real, seen = nil, nil --: is(real, Optional(presentations.Window)); is(seen, Optional(presentations.Window))
	local function window()
		local own = o.window()
		if own == real then return seen end
		real, seen = own, own and {
			open_chooser = own.open_chooser,
			close = own.close,
			forget = own.forget,
			go_to = own.go_to,
			come_forward = own.come_forward,
			set_title = own.set_title,
			size = own.size,
			reshape = own.reshape,
			copy = own.copy,
			copied = own.copied,
			clipboard = own.clipboard,
			at = own.at,
			box = own.box,
			open_menu = own.open_menu,
			hide_controls = function() return false end,
			move = own.move,
			drag = own.drag,
			tools = own.tools,
		} or nil
		return seen
	end
	--: is_function(window, {}, { Optional(presentations.Window) })
	local function nest(one, told)
		--: is(one, thing.Thing); is(told, Function({ Boolean, String }, {}))
		local new = nested.new({ person = o.person, is_quiet = true, window = window, close = o.close })
		local focus = nil --: is(focus, Optional(Function({}, {})))
		all[#all + 1] = new
		o.open(one, new.presentation, function(is_open, why, enter)
			focus = enter
			told(is_open, why)
		end)
		local out = { element = new.element, has_focus = function()
			-- Once the focus is in it, it's quiet again.
			new.has_focus()
			return holds(new)
		end, enter = function()
			local go, there = focus, new.given()
			if not there then return end
			new.use()
			-- Without a text in it: whatever in it can have the focus first.
			if go then go() else there.kept:state():ask("") end
		end, close = function()
			for i, other in ipairs(all) do if other == new then table.remove(all, i) end end
			new.close(false)
		end } --: is(out, way.Nest)
		return out
	end
	--: is_function(nest, { thing.Thing, Function({ Boolean, String }, {}) }, { Optional(way.Nest) })
	return routed, nest
end

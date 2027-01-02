-- Things shown by their own Ways in parts of a window's view, such as the files on a board (pdog.embedded_viewer). The view places them (way.Around's nest); here they are opened and get the window's input.
--
--   embedded_viewers(formatted_text_view_constructor, options) -> what nest_in of pdog.presentation returns for the options
--   Only the one with the focus counts for pdog.embedded_viewer's route: what it says, its toolbar and its buttons for editing and saving take the place of the window's own while the focus is in it, and of no other.
local formatted_text_view = require("ui.formatted_text_view")
local nested = require("pdog.embedded_viewer")
local presentations = require("pdog.presentation")
local thing = require("pdog.resource")
local way = require("pdog.viewer")

return function(formatted_text_view_constructor, o)
	--: is(formatted_text_view_constructor, formatted_text_view.CreateFormattedTextView); is(o, presentations.NestIn)
	local all, state = {}, o.options.ui_state:get_interaction_state() --: is(all, List(nested.Nested))
	-- Read while something is described, that is described again when the focus enters or leaves it.
	local function holds(one)
		--: is(one, nested.Nested)
		--: returns(Boolean)
		local at = one.outside("")
		return at ~= "" and state:has_focus_within(at)
	end
	local routed = nested.route(o.options, function()
		local out = {} --: is(out, List(nested.Nested))
		for _, one in ipairs(all) do if holds(one) then out[#out + 1] = one end end
		return out
	end)
	local closed = routed.on_closed
	routed.on_closed = function(is_lost)
		local ones = all
		all = {}
		for _, one in ipairs(ones) do one.close(is_lost) end
		closed(is_lost)
	end
	-- The window as what is nested sees it: Escape in it doesn't hide the window's controls, so that it's left for the view to leave it.
	local real, seen = nil, nil --: is(real, Optional(presentations.Window)); is(seen, Optional(presentations.Window))
	local function window()
		--: returns(Optional(presentations.Window))
		local own = o.window()
		if own == real then return seen end
		real, seen = own, own and {
			open_chooser = own.open_chooser,
			close = own.close,
			forget = own.forget,
			switch_to_window = own.switch_to_window,
			request_activation = own.request_activation,
			set_title = own.set_title,
			size = own.size,
			move_and_resize = own.move_and_resize,
			copy = own.copy,
			read_clipboard = own.read_clipboard,
			clipboard = own.clipboard,
			list_element_paths_at = own.list_element_paths_at,
			box = own.box,
			open_menu = own.open_menu,
			hide_controls = function() return false end,
			move = own.move,
			drag = own.drag,
			presentation_actions = own.presentation_actions,
		} or nil
		return seen
	end
	local function nest(one, told)
		--: is(one, thing.Resource); is(told, Function({ Boolean, String }, {}))
		local new = nested.new({ formatted_text_view_constructor = formatted_text_view_constructor, person = o.person, is_quiet = true, window = window, close = o.close })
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
			if go then go() else there.ui_state:get_interaction_state():request_focus("") end
		end, close = function()
			for i, other in ipairs(all) do if other == new then table.remove(all, i) end end
			new.close(false)
		end } --: is(out, way.Nest)
		return out
	end
	--: is(nest, presentations.Nester)
	return routed, nest
end

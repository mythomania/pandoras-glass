-- Functions that return the ControlProperties of common controls: their behavior without their appearance. Sources of the keyboard
-- behavior: the ARIA Authoring Practices for buttons, checkboxes and lists, and for text fields what GTK, Qt and browsers on Linux have in
-- common.
local scroll_bars = require("ui.bar")
local controls = require("ui.control")

local M = {}

local max, min = math.max, math.min

-- should_preserve_focus: a press doesn't move the focus.
--: ButtonOptions = { name = String, press = Function({}, {}), is_disabled = Optional(Boolean), should_preserve_focus = Optional(Boolean) }
--: is_data_type(ButtonOptions)

function M.create_button_control(options)
	--: is(options, ButtonOptions)
	--: returns(controls.ControlProperties)
	return {
		role = "button", name = options.name, is_disabled = options.is_disabled, is_focusable = true, should_preserve_focus = options.should_preserve_focus,
		press = function() options.press() end,
		on_key = function(key_event)
			if key_event.key_name ~= "enter" and key_event.text ~= " " then return false end
			-- Ignore repeated key events.
			if not key_event.is_repeat then options.press() end
			return true
		end,
	}
end

-- follow: called when the link is pressed.
--: LinkOptions = { name = String, follow = Function({}, {}) }
--: is_data_type(LinkOptions)

function M.create_link_control(options)
	--: is(options, LinkOptions)
	--: returns(controls.ControlProperties)
	return {
		role = "link", name = options.name, is_focusable = true,
		press = function() options.follow() end,
		on_key = function(key_event)
			if key_event.key_name ~= "enter" then return false end
			if not key_event.is_repeat then options.follow() end
			return true
		end,
	}
end

-- A button that shows or hides the content below it. set_open(is_open): receives the new state.
--: DisclosureOptions = { name = String, is_open = Boolean, set_open = Function({ Boolean }, {}) }
--: is_data_type(DisclosureOptions)

function M.create_disclosure_control(options)
	--: is(options, DisclosureOptions)
	--: returns(controls.ControlProperties)
	local button_control = M.create_button_control({ name = options.name, press = function() options.set_open(not options.is_open) end })
	button_control.is_expanded = options.is_open
	return button_control
end

-- checked_state: "true", "false", or "mixed" if it stands for several values that differ. set_checked(is_checked): receives the new state.
--: CheckboxOptions = { name = String, checked_state = controls.CheckedState, set_checked = Function({ Boolean }, {}), is_disabled = Optional(Boolean) }
--: is_data_type(CheckboxOptions)

function M.create_checkbox_control(options)
	--: is(options, CheckboxOptions)
	--: returns(controls.ControlProperties)
	local function change() options.set_checked(options.checked_state ~= "true") end
	return {
		role = "checkbox", name = options.name, checked_state = options.checked_state, is_disabled = options.is_disabled, is_focusable = true,
		press = change, set_checked = options.set_checked,
		on_key = function(key_event)
			if key_event.text ~= " " then return false end
			if not key_event.is_repeat then change() end
			return true
		end,
	}
end

-- A modal dialog. The first control inside gets the focus unless another one requests it. close: called for Escape.
--: DialogOptions = { name = String, close = Function({}, {}) }
--: is_data_type(DialogOptions)

function M.create_dialog_control(options)
	--: is(options, DialogOptions)
	--: returns(controls.ControlProperties)
	return { role = "dialog", name = options.name, is_modal = true, on_key = function(key_event)
		if key_event.key_name ~= "escape" then return false end
		if not key_event.is_repeat then options.close() end
		return true
	end }
end

-- scroll_bar_state: that of the view. min_thumb_length_px: must be the same as for drawing the thumb.
-- on_track_press(visible_start, is_before_thumb): called when the track beside the thumb is pressed, because desktops differ in what this
-- does. visible_start: the scroll position at which the thumb would be centered there. Returns whether the pointer drags the center of the
-- thumb from now on.
--: ScrollBarOptions = {
--:   is_horizontal = Optional(Boolean), name = String, scroll_bar_state = scroll_bars.ScrollBarState, min_thumb_length_px = Number, on_track_press = Function({ Number, Boolean }, { Boolean }),
--: }
--: is_data_type(ScrollBarOptions)

function M.create_scroll_bar_control(options)
	--: is(options, ScrollBarOptions)
	--: returns(controls.ControlProperties)
	local scroll_bar_state = options.scroll_bar_state
	return {
		role = "scrollbar", name = options.name, wheel_scroll_bar = scroll_bar_state, should_preserve_focus = true, is_horizontal = options.is_horizontal,
		on_drag = function(drag_event)
			local visible_start, visible_end = scroll_bar_state.visible_start, scroll_bar_state.visible_end
			local visible_fraction = visible_end - visible_start
			if visible_fraction >= 1 or drag_event.is_end then return end
			local pointer_px, track_length_px = options.is_horizontal and drag_event.x or drag_event.y, options.is_horizontal and drag_event.element_width or drag_event.element_height
			local thumb_start_px, thumb_length_px = scroll_bars.compute_thumb_extent(visible_start, visible_end, track_length_px, options.min_thumb_length_px)
			local free_track_px = max(1e-9, track_length_px - thumb_length_px)
			if drag_event.is_start then
				scroll_bar_state.grab_offset_px = nil
				if pointer_px >= thumb_start_px and pointer_px < thumb_start_px + thumb_length_px then scroll_bar_state.grab_offset_px = pointer_px - thumb_start_px
				elseif options.on_track_press(max(0, min((pointer_px - thumb_length_px / 2) / free_track_px, 1)) * (1 - visible_fraction), pointer_px < thumb_start_px) then scroll_bar_state.grab_offset_px = thumb_length_px / 2 end
			else
				local grab_offset_px = scroll_bar_state.grab_offset_px
				if grab_offset_px then scroll_bar_state:scroll_to_fraction(max(0, min((pointer_px - grab_offset_px) / free_track_px, 1)) * (1 - visible_fraction)) end
			end
		end,
	}
end

return M

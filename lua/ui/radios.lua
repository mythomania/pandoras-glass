-- ARIA's radio group, with the keyboard behavior of the ARIA Authoring Practices: Tab moves to the selected radio button, and the arrow
-- keys move to the next one and select it. Doesn't define the appearance. Create a RadioGroup outside of the parts of a UI.
local change_tracking = require("object_store.change_tracking")
local controls = require("ui.control")

local M = {}

--: RadioGroupOptions = {
--:   name = String, source = controls.ItemSource, selected_key = Optional(String), on_value_changed = Function({ String }, {}), disabled = Optional(Boolean),
--:   is_right_to_left = Boolean,
--: }
--: is_data_type(RadioGroupOptions)

local RadioGroup = {}
RadioGroup.__index = RadioGroup

-- focus_requested_key: the radio button that gets the focus when its element is created again.
function M.new()
	--: returns(RadioGroup)
	return setmetatable({ focus_requested_key = nil, changes = change_tracking.create_change_log() }, RadioGroup)
end

-- In left-to-right text.
local ITEM_DELTA_BY_KEY = { up = -1, down = 1, left = -1, right = 1 }
--: is(ITEM_DELTA_BY_KEY, Map(String, Number))

function RadioGroup:get_group_control(options)
	--: is(options, RadioGroupOptions)
	--: returns(controls.ControlProperties)
	return { role = "radiogroup", name = options.name, is_disabled = options.disabled }
end

function RadioGroup:get_radio_control(options, key)
	--: is(options, RadioGroupOptions)
	--: is(key, String)
	--: returns(controls.ControlProperties)
	self.changes:record_read("")
	local source, is_checked = options.source, options.selected_key == key
	return {
		role = "radio", name = source.get_name(key), checked_state = is_checked and "true" or "false", is_disabled = options.disabled,
		is_focusable = is_checked or not options.selected_key and source.find_key_at(1) == key, is_focus_requested = self.focus_requested_key == key,
		press = function()
			if not is_checked then
				self.focus_requested_key = key
				self.changes:record_change("")
				options.on_value_changed(key)
			end
		end,
		on_focus_change = function(focus_change)
			if focus_change.is_focused then self.focus_requested_key = nil end
		end,
		on_key = function(key_event)
			local item_delta = ITEM_DELTA_BY_KEY[key_event.key_name or ""]
			if item_delta and options.is_right_to_left and (key_event.key_name == "left" or key_event.key_name == "right") then item_delta = -item_delta end
			local new_key = item_delta and source.find_key_at(((source.find_index_of(key) or 1) + item_delta - 1) % source.count_items() + 1) or key_event.text == " " and key or nil
			if not new_key then return false end
			if new_key ~= options.selected_key then
				self.focus_requested_key = new_key
				self.changes:record_change("")
				options.on_value_changed(new_key)
			end
			return true
		end,
	}
end

M.RadioGroup = RadioGroup

return M

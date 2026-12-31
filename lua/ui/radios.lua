-- ARIA's radio group, with the keyboard behavior of its Authoring Practices: Tab moves to the selected
-- radio button; arrow keys move to the next one and select it. It doesn't define the appearance.
--
--   radios.new() -> radios; create one for each UI, outside of its parts
--   radios:is(o): for the group; radios:radio(o, key): for each radio button
local change_tracking = require("object_store.change_tracking")
local controls = require("ui.control")

local M = {}

--: RadioGroupOptions = {
--:   name = String, source = controls.Source, selected_key = Optional(String), on_value_changed = Function({ String }, {}), disabled = Optional(Boolean),
--:   is_right_to_left = Boolean,
--: }

local RadioGroup = {}
RadioGroup.__index = RadioGroup

-- wants: the key of the radio button that should get the focus as soon as possible.
function M.new() return setmetatable({ focus_requested_key = nil, changes = change_tracking.new() }, RadioGroup) end

local ITEM_DELTA_BY_KEY = { up = -1, down = 1, left = -1, right = 1 }
--: is(ITEM_DELTA_BY_KEY, Map(String, Number))

function RadioGroup:get_group_control(options)
	--: is(options, RadioGroupOptions)
	--: returns(controls.ControlProperties)
	return { role = "radiogroup", name = options.name, disabled = options.disabled }
end

function RadioGroup:get_radio_control(options, key)
	--: is(options, RadioGroupOptions)
	--: is(key, String)
	--: returns(controls.ControlProperties)
	self.changes:read("")
	local source, is_checked = options.source, options.selected_key == key
	return {
		role = "radio", name = source.name(key), checked = is_checked and "true" or "false", disabled = options.disabled,
		focusable = is_checked or not options.selected_key and source.key_at(1) == key, is_focus_requested = self.focus_requested_key == key,
		press = function()
			if not is_checked then
				self.focus_requested_key = key
				self.changes:record_change("")
				options.on_value_changed(key)
			end
		end,
		focused = function(has_focus)
			if has_focus then self.focus_requested_key = nil end
		end,
		key = function(key_event)
			local item_delta = ITEM_DELTA_BY_KEY[key_event.key or ""]
			if item_delta and options.is_right_to_left and (key_event.key == "left" or key_event.key == "right") then item_delta = -item_delta end
			local new_key = item_delta and source.key_at(((source.index_of(key) or 1) + item_delta - 1) % source.count() + 1) or key_event.text == " " and key or nil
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

M.Radios = RadioGroup

return M

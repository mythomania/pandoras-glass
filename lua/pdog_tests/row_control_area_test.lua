-- A row of buttons that is arranged with the mouse (controls.row_control_area).
local action_button_controls = require("controls.action_button_control")
local arranged_control_sources = require("controls.arranged_control_source")
local buttons = require("ui.buttons")
local change_tracking = require("object_store.change_tracking")
local control_arrangement_editors = require("controls.stored_control_arrangement_editor")
local persistent_state = require("ui.persistent_state")
local row_control_areas = require("controls.row_control_area")
local test_windows = require("ui.test_window")
local support = ...
local eq = support.eq
local T = {}

local LABELS = { previous_item = "Previous item", edit = "Edit", share = "Share with a device", close = "Close" }

local function open_row(disabled_action_id, row_width_px)
	local arranged_control_ids, pressed_action_ids, row_changes = nil, {}, change_tracking.create_change_log()
	local arrangement = { control_arrangement_store = {
		read_control_arrangement = function() return { control_arrangement_state_id = table.concat(arranged_control_ids or { "default" }, " "), arranged_control_ids = arranged_control_ids }, nil end,
		replace_control_arrangement = function(new_control_ids)
			arranged_control_ids = new_control_ids
			row_changes:record_change("row")
			return { control_arrangement_state_id = "", arranged_control_ids = new_control_ids }, nil
		end,
	}, default_arranged_control_ids = { "previous_item", "edit", "share", "close" } }
	local styles = {}
	local user_preferences = { is_right_to_left = false, get_text_style = function(size)
		styles[size] = styles[size] or support.style(size)
		return styles[size]
	end }
	local button_options = { user_preferences = user_preferences, colors = { background_color = 0xff202020, border_color = 0xff404040, text_color = 0xffffffff, destructive_text_color = 0xffff0000, secondary_text_color = 0xffaaaaaa,
		active_background_color = 0xff303030, selected_text_background_color = 0xff0000ff, corner_radius_px = 4 }, on_button_pressed = function(action_id) pressed_action_ids[#pressed_action_ids + 1] = action_id end, on_hint_changed = function() end }
	local row = row_control_areas.create_row_control_area({
		row_control_source = arranged_control_sources.create_arranged_control_source(arrangement), row_arrangement_editor = control_arrangement_editors.create_stored_control_arrangement_editor(arrangement),
		row_accessibility_label = "Actions", redraw_row_control_area = function() row_changes:record_change("row") end, show_row_arrangement_error = error, is_row_order_held = function() return false end,
		find_user_interface_control = function(control_id)
			return LABELS[control_id] and action_button_controls.create_action_button_control({ create_button = buttons.create_button, get_action_button_options = function() return button_options end,
				describe_action_button = function() return { id = control_id, label = LABELS[control_id], is_button_disabled = control_id == disabled_action_id } end }) or nil
		end })
	local window = test_windows.new({ user_preferences = user_preferences, glyphs = support.glyphs(), memory = support.memory, ui_state = persistent_state.new(nil), width = 600, height = 300, clock = { now_ms = 0 }, create_root_element = function()
		row_changes:record_read("row")
		return (row.create_control_area_element(row_width_px or 600))
	end })
	local function get_center(action_id)
		local node = window:get_node("button", LABELS[action_id])
		return node.drawn_x + node.width / 2, node.drawn_y + node.height / 2
	end
	return { window = window, get_center = get_center, list_shown = function()
		local shown = {}
		for action_id, label in pairs(LABELS) do
			local node = window:find_node("button", label)
			if node and node.drawn_x + node.width <= (row_width_px or 600) then shown[#shown + 1] = { action_id = action_id, left = node.drawn_x } end
		end
		table.sort(shown, function(a, b) return a.left < b.left end)
		for i, one in ipairs(shown) do shown[i] = one.action_id end
		return table.concat(shown, " ")
	end, list_stored = function() return arranged_control_ids and table.concat(arranged_control_ids, " ") end, list_pressed = function() return table.concat(pressed_action_ids, " ") end }
end

function T.a_dragged_button_moves_and_is_not_pressed()
	local row = open_row()
	eq(row.list_shown(), "previous_item edit share close")
	local x, y = row.get_center("close")
	local to_x = row.get_center("previous_item")
	row.window:drag(x, y, to_x - 10, y)
	eq(row.list_stored(), "close previous_item edit share")
	eq(row.list_shown(), "close previous_item edit share")
	x, y = row.get_center("close")
	row.window:drag(x, y, 590, y)
	eq(row.list_shown(), "previous_item edit share close")
	eq(row.list_pressed(), "")
end

function T.the_row_shows_the_result_while_a_button_is_dragged()
	local row = open_row()
	local x, y = row.get_center("close")
	local modifiers = { device = "mouse", is_shift_pressed = false, is_ctrl_pressed = false, time_ms = 0 }
	row.window.input:press_button(x, y, "left", modifiers)
	-- Small steps, as with a hand: the buttons are of different widths.
	local previous_order, order_change_count = row.list_shown(), 0
	for step_x = x, 5, -3 do
		row.window:move_pointer(step_x, y)
		if row.list_shown() ~= previous_order then previous_order, order_change_count = row.list_shown(), order_change_count + 1 end
	end
	eq(row.list_shown(), "close previous_item edit share")
	eq(order_change_count, 3)
	eq(row.list_stored(), nil)
	-- Back to where it was: nothing has changed, and it isn't a click.
	row.window:move_pointer(x, y)
	row.window.input:release_button(x, y)
	row.window:process_pending_changes()
	eq(row.list_shown(), "previous_item edit share close")
	eq(row.list_stored(), nil)
	eq(row.list_pressed(), "")
end

function T.a_click_that_slips_still_presses()
	local row = open_row()
	local x, y = row.get_center("edit")
	row.window:drag(x, y, x + 8, y + 2)
	eq(row.list_pressed(), "edit")
	eq(row.list_stored(), nil)
	row.window:press_element("button", "Close")
	eq(row.list_pressed(), "edit close")
end

function T.a_button_that_is_dragged_out_is_removed()
	local row = open_row()
	local x, y = row.get_center("share")
	row.window:drag(x, y, x, y + 150)
	eq(row.list_shown(), "previous_item edit close")
	eq(row.list_stored(), "previous_item edit close")
	-- Out and back in again.
	x, y = row.get_center("close")
	row.window.input:press_button(x, y, "left", { device = "mouse", is_shift_pressed = false, is_ctrl_pressed = false, time_ms = 5000 })
	row.window:move_pointer(x, y + 150)
	eq(row.list_shown(), "previous_item edit")
	row.window:move_pointer(x, y)
	eq(row.list_shown(), "previous_item edit close")
	row.window.input:release_button(x, y)
	row.window:process_pending_changes()
	eq(row.list_stored(), "previous_item edit close")
	eq(row.list_pressed(), "")
end

function T.a_disabled_button_moves_but_does_nothing()
	local row = open_row("share")
	row.window:press_element("button", LABELS.share)
	local x, y = row.get_center("share")
	row.window:drag(x, y, x + 8, y)
	eq(row.list_pressed(), "")
	row.window:drag(x, y, 5, y)
	eq(row.list_shown(), "share previous_item edit close")
end

function T.what_does_not_fit_is_left_out_but_stays_in_the_arrangement()
	local row = open_row(nil, 200)
	eq(row.list_shown(), "previous_item edit")
	local x, y = row.get_center("edit")
	row.window:drag(x, y, 2, y)
	eq(row.list_stored(), "edit previous_item share close")
	-- To the visible end, and past the edge.
	x, y = row.get_center("edit")
	row.window:drag(x, y, 199, y)
	eq(row.list_stored(), "previous_item edit share close")
	x, y = row.get_center("previous_item")
	row.window:drag(x, y, 500, y)
	eq(row.list_stored(), "edit previous_item share close")
	eq(row.list_shown(), "edit previous_item")
end

return T

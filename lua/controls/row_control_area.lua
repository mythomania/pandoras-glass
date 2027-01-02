-- Shows the controls of a source in a row, in which they can be dragged to another place if the row has an editor. A control that is dragged out of such a row is removed from it.
-- Controls can be dragged into a row with an editor from the row directly above it, which has its drop target.
-- While a control is dragged, the rows already look as they will afterwards.
-- A row that wraps shows all of its controls, on as many lines as they need. It keeps its number of lines while a control is dragged, as the rows are placed by their height and the pointer's position in them would change with it:
-- until the drag ends, what no longer fits stays on the last line, beyond the width. A row that doesn't wrap has one line. It skips a control that doesn't fit on it, and shows the following ones that do.
local control_arrangement_editors = require("controls.control_arrangement_editor")
--: local control_arrangement_stores = require("controls.control_arrangement_store")
local controls = require("ui.control")
local elements = require("ui.elements")
local user_interface_control_areas = require("controls.user_interface_control_area")
local user_interface_control_drop_targets = require("controls.user_interface_control_drop_target")
local user_interface_control_sources = require("controls.user_interface_control_source")
local user_interface_controls = require("controls.user_interface_control")

local M = {}

-- In logical pixels. REMOVAL_DISTANCE_PX: how far above or below the row a control has to be dragged to be removed.
local CONTROL_GAP_PX, REMOVAL_DISTANCE_PX = 3, 40
-- Right of any screen. The popup that the rows are in can be wider than one of them.
local HIDDEN_CONTROL_LEFT_PX = 100000

-- find_user_interface_control(id): nil if there is no such control (any more).
-- does_row_wrap_controls_onto_more_lines: see above.
-- row_arrangement_editor: nil if the order isn't the person's, such as that of recently used controls.
-- drop_target_of_row_below: that of the row that is shown directly below this one and begins at the same place, if controls can be dragged into it.
-- is_row_kept_unchanged(): whether the row keeps the controls that it shows, in their order, whatever the source supplies by then, so that none moves or is replaced under the pointer. Only one for which
-- find_user_interface_control returns nil goes. redraw_row_control_area() has to cause a drawing when that ends.
-- max_shown_control_count: a row that doesn't wrap shows at most this many, the first that fit; nil: all that fit.
-- report_control_drag_in_progress(is_in_progress): called when a drag of one of the row's controls starts and ends, while the row can change its width.
-- open_row_context_menu(): called for the right button on the row. create_empty_row_placeholder_element(): shown while the row has no controls, so that there is something to drop a control on.
-- redraw_row_control_area(): called when the row looks different. show_row_arrangement_error(message): called when a change couldn't be stored.
--: RowControlAreaDependencies = {
--:   row_control_source = user_interface_control_sources.UserInterfaceControlSource, find_user_interface_control = Function({ String }, { Optional(user_interface_controls.UserInterfaceControl) }),
--:   row_arrangement_editor = Optional(control_arrangement_editors.ControlArrangementEditor), row_accessibility_label = String,
--:   redraw_row_control_area = Function({}, {}), show_row_arrangement_error = Function({ String }, {}), is_row_kept_unchanged = Function({}, { Boolean }),
--:   drop_target_of_row_below = Optional(user_interface_control_drop_targets.UserInterfaceControlDropTarget), open_row_context_menu = Optional(Function({}, {})),
--:   create_empty_row_placeholder_element = Optional(Function({}, { elements.Element })), report_control_drag_in_progress = Function({ Boolean }, {}),
--:   does_row_wrap_controls_onto_more_lines = Boolean, max_shown_control_count = Optional(Number),
--: }
--: is_data_type(RowControlAreaDependencies)
-- following_control_id: the control that it's before, nil at the end. grabbed_at_x_px: where on the control the pointer took it.
-- has_left_first_place: letting go at the first place again is then no click.
--: ControlDrag = { dragged_control_id = String, following_control_id = Optional(String), first_following_control_id = Optional(String), grabbed_at_x_px = Number, is_outside_row = Boolean, is_over_drop_target = Boolean, has_left_first_place = Boolean }
-- A control of another row that is held over this one.
--: PreviewedControlDrop = { previewed_control_id = String, previewed_following_control_id = Optional(String) }

-- Where controls of these widths are: a new line begins where the next one doesn't fit, unless there are max_line_count lines already.
local function compute_control_line_positions(control_widths_px, row_width_limit_px, max_line_count)
	--: is(control_widths_px, List(Number)); is(row_width_limit_px, Number); is(max_line_count, Optional(Number))
	--: returns(List(Number), List(Number))
	local left_positions_px, line_numbers = {}, {} --: is(left_positions_px, List(Number)); is(line_numbers, List(Number))
	local left_px, line_number = 0, 1
	for i, width_px in ipairs(control_widths_px) do
		if left_px > 0 and left_px + width_px > row_width_limit_px and (not max_line_count or line_number < max_line_count) then left_px, line_number = 0, line_number + 1 end
		left_positions_px[i], line_numbers[i] = left_px, line_number
		left_px = left_px + width_px + CONTROL_GAP_PX
	end
	return left_positions_px, line_numbers
end

-- Where controls of these widths are on a single line: one that doesn't fit has no position, and takes no room from the following ones.
local function compute_fitting_control_positions(control_widths_px, row_width_limit_px, max_shown_control_count)
	--: is(control_widths_px, List(Number)); is(row_width_limit_px, Number); is(max_shown_control_count, Optional(Number))
	--: returns(Map(Number, Number))
	local left_positions_px = {} --: is(left_positions_px, Map(Number, Number))
	local left_px, shown_control_count = 0, 0
	for i, width_px in ipairs(control_widths_px) do
		if max_shown_control_count and shown_control_count >= max_shown_control_count then break end
		if left_px + width_px <= row_width_limit_px then
			left_positions_px[i], shown_control_count = left_px, shown_control_count + 1
			left_px = left_px + width_px + CONTROL_GAP_PX
		end
	end
	return left_positions_px
end

-- Also returns the row's drop target, which does nothing if the row has no editor.
function M.create_row_control_area(dependencies)
	--: is(dependencies, RowControlAreaDependencies)
	--: returns(user_interface_control_areas.UserInterfaceControlArea, user_interface_control_drop_targets.UserInterfaceControlDropTarget)
	local control_drag = nil --: is(control_drag, Optional(ControlDrag))
	local previewed_control_drop = nil --: is(previewed_control_drop, Optional(PreviewedControlDrop))
	-- All controls that there are, in order, including those that don't fit.
	local existing_control_ids = {} --: is(existing_control_ids, List(String))
	local row_width_limit_px = 0
	-- When each was last laid out.
	local left_px_by_control_id, top_px_by_control_id, width_px_by_control_id = {}, {}, {} --: is(left_px_by_control_id, Map(String, Number)); is(top_px_by_control_id, Map(String, Number)); is(width_px_by_control_id, Map(String, Number))
	local row_line_height_px, row_height_px = 0, 0
	-- Of the row without anything being dragged in it or onto it.
	local line_count_without_drag = 1
	-- The controls that a row that doesn't wrap doesn't show, for the row and the width that this was determined for.
	local left_off_controls_row_state, is_left_off_row_by_control_id = "", {} --: is(is_left_off_row_by_control_id, Map(String, Boolean))

	local function find_following_control_id(control_id)
		--: is(control_id, String)
		--: returns(Optional(String))
		for i, existing_control_id in ipairs(existing_control_ids) do if existing_control_id == control_id then return existing_control_ids[i + 1] end end
		return nil
	end
	-- Goes by the places that the other controls have without this one, so that it doesn't depend on where it was shown before. In a row that doesn't wrap, never returns a place where the control wouldn't fit.
	local function find_following_control_id_at(dragged_control_id, dragged_left_px, dragged_width_px, pointer_y_below_row_top_px)
		--: is(dragged_control_id, String); is(dragged_left_px, Number); is(dragged_width_px, Number); is(pointer_y_below_row_top_px, Number)
		--: returns(Optional(String))
		local other_control_ids, other_widths_px = {}, {} --: is(other_control_ids, List(String)); is(other_widths_px, List(Number))
		for _, control_id in ipairs(existing_control_ids) do
			if control_id == dragged_control_id then continue end
			local width_px = width_px_by_control_id[control_id]
			-- The ones after it have never been shown.
			if not width_px then
				other_control_ids[#other_control_ids + 1] = control_id
				break
			end
			other_control_ids[#other_control_ids + 1], other_widths_px[#other_widths_px + 1] = control_id, width_px
		end
		local does_row_wrap_controls = dependencies.does_row_wrap_controls_onto_more_lines
		local line_count = does_row_wrap_controls and line_count_without_drag or 1
		local left_positions_px, line_numbers = compute_control_line_positions(other_widths_px, row_width_limit_px, line_count)
		local line_number_under_pointer = math.max(1, math.min(line_count, math.floor(pointer_y_below_row_top_px / (row_line_height_px + CONTROL_GAP_PX)) + 1))
		for i, control_id in ipairs(other_control_ids) do
			local left_px, width_px, line_number = left_positions_px[i], other_widths_px[i], line_numbers[i]
			if not left_px or not width_px or not line_number then return control_id end
			if line_number > line_number_under_pointer or line_number == line_number_under_pointer and left_px + width_px / 2 > dragged_left_px then return control_id end
			if not does_row_wrap_controls and left_px + width_px + CONTROL_GAP_PX + dragged_width_px > row_width_limit_px then return control_id end
		end
		return nil
	end
	local function show_arrangement_write_error(write_error)
		--: is(write_error, control_arrangement_stores.ControlArrangementWriteError)
		--: returns()
		if write_error.discriminator == "request rejected" then dependencies.show_row_arrangement_error(write_error.rejection_message)
		elseif write_error.discriminator == "access revoked" then return end
	end
	local control_drop_target = {
		preview_dropped_user_interface_control = function(previewed_control_id, previewed_control_left_px, previewed_control_width_px, pointer_y_below_row_top_px)
			if not dependencies.row_arrangement_editor then return false, nil end
			local is_over_row = pointer_y_below_row_top_px >= 0 and pointer_y_below_row_top_px <= row_height_px + REMOVAL_DISTANCE_PX
			if is_over_row then
				previewed_control_drop = { previewed_control_id = previewed_control_id, previewed_following_control_id = find_following_control_id_at(previewed_control_id, previewed_control_left_px, previewed_control_width_px, pointer_y_below_row_top_px) }
			else previewed_control_drop = nil end
			dependencies.redraw_row_control_area()
			return is_over_row, nil
		end,
		cancel_dropped_control_preview = function()
			if not previewed_control_drop then return true, nil end
			previewed_control_drop = nil
			dependencies.redraw_row_control_area()
			return true, nil
		end,
		drop_user_interface_control = function()
			local control_drop_to_complete, row_arrangement_editor = previewed_control_drop, dependencies.row_arrangement_editor
			if not control_drop_to_complete or not row_arrangement_editor then return true, nil end
			previewed_control_drop = nil
			local is_placed, write_error = row_arrangement_editor.place_user_interface_control(control_drop_to_complete.previewed_control_id, control_drop_to_complete.previewed_following_control_id)
			if not is_placed and write_error then show_arrangement_write_error(write_error) end
			dependencies.redraw_row_control_area()
			return true, nil
		end,
	} --: is(control_drop_target, user_interface_control_drop_targets.UserInterfaceControlDropTarget)
	local function finish_control_drag(finished_drag, is_released_over_control, press_control)
		--: is(finished_drag, ControlDrag); is(is_released_over_control, Boolean); is(press_control, Function({}, {}))
		--: returns()
		local row_arrangement_editor, drop_target_below_row = dependencies.row_arrangement_editor, dependencies.drop_target_of_row_below
		control_drag = nil
		dependencies.report_control_drag_in_progress(false)
		if finished_drag.is_over_drop_target and drop_target_below_row then
			drop_target_below_row.drop_user_interface_control()
			return
		end
		-- As for any button, letting go beside it doesn't press it.
		if not finished_drag.has_left_first_place then
			if is_released_over_control then press_control() end
			return
		end
		if not row_arrangement_editor then return end
		local is_changed, write_error = true, nil --: is(is_changed, Optional(Boolean))
		if finished_drag.is_outside_row then is_changed, write_error = row_arrangement_editor.remove_user_interface_control(finished_drag.dragged_control_id)
		elseif finished_drag.following_control_id ~= finished_drag.first_following_control_id then
			is_changed, write_error = row_arrangement_editor.place_user_interface_control(finished_drag.dragged_control_id, finished_drag.following_control_id)
		end
		if not is_changed and write_error then show_arrangement_write_error(write_error) end
	end
	local function cancel_control_drag()
		--: returns()
		local drop_target_below_row = dependencies.drop_target_of_row_below
		if not control_drag then return end
		control_drag = nil
		if drop_target_below_row then drop_target_below_row.cancel_dropped_control_preview() end
		dependencies.report_control_drag_in_progress(false)
		dependencies.redraw_row_control_area()
	end
	local function update_control_drag(current_drag, drag_event)
		--: is(current_drag, ControlDrag); is(drag_event, controls.DragEvent)
		--: returns()
		local control_id, drop_target_below_row = current_drag.dragged_control_id, dependencies.drop_target_of_row_below
		local dragged_left_px, dragged_width_px = (left_px_by_control_id[control_id] or 0) + drag_event.x - current_drag.grabbed_at_x_px, width_px_by_control_id[control_id] or 0
		local pointer_y_below_row_top_px = (top_px_by_control_id[control_id] or 0) + drag_event.y
		if drop_target_below_row then
			current_drag.is_over_drop_target = drop_target_below_row.preview_dropped_user_interface_control(control_id, dragged_left_px, dragged_width_px, pointer_y_below_row_top_px - row_height_px - CONTROL_GAP_PX) == true
			if current_drag.is_over_drop_target then current_drag.has_left_first_place = true end
		end
		if not dependencies.row_arrangement_editor then return end
		current_drag.is_outside_row = pointer_y_below_row_top_px < -REMOVAL_DISTANCE_PX or pointer_y_below_row_top_px > row_height_px + REMOVAL_DISTANCE_PX
		current_drag.following_control_id = find_following_control_id_at(control_id, dragged_left_px, dragged_width_px, pointer_y_below_row_top_px)
		if current_drag.is_outside_row or current_drag.following_control_id ~= current_drag.first_following_control_id then current_drag.has_left_first_place = true end
	end
	local function make_control_draggable(control_id, control)
		--: is(control_id, String); is(control, controls.ControlProperties)
		--: returns()
		local press_control = control.press
		-- A control that is operated by dragging, such as a slider, stays where it is.
		if control.on_drag or not press_control then return end
		control.is_draggable_while_disabled = true
		control.on_drag_cancel = cancel_control_drag
		control.on_drag = function(drag_event)
			if drag_event.is_start then
				local following_control_id = find_following_control_id(control_id)
				control_drag = { dragged_control_id = control_id, following_control_id = following_control_id, first_following_control_id = following_control_id, grabbed_at_x_px = drag_event.x, is_outside_row = false, is_over_drop_target = false, has_left_first_place = false }
				dependencies.report_control_drag_in_progress(true)
			end
			local current_drag = control_drag
			if not current_drag then return end
			update_control_drag(current_drag, drag_event)
			local is_released_over_control = drag_event.x >= 0 and drag_event.x <= drag_event.element_width and drag_event.y >= 0 and drag_event.y <= drag_event.element_height
			if drag_event.is_end then finish_control_drag(current_drag, is_released_over_control, function()
				if control.is_disabled then return end
				press_control({ x = drag_event.x, y = drag_event.y, element_width = drag_event.element_width, element_height = drag_event.element_height, press_count = 1, is_shift_pressed = false, is_ctrl_pressed = drag_event.is_ctrl_pressed, device = drag_event.device })
			end) end
			dependencies.redraw_row_control_area()
		end
	end
	-- The controls of the element that was created last, and the state of its row.
	local created_control_ids, created_row_state = {}, "" --: is(created_control_ids, List(String))
	-- A control that is dragged out of the row, or into the one below, keeps its element, as the end of the drag is only reported to that. It takes no space and is beyond the edge, where it can't be seen.
	local function find_control_id_hidden_during_drag()
		--: returns(Optional(String))
		local current_drag = control_drag
		return current_drag and (current_drag.is_outside_row or current_drag.is_over_drop_target) and current_drag.dragged_control_id or nil
	end
	local function is_dragged_outside(control_id)
		--: is(control_id, Optional(String))
		--: returns(Boolean)
		return control_id ~= nil and control_id == find_control_id_hidden_during_drag()
	end
	local function create_row_layout_manager(available_area_width_px)
		--: is(available_area_width_px, Number)
		--: returns(elements.LayoutManager)
		-- The lines that the children are on, without one that is dragged outside, and the width of the widest line.
		local function arrange_controls_on_row_lines(children, row_wrap_width_px)
			--: is(children, elements.LayoutChildren); is(row_wrap_width_px, Number)
			--: returns(List(Number), List(Number), Number, List(Number))
			local widths_px, child_indexes = {}, {} --: is(widths_px, List(Number)); is(child_indexes, List(Number))
			for i = 1, children.count do
				if is_dragged_outside(created_control_ids[i]) then continue end
				local _, preferred_width_px = children.get_child(i):measure_intrinsic_widths()
				widths_px[#widths_px + 1], child_indexes[#child_indexes + 1] = preferred_width_px, i
			end
			local max_line_count = nil --: is(max_line_count, Optional(Number))
			if not dependencies.does_row_wrap_controls_onto_more_lines then max_line_count = 1
			elseif control_drag or previewed_control_drop then max_line_count = line_count_without_drag end
			local left_positions_px, line_numbers = nil, {} --: is(left_positions_px, Optional(Map(Number, Number))); is(line_numbers, List(Number))
			if dependencies.does_row_wrap_controls_onto_more_lines then
				local wrapped_left_positions_px, wrapped_line_numbers = compute_control_line_positions(widths_px, row_wrap_width_px, max_line_count)
				left_positions_px, line_numbers = {}, wrapped_line_numbers
				for i, left_px in ipairs(wrapped_left_positions_px) do left_positions_px[i] = left_px end
			else left_positions_px = compute_fitting_control_positions(widths_px, row_wrap_width_px, dependencies.max_shown_control_count) end
			local left_px_by_child_index, line_number_by_child_index, widest_line_right_edge_px = {}, {}, 0 --: is(left_px_by_child_index, List(Number)); is(line_number_by_child_index, List(Number))
			for i, child_index in ipairs(child_indexes) do
				local left_px, width_px = left_positions_px[i], widths_px[i] or 0
				if left_px then
					left_px_by_child_index[child_index], line_number_by_child_index[child_index] = left_px, line_numbers[i] or 1
					widest_line_right_edge_px = math.max(widest_line_right_edge_px, left_px + width_px)
				else left_px_by_child_index[child_index] = HIDDEN_CONTROL_LEFT_PX end
			end
			return left_px_by_child_index, line_number_by_child_index, widest_line_right_edge_px, child_indexes
		end
		return { measure_intrinsic_widths = function(children)
			local _, _, widest_line_width_px = arrange_controls_on_row_lines(children, available_area_width_px)
			if not dependencies.does_row_wrap_controls_onto_more_lines then return widest_line_width_px, widest_line_width_px end
			local widest_control_width_px = 0
			for i = 1, children.count do
				local _, preferred_width_px = children.get_child(i):measure_intrinsic_widths()
				widest_control_width_px = math.max(widest_control_width_px, preferred_width_px)
			end
			return widest_control_width_px, widest_line_width_px
		end, place_children = function(children, available_space)
			local does_row_wrap_controls = dependencies.does_row_wrap_controls_onto_more_lines
			-- The popup is narrower than the limit where the screen is.
			local row_wrap_width_px = does_row_wrap_controls and math.min(available_area_width_px, available_space.width) or available_area_width_px
			local left_px_by_child_index, line_number_by_child_index, widest_line_width_px, shown_child_indexes = arrange_controls_on_row_lines(children, row_wrap_width_px + 0.001)
			local control_heights_px, tallest_control_height_px = {}, 0 --: is(control_heights_px, List(Number))
			for i = 1, children.count do
				local child = children.get_child(i)
				local _, preferred_width_px = child:measure_intrinsic_widths()
				local control_width_px, control_height_px = child:measure(preferred_width_px, nil)
				width_px_by_control_id[created_control_ids[i] or ""], control_heights_px[i], tallest_control_height_px = control_width_px, control_height_px, math.max(tallest_control_height_px, control_height_px)
			end
			local line_count, newly_left_off_control_ids = 1, {} --: is(newly_left_off_control_ids, List(String))
			for _, i in ipairs(shown_child_indexes) do
				local control_id, left_px, line_number = created_control_ids[i] or "", left_px_by_child_index[i] or 0, line_number_by_child_index[i]
				local top_px = ((line_number or 1) - 1) * (tallest_control_height_px + CONTROL_GAP_PX)
				children.get_child(i):set_position(left_px, top_px)
				left_px_by_control_id[control_id], top_px_by_control_id[control_id] = left_px, top_px
				if line_number then line_count = math.max(line_count, line_number) else newly_left_off_control_ids[#newly_left_off_control_ids + 1] = control_id end
			end
			local hidden_control_id = find_control_id_hidden_during_drag()
			for i = 1, children.count do
				if not is_dragged_outside(created_control_ids[i]) then continue end
				children.get_child(i):set_position(HIDDEN_CONTROL_LEFT_PX, 0)
				left_px_by_control_id[hidden_control_id or ""], top_px_by_control_id[hidden_control_id or ""] = HIDDEN_CONTROL_LEFT_PX, 0
			end
			if not control_drag and not previewed_control_drop then line_count_without_drag = line_count end
			if does_row_wrap_controls then line_count = line_count_without_drag end
			row_line_height_px, row_width_limit_px = tallest_control_height_px, row_wrap_width_px
			row_height_px = children.count == 0 and 0 or line_count * tallest_control_height_px + (line_count - 1) * CONTROL_GAP_PX
			-- Drawn again without them, so that they can't be pressed or focused.
			if #newly_left_off_control_ids > 0 then
				if left_off_controls_row_state ~= created_row_state then left_off_controls_row_state, is_left_off_row_by_control_id = created_row_state, {} end
				for _, control_id in ipairs(newly_left_off_control_ids) do is_left_off_row_by_control_id[control_id] = true end
				dependencies.redraw_row_control_area()
			end
			return widest_line_width_px, row_height_px
		end }
	end
	-- The same one for as long as the width and the control that is dragged outside are the same, so that the row isn't laid out again while nothing has changed.
	local row_layout_manager, row_layout_state = nil, nil --: is(row_layout_manager, Optional(elements.LayoutManager)); is(row_layout_state, Optional(String))
	local held_control_ids = nil --: is(held_control_ids, Optional(List(String)))
	return { create_control_area_element = function(available_area_width_px)
		local snapshot, read_error = dependencies.row_control_source.read_control_source_snapshot()
		if not snapshot then return nil, read_error end
		local ordered_control_ids, current_drag = snapshot.supplied_control_ids, control_drag
		local previously_shown_control_ids = held_control_ids
		if previously_shown_control_ids and dependencies.is_row_kept_unchanged() then ordered_control_ids = previously_shown_control_ids end
		held_control_ids = ordered_control_ids
		-- The control that a drag in this row, or from the row above, has put elsewhere.
		local previewed_move_control_id, following_control_id = nil, nil --: is(previewed_move_control_id, Optional(String)); is(following_control_id, Optional(String))
		local current_previewed_control_drop = previewed_control_drop
		if current_previewed_control_drop then previewed_move_control_id, following_control_id = current_previewed_control_drop.previewed_control_id, current_previewed_control_drop.previewed_following_control_id
		elseif current_drag and dependencies.row_arrangement_editor then previewed_move_control_id, following_control_id = current_drag.dragged_control_id, current_drag.following_control_id end
		if previewed_move_control_id then
			local is_waiting, reordered_control_ids = true, {} --: is(reordered_control_ids, List(String))
			for _, control_id in ipairs(ordered_control_ids) do
				if is_waiting and not is_dragged_outside(previewed_move_control_id) and control_id == following_control_id then reordered_control_ids[#reordered_control_ids + 1], is_waiting = previewed_move_control_id, false end
				if control_id ~= previewed_move_control_id then reordered_control_ids[#reordered_control_ids + 1] = control_id end
			end
			if is_waiting then reordered_control_ids[#reordered_control_ids + 1] = previewed_move_control_id end
			ordered_control_ids = reordered_control_ids
		end
		local hidden_control_id = find_control_id_hidden_during_drag()
		local row_state = available_area_width_px .. (hidden_control_id and " without " or " ") .. table.concat(ordered_control_ids, " ")
		local children, new_control_ids = {}, {} --: is(children, List(elements.Element)); is(new_control_ids, List(String))
		local new_existing_control_ids = {} --: is(new_existing_control_ids, List(String))
		for _, control_id in ipairs(ordered_control_ids) do
			local user_interface_control = dependencies.find_user_interface_control(control_id)
			if not user_interface_control then continue end
			new_existing_control_ids[#new_existing_control_ids + 1] = control_id
			local is_dragged = current_drag ~= nil and current_drag.dragged_control_id == control_id
			if row_state == left_off_controls_row_state and is_left_off_row_by_control_id[control_id] and not is_dragged then continue end
			local control_element = user_interface_control.create_user_interface_control_element()
			if control_element then
				local control = control_element.discriminator == "group" and control_element.control or nil
				if control and (dependencies.row_arrangement_editor or dependencies.drop_target_of_row_below) then make_control_draggable(control_id, control) end
				children[#children + 1], new_control_ids[#new_control_ids + 1] = control_element, control_id
			end
		end
		created_control_ids, created_row_state, existing_control_ids = new_control_ids, row_state, new_existing_control_ids
		-- Without its element, the end of its drag would never be reported.
		if current_drag then
			local has_element = false
			for _, control_id in ipairs(new_control_ids) do has_element = has_element or control_id == current_drag.dragged_control_id end
			if not has_element then cancel_control_drag() end
		end
		local create_empty_row_placeholder_element = dependencies.create_empty_row_placeholder_element
		if #new_existing_control_ids == 0 and create_empty_row_placeholder_element then children[1] = create_empty_row_placeholder_element() end
		local layout_state = available_area_width_px .. " " .. (hidden_control_id or "") .. (control_drag and " dragging" or previewed_control_drop and " previewing" or "")
		local layout_manager = row_layout_state == layout_state and row_layout_manager or create_row_layout_manager(available_area_width_px)
		row_layout_manager, row_layout_state = layout_manager, layout_state
		local open_row_context_menu = dependencies.open_row_context_menu
		local row_control_properties = { role = "toolbar", name = dependencies.row_accessibility_label, open_context_menu = open_row_context_menu and function() open_row_context_menu() end or nil } --: is(row_control_properties, controls.ControlProperties)
		return { discriminator = "group", key = dependencies.row_accessibility_label, control = row_control_properties, layout_manager = layout_manager, children = children }, nil
	end }, control_drop_target
end

return M

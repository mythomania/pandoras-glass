-- Shows the controls of a source in a row, in which they can be dragged to another place if the row has an editor. A control that is dragged out of the row is removed from it.
-- While a control is dragged, the row already looks as it will afterwards. What doesn't fit isn't shown.
local control_arrangement_editors = require("controls.control_arrangement_editor")
local controls = require("ui.control")
local elements = require("ui.elements")
local user_interface_control_areas = require("controls.user_interface_control_area")
local user_interface_control_sources = require("controls.user_interface_control_source")
local user_interface_controls = require("controls.user_interface_control")

local M = {}

-- In logical pixels. REMOVAL_DISTANCE_PX: how far above or below the row a control has to be dragged to be removed.
local CONTROL_GAP_PX, REMOVAL_DISTANCE_PX = 3, 40

-- find_user_interface_control(id): nil if there is no such control (any more).
-- row_arrangement_editor: nil if the order isn't the person's, such as that of recently used controls.
-- is_row_order_held(): whether the row keeps the controls that it shows, so that none moves under the pointer because it was pressed. redraw_row_control_area() has to cause a drawing when that ends.
-- redraw_row_control_area(): called when the row looks different. show_row_arrangement_error(message): called when a change couldn't be stored.
--: RowControlAreaDependencies = {
--:   row_control_source = user_interface_control_sources.UserInterfaceControlSource, find_user_interface_control = Function({ String }, { Optional(user_interface_controls.UserInterfaceControl) }),
--:   row_arrangement_editor = Optional(control_arrangement_editors.ControlArrangementEditor), row_accessibility_label = String,
--:   redraw_row_control_area = Function({}, {}), show_row_arrangement_error = Function({ String }, {}), is_row_order_held = Function({}, { Boolean }),
--: }
--: is_data_type(RowControlAreaDependencies)
-- following_control_id: the control that it's before, nil at the end. grabbed_at_x_px: where on the control the pointer took it.
-- has_left_first_place: letting go at the first place again is then no click.
--: ControlDrag = { dragged_control_id = String, following_control_id = Optional(String), first_following_control_id = Optional(String), grabbed_at_x_px = Number, is_outside_row = Boolean, has_left_first_place = Boolean }

function M.create_row_control_area(dependencies)
	--: is(dependencies, RowControlAreaDependencies)
	--: returns(user_interface_control_areas.UserInterfaceControlArea)
	local control_drag = nil --: is(control_drag, Optional(ControlDrag))
	-- All controls that there are, in order, including those that don't fit.
	local existing_control_ids = {} --: is(existing_control_ids, List(String))
	local row_width_limit_px = 0
	-- When each was last laid out.
	local left_px_by_control_id, width_px_by_control_id = {}, {} --: is(left_px_by_control_id, Map(String, Number)); is(width_px_by_control_id, Map(String, Number))
	-- How many controls fit, for the row and the width that it was determined for.
	local fitting_row_state, fitting_control_count = "", 0

	local function find_following_control_id(control_id)
		--: is(control_id, String)
		--: returns(Optional(String))
		for i, existing_control_id in ipairs(existing_control_ids) do if existing_control_id == control_id then return existing_control_ids[i + 1] end end
		return nil
	end
	-- Goes by the places that the other controls have without this one, so that it doesn't depend on where it was shown before. Never returns a place where the control wouldn't fit.
	local function find_following_control_id_at(dragged_control_id, dragged_left_px)
		--: is(dragged_control_id, String); is(dragged_left_px, Number)
		--: returns(Optional(String))
		local left_px, dragged_width_px = 0, width_px_by_control_id[dragged_control_id] or 0
		for _, control_id in ipairs(existing_control_ids) do
			if control_id == dragged_control_id then continue end
			local width_px = width_px_by_control_id[control_id]
			if not width_px or left_px + width_px / 2 > dragged_left_px or left_px + width_px + CONTROL_GAP_PX + dragged_width_px > row_width_limit_px then return control_id end
			left_px = left_px + width_px + CONTROL_GAP_PX
		end
		return nil
	end
	local function finish_control_drag(finished_drag, press_control)
		--: is(finished_drag, ControlDrag); is(press_control, Function({}, {}))
		--: returns()
		local row_arrangement_editor = dependencies.row_arrangement_editor
		control_drag = nil
		if not row_arrangement_editor then return end
		if not finished_drag.has_left_first_place then return press_control() end
		local is_changed, write_error = true, nil --: is(is_changed, Optional(Boolean))
		if finished_drag.is_outside_row then is_changed, write_error = row_arrangement_editor.remove_user_interface_control(finished_drag.dragged_control_id)
		elseif finished_drag.following_control_id ~= finished_drag.first_following_control_id then
			is_changed, write_error = row_arrangement_editor.place_user_interface_control(finished_drag.dragged_control_id, finished_drag.following_control_id)
		end
		if is_changed or not write_error then return end
		if write_error.discriminator == "request rejected" then dependencies.show_row_arrangement_error(write_error.rejection_message)
		elseif write_error.discriminator == "access revoked" then return end
	end
	local function make_control_draggable(control_id, control)
		--: is(control_id, String); is(control, controls.ControlProperties)
		--: returns()
		local press_control = control.press
		-- A control that is operated by dragging, such as a slider, stays where it is.
		if control.on_drag or not press_control then return end
		control.is_draggable_while_disabled = true
		control.on_drag = function(drag_event)
			if drag_event.is_start then
				local following_control_id = find_following_control_id(control_id)
				control_drag = { dragged_control_id = control_id, following_control_id = following_control_id, first_following_control_id = following_control_id, grabbed_at_x_px = drag_event.x, is_outside_row = false, has_left_first_place = false }
			end
			local current_drag = control_drag
			if not current_drag then return end
			current_drag.is_outside_row = drag_event.y < -REMOVAL_DISTANCE_PX or drag_event.y > drag_event.element_height + REMOVAL_DISTANCE_PX
			current_drag.following_control_id = find_following_control_id_at(control_id, (left_px_by_control_id[control_id] or 0) + drag_event.x - current_drag.grabbed_at_x_px)
			if current_drag.is_outside_row or current_drag.following_control_id ~= current_drag.first_following_control_id then current_drag.has_left_first_place = true end
			if drag_event.is_end then finish_control_drag(current_drag, function()
				if control.is_disabled then return end
				press_control({ x = drag_event.x, y = drag_event.y, element_width = drag_event.element_width, element_height = drag_event.element_height, press_count = 1, is_shift_pressed = false, is_ctrl_pressed = drag_event.is_ctrl_pressed, device = drag_event.device })
			end) end
			dependencies.redraw_row_control_area()
		end
	end
	-- The controls of the element that was created last, and the state of its row.
	local created_control_ids, created_row_state = {}, "" --: is(created_control_ids, List(String))
	-- A control that is dragged out of the row keeps its element, as the end of the drag is only reported to that. It takes no space and is beyond the edge, where it can't be seen.
	local function is_dragged_outside(control_id)
		--: is(control_id, Optional(String))
		--: returns(Boolean)
		return control_drag ~= nil and control_drag.is_outside_row and control_drag.dragged_control_id == control_id
	end
	local function create_row_layout_manager(available_area_width_px)
		--: is(available_area_width_px, Number)
		--: returns(elements.LayoutManager)
		local function measure_row_width(children)
			--: is(children, elements.LayoutChildren)
			--: returns(Number)
			local row_width_px = 0
			for i = 1, children.count do
				if is_dragged_outside(created_control_ids[i]) then continue end
				local _, control_width_px = children.get_child(i):measure_intrinsic_widths()
				row_width_px = row_width_px + control_width_px + (i > 1 and CONTROL_GAP_PX or 0)
			end
			return math.min(available_area_width_px, row_width_px)
		end
		return { measure_intrinsic_widths = function(children)
			local row_width_px = measure_row_width(children)
			return row_width_px, row_width_px
		end, place_children = function(children)
			local left_px, row_height_px, control_count = 0, 0, 0
			for i = 1, children.count do
				local child, control_id = children.get_child(i), created_control_ids[i] or ""
				local _, preferred_width_px = child:measure_intrinsic_widths()
				local control_width_px, control_height_px = child:measure(preferred_width_px, nil)
				if is_dragged_outside(control_id) then
					local hidden_left_px = available_area_width_px + CONTROL_GAP_PX
					child:set_position(hidden_left_px, 0)
					left_px_by_control_id[control_id], control_count = hidden_left_px, i
					continue
				end
				child:set_position(left_px, 0)
				left_px_by_control_id[control_id], width_px_by_control_id[control_id] = left_px, control_width_px
				if left_px + control_width_px <= available_area_width_px then control_count, row_height_px = i, math.max(row_height_px, control_height_px) end
				left_px = left_px + control_width_px + CONTROL_GAP_PX
			end
			if control_count < children.count and (fitting_row_state ~= created_row_state or fitting_control_count ~= control_count) then
				fitting_row_state, fitting_control_count = created_row_state, control_count
				dependencies.redraw_row_control_area()
			end
			return measure_row_width(children), row_height_px
		end }
	end
	-- The same one for as long as the width and the control that is dragged outside are the same, so that the row isn't laid out again while nothing has changed.
	local row_layout_manager, row_layout_state = nil, nil --: is(row_layout_manager, Optional(elements.LayoutManager)); is(row_layout_state, Optional(String))
	local held_control_ids = nil --: is(held_control_ids, Optional(List(String)))
	return { create_control_area_element = function(available_area_width_px)
		local snapshot, read_error = dependencies.row_control_source.read_control_source_snapshot()
		if not snapshot then return nil, read_error end
		local ordered_control_ids, current_drag = dependencies.is_row_order_held() and held_control_ids or snapshot.supplied_control_ids, control_drag
		held_control_ids = ordered_control_ids
		if current_drag then
			local is_waiting, dragged_order = true, {} --: is(dragged_order, List(String))
			for _, control_id in ipairs(ordered_control_ids) do
				if is_waiting and not current_drag.is_outside_row and control_id == current_drag.following_control_id then dragged_order[#dragged_order + 1], is_waiting = current_drag.dragged_control_id, false end
				if control_id ~= current_drag.dragged_control_id then dragged_order[#dragged_order + 1] = control_id end
			end
			if is_waiting then dragged_order[#dragged_order + 1] = current_drag.dragged_control_id end
			ordered_control_ids = dragged_order
		end
		local row_state = available_area_width_px .. (current_drag and current_drag.is_outside_row and " without " or " ") .. table.concat(ordered_control_ids, " ")
		local children, new_control_ids = {}, {} --: is(children, List(elements.Element)); is(new_control_ids, List(String))
		local new_existing_control_ids = {} --: is(new_existing_control_ids, List(String))
		for _, control_id in ipairs(ordered_control_ids) do
			local user_interface_control = dependencies.find_user_interface_control(control_id)
			if not user_interface_control then continue end
			new_existing_control_ids[#new_existing_control_ids + 1] = control_id
			local is_dragged = current_drag ~= nil and current_drag.dragged_control_id == control_id
			if row_state == fitting_row_state and #children >= fitting_control_count and not is_dragged then continue end
			local control_element = user_interface_control.create_user_interface_control_element()
			if control_element then
				local control = control_element.discriminator == "group" and control_element.control or nil
				if control and dependencies.row_arrangement_editor then make_control_draggable(control_id, control) end
				children[#children + 1], new_control_ids[#new_control_ids + 1] = control_element, control_id
			end
		end
		created_control_ids, created_row_state, existing_control_ids = new_control_ids, row_state, new_existing_control_ids
		local layout_state = available_area_width_px .. " " .. (current_drag and current_drag.is_outside_row and current_drag.dragged_control_id or "")
		local layout_manager = row_layout_state == layout_state and row_layout_manager or create_row_layout_manager(available_area_width_px)
		row_layout_manager, row_layout_state, row_width_limit_px = layout_manager, layout_state, available_area_width_px
		return { discriminator = "group", key = dependencies.row_accessibility_label, control = { role = "toolbar", name = dependencies.row_accessibility_label }, layout_manager = layout_manager, children = children }, nil
	end }
end

return M

-- Implements controls.control_arrangement_editor with a store. The first change starts from the defaults.
local control_arrangement_editors = require("controls.control_arrangement_editor")
local control_arrangement_stores = require("controls.control_arrangement_store")

local M = {}

function M.create_stored_control_arrangement_editor(dependencies)
	--: is(dependencies, control_arrangement_stores.ControlArrangementDependency)
	--: returns(control_arrangement_editors.ControlArrangementEditor)
	local control_arrangement_store = dependencies.control_arrangement_store
	-- Stores the current order without one control, which is then at following_control_id, or at the end, if is_placed.
	local function store_changed_order(changed_control_id, is_placed, following_control_id)
		--: is(changed_control_id, String); is(is_placed, Boolean); is(following_control_id, Optional(String))
		--: returns(True, Nil)
		--: returns(Nil, control_arrangement_stores.ControlArrangementWriteError)
		if is_placed and following_control_id == changed_control_id then return true, nil end
		local stored_arrangement, read_error = control_arrangement_store.read_control_arrangement()
		if not stored_arrangement then return nil, read_error end
		local new_control_ids, is_waiting = {}, is_placed --: is(new_control_ids, List(String))
		for _, control_id in ipairs(stored_arrangement.arranged_control_ids or dependencies.default_arranged_control_ids) do
			if is_waiting and control_id == following_control_id then new_control_ids[#new_control_ids + 1], is_waiting = changed_control_id, false end
			if control_id ~= changed_control_id then new_control_ids[#new_control_ids + 1] = control_id end
		end
		if is_waiting then new_control_ids[#new_control_ids + 1] = changed_control_id end
		local new_arrangement, write_error = control_arrangement_store.replace_control_arrangement(new_control_ids)
		if not new_arrangement then return nil, write_error end
		return true, nil
	end
	return {
		place_user_interface_control = function(placed_control_id, following_control_id) return store_changed_order(placed_control_id, true, following_control_id) end,
		remove_user_interface_control = function(removed_control_id) return store_changed_order(removed_control_id, false, nil) end,
		restore_default_user_interface_controls = function()
			local new_arrangement, write_error = control_arrangement_store.replace_control_arrangement(nil)
			if not new_arrangement then return nil, write_error end
			return true, nil
		end,
	}
end

return M

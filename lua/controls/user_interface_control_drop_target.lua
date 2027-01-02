-- Where a control can be dragged to from elsewhere, such as a row that a control of another row can be put into. Whoever is dragged from gets this, and not
-- the rest of what it is a part of. Positions are in logical pixels from the top left corner of the drop target.
local failures = require("failures")
local results = require("results")

local M = {}

local UserInterfaceControlDropTarget = {} --: is_interface(UserInterfaceControlDropTarget)
-- A control is held at a position. previewed_control_left_px: its left edge. pointer_y_below_row_top_px: how far below the top of the target the pointer is.
-- Returns whether that is over the target, which then shows what dropping it there would result in, and otherwise shows nothing of it any more.
function UserInterfaceControlDropTarget.preview_dropped_user_interface_control(previewed_control_id, previewed_control_left_px, previewed_control_width_px, pointer_y_below_row_top_px)
	--: is(previewed_control_id, String); is(previewed_control_left_px, Number); is(previewed_control_width_px, Number); is(pointer_y_below_row_top_px, Number)
	--: returns(Boolean, Nil)
	--: returns(Nil, failures.AccessRevoked)
end
function UserInterfaceControlDropTarget.cancel_dropped_control_preview()
	--: returns(True, Nil)
	--: returns(Nil, failures.AccessRevoked)
end
-- Drops what is previewed, if anything is. The target tells the person if that isn't possible.
function UserInterfaceControlDropTarget.drop_user_interface_control()
	--: returns(True, Nil)
	--: returns(Nil, failures.AccessRevoked)
end

M.UserInterfaceControlDropTarget = UserInterfaceControlDropTarget
M.user_interface_control_drop_target_function_effects = {
	[UserInterfaceControlDropTarget.preview_dropped_user_interface_control] = { is_safe_to_repeat = true },
	[UserInterfaceControlDropTarget.cancel_dropped_control_preview] = { is_safe_to_repeat = true },
	[UserInterfaceControlDropTarget.drop_user_interface_control] = { is_safe_to_repeat = true },
}
--: is(M.user_interface_control_drop_target_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M

-- Constructs the rows of controls that are shown beside windows, and the buttons in them.
local action_button_controls = require("controls.action_button_control")
local failures = require("failures")
local revocable_access = require("revocable_access")
local row_control_areas = require("controls.row_control_area")

--: local user_interface_control_areas = require("controls.user_interface_control_area")
--: local user_interface_control_drop_targets = require("controls.user_interface_control_drop_target")
--: local user_interface_controls = require("controls.user_interface_control")

local M = {}

local function create_revocable_access()
	--: returns(revocable_access.RevocableAccess)
	return revocable_access.create_revocable_access(failures.access_revoked)
end

-- The area and its drop target can be revoked separately, as they are given to different rows.
function M.create_revocable_row_control_area(dependencies)
	--: is(dependencies, row_control_areas.RowControlAreaDependencies)
	--: returns(user_interface_control_areas.UserInterfaceControlArea, user_interface_control_drop_targets.UserInterfaceControlDropTarget)
	local row_control_area, row_control_drop_target = row_control_areas.create_row_control_area(dependencies)
	return revocable_access.create_revocable_proxy(create_revocable_access(), row_control_area), revocable_access.create_revocable_proxy(create_revocable_access(), row_control_drop_target)
end

function M.create_revocable_action_button_control(dependencies)
	--: is(dependencies, action_button_controls.ActionButtonControlDependencies)
	--: returns(user_interface_controls.UserInterfaceControl)
	return revocable_access.wrap_constructor_with_revocable_proxy(create_revocable_access(), action_button_controls.create_action_button_control)(dependencies)
end

return M

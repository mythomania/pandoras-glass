-- A button that runs an action.
--: local buttons = require("ui.buttons")
--: local elements = require("ui.elements")
local user_interface_controls = require("controls.user_interface_control")

local M = {}

-- describe_action_button(), get_action_button_options(): what it shows and how, which can change while it's visible.
--: ActionButtonControlDependencies = {
--:   describe_action_button = Function({}, { buttons.ButtonDescription }), get_action_button_options = Function({}, { buttons.SingleButtonOptions }),
--:   create_button = Function({ buttons.ButtonDescription, buttons.SingleButtonOptions }, { elements.GroupElement }),
--: }
--: is_data_type(ActionButtonControlDependencies)

function M.create_action_button_control(dependencies)
	--: is(dependencies, ActionButtonControlDependencies)
	--: returns(user_interface_controls.UserInterfaceControl)
	return { create_user_interface_control_element = function() return dependencies.create_button(dependencies.describe_action_button(), dependencies.get_action_button_options()), nil end }
end

return M

-- The rows of controls beside the windows that show one type of file. They are the same for all of those windows.
--: local control_arrangement_editors = require("controls.control_arrangement_editor")
--: local recently_used_actions = require("actions.recently_used_actions")
--: local user_interface_control_sources = require("controls.user_interface_control_source")

--: WindowControlRows = {
--:   main_row_control_source = user_interface_control_sources.UserInterfaceControlSource, main_row_arrangement_editor = control_arrangement_editors.ControlArrangementEditor,
--:   recently_used_control_source = user_interface_control_sources.UserInterfaceControlSource, window_action_use_recorder = recently_used_actions.ActionUseRecorder,
--: }
--: is_data_type(WindowControlRows)
-- Receives the ID of the view that shows the type, the IDs of the actions used recently there, the last one first, and a function that saves those whenever they change.
-- Returns nil if this type has no such rows.
--: CreateWindowControlRows = Function({ String, List(String), Function({ List(String) }, {}) }, { Optional(WindowControlRows) })

return {}

-- The rows of controls beside the windows that show one type of file. The main row is the same for all of those windows. The row of suggested actions goes by what each window shows.
--: local action_suggesters = require("actions.action_suggester")
--: local action_use_history_erasers = require("actions.action_use_history_eraser")
--: local control_arrangement_editors = require("controls.control_arrangement_editor")
--: local folder_action_suggesters = require("actions.folder_action_suggester")
--: local json = require("web.json")
--: local recently_used_actions = require("actions.recently_used_actions")
--: local user_interface_control_sources = require("controls.user_interface_control_source")

-- What the suggestions for one window go by. can_window_offer_action(id): false where the window can't offer the action now, or has another button for it.
--: ActionSuggestionWindow = { read_open_folder_address = Function({}, { Optional(String) }), can_window_offer_action = Function({ String }, { Boolean }) }
--: is_data_type(ActionSuggestionWindow)
--: extends(ActionSuggestionWindow, folder_action_suggesters.OpenFolderAddressDependency)
--: SuggestedActionRow = { suggested_action_control_source = user_interface_control_sources.UserInterfaceControlSource, window_action_suggester = action_suggesters.ActionSuggester, max_shown_suggested_action_count = Number }

-- create_window_action_use_recorder(read_open_folder_address): the recorder for the actions used in a window.
-- action_use_history_eraser: deletes all that the suggestions were learned from.
--: WindowControlRows = {
--:   main_row_control_source = user_interface_control_sources.UserInterfaceControlSource, main_row_arrangement_editor = control_arrangement_editors.ControlArrangementEditor,
--:   create_suggested_action_row = Function({ ActionSuggestionWindow }, { SuggestedActionRow }),
--:   create_window_action_use_recorder = Function({ Function({}, { Optional(String) }) }, { recently_used_actions.ActionUseRecorder }),
--:   action_use_history_eraser = action_use_history_erasers.ActionUseHistoryEraser,
--: }
--: is_data_type(WindowControlRows)
-- view_id_of_shown_type: of the view that shows the type. The saved values are as they were last given to the functions that save them; at first an empty list and nil.
--: SavedActionUseOfView = {
--:   view_id_of_shown_type = String, saved_recently_used_action_ids = List(String), save_recently_used_action_ids = Function({ List(String) }, {}),
--:   saved_contextual_action_use = Optional(json.Json), save_contextual_action_use = Function({ json.Json }, {}),
--: }
--: is_data_type(SavedActionUseOfView)
--: extends(SavedActionUseOfView, recently_used_actions.SavedRecentlyUsedActions)
-- Returns nil if this type has no such rows.
--: CreateWindowControlRows = Function({ SavedActionUseOfView }, { Optional(WindowControlRows) })

return {}

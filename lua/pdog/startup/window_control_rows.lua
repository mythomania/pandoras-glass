-- Constructs the rows of controls beside windows (pdog.window_control_rows).
local arranged_control_sources = require("controls.arranged_control_source")
local change_tracked_control_sources = require("controls.change_tracked_control_source")
local coroutine_condition_variable = require("coroutine_condition_variable")
local excluding_control_sources = require("controls.excluding_control_source")
local failures = require("failures")
local recently_used_actions = require("actions.recently_used_actions_in_memory")
local recently_used_control_sources = require("controls.recently_used_control_source")
local revocable_access = require("revocable_access")
local settings_control_arrangement_stores = require("pdog.settings_control_arrangement_store")
local stored_control_arrangement_editors = require("controls.stored_control_arrangement_editor")
--: local control_arrangement_stores = require("controls.control_arrangement_store")
--: local program_settings = require("pdog.settings")
--: local window_control_rows = require("pdog.window_control_rows")

-- More than fit in a row, as those in the main row are left out.
local MAX_REMEMBERED_ACTION_COUNT = 20

return function(settings, default_main_row_control_ids_by_view_id)
	--: is(settings, program_settings.Settings); is(default_main_row_control_ids_by_view_id, Map(String, List(String)))
	--: returns(window_control_rows.CreateWindowControlRows)
	return function(view_id, saved_recently_used_action_ids, save_recently_used_action_ids)
		local default_arranged_control_ids = default_main_row_control_ids_by_view_id[view_id]
		if not default_arranged_control_ids then return nil end
		local create_condition_variable = coroutine_condition_variable.create_condition_variable
		local function create_access()
			--: returns(revocable_access.RevocableAccess)
			return revocable_access.create_revocable_access(failures.access_revoked)
		end
		local control_arrangement_store, signal_setting_change = settings_control_arrangement_stores.create_settings_control_arrangement_store({ create_condition_variable = create_condition_variable, control_arrangement_setting = {
			read_arranged_control_ids_setting = function() return settings.now().window_main_row_controls.value[view_id] end,
			change_arranged_control_ids_setting = function(new_arranged_control_ids) return settings.change({ settings.now().window_main_row_controls.create_change(view_id, new_arranged_control_ids) }) end,
		} })
		settings.follow(function()
			signal_setting_change()
			return {}
		end)
		local control_arrangement = { control_arrangement_store = control_arrangement_store, default_arranged_control_ids = default_arranged_control_ids } --: is(control_arrangement, control_arrangement_stores.ControlArrangementDependency)
		local recently_used_actions_reader, action_use_recorder = recently_used_actions.create_in_memory_recently_used_actions({ saved_recently_used_action_ids = saved_recently_used_action_ids,
			max_remembered_action_count = MAX_REMEMBERED_ACTION_COUNT, save_recently_used_action_ids = save_recently_used_action_ids, create_condition_variable = create_condition_variable })
		local function create_arranged_control_source()
			return revocable_access.wrap_constructor_with_revocable_proxy(create_access(), arranged_control_sources.create_arranged_control_source)(control_arrangement)
		end
		local function create_change_tracked_control_source(followed_control_source)
			return revocable_access.wrap_constructor_with_revocable_proxy(create_access(), change_tracked_control_sources.create_change_tracked_control_source)({ followed_control_source = followed_control_source })
		end
		return {
			main_row_control_source = create_change_tracked_control_source(create_arranged_control_source()),
			main_row_arrangement_editor = revocable_access.wrap_constructor_with_revocable_proxy(create_access(), stored_control_arrangement_editors.create_stored_control_arrangement_editor)(control_arrangement),
			recently_used_control_source = create_change_tracked_control_source(revocable_access.wrap_constructor_with_revocable_proxy(create_access(), excluding_control_sources.create_excluding_control_source)({
				filtered_control_source = revocable_access.wrap_constructor_with_revocable_proxy(create_access(), recently_used_control_sources.create_recently_used_control_source)({ recently_used_actions_reader = recently_used_actions_reader }),
				excluded_control_source = create_arranged_control_source(), create_condition_variable = create_condition_variable,
			})),
			window_action_use_recorder = action_use_recorder,
		}
	end
end

-- Implements controls.control_arrangement_store with a setting that holds the arrangement of one area.
local condition_variables = require("condition_variable")
local control_arrangement_stores = require("controls.control_arrangement_store")

local M = {}

-- The setting of one area. nil: not set.
local ControlArrangementSetting = {} --: is_interface(ControlArrangementSetting)
function ControlArrangementSetting.read_arranged_control_ids_setting()
	--: returns(Optional(List(String)))
end
-- Returns why it isn't possible, or nil.
function ControlArrangementSetting.change_arranged_control_ids_setting(new_arranged_control_ids)
	--: is(new_arranged_control_ids, Optional(List(String)))
	--: returns(Optional(String))
end

--: SettingsControlArrangementStoreDependencies = { control_arrangement_setting = ControlArrangementSetting, create_condition_variable = Function({}, { condition_variables.ConditionVariable }) }
--: is_data_type(SettingsControlArrangementStoreDependencies)
--: extends(SettingsControlArrangementStoreDependencies, condition_variables.ConditionVariableDependency)

-- Also returns a function to call when the settings may have changed.
function M.create_settings_control_arrangement_store(dependencies)
	--: is(dependencies, SettingsControlArrangementStoreDependencies)
	--: returns(control_arrangement_stores.ControlArrangementStore, Function({}, {}))
	local control_arrangement_setting, setting_change = dependencies.control_arrangement_setting, dependencies.create_condition_variable()
	local function read_arrangement()
		--: returns(control_arrangement_stores.StoredControlArrangement)
		local arranged_control_ids = control_arrangement_setting.read_arranged_control_ids_setting()
		return { control_arrangement_state_id = arranged_control_ids and "arranged: " .. table.concat(arranged_control_ids, " ") or "default", arranged_control_ids = arranged_control_ids }
	end
	local control_arrangement_store = {
		read_control_arrangement = function() return read_arrangement(), nil end,
		replace_control_arrangement = function(new_arranged_control_ids)
			local rejection_message = control_arrangement_setting.change_arranged_control_ids_setting(new_arranged_control_ids)
			if rejection_message then return nil, { discriminator = "request rejected", rejection_message = rejection_message } end
			return read_arrangement(), nil
		end,
		await_control_arrangement_change = function(known_control_arrangement_state_id)
			while read_arrangement().control_arrangement_state_id == known_control_arrangement_state_id do setting_change.wait_for_change() end
			return read_arrangement().control_arrangement_state_id, nil
		end,
	} --: is(control_arrangement_store, control_arrangement_stores.ControlArrangementStore)
	return control_arrangement_store, setting_change.resume_waiting_tasks
end

M.ControlArrangementSetting = ControlArrangementSetting

return M

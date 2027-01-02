-- The controls that a person has arranged, stored in the real settings (pdog.settings).
local arranged_control_sources = require("controls.arranged_control_source")
local control_arrangement_editors = require("controls.stored_control_arrangement_editor")
local coroutine_condition_variable = require("coroutine_condition_variable")
local coroutine_tasks = require("coroutine_tasks")
local program_settings = require("pdog.settings")
local settings_control_arrangement_stores = require("pdog.settings_control_arrangement_store")
local support = ...
local eq = support.eq
local T = {}

local function create_arranged_area(settings_file_text)
	local settings = program_settings.new({ description = { names = {}, initially_expanded_paths = {}, has_all = true }, now_ms = function() return 0 end, wake = function() end, told = function() end, problem = function() return nil end,
		read = function() return settings_file_text end, write = function(new_text, on_written)
			settings_file_text = new_text
			on_written(true, "")
		end })
	local function get_setting() return settings.now().window_main_row_controls end
	local control_arrangement_store, resume_after_settings_change = settings_control_arrangement_stores.create_settings_control_arrangement_store({
		control_arrangement_setting = {
			read_arranged_control_ids_setting = function() return get_setting().value.picture end,
			change_arranged_control_ids_setting = function(new_control_ids) return settings.change({ get_setting().create_change("picture", new_control_ids) }) end,
		}, create_condition_variable = coroutine_condition_variable.create_condition_variable })
	settings.follow(function()
		resume_after_settings_change()
		return {}
	end)
	local dependencies = { control_arrangement_store = control_arrangement_store, default_arranged_control_ids = { "previous_item", "next_item", "edit", "close" },
		find_user_interface_control = function(control_id) return control_id ~= "removed_in_update" and { user_interface_control_id = control_id } or nil end }
	local control_source = arranged_control_sources.create_arranged_control_source(dependencies)
	return { control_source = control_source, editor = control_arrangement_editors.create_stored_control_arrangement_editor(dependencies), list_control_ids = function()
		local control_ids = {}
		for i, control in ipairs(control_source.read_control_source_snapshot().supplied_user_interface_controls) do control_ids[i] = control.user_interface_control_id end
		return table.concat(control_ids, " ")
	end, get_setting = get_setting, save = function()
		settings.flush()
		return settings_file_text
	end }
end

function T.controls_are_moved_added_and_removed()
	local area = create_arranged_area(nil)
	eq(area.list_control_ids(), "previous_item next_item edit close")
	eq(area.get_setting().value.picture, nil)
	eq(area.editor.place_user_interface_control("close", "next_item"), true)
	eq(area.list_control_ids(), "previous_item close next_item edit")
	eq(area.editor.place_user_interface_control("rotate_right", "edit"), true)
	eq(area.list_control_ids(), "previous_item close next_item rotate_right edit")
	eq(area.editor.place_user_interface_control("close", nil), true)
	eq(area.editor.place_user_interface_control("edit", "edit"), true)
	eq(area.editor.remove_user_interface_control("previous_item"), true)
	eq(area.list_control_ids(), "next_item rotate_right edit close")
	eq(create_arranged_area(area.save()).list_control_ids(), "next_item rotate_right edit close")
end

function T.an_emptied_area_stays_empty_until_the_defaults_are_restored()
	local area = create_arranged_area("[window_main_row_controls]\npicture = [\"edit\"]\n")
	area.editor.remove_user_interface_control("edit")
	eq(create_arranged_area(area.save()).list_control_ids(), "")
	area.editor.restore_default_user_interface_controls()
	eq(create_arranged_area(area.save()).list_control_ids(), "previous_item next_item edit close")
end

function T.a_control_that_an_update_removed_stays_in_the_arrangement()
	local area = create_arranged_area("[window_main_row_controls]\npicture = [\"edit\", \"removed_in_update\", \"close\"]\n")
	eq(area.list_control_ids(), "edit close")
	area.editor.place_user_interface_control("close", "edit")
	eq(table.concat(area.get_setting().value.picture, " "), "close edit removed_in_update")
end

function T.whoever_waits_learns_of_a_change()
	local area, new_state_id = create_arranged_area(nil), nil
	local known_state_id = area.control_source.read_control_source_snapshot().control_source_state_id
	coroutine_tasks.start_task(function() new_state_id = area.control_source.await_control_source_change(known_state_id) end)
	eq(new_state_id, nil)
	area.editor.remove_user_interface_control("edit")
	eq(new_state_id, area.control_source.read_control_source_snapshot().control_source_state_id)
end

return T

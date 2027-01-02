-- The controls that a person has arranged, stored in the real settings (pdog.settings).
local arranged_control_sources = require("controls.arranged_control_source")
local control_arrangement_editors = require("controls.stored_control_arrangement_editor")
local coroutine_condition_variable = require("coroutine_condition_variable")
local coroutine_tasks = require("coroutine_tasks")
local excluding_control_sources = require("controls.excluding_control_source")
local program_settings = require("pdog.settings")
local recently_used_actions = require("actions.recently_used_actions_in_memory")
local recently_used_control_sources = require("controls.recently_used_control_source")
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
	local dependencies = { control_arrangement_store = control_arrangement_store, default_arranged_control_ids = { "previous_item", "next_item", "edit", "close" } }
	local control_source = arranged_control_sources.create_arranged_control_source(dependencies)
	return { control_source = control_source, editor = control_arrangement_editors.create_stored_control_arrangement_editor(dependencies), list_control_ids = function()
		return table.concat(control_source.read_control_source_snapshot().supplied_control_ids, " ")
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

function T.recently_used_controls_leave_out_the_arranged_ones()
	local area, saved_action_ids, new_state_id = create_arranged_area(nil), nil, nil
	local recently_used_actions_reader, action_use_recorder = recently_used_actions.create_in_memory_recently_used_actions({ saved_recently_used_action_ids = { "copy" }, max_remembered_action_count = 3,
		save_recently_used_action_ids = function(action_ids) saved_action_ids = table.concat(action_ids, " ") end, create_condition_variable = coroutine_condition_variable.create_condition_variable })
	local control_source = excluding_control_sources.create_excluding_control_source({ filtered_control_source = recently_used_control_sources.create_recently_used_control_source({ recently_used_actions_reader = recently_used_actions_reader }),
		excluded_control_source = area.control_source, create_condition_variable = coroutine_condition_variable.create_condition_variable })
	for _, action_id in ipairs({ "crop", "edit", "rename", "crop" }) do action_use_recorder.record_action_use(action_id) end
	eq(saved_action_ids, "crop rename edit")
	local snapshot = control_source.read_control_source_snapshot()
	eq(table.concat(snapshot.supplied_control_ids, " "), "crop rename")
	coroutine_tasks.start_task(function() new_state_id = control_source.await_control_source_change(snapshot.control_source_state_id) end)
	-- Changes the main row, but nothing here.
	area.editor.remove_user_interface_control("close")
	eq(new_state_id, nil)
	area.editor.remove_user_interface_control("edit")
	eq(table.concat(control_source.read_control_source_snapshot().supplied_control_ids, " "), "crop rename edit")
	eq(new_state_id, control_source.read_control_source_snapshot().control_source_state_id)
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

-- Implements declared_state.declared_state_target for a configuration file. Each key is an entry. Comments, order and formatting of the file stay.
local cancellation_signals = require("cancellation_signal")
local data_file_entries = require("declared_state.data_file_entries")
local entry_states = require("declared_state.declared_entry_state")
local replaceable_text_files = require("files.replaceable_text_file")
local target_state_by_entry = require("declared_state.target_state_by_entry")
local targets = require("declared_state.declared_state_target")
local timers = require("timers.delay_timer")

local M = {}

-- The program that the file configures.
-- is_configured_program_running(): nil if it can't be determined. A file that the program would overwrite isn't written then either.
-- overwrites_configuration_while_running: whether it writes what it has in memory, such as when it ends, and so undoes changes of others.
-- applies_configuration_changes_while_running: false if it has to be restarted.
--: ConfiguredProgram = { is_configured_program_running = Function({}, { Optional(Boolean) }), overwrites_configuration_while_running = Boolean, applies_configuration_changes_while_running = Boolean }
-- configured_program: nil if nothing is known about it.
--: ConfigurationFileTargetDependencies = {
--:   configuration_file = replaceable_text_files.ReplaceableTextFile, configuration_file_format = data_file_entries.DataFileFormat, hash_file_content = Function({ String }, { String }),
--:   configured_program = Optional(ConfiguredProgram), delay_timer = timers.DelayTimer,
--: }
--: extends(ConfigurationFileTargetDependencies, timers.DelayTimerDependency)
--: is_data_type(ConfigurationFileTargetDependencies)
--: ConfigurationFileState = { configuration_text_file_state = replaceable_text_files.TextFileState, is_configuration_write_postponed = Boolean, configuration_file_state_id = String }

--: EditedConfigurationText = { edited_configuration_text = String, rejected_configuration_entry_changes = List(targets.ImpossibleEntryChange) }

local POLLING_INTERVAL_MS = 2000

-- For display.
local function describe_value(value)
	--: is(value, targets.DeclaredValue)
	--: returns(String)
	if type(value) ~= "table" then return tostring(value) end
	local parts = {} --: is(parts, List(String))
	if value.discriminator == "null" then return "null" elseif value.discriminator == "integer" then return value.decimal_integer_text elseif value.discriminator == "date time" then return value.declared_date_time_text
	elseif value.discriminator == "declared list" then
		for i, item in ipairs(value.declared_list_items) do parts[i] = describe_value(item) end
		return "[" .. table.concat(parts, "; ") .. "]"
	end
	for name, field_value in pairs(value.declared_record_fields) do parts[#parts + 1] = name .. " = " .. describe_value(field_value) end
	table.sort(parts)
	return "{" .. table.concat(parts, "; ") .. "}"
end

function M.create_configuration_file_target(dependencies)
	--: is(dependencies, ConfigurationFileTargetDependencies)
	--: returns(targets.DeclaredStateTarget)
	local configuration_file, file_format, program = dependencies.configuration_file, dependencies.configuration_file_format, dependencies.configured_program

	local function read_state()
		--: returns(ConfigurationFileState, Nil)
		--: returns(Nil, targets.TargetReadError)
		local is_postponed = program ~= nil and program.overwrites_configuration_while_running and program.is_configured_program_running() ~= false
		local file_state, read_error = configuration_file.read_text_file_state()
		if not file_state then return nil, read_error end
		local text = file_state.text_file_content
		return { configuration_text_file_state = file_state, is_configuration_write_postponed = is_postponed, configuration_file_state_id = (text and dependencies.hash_file_content(text) or "missing") .. (is_postponed and " postponed" or "") }, nil
	end

	local function create_snapshot(state_id, text)
		--: is(state_id, String); is(text, String)
		--: returns(targets.TargetSnapshot)
		local entries, snapshot_entries = data_file_entries.read_data_file_entries(file_format, text), {} --: is(snapshot_entries, List(targets.TargetEntry))
		for i, entry in ipairs(entries.readable_data_file_entries) do snapshot_entries[i] = { target_entry_path = entry.data_file_entry_path, target_entry_value = entry.data_file_entry_value } end
		return { target_state_id = state_id, snapshot_entries = snapshot_entries, unreadable_snapshot_entries = entries.unreadable_data_file_entries, writes_lists_as_repeated_names = file_format.has_only_text_values }
	end
	-- The states at the paths that change. All entries of a section count as one there.
	local function read_changed_states(text, entry_changes)
		--: is(text, String); is(entry_changes, List(targets.TargetEntryChange))
		--: returns(Map(String, target_state_by_entry.TargetEntryState))
		local known_states = {} --: is(known_states, List(entry_states.EntryPathWithState))
		local section_list = { discriminator = "declared list", declared_list_items = { { discriminator = "declared record", declared_record_fields = {} } } } --: is(section_list, targets.DeclaredList)
		for i, change in ipairs(entry_changes) do known_states[i] = { stated_entry_path = change.changed_entry_path, stated_entry_state = entry_states.create_value_state(section_list) } end
		return target_state_by_entry.read_target_states(create_snapshot("", text), known_states)
	end
	local function describe_state(state)
		--: is(state, Optional(target_state_by_entry.TargetEntryState))
		--: returns(Optional(String))
		local value = state and state.target_entry_state.expected_entry_value
		if value == nil then return nil end
		return describe_value(value)
	end

	-- Makes the changes that are possible, and says why the others aren't.
	local function edit_text(old_text, entry_changes)
		--: is(old_text, String); is(entry_changes, List(targets.TargetEntryChange))
		--: returns(EditedConfigurationText)
		local removals, others = {}, {} --: is(removals, List(data_file_entries.DataFileEntryChange)); is(others, List(data_file_entries.DataFileEntryChange))
		for _, change in ipairs(entry_changes) do
			local file_change = { edited_entry_path = change.changed_entry_path, new_entry_value = change.requested_entry_value } --: is(file_change, data_file_entries.DataFileEntryChange)
			if change.requested_entry_value == nil then removals[#removals + 1] = file_change else others[#others + 1] = file_change end
		end
		-- What is removed can make room for something else, so it comes first.
		local changes = { unpack(removals) } --: is(changes, List(data_file_entries.DataFileEntryChange))
		for _, change in ipairs(others) do changes[#changes + 1] = change end
		local new_text = data_file_entries.edit_data_file_entries(file_format, old_text, changes)
		if new_text then return { edited_configuration_text = new_text, rejected_configuration_entry_changes = {} } end
		local text, impossible_changes = old_text, {} --: is(impossible_changes, List(targets.ImpossibleEntryChange))
		for _, change in ipairs(changes) do
			local next_text, edit_error = data_file_entries.edit_data_file_entries(file_format, text, { change })
			if next_text then text = next_text else impossible_changes[#impossible_changes + 1] = { impossible_entry_path = change.edited_entry_path, impossible_entry_reason = edit_error } end
		end
		return { edited_configuration_text = text, rejected_configuration_entry_changes = impossible_changes }
	end

	local function create_plan(state, entry_changes, new_text)
		--: is(state, ConfigurationFileState); is(entry_changes, List(targets.TargetEntryChange)); is(new_text, String)
		--: returns(targets.TargetChangePlan)
		local file_state, effects, is_used = state.configuration_text_file_state, {}, false --: is(effects, List(targets.PreviewedTargetEffect))
		local old_text = file_state.text_file_content
		local old_states, new_states = read_changed_states(old_text or "", entry_changes), read_changed_states(new_text, entry_changes)
		for _, change in ipairs(entry_changes) do
			local entry_key = entry_states.entry_key_from_path(change.changed_entry_path)
			local old_state, new_state = old_states[entry_key], new_states[entry_key]
			if not entry_states.are_entry_states_equal(old_state and old_state.target_entry_state, new_state and new_state.target_entry_state) then
				effects[#effects + 1] = { affected_item_name = table.concat(change.changed_entry_path, "."), target_effect_kind = not old_state and "added" or not new_state and "removed" or "changed", is_effect_requested = true, effect_value_before = describe_state(old_state), effect_value_after = describe_state(new_state) }
			end
		end
		local edits = {} --: is(edits, List(targets.PreviewedFileEdit))
		if new_text ~= (old_text or "") then edits[1] = { edited_file_path = file_state.resolved_text_file_path, file_text_before_edit = old_text, file_text_after_edit = new_text } end
		local requires_restart = program ~= nil and not program.applies_configuration_changes_while_running
		local function create_result(state_id, status)
			--: is(state_id, String); is(status, targets.EntryApplicationStatus)
			--: returns(targets.AppliedTargetChange)
			local entry_results = {} --: is(entry_results, List(targets.EntryApplicationResult))
			for i, change in ipairs(entry_changes) do entry_results[i] = { applied_entry_path = change.changed_entry_path, entry_application_status = status } end
			return { applied_target_state_id = state_id, entry_application_results = entry_results }
		end
		return {
			target_change_preview = {
				previewed_target_effects = effects, previewed_file_edits = edits, irreversible_effect_descriptions = {}, unknown_effect_descriptions = {}, newly_granted_permission_descriptions = {}, required_user_agreements = {},
				requires_administrator_rights = false, required_restart_scope = requires_restart and "program" or nil, is_change_postponed_until_program_ends = state.is_configuration_write_postponed,
			},
			apply_target_change = function(_, _, cancellation_signal)
				if is_used then return nil, targets.target_state_outdated end
				if cancellation_signal.is_cancellation_requested() then return nil, cancellation_signals.task_canceled end
				is_used = true
				local current_state, read_error = read_state()
				if not current_state then return nil, read_error end
				if current_state.configuration_file_state_id ~= state.configuration_file_state_id then return nil, targets.target_state_outdated end
				if state.is_configuration_write_postponed then return create_result(state.configuration_file_state_id, "waiting for program to end"), nil end
				if #edits > 0 then
					local replacement, replacement_error = configuration_file.replace_text_file_content(file_state, new_text)
					if not replacement then return nil, replacement_error end
					if replacement.text_file_replacement_outcome == "text file outdated" then return nil, targets.target_state_outdated end
					if replacement.text_file_replacement_outcome == "text file replacement interrupted" then
						return nil, { discriminator = "target change incomplete", incomplete_change_reason = "another program wrote the file meanwhile; one version is in " .. (replacement.kept_text_file_path or "") }
					end
				end
				local has_to_restart = requires_restart and program ~= nil and program.is_configured_program_running() ~= false
				return create_result(dependencies.hash_file_content(new_text), has_to_restart and "in effect after restart" or "in effect"), nil
			end,
			discard_target_change_plan = function()
				is_used = true
				return true, nil
			end,
		}
	end

	return {
		read_target_snapshot = function()
			local state, read_error = read_state()
			if not state then return nil, read_error end
			return create_snapshot(state.configuration_file_state_id, state.configuration_text_file_state.text_file_content or ""), nil
		end,
		await_target_state_change = function(known_state_id)
			while true do
				local state, read_error = read_state()
				if not state then return nil, read_error end
				if state.configuration_file_state_id ~= known_state_id then return state.configuration_file_state_id, nil end
				local has_waited, wait_error = dependencies.delay_timer.wait_for_duration(POLLING_INTERVAL_MS)
				if not has_waited then return nil, wait_error end
			end
		end,
		plan_target_entry_changes = function(planned_from_state_id, entry_changes, _, cancellation_signal)
			if cancellation_signal.is_cancellation_requested() then return nil, cancellation_signals.task_canceled end
			local state, read_error = read_state()
			if not state then return nil, read_error end
			if state.configuration_file_state_id ~= planned_from_state_id then return nil, targets.target_state_outdated end
			local can_replace, check_error = configuration_file.check_text_file_replacement()
			if not can_replace then return nil, check_error end
			local edited = edit_text(state.configuration_text_file_state.text_file_content or "", entry_changes)
			if #edited.rejected_configuration_entry_changes > 0 then
				local reasons = {} --: is(reasons, List(String))
				for i, impossible in ipairs(edited.rejected_configuration_entry_changes) do reasons[i] = impossible.impossible_entry_reason end
				return nil, { discriminator = "target change impossible", change_rejection_reasons = reasons, impossible_entry_changes = edited.rejected_configuration_entry_changes }
			end
			return create_plan(state, entry_changes, edited.edited_configuration_text), nil
		end,
	}
end

return M

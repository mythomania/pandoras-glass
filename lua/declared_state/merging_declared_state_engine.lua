-- Implements declared_state.declared_state_engine with a three-way merge of each entry.
--
-- The files of this computer, which no other computer gets, since they have values that the person never declared:
--   agreed/<target>.toml      what the declarations and the target last agreed on
--   original/<target>.toml    what the target had when an entry was first declared
--   changes/<last two characters of the ID>/<change ID>/<target>/entries_before.toml, entries_after.toml, versions_before.toml, versions_after.toml    what a change did to a target
--   unfinished/<change ID>    exists while the change is applied
-- All but the last have the format of declared_state.declared_entry_document.
--
-- Applying saves in this order, each step as a whole or not at all:
--   1. the declarations
--   2. for this computer: the state that the change starts from, as agreed state, as original state and in the record of the change
--   3. each target
--   4. for this computer: the new agreed state and the rest of the record
-- If it ends after step 1, the declarations differ from the target and nothing says that the person saw the target's state, so a conflict is reported. After step 2, the declarations are newer
-- than the agreed state, so the next synchronization writes what is missing. After step 3, both are the same already.
local cancellation_signals = require("cancellation_signal")
local condition_variables = require("condition_variable")
local declaration_layers = require("declared_state.declaration_layers")
local declaration_version_merge = require("declared_state.declaration_version_merge")
local engines = require("declared_state.declared_state_engine")
local entry_documents = require("declared_state.declared_entry_document")
local entry_states = require("declared_state.declared_entry_state")
local progress_reporters = require("progress_reporter")
local target_comparison = require("declared_state.target_comparison")
local target_state_by_entry = require("declared_state.target_state_by_entry")
local targets = require("declared_state.declared_state_target")
local versioned_text_files = require("declared_state.versioned_text_files")

local M = {}

--: local DeclaredEntryState = entry_states.DeclaredEntryState
--: local AgreementUpdate = target_comparison.AgreementUpdate
--: local DeclaredStateError = engines.DeclaredStateError
--: local EngineTarget = target_comparison.EngineTarget
--: local EntryPathWithState = entry_states.EntryPathWithState
--: local PlannedChangeContext = engines.PlannedChangeContext
--: local TargetComparison = target_comparison.TargetComparison
--: local TargetComparisonScope = target_comparison.TargetComparisonScope
--: local TargetEntryReversion = target_comparison.TargetEntryReversion
--: local TextFileByPath = versioned_text_files.TextFileByPath
-- declaration_files: shared by all computers of the person. this_computer_files: only of this computer, and only used by one engine at a time.
-- declaration_version_exchange: of declaration_files.
-- create_unique_change_id_suffix(): returns letters and digits that no other call returns.
--: MergingDeclaredStateEngineDependencies = {
--:   engine_targets = List(EngineTarget), declaration_files = versioned_text_files.VersionedTextFiles, declaration_version_exchange = versioned_text_files.TextFileVersionExchange,
--:   this_computer_files = versioned_text_files.VersionedTextFiles, this_computer_id = String, declaration_document_formats = entry_documents.DeclaredEntryDocumentFormats,
--:   create_condition_variable = Function({}, { condition_variables.ConditionVariable }), create_unique_change_id_suffix = Function({}, { String }),
--: }
--: extends(MergingDeclaredStateEngineDependencies, condition_variables.ConditionVariableDependency)
--: is_data_type(MergingDeclaredStateEngineDependencies)

--: LoadedDeclarations = { loaded_declaration_version_id = String, loaded_declaration_files = TextFileByPath }
--: LoadedComputerState = { loaded_computer_version_id = String, loaded_computer_files = TextFileByPath }
--: PlannedTargetApplication = { applied_comparison = TargetComparison, applied_entry_changes = List(targets.TargetEntryChange), target_change_plan = targets.TargetChangePlan, versions_before_application = Optional(targets.TargetVersionRecord) }
-- planned_scopes: nil: every target is compared completely. planned_blocked_entries: what the declarations can't say.
--: ChangePlanRequest = {
--:   planned_context = PlannedChangeContext, planned_from_declarations = LoadedDeclarations, planned_declaration_files = TextFileByPath, planned_declaration_conflicts = List(engines.DeclarationVersionConflict),
--:   planned_scopes = Optional(Map(String, TargetComparisonScope)), planned_version_changes = Map(String, targets.TargetVersionChange), planned_entry_placements = Map(String, String),
--:   planned_blocked_entries = List(engines.BlockedDeclaredEntry),
--: }
-- rejected_entry_reasons: by entry key.
--: EditedDeclarationFile = { edited_declaration_text = String, rejected_entry_reasons = Map(String, String) }
-- planned_application: nil if there is nothing to apply to the target.
--: TargetPlanningResult = { planned_application = Optional(PlannedTargetApplication), target_blocked_entries = List(engines.BlockedDeclaredEntry), failed_target_plan = Optional(engines.FailedTargetPlan) }
--: ChangeRecordFiles = { entries_before_path = String, entries_after_path = String, versions_before_path = String, versions_after_path = String }

local AGREED_DIRECTORY, ORIGINAL_DIRECTORY, UNFINISHED_DIRECTORY, CHANGE_DIRECTORY = "agreed/", "original/", "unfinished/", "changes/"
local LOCAL_CHANGE_ID_PREFIX, CHANGE_ID_LINE = "local-", "\n\nChange: "
local LISTED_PAGE_SIZE = 200
local NO_FILES = {} --: is(NO_FILES, TextFileByPath)

local function state_from_entry(entry)
	--: is(entry, Optional(EntryPathWithState))
	--: returns(Optional(DeclaredEntryState))
	return entry and entry.stated_entry_state
end

local function describe_alternatives(alternatives)
	--: is(alternatives, Optional(List(entry_documents.EntryStateAlternative)))
	--: returns(String)
	local texts = {} --: is(texts, List(String))
	for i, alternative in ipairs(alternatives or {}) do texts[i] = entry_states.canonical_text_from_entry_state(alternative.alternative_entry_state) end
	return table.concat(texts)
end

local function create_placement_key(target_key, entry_path)
	--: is(target_key, String); is(entry_path, List(String))
	--: returns(String)
	return target_key .. "\0" .. entry_states.entry_key_from_path(entry_path)
end

local function copy_text_files(files)
	--: is(files, TextFileByPath)
	--: returns(TextFileByPath)
	local copied_files = {} --: is(copied_files, TextFileByPath)
	for file_path, text in pairs(files) do copied_files[file_path] = text end
	return copied_files
end

local function list_sorted_keys(map)
	--: is(map, Map(String, T))
	--: returns(List(String))
	local keys = {} --: is(keys, List(String))
	for key in pairs(map) do keys[#keys + 1] = key end
	table.sort(keys)
	return keys
end

local function get_change_directory(change_id)
	--: is(change_id, String)
	--: returns(String)
	return CHANGE_DIRECTORY .. change_id:sub(-2) .. "/" .. change_id .. "/"
end

local function get_change_record_files(change_id, target_key)
	--: is(change_id, String); is(target_key, String)
	--: returns(ChangeRecordFiles)
	local directory = get_change_directory(change_id) .. declaration_layers.encode_file_name(target_key) .. "/"
	return { entries_before_path = directory .. "entries_before.toml", entries_after_path = directory .. "entries_after.toml", versions_before_path = directory .. "versions_before.toml", versions_after_path = directory .. "versions_after.toml" }
end

local function is_effect_list_harmless(preview)
	--: is(preview, targets.TargetChangePreview)
	--: returns(Boolean)
	for _, effect in ipairs(preview.previewed_target_effects) do if not effect.is_effect_requested or effect.target_effect_kind == "removed" then return false end end
	return #preview.irreversible_effect_descriptions == 0 and #preview.unknown_effect_descriptions == 0 and #preview.newly_granted_permission_descriptions == 0 and #preview.required_user_agreements == 0
end

local function create_error(cause, description)
	--: is(cause, OneOf("target unreadable", "layer list unreadable", "declaration rejected", "change reversal impossible", "declared state outdated", "user agreement missing", "canceled")); is(description, String)
	--: returns(DeclaredStateError)
	return { declared_state_error_cause = cause, declared_state_error_description = description }
end
local function create_outdated_error()
	--: returns(DeclaredStateError)
	return create_error("declared state outdated", "something has changed since the change was planned")
end
local function create_canceled_error()
	--: returns(DeclaredStateError)
	return create_error("canceled", "the change was canceled")
end

local function describe_read_error(read_error)
	--: is(read_error, targets.TargetReadError)
	--: returns(String)
	return read_error.discriminator == "request rejected" and read_error.rejection_message or read_error.discriminator
end

local function create_storage_error(storage_error)
	--: is(storage_error, versioned_text_files.TextFileStorageError)
	--: returns(DeclaredStateError)
	return { declared_state_error_cause = "storage failed", declared_state_error_description = describe_read_error(storage_error), underlying_storage_error = storage_error }
end

function M.create_merging_declared_state_engine(dependencies)
	--: is(dependencies, MergingDeclaredStateEngineDependencies)
	--: returns(engines.DeclaredStateEngine)
	local document_formats, declaration_files, computer_files, exchange = dependencies.declaration_document_formats, dependencies.declaration_files, dependencies.this_computer_files, dependencies.declaration_version_exchange
	local engine_target_by_key = {} --: is(engine_target_by_key, Map(String, EngineTarget))
	for _, engine_target in ipairs(dependencies.engine_targets) do engine_target_by_key[engine_target.engine_target_key] = engine_target end

	-- One call at a time ------------------------------------------------------------------------------

	local is_call_running, call_end_condition = false, dependencies.create_condition_variable()
	local function begin_call()
		--: returns()
		while is_call_running do call_end_condition.wait_for_change() end
		is_call_running = true
	end
	local function end_call()
		--: returns()
		is_call_running = false
		call_end_condition.resume_waiting_tasks()
	end

	-- Documents of this computer -------------------------------------------------------------------------

	local function read_computer_document(files, file_path)
		--: is(files, TextFileByPath); is(file_path, String)
		--: returns(entry_documents.DeclaredEntryDocument)
		return entry_documents.read_declared_entry_document(document_formats, files[file_path] or "")
	end
	-- Written from nothing, as nobody edits these by hand.
	local function write_computer_document(entries)
		--: is(entries, List(EntryPathWithState))
		--: returns(String, Nil)
		--: returns(Nil, DeclaredStateError)
		local text, edit_error = entry_documents.edit_declared_entry_document(document_formats, "", entries, {})
		if not text then return nil, create_error("declaration rejected", edit_error) end
		return text, nil
	end
	local function write_version_document(version_record)
		--: is(version_record, targets.TargetVersionRecord)
		--: returns(String, Nil)
		--: returns(Nil, DeclaredStateError)
		local entries = {} --: is(entries, List(EntryPathWithState))
		for i, name in ipairs(list_sorted_keys(version_record)) do entries[i] = { stated_entry_path = { name }, stated_entry_state = entry_states.create_value_state(version_record[name] or "") } end
		return write_computer_document(entries)
	end
	local function read_version_document(files, file_path)
		--: is(files, TextFileByPath); is(file_path, String)
		--: returns(Optional(targets.TargetVersionRecord))
		if not files[file_path] then return nil end
		local version_record = {} --: is(version_record, targets.TargetVersionRecord)
		for _, entry in pairs(read_computer_document(files, file_path).stated_entry_by_key) do
			local state = entry.stated_entry_state
			local value = state and state.expected_entry_value
			if type(value) == "string" then version_record[entry.stated_entry_path[1] or ""] = value end
		end
		return version_record
	end

	-- Returns the text with all states that it can say. One that it can't say doesn't keep the others out.
	local function edit_declaration_states(file_path, old_text, new_states)
		--: is(file_path, String); is(old_text, String); is(new_states, List(EntryPathWithState))
		--: returns(EditedDeclarationFile)
		local edited_text = declaration_layers.edit_declaration_file(document_formats, file_path, old_text, new_states, {})
		if edited_text then return { edited_declaration_text = edited_text, rejected_entry_reasons = {} } end
		local text, rejected_reasons = old_text, {} --: is(rejected_reasons, Map(String, String))
		for _, new_state in ipairs(new_states) do
			local next_text, edit_error = declaration_layers.edit_declaration_file(document_formats, file_path, text, { new_state }, {})
			if next_text then text = next_text else rejected_reasons[entry_states.entry_key_from_path(new_state.stated_entry_path)] = file_path .. ": " .. edit_error end
		end
		return { edited_declaration_text = text, rejected_entry_reasons = rejected_reasons }
	end

	-- Puts the changed files of agreed states into replaced_files. If an agreement can't be stored, nothing is agreed on there, so that the person is asked instead of something being overwritten.
	local function add_agreement_updates(files, target_key, updates, replaced_files)
		--: is(files, TextFileByPath); is(target_key, String); is(updates, List(AgreementUpdate)); is(replaced_files, TextFileByPath)
		--: returns()
		local agreed_states, original_states = {}, {} --: is(agreed_states, List(EntryPathWithState)); is(original_states, List(EntryPathWithState))
		for i, update in ipairs(updates) do
			agreed_states[i] = { stated_entry_path = update.agreement_entry_path, stated_entry_state = update.new_agreed_state }
			original_states[i] = { stated_entry_path = update.agreement_entry_path, stated_entry_state = update.new_original_state }
		end
		local file_name = declaration_layers.encode_file_name(target_key) .. ".toml"
		for file_path, states in pairs({ [AGREED_DIRECTORY .. file_name] = agreed_states, [ORIGINAL_DIRECTORY .. file_name] = original_states }) do
			local old_text = replaced_files[file_path] or files[file_path] or ""
			local new_text = entry_documents.edit_declared_entry_document(document_formats, old_text, states, {})
			if not new_text then
				new_text = old_text
				for _, state in ipairs(states) do
					local next_text = entry_documents.edit_declared_entry_document(document_formats, new_text, { state }, {})
						or entry_documents.edit_declared_entry_document(document_formats, new_text, { { stated_entry_path = state.stated_entry_path, stated_entry_state = nil } }, {})
					new_text = next_text or new_text
				end
			end
			if new_text ~= old_text then replaced_files[file_path] = new_text end
		end
	end

	-- Loading ---------------------------------------------------------------------------------------------

	local function load_declarations()
		--: returns(LoadedDeclarations, Nil)
		--: returns(Nil, DeclaredStateError)
		local version_id, find_error = declaration_files.find_newest_text_file_version_id()
		if not version_id then return nil, create_storage_error(find_error) end
		local files, read_error = declaration_files.read_text_files_of_version(version_id, { "" })
		if not files then return nil, create_storage_error(read_error) end
		return { loaded_declaration_version_id = version_id, loaded_declaration_files = files }, nil
	end
	local function read_layer_list(files)
		--: is(files, TextFileByPath)
		--: returns(declaration_layers.DeclarationLayerList, Nil)
		--: returns(Nil, DeclaredStateError)
		local layer_list, unreadable_reason = declaration_layers.read_declaration_layers(document_formats, files[declaration_layers.LAYER_LIST_PATH] or "")
		if not layer_list then return nil, create_error("layer list unreadable", declaration_layers.LAYER_LIST_PATH .. ": " .. unreadable_reason) end
		return layer_list, nil
	end
	local function resolve_declarations(files, layer_list, target_key)
		--: is(files, TextFileByPath); is(layer_list, declaration_layers.DeclarationLayerList); is(target_key, String)
		--: returns(declaration_layers.EffectiveTargetDeclarations)
		return declaration_layers.resolve_target_declarations(document_formats, files, layer_list, dependencies.this_computer_id, target_key)
	end

	local function save_computer_files(expected_version_id, replaced_files, removed_paths, description)
		--: is(expected_version_id, String); is(replaced_files, TextFileByPath); is(removed_paths, List(String)); is(description, String)
		--: returns(String, Nil)
		--: returns(Nil, DeclaredStateError)
		local outcome, save_error = computer_files.save_text_file_version({ expected_newest_version_id = expected_version_id, replaced_text_files = replaced_files, removed_text_file_paths = removed_paths, requested_version_description = description })
		if not outcome then return nil, create_storage_error(save_error) end
		local saved_version_id = outcome.saved_text_file_version_id
		if not saved_version_id then return nil, create_outdated_error() end
		return saved_version_id, nil
	end

	-- Completes the record of a change that was interrupted with what the targets have now. What wasn't applied is planned again by the next synchronization. The record of a target that can't be
	-- read now stays unfinished.
	local function complete_interrupted_change(version_id, change_id)
		--: is(version_id, String); is(change_id, String)
		--: returns(String, Nil)
		--: returns(Nil, DeclaredStateError)
		local record, read_error = computer_files.read_text_files_of_version(version_id, { get_change_directory(change_id) })
		if not record then return nil, create_storage_error(read_error) end
		local replaced_files, is_every_target_readable = {}, true --: is(replaced_files, TextFileByPath)
		for _, target_key in ipairs(list_sorted_keys(engine_target_by_key)) do
			local engine_target, record_files = engine_target_by_key[target_key], get_change_record_files(change_id, target_key)
			if not engine_target or not record[record_files.entries_before_path] or record[record_files.entries_after_path] then continue end
			local snapshot, versioned_target = engine_target.state_of_engine_target.read_target_snapshot(), engine_target.versions_of_engine_target
			local versions = versioned_target and versioned_target.read_target_versions()
			if not snapshot or versioned_target and not versions then
				is_every_target_readable = false
				continue
			end
			local before, known_states, changed_entries = read_computer_document(record, record_files.entries_before_path), {}, {} --: is(known_states, List(EntryPathWithState)); is(changed_entries, List(EntryPathWithState))
			for _, entry in pairs(before.stated_entry_by_key) do known_states[#known_states + 1] = entry end
			local current_states = target_state_by_entry.read_target_states(snapshot, known_states)
			for _, entry_key in ipairs(list_sorted_keys(before.stated_entry_by_key)) do
				local entry, target_state = before.stated_entry_by_key[entry_key], current_states[entry_key]
				local current_state = target_state and target_state.target_entry_state or entry_states.entry_is_absent
				if entry and not entry_states.are_entry_states_equal(current_state, entry.stated_entry_state) then changed_entries[#changed_entries + 1] = { stated_entry_path = entry.stated_entry_path, stated_entry_state = current_state } end
			end
			local after_text, write_error = write_computer_document(changed_entries)
			if not after_text then return nil, write_error end
			replaced_files[record_files.entries_after_path] = after_text
			if versions then
				local versions_text, versions_write_error = write_version_document(versions)
				if not versions_text then return nil, versions_write_error end
				replaced_files[record_files.versions_after_path] = versions_text
			end
		end
		if not is_every_target_readable and next(replaced_files) == nil then return version_id, nil end
		return save_computer_files(version_id, replaced_files, is_every_target_readable and { UNFINISHED_DIRECTORY .. change_id } or {}, "Complete the interrupted change " .. change_id)
	end

	local function load_computer_state()
		--: returns(LoadedComputerState, Nil)
		--: returns(Nil, DeclaredStateError)
		local version_id, find_error = computer_files.find_newest_text_file_version_id()
		if not version_id then return nil, create_storage_error(find_error) end
		local unfinished, unfinished_error = computer_files.read_text_files_of_version(version_id, { UNFINISHED_DIRECTORY })
		if not unfinished then return nil, create_storage_error(unfinished_error) end
		for _, file_path in ipairs(list_sorted_keys(unfinished)) do
			local completed_version_id, complete_error = complete_interrupted_change(version_id, file_path:sub(#UNFINISHED_DIRECTORY + 1))
			if not completed_version_id then return nil, complete_error end
			version_id = completed_version_id
		end
		local files, read_error = computer_files.read_text_files_of_version(version_id, { AGREED_DIRECTORY, ORIGINAL_DIRECTORY })
		if not files then return nil, create_storage_error(read_error) end
		return { loaded_computer_version_id = version_id, loaded_computer_files = files }, nil
	end

	-- Previews ----------------------------------------------------------------------------------------------

	local function describe_declaration_changes(old_files, new_files, preview)
		--: is(old_files, TextFileByPath); is(new_files, TextFileByPath); is(preview, engines.DeclaredStateChangePreview)
		--: returns()
		local all_files = copy_text_files(old_files)
		for file_path, text in pairs(new_files) do all_files[file_path] = text end
		for _, file_path in ipairs(list_sorted_keys(all_files)) do
			local old_text, new_text = old_files[file_path], new_files[file_path]
			if old_text == new_text then continue end
			preview.previewed_declaration_file_edits[#preview.previewed_declaration_file_edits + 1] = { edited_file_path = file_path, file_text_before_edit = old_text, file_text_after_edit = new_text }
			local old_document, new_document = declaration_layers.read_declaration_file(document_formats, file_path, old_text or ""), declaration_layers.read_declaration_file(document_formats, file_path, new_text or "")
			local location = declaration_layers.declaration_location_from_file_path(file_path)
			if not old_document or not new_document then continue end
			local entry_path_by_key = {} --: is(entry_path_by_key, Map(String, List(String)))
			for _, document in ipairs({ old_document, new_document }) do
				for entry_key, entry in pairs(document.stated_entry_by_key) do entry_path_by_key[entry_key] = entry.stated_entry_path end
				for entry_key, entry in pairs(document.undecided_entry_by_key) do entry_path_by_key[entry_key] = entry.undecided_entry_path end
			end
			for _, entry_key in ipairs(list_sorted_keys(entry_path_by_key)) do
				local state_before, state_after = state_from_entry(old_document.stated_entry_by_key[entry_key]), state_from_entry(new_document.stated_entry_by_key[entry_key])
				local undecided_before, undecided_after = old_document.undecided_entry_by_key[entry_key], new_document.undecided_entry_by_key[entry_key]
				local alternatives_before, alternatives_after = undecided_before and undecided_before.entry_state_alternatives, undecided_after and undecided_after.entry_state_alternatives
				if describe_alternatives(alternatives_before) == describe_alternatives(alternatives_after) and entry_states.are_entry_states_equal(state_before, state_after) then continue end
				preview.previewed_declaration_effects[#preview.previewed_declaration_effects + 1] = {
					declaration_effect_target_key = location and location.located_declaration_target_key or "", declaration_effect_entry_path = entry_path_by_key[entry_key] or {},
					declaration_layer_name_of_effect = location and location.located_declaration_layer_name or nil, declared_state_before_change = state_before, declared_state_after_change = state_after,
					undecided_states_before_change = alternatives_before, undecided_states_after_change = alternatives_after,
				}
			end
		end
	end

	local function create_empty_preview()
		--: returns(engines.DeclaredStateChangePreview)
		return {
			previewed_declaration_effects = {}, previewed_declaration_file_edits = {}, previewed_target_changes = {}, target_entry_conflicts = {}, declaration_version_conflicts = {}, blocked_declared_entries = {},
			failed_target_plans = {}, undeclared_target_entries = {}, target_keys_missing_on_this_computer = {}, has_only_requested_reversible_effects = true,
		}
	end

	-- Saves the files that differ. Returns the version's ID.
	local function save_declarations(old_version_id, old_files, new_files, description, joined_version_id)
		--: is(old_version_id, String); is(old_files, TextFileByPath); is(new_files, TextFileByPath); is(description, String); is(joined_version_id, Optional(String))
		--: returns(String, Nil)
		--: returns(Nil, DeclaredStateError)
		local replaced_files, removed_paths = {}, {} --: is(replaced_files, TextFileByPath); is(removed_paths, List(String))
		for file_path, text in pairs(new_files) do if old_files[file_path] ~= text then replaced_files[file_path] = text end end
		for file_path in pairs(old_files) do if not new_files[file_path] then removed_paths[#removed_paths + 1] = file_path end end
		local outcome, save_error = declaration_files.save_text_file_version({ expected_newest_version_id = old_version_id, replaced_text_files = replaced_files, removed_text_file_paths = removed_paths, requested_version_description = description, joined_version_id = joined_version_id })
		if not outcome then return nil, create_storage_error(save_error) end
		local saved_version_id = outcome.saved_text_file_version_id
		if not saved_version_id then return nil, create_outdated_error() end
		return saved_version_id, nil
	end

	-- Applying ------------------------------------------------------------------------------------------------

	local function create_change_plan(request, new_files, computer_state, comparisons, applications, preview)
		--: is(request, ChangePlanRequest); is(new_files, TextFileByPath); is(computer_state, LoadedComputerState); is(comparisons, List(TargetComparison)); is(applications, List(PlannedTargetApplication))
		--: is(preview, engines.DeclaredStateChangePreview)
		--: returns(engines.DeclaredStateChangePlan)
		local declarations, description, is_used = request.planned_from_declarations, request.planned_context.planned_change_description, false
		local function apply(accepted_agreement_ids, progress_reporter, cancellation_signal)
			--: is(accepted_agreement_ids, Map(String, List(String))); is(progress_reporter, progress_reporters.ProgressReporter); is(cancellation_signal, cancellation_signals.CancellationSignal)
			--: returns(engines.AppliedDeclaredStateChange, Nil)
			--: returns(Nil, DeclaredStateError)
			if is_used then return nil, create_outdated_error() end
			for _, application in ipairs(applications) do
				local accepted_ids = {} --: is(accepted_ids, Set(String))
				for _, agreement_id in ipairs(accepted_agreement_ids[application.applied_comparison.compared_target.engine_target_key] or {}) do accepted_ids[agreement_id] = true end
				for _, agreement in ipairs(application.target_change_plan.target_change_preview.required_user_agreements) do if not accepted_ids[agreement.user_agreement_id] then return nil, create_error("user agreement missing", agreement.user_agreement_title) end end
			end
			if cancellation_signal.is_cancellation_requested() then return nil, create_canceled_error() end
			local declaration_version_id, find_error = declaration_files.find_newest_text_file_version_id()
			if not declaration_version_id then return nil, create_storage_error(find_error) end
			local computer_version_id, computer_find_error = computer_files.find_newest_text_file_version_id()
			if not computer_version_id then return nil, create_storage_error(computer_find_error) end
			if declaration_version_id ~= declarations.loaded_declaration_version_id or computer_version_id ~= computer_state.loaded_computer_version_id then return nil, create_outdated_error() end
			for _, comparison in ipairs(comparisons) do
				if #comparison.planned_target_writes == 0 and #comparison.captured_target_entries == 0 and not request.planned_version_changes[comparison.compared_target.engine_target_key] then continue end
				local applied_target = comparison.compared_target.state_of_engine_target --: is(applied_target, targets.DeclaredStateTarget)
				local snapshot, snapshot_error = applied_target.read_target_snapshot()
				if not snapshot then return nil, create_error("target unreadable", describe_read_error(snapshot_error)) end
				if snapshot.target_state_id ~= comparison.compared_target_state_id then return nil, create_outdated_error() end
			end

			-- Everything that could be wrong beforehand is checked, so what is written for this computer is put together before anything is saved.
			local changes_declarations = #preview.previewed_declaration_file_edits > 0
			local computer_edits, record_texts = {}, {} --: is(computer_edits, TextFileByPath); is(record_texts, List({ recorded_target_key = String, entries_before_text = String, versions_before_text = Optional(String) }))
			for _, comparison in ipairs(comparisons) do
				local target_key = comparison.compared_target.engine_target_key
				for _, updates in ipairs({ comparison.settled_agreement_updates, comparison.started_agreement_updates }) do add_agreement_updates(computer_state.loaded_computer_files, target_key, updates, computer_edits) end
			end
			for i, application in ipairs(applications) do
				local entries = {} --: is(entries, List(EntryPathWithState))
				for j, write in ipairs(application.applied_comparison.planned_target_writes) do entries[j] = { stated_entry_path = write.written_entry_path, stated_entry_state = write.target_state_before_write } end
				local entries_text, write_error = write_computer_document(entries)
				if not entries_text then return nil, write_error end
				local versions, versions_text, versions_error = application.versions_before_application, nil, nil --: is(versions_text, Optional(String)); is(versions_error, Optional(DeclaredStateError))
				if versions then versions_text, versions_error = write_version_document(versions) end
				if versions_error then return nil, versions_error end
				record_texts[i] = { recorded_target_key = application.applied_comparison.compared_target.engine_target_key, entries_before_text = entries_text, versions_before_text = versions_text }
			end
			if not changes_declarations and #applications == 0 and next(computer_edits) == nil then
				is_used = true
				return { applied_declared_state_change_id = nil, target_application_outcomes = {} }, nil
			end

			is_used = true
			local change_id = LOCAL_CHANGE_ID_PREFIX .. dependencies.create_unique_change_id_suffix() --: is(change_id, String)
			if changes_declarations then
				local saved_version_id, save_error = save_declarations(declarations.loaded_declaration_version_id, declarations.loaded_declaration_files, new_files, description, nil)
				if not saved_version_id then return nil, save_error end
				change_id = saved_version_id
			end
			local function report_incomplete(recording_error)
				--: is(recording_error, DeclaredStateError)
				--: returns(DeclaredStateError)
				return {
					declared_state_error_cause = "change incomplete", declared_state_error_description = recording_error.declared_state_error_description, underlying_storage_error = recording_error.underlying_storage_error,
					incomplete_declared_state_change_id = change_id,
				}
			end
			for _, record in ipairs(record_texts) do
				local record_files = get_change_record_files(change_id, record.recorded_target_key)
				computer_edits[record_files.entries_before_path] = record.entries_before_text
				computer_edits[record_files.versions_before_path] = record.versions_before_text
			end
			if #applications > 0 then computer_edits[UNFINISHED_DIRECTORY .. change_id] = "" end
			if next(computer_edits) ~= nil then
				local started_version_id, start_error = save_computer_files(computer_version_id, computer_edits, {}, description .. CHANGE_ID_LINE .. change_id)
				if not started_version_id then return nil, report_incomplete(start_error) end
				computer_version_id = started_version_id
			end
			if #applications == 0 then return { applied_declared_state_change_id = change_id, target_application_outcomes = {} }, nil end

			local outcomes, finished_edits = {}, {} --: is(outcomes, List(engines.TargetApplicationOutcome)); is(finished_edits, TextFileByPath)
			local started_files = copy_text_files(computer_state.loaded_computer_files)
			for file_path, text in pairs(computer_edits) do started_files[file_path] = text end
			local is_record_complete, record_error = true, nil --: is(record_error, Optional(DeclaredStateError))
			for i, application in ipairs(applications) do
				local comparison = application.applied_comparison
				local target_key = comparison.compared_target.engine_target_key
				local applied_change, application_error = application.target_change_plan.apply_target_change(accepted_agreement_ids[target_key] or {}, progress_reporter, cancellation_signal)
				outcomes[i] = { applied_target_key = target_key, applied_target_change = applied_change, target_application_error = application_error }
				if not applied_change then
					-- These say that nothing was changed. After any other error the target has to be read to know, which completing the change does.
					local cause = application_error and application_error.discriminator
					if cause ~= "target state outdated" and cause ~= "user agreement missing" and cause ~= "task canceled" then is_record_complete = false end
					continue
				end
				local is_in_effect = {} --: is(is_in_effect, Set(String))
				for _, entry_result in ipairs(applied_change.entry_application_results) do
					local status = entry_result.entry_application_status
					if status == "in effect" or status == "in effect after restart" then is_in_effect[entry_states.entry_key_from_path(entry_result.applied_entry_path)] = true end
				end
				local entries_after, agreement_updates = {}, {} --: is(entries_after, List(EntryPathWithState)); is(agreement_updates, List(AgreementUpdate))
				for _, write in ipairs(comparison.planned_target_writes) do
					if not is_in_effect[entry_states.entry_key_from_path(write.written_entry_path)] then continue end
					entries_after[#entries_after + 1] = { stated_entry_path = write.written_entry_path, stated_entry_state = write.target_state_after_write }
					agreement_updates[#agreement_updates + 1] = write.agreement_once_written
				end
				local record_files = get_change_record_files(change_id, target_key)
				local entries_text, entries_error = write_computer_document(entries_after)
				add_agreement_updates(started_files, target_key, agreement_updates, finished_edits)
				local versions_after, versions_text, versions_error = applied_change.applied_target_versions, nil, nil --: is(versions_text, Optional(String)); is(versions_error, Optional(DeclaredStateError))
				if versions_after then versions_text, versions_error = write_version_document(versions_after) end
				record_error = record_error or entries_error or versions_error
				finished_edits[record_files.entries_after_path] = entries_text
				finished_edits[record_files.versions_after_path] = versions_text
			end
			if not record_error then
				local removed_paths = {} --: is(removed_paths, List(String))
				if is_record_complete then removed_paths[1] = UNFINISHED_DIRECTORY .. change_id end
				local _, finish_error = save_computer_files(computer_version_id, finished_edits, removed_paths, "Finish the change " .. change_id)
				record_error = finish_error
			end
			if record_error then return nil, report_incomplete(record_error) end
			return { applied_declared_state_change_id = change_id, target_application_outcomes = outcomes }, nil
		end
		return {
			declared_state_change_preview = preview,
			apply_declared_state_change = function(accepted_agreement_ids, progress_reporter, cancellation_signal)
				begin_call()
				local applied_change, application_error = apply(accepted_agreement_ids, progress_reporter, cancellation_signal)
				end_call()
				if not applied_change then return nil, application_error end
				return applied_change, nil
			end,
			discard_declared_state_change_plan = function()
				if is_used then return end
				is_used = true
				for _, application in ipairs(applications) do application.target_change_plan.discard_target_change_plan() end
			end,
		}
	end

	-- Planning --------------------------------------------------------------------------------------------------

	-- Plans the writes of a comparison. An entry that the target can't change is left out and listed, and the others are planned again without it.
	local function plan_target(comparison, request)
		--: is(comparison, TargetComparison); is(request, ChangePlanRequest)
		--: returns(TargetPlanningResult, Nil)
		--: returns(Nil, DeclaredStateError)
		local context, engine_target, writes = request.planned_context, comparison.compared_target, comparison.planned_target_writes
		local target_key, versioned_target = engine_target.engine_target_key, engine_target.versions_of_engine_target
		local version_change, blocked_entries = request.planned_version_changes[target_key], {} --: is(blocked_entries, List(engines.BlockedDeclaredEntry))
		local versions_before = nil --: is(versions_before, Optional(targets.TargetVersionRecord))
		local function report_failure(planning_error)
			--: is(planning_error, targets.TargetPlanningError)
			--: returns(TargetPlanningResult)
			return { planned_application = nil, target_blocked_entries = blocked_entries, failed_target_plan = { failed_plan_target_key = target_key, failed_plan_error = planning_error } }
		end
		if versioned_target and (#writes > 0 or version_change) then
			local version_reader = versioned_target --: is(version_reader, targets.VersionedStateTarget)
			local read_versions, versions_error = version_reader.read_target_versions()
			if not read_versions then return report_failure(versions_error), nil end
			versions_before = read_versions
		end
		while #writes > 0 or version_change do
			local entry_changes = {} --: is(entry_changes, List(targets.TargetEntryChange))
			for i, write in ipairs(writes) do
				entry_changes[i] = { changed_entry_path = write.written_entry_path, requested_entry_value = write.target_state_after_write.expected_entry_value, requested_placement_id = request.planned_entry_placements[create_placement_key(target_key, write.written_entry_path)] }
			end
			local target_plan, plan_error = nil, nil --: is(target_plan, Optional(targets.TargetChangePlan)); is(plan_error, Optional(targets.TargetPlanningError))
			if versioned_target then
				target_plan, plan_error = versioned_target.plan_entry_and_version_changes(comparison.compared_target_state_id, entry_changes, version_change or "keep versions", context.planned_change_progress_reporter, context.planned_change_cancellation_signal)
			else
				target_plan, plan_error = engine_target.state_of_engine_target.plan_target_entry_changes(comparison.compared_target_state_id, entry_changes, context.planned_change_progress_reporter, context.planned_change_cancellation_signal)
			end
			if target_plan then
				local application = { applied_comparison = target_comparison.replace_planned_writes(comparison, writes), applied_entry_changes = entry_changes, target_change_plan = target_plan, versions_before_application = versions_before } --: is(application, PlannedTargetApplication)
				return { planned_application = application, target_blocked_entries = blocked_entries, failed_target_plan = nil }, nil
			end
			if not plan_error then break end
			if plan_error.discriminator == "task canceled" then return nil, create_canceled_error() end
			local impossible_paths, impossible_reasons, placements = entry_states.create_entry_path_set(), {}, nil --: is(impossible_reasons, Map(String, String)); is(placements, Optional(List(targets.TargetPlacement)))
			if plan_error.discriminator == "target change impossible" then
				for _, impossible in ipairs(plan_error.impossible_entry_changes) do
					entry_states.add_entry_path(impossible_paths, impossible.impossible_entry_path)
					impossible_reasons[entry_states.entry_key_from_path(impossible.impossible_entry_path)] = impossible.impossible_entry_reason
				end
			elseif plan_error.discriminator == "target placement required" then
				placements = plan_error.possible_target_placements
				entry_states.add_entry_path(impossible_paths, plan_error.unplaced_entry_path)
				impossible_reasons[entry_states.entry_key_from_path(plan_error.unplaced_entry_path)] = "the target has several places for the entry"
			else placements = nil end
			local possible_writes = {} --: is(possible_writes, List(target_comparison.PlannedTargetWrite))
			for _, write in ipairs(writes) do
				local entry_path = write.written_entry_path
				-- What is above or below it can only change together with it.
				if not entry_states.has_same_ancestor_or_descendant(impossible_paths, entry_path) then
					possible_writes[#possible_writes + 1] = write
					continue
				end
				blocked_entries[#blocked_entries + 1] = {
					blocked_target_key = target_key, blocked_entry_path = entry_path, entry_block_cause = placements and "target placement required" or "target can't make change",
					entry_block_reason = impossible_reasons[entry_states.entry_key_from_path(entry_path)] or "another change that it depends on isn't possible", possible_entry_placements = placements,
				}
			end
			if #possible_writes == #writes then return report_failure(plan_error), nil end
			writes = possible_writes
		end
		return { planned_application = nil, target_blocked_entries = blocked_entries, failed_target_plan = nil }, nil
	end

	-- Puts what the targets have changed into the files of the layers that declare it. Returns the comparison without the entries whose state the files can't say, which are listed in blocked_entries.
	local function add_captured_entries(comparison, new_files, blocked_entries)
		--: is(comparison, TargetComparison); is(new_files, TextFileByPath); is(blocked_entries, List(engines.BlockedDeclaredEntry))
		--: returns(TargetComparison)
		local target_key = comparison.compared_target.engine_target_key
		local captured_by_layer, rejected_paths = {}, {} --: is(captured_by_layer, Map(String, List(EntryPathWithState))); is(rejected_paths, List(List(String)))
		for _, captured in ipairs(comparison.captured_target_entries) do
			local captured_entry = { stated_entry_path = captured.captured_entry_path, stated_entry_state = captured.captured_target_state } --: is(captured_entry, EntryPathWithState)
			local layer_entries = captured_by_layer[captured.capturing_layer_name]
			if layer_entries then layer_entries[#layer_entries + 1] = captured_entry else captured_by_layer[captured.capturing_layer_name] = { captured_entry } end
		end
		for layer_name, layer_entries in pairs(captured_by_layer) do
			local file_path = declaration_layers.declaration_file_path_from_location({ located_declaration_layer_name = layer_name, located_declaration_target_key = target_key })
			local edited = edit_declaration_states(file_path, new_files[file_path] or "", layer_entries)
			new_files[file_path] = edited.edited_declaration_text
			for _, entry in ipairs(layer_entries) do
				local reason = edited.rejected_entry_reasons[entry_states.entry_key_from_path(entry.stated_entry_path)]
				if not reason then continue end
				rejected_paths[#rejected_paths + 1] = entry.stated_entry_path
				blocked_entries[#blocked_entries + 1] = { blocked_target_key = target_key, blocked_entry_path = entry.stated_entry_path, entry_block_cause = "declaration can't have the value", entry_block_reason = reason, blocking_layer_name = layer_name }
			end
		end
		if #rejected_paths == 0 then return comparison end
		return target_comparison.leave_out_entries(comparison, rejected_paths)
	end

	local function plan_change(request)
		--: is(request, ChangePlanRequest)
		--: returns(engines.DeclaredStateChangePlan, Nil)
		--: returns(Nil, DeclaredStateError)
		local preview = create_empty_preview()
		local layer_list, layer_error = read_layer_list(request.planned_declaration_files)
		if not layer_list then return nil, layer_error end
		local computer_state, state_error = load_computer_state()
		if not computer_state then return nil, state_error end
		local new_files = copy_text_files(request.planned_declaration_files)
		local comparisons, scopes = {}, request.planned_scopes --: is(comparisons, List(TargetComparison))
		for _, blocked in ipairs(request.planned_blocked_entries) do preview.blocked_declared_entries[#preview.blocked_declared_entries + 1] = blocked end
		for _, target_key in ipairs(list_sorted_keys(engine_target_by_key)) do
			local engine_target = engine_target_by_key[target_key]
			local scope = nil --: is(scope, Optional(TargetComparisonScope))
			if scopes then scope = scopes[target_key] else scope = { compared_entry_keys = nil, decided_entry_keys = {}, target_entry_reversions = {}, lists_undeclared_entries = true } end
			if not engine_target or not scope then continue end
			local state_target = engine_target.state_of_engine_target --: is(state_target, targets.DeclaredStateTarget)
			local snapshot, snapshot_error = state_target.read_target_snapshot()
			if not snapshot then
				preview.blocked_declared_entries[#preview.blocked_declared_entries + 1] = { blocked_target_key = target_key, blocked_entry_path = {}, entry_block_cause = "target unreadable", entry_block_reason = describe_read_error(snapshot_error) }
				continue
			end
			local file_name = declaration_layers.encode_file_name(target_key) .. ".toml"
			local comparison = target_comparison.compare_target(document_formats, engine_target, snapshot, resolve_declarations(new_files, layer_list, target_key),
				read_computer_document(computer_state.loaded_computer_files, AGREED_DIRECTORY .. file_name), read_computer_document(computer_state.loaded_computer_files, ORIGINAL_DIRECTORY .. file_name), scope)
			for _, conflict in ipairs(comparison.compared_target_conflicts) do preview.target_entry_conflicts[#preview.target_entry_conflicts + 1] = conflict end
			for _, blocked in ipairs(comparison.compared_blocked_entries) do preview.blocked_declared_entries[#preview.blocked_declared_entries + 1] = blocked end
			for _, undeclared in ipairs(comparison.compared_undeclared_entries) do preview.undeclared_target_entries[#preview.undeclared_target_entries + 1] = undeclared end
			comparisons[#comparisons + 1] = add_captured_entries(comparison, new_files, preview.blocked_declared_entries)
		end

		-- What both sides agree on already is stored now: it changes nothing for the person, who may see no reason to apply a plan that does nothing.
		if not scopes then
			local agreement_edits = {} --: is(agreement_edits, TextFileByPath)
			for _, comparison in ipairs(comparisons) do add_agreement_updates(computer_state.loaded_computer_files, comparison.compared_target.engine_target_key, comparison.settled_agreement_updates, agreement_edits) end
			if next(agreement_edits) ~= nil then
				local saved_version_id, save_error = save_computer_files(computer_state.loaded_computer_version_id, agreement_edits, {}, "Agreed states")
				if not saved_version_id then return nil, save_error end
				local saved_files = copy_text_files(computer_state.loaded_computer_files)
				for file_path, text in pairs(agreement_edits) do saved_files[file_path] = text end
				computer_state = { loaded_computer_version_id = saved_version_id, loaded_computer_files = saved_files } --: is(computer_state, LoadedComputerState)
			end
			local is_listed = {} --: is(is_listed, Set(String))
			for _, file_path in ipairs(list_sorted_keys(new_files)) do
				local location = declaration_layers.declaration_location_from_file_path(file_path)
				local target_key = location and location.located_declaration_target_key
				if target_key and not engine_target_by_key[target_key] and not is_listed[target_key] then
					is_listed[target_key] = true
					preview.target_keys_missing_on_this_computer[#preview.target_keys_missing_on_this_computer + 1] = target_key
				end
			end
		end

		local applications = {} --: is(applications, List(PlannedTargetApplication))
		for _, comparison in ipairs(comparisons) do
			local planned, planning_error = plan_target(comparison, request)
			if not planned then
				for _, application in ipairs(applications) do application.target_change_plan.discard_target_change_plan() end
				return nil, planning_error
			end
			local application, failed_plan = planned.planned_application, planned.failed_target_plan
			for _, blocked in ipairs(planned.target_blocked_entries) do preview.blocked_declared_entries[#preview.blocked_declared_entries + 1] = blocked end
			if failed_plan then preview.failed_target_plans[#preview.failed_target_plans + 1] = failed_plan end
			if not application then continue end
			local target_preview = application.target_change_plan.target_change_preview
			applications[#applications + 1] = application
			preview.previewed_target_changes[#preview.previewed_target_changes + 1] = { previewed_target_key = comparison.compared_target.engine_target_key, previewed_target_entry_changes = application.applied_entry_changes, previewed_target_change = target_preview }
			preview.has_only_requested_reversible_effects = preview.has_only_requested_reversible_effects and is_effect_list_harmless(target_preview)
		end
		describe_declaration_changes(request.planned_from_declarations.loaded_declaration_files, new_files, preview)
		preview.declaration_version_conflicts = request.planned_declaration_conflicts
		return create_change_plan(request, new_files, computer_state, comparisons, applications, preview), nil
	end

	-- The keys of the entries of a target for which something else is declared on this computer now, or for which that isn't known any more.
	local function find_changed_effective_entries(old_files, new_files, target_key)
		--: is(old_files, TextFileByPath); is(new_files, TextFileByPath); is(target_key, String)
		--: returns(Set(String), Nil)
		--: returns(Nil, DeclaredStateError)
		local new_layers, new_error = read_layer_list(new_files)
		if not new_layers then return nil, new_error end
		-- An old version that can't be read declares nothing that anybody could have relied on.
		local no_layers = { readable_declaration_layers = {}, unreadable_layer_reasons = {} } --: is(no_layers, declaration_layers.DeclarationLayerList)
		local old_layers = read_layer_list(old_files) or no_layers
		local old, new = resolve_declarations(old_files, old_layers, target_key).effective_declaration_by_entry_key, resolve_declarations(new_files, new_layers, target_key).effective_declaration_by_entry_key
		local changed_keys = {} --: is(changed_keys, Set(String))
		for _, declarations in ipairs({ old, new }) do
			for entry_key in pairs(declarations) do
				local old_declaration, new_declaration = old[entry_key], new[entry_key]
				if not entry_states.are_entry_states_equal(old_declaration and old_declaration.effective_declared_state, new_declaration and new_declaration.effective_declared_state) then changed_keys[entry_key] = true end
			end
		end
		return changed_keys, nil
	end

	local function plan_entry_declarations(requests, defined_layers, context)
		--: is(requests, List(engines.DeclaredEntryRequest)); is(defined_layers, List(engines.DeclarationLayer)); is(context, PlannedChangeContext)
		--: returns(engines.DeclaredStateChangePlan, Nil)
		--: returns(Nil, DeclaredStateError)
		local declarations, load_error = load_declarations()
		if not declarations then return nil, load_error end
		local old_files = declarations.loaded_declaration_files
		local new_files = copy_text_files(old_files)
		local function reject(reason)
			--: is(reason, String)
			--: returns(DeclaredStateError)
			return create_error("declaration rejected", reason)
		end
		local layer_entries = {} --: is(layer_entries, List(EntryPathWithState))
		for _, layer in ipairs(defined_layers) do
			if layer.declaration_layer_priority % 1 ~= 0 or math.abs(layer.declaration_layer_priority) >= 2 ^ 53 then return nil, reject("the priority of a layer has to be an integer") end
			layer_entries[#layer_entries + 1] = { stated_entry_path = { layer.declaration_layer_name, "priority" }, stated_entry_state = entry_states.create_value_state({ discriminator = "integer", decimal_integer_text = ("%d"):format(layer.declaration_layer_priority) }) }
			local computer_ids = layer.declaration_layer_computer_ids
			local computers_state = nil --: is(computers_state, Optional(DeclaredEntryState))
			if computer_ids then
				local items = {} --: is(items, List(targets.DeclaredValue))
				for i, computer_id in ipairs(computer_ids) do items[i] = computer_id end
				computers_state = entry_states.create_value_state({ discriminator = "declared list", declared_list_items = items })
			end
			layer_entries[#layer_entries + 1] = { stated_entry_path = { layer.declaration_layer_name, "computers" }, stated_entry_state = computers_state }
		end
		if #layer_entries > 0 then
			local layers_text, layers_error = declaration_layers.edit_declaration_file(document_formats, declaration_layers.LAYER_LIST_PATH, new_files[declaration_layers.LAYER_LIST_PATH] or "", layer_entries, {})
			if not layers_text then return nil, reject(layers_error) end
			new_files[declaration_layers.LAYER_LIST_PATH] = layers_text
		end
		local layer_list, layer_error = read_layer_list(new_files)
		if not layer_list then return nil, layer_error end
		local is_known_layer = {} --: is(is_known_layer, Set(String))
		for _, layer in ipairs(layer_list.readable_declaration_layers) do is_known_layer[layer.declaration_layer_name] = true end
		for layer_name in pairs(layer_list.unreadable_layer_reasons) do is_known_layer[layer_name] = true end
		local states_by_file, placements, requests_by_target = {}, {}, {}
		--: is(states_by_file, Map(String, List(EntryPathWithState))); is(placements, Map(String, String)); is(requests_by_target, Map(String, List(engines.DeclaredEntryRequest)))
		for _, entry_request in ipairs(requests) do
			local layer_name, target_key, entry_path = entry_request.requested_declaration_layer_name, entry_request.requested_target_key, entry_request.requested_declared_entry_path
			if not is_known_layer[layer_name] then return nil, reject("there is no layer named " .. layer_name) end
			local file_path = declaration_layers.declaration_file_path_from_location({ located_declaration_layer_name = layer_name, located_declaration_target_key = target_key })
			local requested_entry = { stated_entry_path = entry_path, stated_entry_state = entry_request.requested_entry_state } --: is(requested_entry, EntryPathWithState)
			local file_states, target_requests = states_by_file[file_path], requests_by_target[target_key]
			if file_states then file_states[#file_states + 1] = requested_entry else states_by_file[file_path] = { requested_entry } end
			if target_requests then target_requests[#target_requests + 1] = entry_request else requests_by_target[target_key] = { entry_request } end
			local placement_id = entry_request.requested_target_placement_id
			if placement_id then placements[create_placement_key(target_key, entry_path)] = placement_id end
		end
		local rejected_reasons_by_file, blocked_entries = {}, {} --: is(rejected_reasons_by_file, Map(String, Map(String, String))); is(blocked_entries, List(engines.BlockedDeclaredEntry))
		for file_path, file_states in pairs(states_by_file) do
			local edited = edit_declaration_states(file_path, new_files[file_path] or "", file_states)
			if edited.edited_declaration_text ~= "" or new_files[file_path] then new_files[file_path] = edited.edited_declaration_text end
			rejected_reasons_by_file[file_path] = edited.rejected_entry_reasons
		end
		local function get_request_key(entry_request)
			--: is(entry_request, engines.DeclaredEntryRequest)
			--: returns(String)
			return entry_request.requested_declaration_layer_name .. "\0" .. create_placement_key(entry_request.requested_target_key, entry_request.requested_declared_entry_path)
		end
		local is_rejected = {} --: is(is_rejected, Set(String))
		for _, entry_request in ipairs(requests) do
			local layer_name, target_key, entry_path = entry_request.requested_declaration_layer_name, entry_request.requested_target_key, entry_request.requested_declared_entry_path
			local file_reasons = rejected_reasons_by_file[declaration_layers.declaration_file_path_from_location({ located_declaration_layer_name = layer_name, located_declaration_target_key = target_key })]
			local reason = file_reasons and file_reasons[entry_states.entry_key_from_path(entry_path)]
			if not reason then continue end
			is_rejected[get_request_key(entry_request)] = true
			blocked_entries[#blocked_entries + 1] = { blocked_target_key = target_key, blocked_entry_path = entry_path, entry_block_cause = "declaration can't have the value", entry_block_reason = reason, blocking_layer_name = layer_name }
		end
		local scopes = {} --: is(scopes, Map(String, TargetComparisonScope))
		for target_key in pairs(engine_target_by_key) do
			local compared_keys, compare_error = find_changed_effective_entries(old_files, new_files, target_key)
			if not compared_keys then return nil, compare_error end
			local target_requests = requests_by_target[target_key]
			local decided_keys = {} --: is(decided_keys, Set(String))
			local effective = resolve_declarations(new_files, layer_list, target_key).effective_declaration_by_entry_key
			for _, entry_request in ipairs(target_requests or {}) do
				if is_rejected[get_request_key(entry_request)] then continue end
				local requested_key = entry_states.entry_key_from_path(entry_request.requested_declared_entry_path)
				for entry_key, declaration in pairs(effective) do
					-- A record is declared as its entries. A layer above this one can still declare something else for this computer.
					if (entry_key == requested_key or entry_key:sub(1, #requested_key + 1) == requested_key .. "/") and declaration.effective_declaration_layer_name == entry_request.requested_declaration_layer_name then
						decided_keys[entry_key], compared_keys[entry_key] = true, true
					end
				end
			end
			if next(compared_keys) ~= nil then scopes[target_key] = { compared_entry_keys = compared_keys, decided_entry_keys = decided_keys, target_entry_reversions = {}, lists_undeclared_entries = false } end
		end
		return plan_change({
			planned_context = context, planned_from_declarations = declarations, planned_declaration_files = new_files, planned_declaration_conflicts = {}, planned_scopes = scopes, planned_version_changes = {},
			planned_entry_placements = placements, planned_blocked_entries = blocked_entries,
		})
	end

	local function plan_change_reversal(change_id, context)
		--: is(change_id, String); is(context, PlannedChangeContext)
		--: returns(engines.DeclaredStateChangePlan, Nil)
		--: returns(Nil, DeclaredStateError)
		local function report_impossible(reason)
			--: is(reason, String)
			--: returns(DeclaredStateError)
			return create_error("change reversal impossible", reason)
		end
		if not change_id:find("^[%w-]+$") then return nil, report_impossible("there is no such change") end
		local declarations, load_error = load_declarations()
		if not declarations then return nil, load_error end
		local new_files, conflicts = declarations.loaded_declaration_files, {} --: is(conflicts, List(engines.DeclarationVersionConflict))
		local declaration_files_before_change, declaration_files_after_change = NO_FILES, NO_FILES
		if change_id:sub(1, #LOCAL_CHANGE_ID_PREFIX) ~= LOCAL_CHANGE_ID_PREFIX then
			-- The version after the change is the common one of what there is now and of the version before the change.
			local versions, list_error = declaration_files.list_text_file_versions(change_id, 1)
			if not versions then return nil, create_storage_error(list_error) end
			local changed_version = versions[1]
			if not changed_version then return nil, report_impossible("there is no such change") end
			if #changed_version.parent_text_file_version_ids > 1 then return nil, report_impossible("it merged the changes of two computers, which can be undone one by one") end
			local files_after, after_error = declaration_files.read_text_files_of_version(change_id, { "" })
			if not files_after then return nil, create_storage_error(after_error) end
			local files_before, before_error = declaration_files.read_text_files_of_version(changed_version.parent_text_file_version_ids[1] or "", { "" })
			if not files_before then return nil, create_storage_error(before_error) end
			local merged = declaration_version_merge.merge_declaration_versions(document_formats, files_after, declarations.loaded_declaration_files, files_before, "keep current state")
			new_files, conflicts = merged.merged_declaration_files, merged.declaration_merge_conflicts
			declaration_files_before_change, declaration_files_after_change = files_before, files_after
		end

		local computer_state, state_error = load_computer_state()
		if not computer_state then return nil, state_error end
		local record, record_error = computer_files.read_text_files_of_version(computer_state.loaded_computer_version_id, { get_change_directory(change_id) })
		if not record then return nil, create_storage_error(record_error) end
		if change_id:sub(1, #LOCAL_CHANGE_ID_PREFIX) == LOCAL_CHANGE_ID_PREFIX and next(record) == nil then return nil, report_impossible("this computer has no record of the change") end
		local scopes, version_changes = {}, {} --: is(scopes, Map(String, TargetComparisonScope)); is(version_changes, Map(String, targets.TargetVersionChange))
		for target_key, engine_target in pairs(engine_target_by_key) do
			local compared_keys, compare_error = find_changed_effective_entries(declarations.loaded_declaration_files, new_files, target_key)
			if not compared_keys then return nil, compare_error end
			-- A version of the declarations that can't be read wasn't applied to the target.
			local keys_changed_then = find_changed_effective_entries(declaration_files_before_change, declaration_files_after_change, target_key) or {}
			local record_files, reversions = get_change_record_files(change_id, target_key), {} --: is(reversions, List(TargetEntryReversion))
			local before, after = read_computer_document(record, record_files.entries_before_path), read_computer_document(record, record_files.entries_after_path)
			for _, entry_key in ipairs(list_sorted_keys(after.stated_entry_by_key)) do
				local entry, state_before, state_after = after.stated_entry_by_key[entry_key], state_from_entry(before.stated_entry_by_key[entry_key]), state_from_entry(after.stated_entry_by_key[entry_key])
				-- If the change declared something else, but that doesn't go back now, it was changed again later, which stays.
				if entry and state_before and state_after and (compared_keys[entry_key] or not keys_changed_then[entry_key]) then
					reversions[#reversions + 1] = { reverted_entry_path = entry.stated_entry_path, reverted_target_state = state_before, expected_reverted_state = state_after }
				end
			end
			local versions_before, versions_after, versioned_target = read_version_document(record, record_files.versions_before_path), read_version_document(record, record_files.versions_after_path), engine_target.versions_of_engine_target
			if versioned_target and versions_before and versions_after then
				local read_target = versioned_target --: is(read_target, targets.VersionedStateTarget)
				local current_versions, versions_error = read_target.read_target_versions()
				if not current_versions then return nil, create_error("target unreadable", describe_read_error(versions_error)) end
				local restored_versions, has_restored_version = copy_text_files(current_versions), false
				for _, version_record in ipairs({ versions_before, versions_after }) do
					for name in pairs(version_record) do
						-- Versions that changed again later stay.
						if versions_before[name] ~= versions_after[name] and current_versions[name] == versions_after[name] then restored_versions[name], has_restored_version = versions_before[name], true end
					end
				end
				if has_restored_version then version_changes[target_key] = { discriminator = "restore versions", restored_target_versions = restored_versions } end
			end
			if next(compared_keys) ~= nil or #reversions > 0 or version_changes[target_key] then
				scopes[target_key] = { compared_entry_keys = compared_keys, decided_entry_keys = {}, target_entry_reversions = reversions, lists_undeclared_entries = false }
			end
		end
		return plan_change({
			planned_context = context, planned_from_declarations = declarations, planned_declaration_files = new_files, planned_declaration_conflicts = conflicts, planned_scopes = scopes,
			planned_version_changes = version_changes, planned_entry_placements = {}, planned_blocked_entries = {},
		})
	end

	-- What two versions were made from, as one version. If they have several newest common versions, as after two computers merged each other's version at the same time, these are merged first.
	local function read_common_declaration_files(first_version_id, second_version_id)
		--: is(first_version_id, String); is(second_version_id, String)
		--: returns(TextFileByPath, Nil)
		--: returns(Nil, versioned_text_files.TextFileStorageError)
		local common_ids, common_error = exchange.list_newest_common_version_ids(first_version_id, second_version_id)
		if not common_ids then return nil, common_error end
		local first_common_id, common_files = common_ids[1] or "", NO_FILES
		for i, common_id in ipairs(common_ids) do
			local files, read_error = declaration_files.read_text_files_of_version(common_id, { "" })
			if not files then return nil, read_error end
			if i == 1 then
				common_files = files
				continue
			end
			local earlier_files, earlier_error = read_common_declaration_files(first_common_id, common_id)
			if not earlier_files then return nil, earlier_error end
			common_files = declaration_version_merge.merge_declaration_versions(document_formats, earlier_files, common_files, files, "declare alternatives").merged_declaration_files
		end
		return common_files, nil
	end

	local function plan_declaration_merge(other_version_id, context)
		--: is(other_version_id, String); is(context, PlannedChangeContext)
		--: returns(engines.DeclaredStateChangePlan, Nil)
		--: returns(Nil, DeclaredStateError)
		local declarations, load_error = load_declarations()
		if not declarations then return nil, load_error end
		local current_version_id = declarations.loaded_declaration_version_id
		local common_ids, common_error = exchange.list_newest_common_version_ids(current_version_id, other_version_id)
		if not common_ids then return nil, create_storage_error(common_error) end
		local other_files, other_error = declaration_files.read_text_files_of_version(other_version_id, { "" })
		if not other_files then return nil, create_storage_error(other_error) end
		local new_files, conflicts = declarations.loaded_declaration_files, {} --: is(conflicts, List(engines.DeclarationVersionConflict))
		local is_other_included, can_advance = other_version_id == "" or common_ids[1] == other_version_id, current_version_id == "" or common_ids[1] == current_version_id
		if can_advance then new_files = other_files
		elseif not is_other_included then
			local common_files, read_error = read_common_declaration_files(current_version_id, other_version_id)
			if not common_files then return nil, create_storage_error(read_error) end
			local merged = declaration_version_merge.merge_declaration_versions(document_formats, common_files, declarations.loaded_declaration_files, other_files, "declare alternatives")
			new_files, conflicts = merged.merged_declaration_files, merged.declaration_merge_conflicts
		end
		local preview, is_used = create_empty_preview(), false
		describe_declaration_changes(declarations.loaded_declaration_files, new_files, preview)
		preview.declaration_version_conflicts = conflicts
		local plan = {
			declared_state_change_preview = preview,
			apply_declared_state_change = function(_, _, cancellation_signal)
				if is_used then return nil, create_outdated_error() end
				if cancellation_signal.is_cancellation_requested() then return nil, create_canceled_error() end
				is_used = true
				if is_other_included then return { applied_declared_state_change_id = nil, target_application_outcomes = {} }, nil end
				begin_call()
				local merged_version_id, save_error = other_version_id, nil --: is(merged_version_id, Optional(String)); is(save_error, Optional(DeclaredStateError))
				if can_advance then
					local advance_outcome, advance_error = exchange.advance_to_text_file_version(current_version_id, other_version_id)
					if advance_error then merged_version_id, save_error = nil, create_storage_error(advance_error) elseif advance_outcome == "newest version outdated" then merged_version_id = nil end
				else merged_version_id, save_error = save_declarations(current_version_id, declarations.loaded_declaration_files, new_files, context.planned_change_description, other_version_id) end
				end_call()
				if not merged_version_id then return nil, save_error or create_outdated_error() end
				return { applied_declared_state_change_id = merged_version_id, target_application_outcomes = {} }, nil
			end,
			discard_declared_state_change_plan = function() is_used = true end,
		} --: is(plan, engines.DeclaredStateChangePlan)
		return plan, nil
	end

	local function list_changes(max_count)
		--: is(max_count, Number)
		--: returns(List(engines.DeclaredStateChange), Nil)
		--: returns(Nil, versioned_text_files.TextFileStorageError)
		local declaration_version_id, find_error = declaration_files.find_newest_text_file_version_id()
		if not declaration_version_id then return nil, find_error end
		local declaration_versions, list_error = declaration_files.list_text_file_versions(declaration_version_id, max_count)
		if not declaration_versions then return nil, list_error end
		local local_changes = {} --: is(local_changes, List(engines.DeclaredStateChange))
		local next_version_id, computer_find_error = computer_files.find_newest_text_file_version_id()
		if not next_version_id then return nil, computer_find_error end
		while next_version_id ~= "" and #local_changes < max_count do
			local versions, versions_error = computer_files.list_text_file_versions(next_version_id, LISTED_PAGE_SIZE)
			if not versions then return nil, versions_error end
			next_version_id = ""
			for _, version in ipairs(versions) do
				local description, change_id = version.text_file_version_description:match("^(.*)" .. CHANGE_ID_LINE .. "(%S+)%s*$")
				if type(description) == "string" and type(change_id) == "string" and change_id:sub(1, #LOCAL_CHANGE_ID_PREFIX) == LOCAL_CHANGE_ID_PREFIX then
					local_changes[#local_changes + 1] = { declared_state_change_id = change_id, declared_state_change_description = description, declared_state_changed_at_unix_seconds = version.text_file_version_saved_at_unix_seconds, declared_state_change_author = version.text_file_version_author, changed_declarations = false }
				end
				next_version_id = #versions == LISTED_PAGE_SIZE and version.parent_text_file_version_ids[1] or ""
			end
		end
		local changes, declaration_index, local_index = {}, 1, 1 --: is(changes, List(engines.DeclaredStateChange))
		while #changes < max_count do
			local version, local_change = declaration_versions[declaration_index], local_changes[local_index]
			if version and (not local_change or version.text_file_version_saved_at_unix_seconds >= local_change.declared_state_changed_at_unix_seconds) then
				declaration_index = declaration_index + 1
				changes[#changes + 1] = { declared_state_change_id = version.text_file_version_id, declared_state_change_description = version.text_file_version_description, declared_state_changed_at_unix_seconds = version.text_file_version_saved_at_unix_seconds, declared_state_change_author = version.text_file_version_author, changed_declarations = true }
			elseif local_change then
				local_index = local_index + 1
				changes[#changes + 1] = local_change
			else break end
		end
		return changes, nil
	end

	-- Runs plan() while no other call runs.
	local function run_planning(plan)
		--: is(plan, Function({}, { engines.DeclaredStateChangePlan, Nil }, { Nil, DeclaredStateError }))
		--: returns(engines.DeclaredStateChangePlan, Nil)
		--: returns(Nil, DeclaredStateError)
		begin_call()
		local change_plan, planning_error = plan()
		end_call()
		if not change_plan then return nil, planning_error end
		return change_plan, nil
	end
	return {
		plan_synchronization = function(context)
			return run_planning(function()
				local declarations, load_error = load_declarations()
				if not declarations then return nil, load_error end
				return plan_change({
					planned_context = context, planned_from_declarations = declarations, planned_declaration_files = declarations.loaded_declaration_files, planned_declaration_conflicts = {}, planned_scopes = nil,
					planned_version_changes = {}, planned_entry_placements = {}, planned_blocked_entries = {},
				})
			end)
		end,
		plan_entry_declarations = function(requests, defined_layers, context) return run_planning(function() return plan_entry_declarations(requests, defined_layers, context) end) end,
		plan_target_version_change = function(target_key, version_change, context)
			return run_planning(function()
				local engine_target = engine_target_by_key[target_key]
				if not engine_target or not engine_target.versions_of_engine_target then return nil, create_error("declaration rejected", "this computer has no target with versions that is named " .. target_key) end
				local declarations, load_error = load_declarations()
				if not declarations then return nil, load_error end
				local scope = { compared_entry_keys = {}, decided_entry_keys = {}, target_entry_reversions = {}, lists_undeclared_entries = false } --: is(scope, TargetComparisonScope)
				return plan_change({
					planned_context = context, planned_from_declarations = declarations, planned_declaration_files = declarations.loaded_declaration_files, planned_declaration_conflicts = {},
					planned_scopes = { [target_key] = scope }, planned_version_changes = { [target_key] = version_change }, planned_entry_placements = {}, planned_blocked_entries = {},
				})
			end)
		end,
		plan_change_reversal = function(change_id, context) return run_planning(function() return plan_change_reversal(change_id, context) end) end,
		plan_declaration_merge = function(other_version_id, context) return run_planning(function() return plan_declaration_merge(other_version_id, context) end) end,
		list_declared_state_changes = list_changes,
	}
end

return M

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
local data_file_entries = require("declared_state.data_file_entries")
local declaration_layers = require("declared_state.declaration_layers")
local declaration_version_merge = require("declared_state.declaration_version_merge")
local engines = require("declared_state.declared_state_engine")
local entry_documents = require("declared_state.declared_entry_document")
local entry_states = require("declared_state.declared_entry_state")
local progress_reporters = require("progress_reporter")
local target_entry_decision = require("declared_state.target_entry_decision")
local targets = require("declared_state.declared_state_target")
local versioned_text_files = require("declared_state.versioned_text_files")

local M = {}

--: local DeclaredEntryState = entry_states.DeclaredEntryState
--: local DeclaredStatePlanningError = engines.DeclaredStatePlanningError
--: local EntryPathWithState = entry_states.EntryPathWithState
--: local PlannedChangeContext = engines.PlannedChangeContext
--: local TextFileByPath = versioned_text_files.TextFileByPath
-- engine_target_key: the same on every computer for the same thing, and unique here.
-- versions_of_engine_target: the same target, if it has versions.
--: EngineTarget = { engine_target_key = String, state_of_engine_target = targets.DeclaredStateTarget, versions_of_engine_target = Optional(targets.VersionedStateTarget) }
-- declaration_files: shared by all computers of the person. this_computer_files: only of this computer, and only used by one engine at a time.
-- declaration_version_exchange: of declaration_files.
-- create_unique_change_id_suffix(): returns letters and digits that no other call returns.
--: MergingDeclaredStateEngineDependencies = {
--:   engine_targets = List(EngineTarget), declaration_files = versioned_text_files.VersionedTextFiles, declaration_version_exchange = versioned_text_files.TextFileVersionExchange,
--:   this_computer_files = versioned_text_files.VersionedTextFiles, this_computer_id = String, toml_format_of_declarations = data_file_entries.DataFileFormat,
--:   create_condition_variable = Function({}, { condition_variables.ConditionVariable }), create_unique_change_id_suffix = Function({}, { String }),
--: }
--: extends(MergingDeclaredStateEngineDependencies, condition_variables.ConditionVariableDependency)
--: is_data_type(MergingDeclaredStateEngineDependencies)

-- Both nil: nothing is agreed on.
--: AgreementUpdate = { agreement_entry_path = List(String), new_agreed_state = Optional(DeclaredEntryState), new_original_state = Optional(DeclaredEntryState) }
-- agreement_once_written: for when the target has the new state.
--: PlannedTargetWrite = { written_entry_path = List(String), target_state_before_write = DeclaredEntryState, target_state_after_write = DeclaredEntryState, agreement_once_written = AgreementUpdate }
--: CapturedTargetEntry = { captured_entry_path = List(String), captured_target_state = DeclaredEntryState, capturing_layer_name = String }
-- settled_agreement_updates: where both already agree. started_agreement_updates: for what the plan changes.
--: TargetComparison = {
--:   compared_target = EngineTarget, compared_target_state_id = String, planned_target_writes = List(PlannedTargetWrite), captured_target_entries = List(CapturedTargetEntry),
--:   settled_agreement_updates = List(AgreementUpdate), started_agreement_updates = List(AgreementUpdate),
--:   compared_target_conflicts = List(engines.TargetEntryConflict), compared_blocked_entries = List(engines.BlockedDeclaredEntry), compared_undeclared_entries = List(engines.UndeclaredTargetEntry),
--: }
-- An earlier state of an entry that undoing a change brings back. expected_reverted_state: what the change wrote.
--: TargetEntryReversion = { reverted_entry_path = List(String), reverted_target_state = DeclaredEntryState, expected_reverted_state = DeclaredEntryState }
-- compared_entry_keys: nil for all. decided_entry_keys: the person has chosen the declared state, having seen the target's.
--: TargetComparisonScope = { compared_entry_keys = Optional(Set(String)), decided_entry_keys = Set(String), target_entry_reversions = List(TargetEntryReversion), lists_undeclared_entries = Boolean }
--: LoadedDeclarations = { loaded_declaration_version_id = String, loaded_declaration_files = TextFileByPath, loaded_applicable_layers = List(engines.DeclarationLayer) }
--: LoadedComputerState = { loaded_computer_version_id = String, loaded_computer_files = TextFileByPath }
--: PlannedTargetApplication = { applied_comparison = TargetComparison, target_change_plan = targets.TargetChangePlan, versions_before_application = Optional(targets.TargetVersionRecord) }
-- planned_scopes: nil: every target is compared completely. fails_with_target: whether the plan is worthless if a target can't do its part.
--: ChangePlanRequest = {
--:   planned_context = PlannedChangeContext, planned_from_declarations = LoadedDeclarations, planned_declaration_files = TextFileByPath, planned_declaration_conflicts = List(engines.DeclarationVersionConflict),
--:   planned_scopes = Optional(Map(String, TargetComparisonScope)), planned_version_changes = Map(String, targets.TargetVersionChange), planned_entry_placements = Map(String, String), fails_with_target = Boolean,
--: }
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

local function describe_read_error(read_error)
	--: is(read_error, targets.TargetReadError)
	--: returns(String)
	return read_error.discriminator == "request rejected" and read_error.rejection_message or read_error.discriminator
end

-- Changes nothing. agreed, original: what is stored for this target.
local function compare_target(engine_target, snapshot, declarations, agreed, original, scope)
	--: is(engine_target, EngineTarget); is(snapshot, targets.TargetSnapshot); is(declarations, declaration_layers.EffectiveTargetDeclarations)
	--: is(agreed, entry_documents.DeclaredEntryDocument); is(original, entry_documents.DeclaredEntryDocument); is(scope, TargetComparisonScope)
	--: returns(TargetComparison)
	local target_key, compared_keys = engine_target.engine_target_key, scope.compared_entry_keys
	local comparison = {
		compared_target = engine_target, compared_target_state_id = snapshot.target_state_id, planned_target_writes = {}, captured_target_entries = {}, settled_agreement_updates = {}, started_agreement_updates = {},
		compared_target_conflicts = {}, compared_blocked_entries = {}, compared_undeclared_entries = {},
	} --: is(comparison, TargetComparison)
	local function block(entry_path, cause, reason)
		--: is(entry_path, List(String)); is(cause, OneOf("target entry unreadable", "value and record at the same path", "target entry changed later")); is(reason, String)
		--: returns()
		comparison.compared_blocked_entries[#comparison.compared_blocked_entries + 1] = { blocked_target_key = target_key, blocked_entry_path = entry_path, entry_block_cause = cause, entry_block_reason = reason }
	end
	local function add_write(entry_path, state_before, state_after, agreement)
		--: is(entry_path, List(String)); is(state_before, DeclaredEntryState); is(state_after, DeclaredEntryState); is(agreement, AgreementUpdate)
		--: returns()
		comparison.planned_target_writes[#comparison.planned_target_writes + 1] = { written_entry_path = entry_path, target_state_before_write = state_before, target_state_after_write = state_after, agreement_once_written = agreement }
	end
	local target_states, target_paths, unreadable_paths = {}, entry_states.create_entry_path_set(), entry_states.create_entry_path_set() --: is(target_states, Map(String, DeclaredEntryState))
	for _, entry in ipairs(snapshot.snapshot_entries) do
		entry_states.add_entry_path(target_paths, entry.target_entry_path)
		-- What is only there because something else needs it, such as a dependency, isn't set by anybody. Declaring it is a change, as it stays then.
		if entry.is_entry_chosen_by_person ~= false then target_states[entry_states.entry_key_from_path(entry.target_entry_path)] = entry_states.create_value_state(entry.target_entry_value) end
	end
	for _, entry in ipairs(snapshot.unreadable_snapshot_entries) do entry_states.add_entry_path(unreadable_paths, entry.unreadable_entry_path) end
	for _, blocked in ipairs(declarations.blocked_declarations) do comparison.compared_blocked_entries[#comparison.compared_blocked_entries + 1] = blocked end
	local entry_path_by_key = {} --: is(entry_path_by_key, Map(String, List(String)))
	for entry_key, entry in pairs(agreed.stated_entry_by_key) do entry_path_by_key[entry_key] = entry.stated_entry_path end
	for entry_key, declaration in pairs(declarations.effective_declaration_by_entry_key) do entry_path_by_key[entry_key] = declaration.effective_declared_entry_path end
	if scope.lists_undeclared_entries then
		for _, entry in ipairs(snapshot.snapshot_entries) do
			if not declarations.effective_declaration_by_entry_key[entry_states.entry_key_from_path(entry.target_entry_path)] then
				comparison.compared_undeclared_entries[#comparison.compared_undeclared_entries + 1] = { undeclared_entry_target_key = target_key, undeclared_target_entry = entry }
			end
		end
	end

	local is_reverted = {} --: is(is_reverted, Set(String))
	for _, reversion in ipairs(scope.target_entry_reversions) do
		local entry_path, entry_key = reversion.reverted_entry_path, entry_states.entry_key_from_path(reversion.reverted_entry_path)
		local target_state, declaration = target_states[entry_key] or entry_states.entry_is_absent, declarations.effective_declaration_by_entry_key[entry_key]
		if entry_states.has_same_ancestor_or_descendant(declarations.blocked_declaration_paths, entry_path) then continue end
		if entry_states.has_same_ancestor_or_descendant(unreadable_paths, entry_path) then
			is_reverted[entry_key] = true
			block(entry_path, "target entry unreadable", "its state is unknown")
		elseif not entry_states.are_entry_states_equal(target_state, reversion.expected_reverted_state) or entry_states.has_ancestor_or_descendant(target_paths, entry_path) then
			-- If the declaration goes back too, it's merged with the target below like any other change.
			if not compared_keys or compared_keys[entry_key] then continue end
			is_reverted[entry_key] = true
			block(entry_path, "target entry changed later", "it doesn't have the state any more that the change gave it")
		else
			is_reverted[entry_key] = true
			local agreement_before, agreement_after = { agreement_entry_path = entry_path }, { agreement_entry_path = entry_path } --: is(agreement_before, AgreementUpdate); is(agreement_after, AgreementUpdate)
			if declaration and entry_states.are_entry_states_equal(declaration.effective_declared_state, reversion.reverted_target_state) then
				local original_state = state_from_entry(original.stated_entry_by_key[entry_key]) or target_state
				agreement_before = { agreement_entry_path = entry_path, new_agreed_state = target_state, new_original_state = original_state } --: is(agreement_before, AgreementUpdate)
				agreement_after = { agreement_entry_path = entry_path, new_agreed_state = reversion.reverted_target_state, new_original_state = original_state } --: is(agreement_after, AgreementUpdate)
			end
			-- Otherwise nothing is agreed on from the start: an agreement on the state that is taken back would make the earlier state look like a change by a program.
			comparison.started_agreement_updates[#comparison.started_agreement_updates + 1] = agreement_before
			add_write(entry_path, target_state, reversion.reverted_target_state, agreement_after)
		end
	end

	for _, entry_key in ipairs(list_sorted_keys(entry_path_by_key)) do
		local entry_path, declaration = entry_path_by_key[entry_key] or {}, declarations.effective_declaration_by_entry_key[entry_key]
		if is_reverted[entry_key] or compared_keys and not compared_keys[entry_key] or entry_states.has_same_ancestor_or_descendant(declarations.blocked_declaration_paths, entry_path) then continue end
		if entry_states.has_same_ancestor_or_descendant(unreadable_paths, entry_path) then
			block(entry_path, "target entry unreadable", "its state is unknown")
			continue
		end
		local declared_state = declaration and declaration.effective_declared_state
		if entry_states.has_ancestor_or_descendant(target_paths, entry_path) then
			if declared_state then block(entry_path, "value and record at the same path", "the target has a record where a value is declared, or a value where a record is declared") end
			continue
		end
		local target_state = target_states[entry_key] or entry_states.entry_is_absent
		local agreed_state, original_state = state_from_entry(agreed.stated_entry_by_key[entry_key]), state_from_entry(original.stated_entry_by_key[entry_key])
		if scope.decided_entry_keys[entry_key] then agreed_state = target_state end
		local decision = target_entry_decision.decide_target_entry({ current_declared_state = declared_state, current_target_state = target_state, agreed_entry_state = agreed_state, state_before_declaration = original_state })
		local agreement_on_target_state = { agreement_entry_path = entry_path, new_agreed_state = target_state, new_original_state = original_state or target_state } --: is(agreement_on_target_state, AgreementUpdate)
		local no_agreement = { agreement_entry_path = entry_path, new_agreed_state = nil, new_original_state = nil } --: is(no_agreement, AgreementUpdate)
		if decision == "already in agreement" then comparison.settled_agreement_updates[#comparison.settled_agreement_updates + 1] = agreement_on_target_state
		elseif decision == "forget agreement" then comparison.settled_agreement_updates[#comparison.settled_agreement_updates + 1] = no_agreement
		elseif decision == "restore state before declaration" then
			if original_state then add_write(entry_path, target_state, original_state, no_agreement) end
		elseif not declaration then continue
		elseif decision == "write to target" then
			comparison.started_agreement_updates[#comparison.started_agreement_updates + 1] = agreement_on_target_state
			add_write(entry_path, target_state, declaration.effective_declared_state, { agreement_entry_path = entry_path, new_agreed_state = declaration.effective_declared_state, new_original_state = original_state or target_state })
		elseif decision == "declare target state" then
			comparison.started_agreement_updates[#comparison.started_agreement_updates + 1] = agreement_on_target_state
			comparison.captured_target_entries[#comparison.captured_target_entries + 1] = { captured_entry_path = entry_path, captured_target_state = target_state, capturing_layer_name = declaration.effective_declaration_layer_name }
		else
			comparison.compared_target_conflicts[#comparison.compared_target_conflicts + 1] = {
				conflicting_target_key = target_key, conflicting_target_entry_path = entry_path, conflicting_declaration_layer_name = declaration.effective_declaration_layer_name,
				conflicting_declared_state = declaration.effective_declared_state, conflicting_target_state = target_state, last_agreed_entry_state = agreed_state,
			}
		end
	end
	return comparison
end

function M.create_merging_declared_state_engine(dependencies)
	--: is(dependencies, MergingDeclaredStateEngineDependencies)
	--: returns(engines.DeclaredStateEngine)
	local toml_format, declaration_files, computer_files, exchange = dependencies.toml_format_of_declarations, dependencies.declaration_files, dependencies.this_computer_files, dependencies.declaration_version_exchange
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
		return entry_documents.read_declared_entry_document(toml_format, files[file_path] or "")
	end
	-- Written from nothing, as nobody edits these by hand.
	local function write_computer_document(entries)
		--: is(entries, List(EntryPathWithState))
		--: returns(String, Nil)
		--: returns(Nil, versioned_text_files.TextFileStorageError)
		local text, edit_error = entry_documents.edit_declared_entry_document(toml_format, "", entries)
		if not text then return nil, { discriminator = "request rejected", rejection_message = edit_error } end
		return text, nil
	end
	local function write_version_document(version_record)
		--: is(version_record, targets.TargetVersionRecord)
		--: returns(String, Nil)
		--: returns(Nil, versioned_text_files.TextFileStorageError)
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
			if not state or state.discriminator == "entry is absent" then continue end
			if type(state.expected_entry_value) == "string" then version_record[entry.stated_entry_path[1] or ""] = state.expected_entry_value end
		end
		return version_record
	end

	-- Puts the changed files of agreed states into replaced_files.
	local function add_agreement_updates(files, target_key, updates, replaced_files)
		--: is(files, TextFileByPath); is(target_key, String); is(updates, List(AgreementUpdate)); is(replaced_files, TextFileByPath)
		--: returns(True, Nil)
		--: returns(Nil, versioned_text_files.TextFileStorageError)
		local agreed_states, original_states = {}, {} --: is(agreed_states, List(EntryPathWithState)); is(original_states, List(EntryPathWithState))
		for i, update in ipairs(updates) do
			agreed_states[i] = { stated_entry_path = update.agreement_entry_path, stated_entry_state = update.new_agreed_state }
			original_states[i] = { stated_entry_path = update.agreement_entry_path, stated_entry_state = update.new_original_state }
		end
		local file_name = declaration_layers.encode_file_name(target_key) .. ".toml"
		for file_path, states in pairs({ [AGREED_DIRECTORY .. file_name] = agreed_states, [ORIGINAL_DIRECTORY .. file_name] = original_states }) do
			local old_text = replaced_files[file_path] or files[file_path] or ""
			local new_text, edit_error = entry_documents.edit_declared_entry_document(toml_format, old_text, states)
			if not new_text then return nil, { discriminator = "request rejected", rejection_message = edit_error } end
			if new_text ~= old_text then replaced_files[file_path] = new_text end
		end
		return true, nil
	end

	-- Loading ---------------------------------------------------------------------------------------------

	local function load_declarations()
		--: returns(LoadedDeclarations, Nil)
		--: returns(Nil, DeclaredStatePlanningError)
		local version_id, find_error = declaration_files.find_newest_text_file_version_id()
		if not version_id then return nil, find_error end
		local files, read_error = declaration_files.read_text_files_of_version(version_id, { "" })
		if not files then return nil, read_error end
		return { loaded_declaration_version_id = version_id, loaded_declaration_files = files, loaded_applicable_layers = {} }, nil
	end
	local function list_applicable_layers(files)
		--: is(files, TextFileByPath)
		--: returns(List(engines.DeclarationLayer), Nil)
		--: returns(Nil, engines.DeclarationsUnreadable)
		local layers, unreadable_reason = declaration_layers.read_declaration_layers(toml_format, files[declaration_layers.LAYER_LIST_PATH] or "")
		if not layers then return nil, { discriminator = "declarations unreadable", unreadable_declaration_file_path = declaration_layers.LAYER_LIST_PATH, unreadable_declaration_reason = unreadable_reason } end
		local applicable_layers, listed_names = {}, {} --: is(applicable_layers, List(engines.DeclarationLayer)); is(listed_names, Set(String))
		for _, layer in ipairs(layers) do
			listed_names[layer.declaration_layer_name] = true
			if declaration_layers.does_layer_apply_to_computer(layer, dependencies.this_computer_id) then applicable_layers[#applicable_layers + 1] = layer end
		end
		for _, file_path in ipairs(list_sorted_keys(files)) do
			local location = declaration_layers.declaration_location_from_file_path(file_path)
			if location and not listed_names[location.located_declaration_layer_name] then
				return nil, { discriminator = "declarations unreadable", unreadable_declaration_file_path = file_path, unreadable_declaration_reason = "its layer isn't in " .. declaration_layers.LAYER_LIST_PATH }
			end
		end
		return applicable_layers, nil
	end

	local function save_computer_files(expected_version_id, replaced_files, removed_paths, description)
		--: is(expected_version_id, String); is(replaced_files, TextFileByPath); is(removed_paths, List(String)); is(description, String)
		--: returns(String, Nil)
		--: returns(Nil, versioned_text_files.TextFileSaveError)
		return computer_files.save_text_file_version({ expected_newest_version_id = expected_version_id, replaced_text_files = replaced_files, removed_text_file_paths = removed_paths, requested_version_description = description })
	end

	-- Completes the record of a change that was interrupted with what the targets have now. What wasn't applied is planned again by the next synchronization. The record of a target that can't be
	-- read now stays unfinished.
	local function complete_interrupted_change(version_id, change_id)
		--: is(version_id, String); is(change_id, String)
		--: returns(String, Nil)
		--: returns(Nil, versioned_text_files.TextFileSaveError)
		local record, read_error = computer_files.read_text_files_of_version(version_id, { get_change_directory(change_id) })
		if not record then return nil, read_error end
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
			local current_states, changed_entries = {}, {} --: is(current_states, Map(String, DeclaredEntryState)); is(changed_entries, List(EntryPathWithState))
			for _, entry in ipairs(snapshot.snapshot_entries) do current_states[entry_states.entry_key_from_path(entry.target_entry_path)] = entry_states.create_value_state(entry.target_entry_value) end
			local before = read_computer_document(record, record_files.entries_before_path)
			for _, entry_key in ipairs(list_sorted_keys(before.stated_entry_by_key)) do
				local entry, current_state = before.stated_entry_by_key[entry_key], current_states[entry_key] or entry_states.entry_is_absent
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
		--: returns(Nil, versioned_text_files.TextFileSaveError)
		local version_id, find_error = computer_files.find_newest_text_file_version_id()
		if not version_id then return nil, find_error end
		local unfinished, unfinished_error = computer_files.read_text_files_of_version(version_id, { UNFINISHED_DIRECTORY })
		if not unfinished then return nil, unfinished_error end
		for _, file_path in ipairs(list_sorted_keys(unfinished)) do
			local completed_version_id, complete_error = complete_interrupted_change(version_id, file_path:sub(#UNFINISHED_DIRECTORY + 1))
			if not completed_version_id then return nil, complete_error end
			version_id = completed_version_id
		end
		local files, read_error = computer_files.read_text_files_of_version(version_id, { AGREED_DIRECTORY, ORIGINAL_DIRECTORY })
		if not files then return nil, read_error end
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
			local old_document, new_document = declaration_layers.read_declaration_file(toml_format, file_path, old_text or ""), declaration_layers.read_declaration_file(toml_format, file_path, new_text or "")
			local location = declaration_layers.declaration_location_from_file_path(file_path)
			if not old_document or not new_document then continue end
			local all_entries = {} --: is(all_entries, Map(String, EntryPathWithState))
			for entry_key, entry in pairs(old_document.stated_entry_by_key) do all_entries[entry_key] = entry end
			for entry_key, entry in pairs(new_document.stated_entry_by_key) do all_entries[entry_key] = entry end
			for _, entry_key in ipairs(list_sorted_keys(all_entries)) do
				local entry, state_before, state_after = all_entries[entry_key], state_from_entry(old_document.stated_entry_by_key[entry_key]), state_from_entry(new_document.stated_entry_by_key[entry_key])
				if not entry or entry_states.are_entry_states_equal(state_before, state_after) then continue end
				preview.previewed_declaration_effects[#preview.previewed_declaration_effects + 1] = {
					declaration_effect_target_key = location and location.located_declaration_target_key or "", declaration_effect_entry_path = entry.stated_entry_path,
					declaration_layer_name_of_effect = location and location.located_declaration_layer_name or nil, declared_state_before_change = state_before, declared_state_after_change = state_after,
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
		--: returns(Nil, versioned_text_files.TextFileSaveError)
		local replaced_files, removed_paths = {}, {} --: is(replaced_files, TextFileByPath); is(removed_paths, List(String))
		for file_path, text in pairs(new_files) do if old_files[file_path] ~= text then replaced_files[file_path] = text end end
		for file_path in pairs(old_files) do if not new_files[file_path] then removed_paths[#removed_paths + 1] = file_path end end
		return declaration_files.save_text_file_version({ expected_newest_version_id = old_version_id, replaced_text_files = replaced_files, removed_text_file_paths = removed_paths, requested_version_description = description, joined_version_id = joined_version_id })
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
			--: returns(Nil, engines.DeclaredStateApplicationError)
			if is_used then return nil, engines.declared_state_outdated end
			for _, application in ipairs(applications) do
				local accepted_ids = {} --: is(accepted_ids, Set(String))
				for _, agreement_id in ipairs(accepted_agreement_ids[application.applied_comparison.compared_target.engine_target_key] or {}) do accepted_ids[agreement_id] = true end
				for _, agreement in ipairs(application.target_change_plan.target_change_preview.required_user_agreements) do if not accepted_ids[agreement.user_agreement_id] then return nil, targets.user_agreement_missing end end
			end
			if cancellation_signal.is_cancellation_requested() then return nil, cancellation_signals.task_canceled end
			local declaration_version_id, find_error = declaration_files.find_newest_text_file_version_id()
			if not declaration_version_id then return nil, find_error end
			local computer_version_id, computer_find_error = computer_files.find_newest_text_file_version_id()
			if not computer_version_id then return nil, computer_find_error end
			if declaration_version_id ~= declarations.loaded_declaration_version_id or computer_version_id ~= computer_state.loaded_computer_version_id then return nil, engines.declared_state_outdated end
			for _, comparison in ipairs(comparisons) do
				if #comparison.planned_target_writes == 0 and #comparison.captured_target_entries == 0 and not request.planned_version_changes[comparison.compared_target.engine_target_key] then continue end
				local applied_target = comparison.compared_target.state_of_engine_target --: is(applied_target, targets.DeclaredStateTarget)
				local snapshot, snapshot_error = applied_target.read_target_snapshot()
				if not snapshot then return nil, snapshot_error end
				if snapshot.target_state_id ~= comparison.compared_target_state_id then return nil, engines.declared_state_outdated end
			end

			-- Everything that could be wrong beforehand is checked, so what is written for this computer is put together before anything is saved.
			local changes_declarations = #preview.previewed_declaration_file_edits > 0
			local computer_edits, record_texts = {}, {} --: is(computer_edits, TextFileByPath); is(record_texts, List({ recorded_target_key = String, entries_before_text = String, versions_before_text = Optional(String) }))
			for _, comparison in ipairs(comparisons) do
				local target_key = comparison.compared_target.engine_target_key
				for _, updates in ipairs({ comparison.settled_agreement_updates, comparison.started_agreement_updates }) do
					local is_added, add_error = add_agreement_updates(computer_state.loaded_computer_files, target_key, updates, computer_edits)
					if not is_added then return nil, add_error end
				end
			end
			for i, application in ipairs(applications) do
				local entries = {} --: is(entries, List(EntryPathWithState))
				for j, write in ipairs(application.applied_comparison.planned_target_writes) do entries[j] = { stated_entry_path = write.written_entry_path, stated_entry_state = write.target_state_before_write } end
				local entries_text, write_error = write_computer_document(entries)
				if not entries_text then return nil, write_error end
				local versions, versions_text, versions_error = application.versions_before_application, nil, nil --: is(versions_text, Optional(String)); is(versions_error, Optional(versioned_text_files.TextFileStorageError))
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
			local function report_incomplete(storage_error)
				--: is(storage_error, versioned_text_files.TextFileSaveError)
				--: returns(engines.DeclaredStateChangeIncomplete)
				return { discriminator = "declared state change incomplete", incomplete_declared_state_change_id = change_id, incomplete_change_storage_error = storage_error }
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
			local is_record_complete, record_error = true, nil --: is(record_error, Optional(versioned_text_files.TextFileSaveError))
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
				local _, agreement_error = add_agreement_updates(started_files, target_key, agreement_updates, finished_edits)
				local versions_after, versions_text, versions_error = applied_change.applied_target_versions, nil, nil --: is(versions_text, Optional(String)); is(versions_error, Optional(versioned_text_files.TextFileStorageError))
				if versions_after then versions_text, versions_error = write_version_document(versions_after) end
				record_error = record_error or entries_error or agreement_error or versions_error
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

	local function plan_change(request)
		--: is(request, ChangePlanRequest)
		--: returns(engines.DeclaredStateChangePlan, Nil)
		--: returns(Nil, DeclaredStatePlanningError)
		local context, preview = request.planned_context, create_empty_preview()
		local applicable_layers, layer_error = list_applicable_layers(request.planned_declaration_files)
		if not applicable_layers then return nil, layer_error end
		local computer_state, state_error = load_computer_state()
		if not computer_state then return nil, state_error end
		local new_files = copy_text_files(request.planned_declaration_files)
		local comparisons, scopes = {}, request.planned_scopes --: is(comparisons, List(TargetComparison))
		for _, target_key in ipairs(list_sorted_keys(engine_target_by_key)) do
			local engine_target = engine_target_by_key[target_key]
			local scope = nil --: is(scope, Optional(TargetComparisonScope))
			if scopes then scope = scopes[target_key] else scope = { compared_entry_keys = nil, decided_entry_keys = {}, target_entry_reversions = {}, lists_undeclared_entries = true } end
			if not engine_target or not scope then continue end
			local state_target = engine_target.state_of_engine_target --: is(state_target, targets.DeclaredStateTarget)
			local snapshot, snapshot_error = state_target.read_target_snapshot()
			if not snapshot then
				if request.fails_with_target then return nil, { discriminator = "requested target plan failed", requested_failed_target_plan = { failed_plan_target_key = target_key, failed_plan_error = snapshot_error } } end
				preview.blocked_declared_entries[#preview.blocked_declared_entries + 1] = { blocked_target_key = target_key, blocked_entry_path = {}, entry_block_cause = "target unreadable", entry_block_reason = describe_read_error(snapshot_error) }
				continue
			end
			local file_name = declaration_layers.encode_file_name(target_key) .. ".toml"
			local comparison = compare_target(engine_target, snapshot, declaration_layers.resolve_target_declarations(toml_format, new_files, applicable_layers, target_key),
				read_computer_document(computer_state.loaded_computer_files, AGREED_DIRECTORY .. file_name), read_computer_document(computer_state.loaded_computer_files, ORIGINAL_DIRECTORY .. file_name), scope)
			for _, conflict in ipairs(comparison.compared_target_conflicts) do preview.target_entry_conflicts[#preview.target_entry_conflicts + 1] = conflict end
			for _, blocked in ipairs(comparison.compared_blocked_entries) do preview.blocked_declared_entries[#preview.blocked_declared_entries + 1] = blocked end
			for _, undeclared in ipairs(comparison.compared_undeclared_entries) do preview.undeclared_target_entries[#preview.undeclared_target_entries + 1] = undeclared end
			comparisons[#comparisons + 1] = comparison
			local captured_by_layer = {} --: is(captured_by_layer, Map(String, List(EntryPathWithState)))
			for _, captured in ipairs(comparison.captured_target_entries) do
				local captured_entry = { stated_entry_path = captured.captured_entry_path, stated_entry_state = captured.captured_target_state } --: is(captured_entry, EntryPathWithState)
				local layer_entries = captured_by_layer[captured.capturing_layer_name]
				if layer_entries then layer_entries[#layer_entries + 1] = captured_entry else captured_by_layer[captured.capturing_layer_name] = { captured_entry } end
			end
			for layer_name, layer_entries in pairs(captured_by_layer) do
				local file_path = declaration_layers.declaration_file_path_from_location({ located_declaration_layer_name = layer_name, located_declaration_target_key = target_key })
				local new_text, edit_error = declaration_layers.edit_declaration_file(toml_format, file_path, new_files[file_path] or "", layer_entries)
				if not new_text then return nil, { discriminator = "declaration rejected", rejected_declaration_reason = file_path .. ": " .. edit_error } end
				new_files[file_path] = new_text
			end
		end

		-- What both sides agree on already is stored now: it changes nothing for the person, who may see no reason to apply a plan that does nothing.
		if not scopes then
			local agreement_edits = {} --: is(agreement_edits, TextFileByPath)
			for _, comparison in ipairs(comparisons) do
				local is_added, add_error = add_agreement_updates(computer_state.loaded_computer_files, comparison.compared_target.engine_target_key, comparison.settled_agreement_updates, agreement_edits)
				if not is_added then return nil, add_error end
			end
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
		local function discard_target_plans()
			--: returns()
			for _, application in ipairs(applications) do application.target_change_plan.discard_target_change_plan() end
		end
		for _, comparison in ipairs(comparisons) do
			local engine_target, entry_changes = comparison.compared_target, {} --: is(entry_changes, List(targets.TargetEntryChange))
			local target_key, versioned_target = engine_target.engine_target_key, engine_target.versions_of_engine_target
			local version_change = request.planned_version_changes[target_key]
			if #comparison.planned_target_writes == 0 and not version_change then continue end
			for i, write in ipairs(comparison.planned_target_writes) do
				local state, value = write.target_state_after_write, nil --: is(value, Optional(targets.DeclaredValue))
				if state.discriminator == "entry has value" then value = state.expected_entry_value else value = nil end
				entry_changes[i] = { changed_entry_path = write.written_entry_path, requested_entry_value = value, requested_placement_id = request.planned_entry_placements[create_placement_key(target_key, write.written_entry_path)] }
			end
			local versions_before, target_plan, plan_error = nil, nil, nil --: is(versions_before, Optional(targets.TargetVersionRecord)); is(target_plan, Optional(targets.TargetChangePlan)); is(plan_error, Optional(targets.TargetPlanningError))
			if versioned_target then versions_before, plan_error = versioned_target.read_target_versions() end
			if not plan_error then
				if versioned_target then
					target_plan, plan_error = versioned_target.plan_entry_and_version_changes(comparison.compared_target_state_id, entry_changes, version_change or "keep versions", context.planned_change_progress_reporter, context.planned_change_cancellation_signal)
				else
					target_plan, plan_error = engine_target.state_of_engine_target.plan_target_entry_changes(comparison.compared_target_state_id, entry_changes, context.planned_change_progress_reporter, context.planned_change_cancellation_signal)
				end
			end
			if target_plan then
				applications[#applications + 1] = { applied_comparison = comparison, target_change_plan = target_plan, versions_before_application = versions_before }
				preview.previewed_target_changes[#preview.previewed_target_changes + 1] = { previewed_target_key = target_key, previewed_target_entry_changes = entry_changes, previewed_target_change = target_plan.target_change_preview }
				preview.has_only_requested_reversible_effects = preview.has_only_requested_reversible_effects and is_effect_list_harmless(target_plan.target_change_preview)
			elseif plan_error then
				local failed_plan = { failed_plan_target_key = target_key, failed_plan_error = plan_error } --: is(failed_plan, engines.FailedTargetPlan)
				if plan_error.discriminator == "task canceled" or request.fails_with_target then
					discard_target_plans()
					if plan_error.discriminator == "task canceled" then return nil, cancellation_signals.task_canceled end
					return nil, { discriminator = "requested target plan failed", requested_failed_target_plan = failed_plan }
				end
				preview.failed_target_plans[#preview.failed_target_plans + 1] = failed_plan
			end
		end
		describe_declaration_changes(request.planned_from_declarations.loaded_declaration_files, new_files, preview)
		preview.declaration_version_conflicts = request.planned_declaration_conflicts
		return create_change_plan(request, new_files, computer_state, comparisons, applications, preview), nil
	end

	-- The keys of the entries of a target for which something else is declared on this computer now.
	local function find_changed_effective_entries(old_files, new_files, target_key)
		--: is(old_files, TextFileByPath); is(new_files, TextFileByPath); is(target_key, String)
		--: returns(Set(String), Nil)
		--: returns(Nil, engines.DeclarationsUnreadable)
		local new_layers, new_error = list_applicable_layers(new_files)
		if not new_layers then return nil, new_error end
		-- An old version that can't be read declares nothing that anybody could have relied on.
		local old_layers = list_applicable_layers(old_files) or {}
		local old, new = declaration_layers.resolve_target_declarations(toml_format, old_files, old_layers, target_key).effective_declaration_by_entry_key, declaration_layers.resolve_target_declarations(toml_format, new_files, new_layers, target_key).effective_declaration_by_entry_key
		local changed_keys = {} --: is(changed_keys, Set(String))
		for _, declarations in ipairs({ old, new }) do
			for entry_key in pairs(declarations) do
				local old_declaration, new_declaration = old[entry_key], new[entry_key]
				if not entry_states.are_entry_states_equal(old_declaration and old_declaration.effective_declared_state, new_declaration and new_declaration.effective_declared_state) then changed_keys[entry_key] = true end
			end
		end
		return changed_keys, nil
	end

	local function plan_entry_declarations(requests, new_layers, context)
		--: is(requests, List(engines.DeclaredEntryRequest)); is(new_layers, List(engines.DeclarationLayer)); is(context, PlannedChangeContext)
		--: returns(engines.DeclaredStateChangePlan, Nil)
		--: returns(Nil, DeclaredStatePlanningError)
		local declarations, load_error = load_declarations()
		if not declarations then return nil, load_error end
		local old_files = declarations.loaded_declaration_files
		local new_files = copy_text_files(old_files)
		local function reject(reason)
			--: is(reason, String)
			--: returns(engines.DeclarationRejected)
			return { discriminator = "declaration rejected", rejected_declaration_reason = reason }
		end
		local layer_entries = {} --: is(layer_entries, List(EntryPathWithState))
		for _, layer in ipairs(new_layers) do
			if layer.declaration_layer_priority % 1 ~= 0 or math.abs(layer.declaration_layer_priority) >= 2 ^ 53 then return nil, reject("the priority of a layer has to be an integer") end
			layer_entries[#layer_entries + 1] = { stated_entry_path = { layer.declaration_layer_name, "priority" }, stated_entry_state = entry_states.create_value_state({ discriminator = "integer", decimal_integer_text = ("%d"):format(layer.declaration_layer_priority) }) }
			local computer_ids = layer.declaration_layer_computer_ids
			if computer_ids then
				local items = {} --: is(items, List(targets.DeclaredValue))
				for i, computer_id in ipairs(computer_ids) do items[i] = computer_id end
				layer_entries[#layer_entries + 1] = { stated_entry_path = { layer.declaration_layer_name, "computers" }, stated_entry_state = entry_states.create_value_state({ discriminator = "declared list", declared_list_items = items }) }
			end
		end
		local known_layers, layer_error = declaration_layers.read_declaration_layers(toml_format, new_files[declaration_layers.LAYER_LIST_PATH] or "")
		if not known_layers then return nil, { discriminator = "declarations unreadable", unreadable_declaration_file_path = declaration_layers.LAYER_LIST_PATH, unreadable_declaration_reason = layer_error } end
		local is_known_layer = {} --: is(is_known_layer, Set(String))
		for _, layer in ipairs(known_layers) do is_known_layer[layer.declaration_layer_name] = true end
		for _, layer in ipairs(new_layers) do
			if is_known_layer[layer.declaration_layer_name] then return nil, reject("there is already a layer named " .. layer.declaration_layer_name) end
			is_known_layer[layer.declaration_layer_name] = true
		end
		if #layer_entries > 0 then
			local layers_text, layers_error = declaration_layers.edit_declaration_file(toml_format, declaration_layers.LAYER_LIST_PATH, new_files[declaration_layers.LAYER_LIST_PATH] or "", layer_entries)
			if not layers_text then return nil, reject(layers_error) end
			new_files[declaration_layers.LAYER_LIST_PATH] = layers_text
		end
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
		for file_path, file_states in pairs(states_by_file) do
			local new_text, edit_error = declaration_layers.edit_declaration_file(toml_format, file_path, new_files[file_path] or "", file_states)
			if not new_text then return nil, reject(file_path .. ": " .. edit_error) end
			new_files[file_path] = new_text
		end
		local applicable_layers, applicable_error = list_applicable_layers(new_files)
		if not applicable_layers then return nil, applicable_error end
		local scopes = {} --: is(scopes, Map(String, TargetComparisonScope))
		for target_key in pairs(engine_target_by_key) do
			local compared_keys, compare_error = find_changed_effective_entries(old_files, new_files, target_key)
			if not compared_keys then return nil, compare_error end
			local target_requests = requests_by_target[target_key]
			local decided_keys = {} --: is(decided_keys, Set(String))
			local effective = declaration_layers.resolve_target_declarations(toml_format, new_files, applicable_layers, target_key).effective_declaration_by_entry_key
			for _, entry_request in ipairs(target_requests or {}) do
				local entry_key = entry_states.entry_key_from_path(entry_request.requested_declared_entry_path)
				local declaration = effective[entry_key]
				-- A layer above this one can still declare something else for this computer.
				if declaration and declaration.effective_declaration_layer_name == entry_request.requested_declaration_layer_name then
					decided_keys[entry_key], compared_keys[entry_key] = true, true
				end
			end
			if next(compared_keys) ~= nil then scopes[target_key] = { compared_entry_keys = compared_keys, decided_entry_keys = decided_keys, target_entry_reversions = {}, lists_undeclared_entries = false } end
		end
		return plan_change({
			planned_context = context, planned_from_declarations = declarations, planned_declaration_files = new_files, planned_declaration_conflicts = {}, planned_scopes = scopes, planned_version_changes = {},
			planned_entry_placements = placements, fails_with_target = true,
		})
	end

	local function plan_change_reversal(change_id, context)
		--: is(change_id, String); is(context, PlannedChangeContext)
		--: returns(engines.DeclaredStateChangePlan, Nil)
		--: returns(Nil, DeclaredStatePlanningError)
		local function report_impossible(reason)
			--: is(reason, String)
			--: returns(engines.ChangeReversalImpossible)
			return { discriminator = "change reversal impossible", impossible_reversal_reason = reason }
		end
		if not change_id:find("^[%w-]+$") then return nil, report_impossible("there is no such change") end
		local declarations, load_error = load_declarations()
		if not declarations then return nil, load_error end
		local new_files, conflicts = declarations.loaded_declaration_files, {} --: is(conflicts, List(engines.DeclarationVersionConflict))
		local declaration_files_before_change, declaration_files_after_change = NO_FILES, NO_FILES
		if change_id:sub(1, #LOCAL_CHANGE_ID_PREFIX) ~= LOCAL_CHANGE_ID_PREFIX then
			-- The version after the change is the common one of what there is now and of the version before the change.
			local versions, list_error = declaration_files.list_text_file_versions(change_id, 1)
			if not versions then return nil, list_error end
			local changed_version = versions[1]
			if not changed_version then return nil, report_impossible("there is no such change") end
			if #changed_version.parent_text_file_version_ids > 1 then return nil, report_impossible("it merged the changes of two computers, which can be undone one by one") end
			local files_after, after_error = declaration_files.read_text_files_of_version(change_id, { "" })
			if not files_after then return nil, after_error end
			local files_before, before_error = declaration_files.read_text_files_of_version(changed_version.parent_text_file_version_ids[1] or "", { "" })
			if not files_before then return nil, before_error end
			local merged = declaration_version_merge.merge_declaration_versions(toml_format, { files_after }, declarations.loaded_declaration_files, files_before, {})
			new_files, conflicts = merged.merged_declaration_files, merged.remaining_declaration_conflicts
			declaration_files_before_change, declaration_files_after_change = files_before, files_after
		end

		local computer_state, state_error = load_computer_state()
		if not computer_state then return nil, state_error end
		local record, record_error = computer_files.read_text_files_of_version(computer_state.loaded_computer_version_id, { get_change_directory(change_id) })
		if not record then return nil, record_error end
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
				if not current_versions then return nil, versions_error end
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
			planned_version_changes = version_changes, planned_entry_placements = {}, fails_with_target = true,
		})
	end

	local function plan_declaration_merge(other_version_id, decisions, context)
		--: is(other_version_id, String); is(decisions, List(engines.DeclarationMergeDecision)); is(context, PlannedChangeContext)
		--: returns(engines.DeclaredStateChangePlan, Nil)
		--: returns(Nil, DeclaredStatePlanningError)
		local declarations, load_error = load_declarations()
		if not declarations then return nil, load_error end
		local current_version_id = declarations.loaded_declaration_version_id
		local common_ids, common_error = exchange.list_newest_common_version_ids(current_version_id, other_version_id)
		if not common_ids then return nil, common_error end
		local other_files, other_error = declaration_files.read_text_files_of_version(other_version_id, { "" })
		if not other_files then return nil, other_error end
		local new_files, conflicts = declarations.loaded_declaration_files, {} --: is(conflicts, List(engines.DeclarationVersionConflict))
		local is_other_included, can_advance = other_version_id == "" or common_ids[1] == other_version_id, current_version_id == "" or common_ids[1] == current_version_id
		if can_advance then new_files = other_files
		elseif not is_other_included then
			local common_versions = {} --: is(common_versions, List(TextFileByPath))
			for i, common_id in ipairs(common_ids) do
				local common_files, read_error = declaration_files.read_text_files_of_version(common_id, { "" })
				if not common_files then return nil, read_error end
				common_versions[i] = common_files
			end
			local merged = declaration_version_merge.merge_declaration_versions(toml_format, common_versions, declarations.loaded_declaration_files, other_files, decisions)
			new_files, conflicts = merged.merged_declaration_files, merged.remaining_declaration_conflicts
		end
		local preview, is_used = create_empty_preview(), false
		describe_declaration_changes(declarations.loaded_declaration_files, new_files, preview)
		preview.declaration_version_conflicts = conflicts
		local plan = {
			declared_state_change_preview = preview,
			apply_declared_state_change = function(_, _, cancellation_signal)
				if is_used then return nil, engines.declared_state_outdated end
				if #conflicts > 0 then return nil, engines.declaration_merge_undecided end
				if cancellation_signal.is_cancellation_requested() then return nil, cancellation_signals.task_canceled end
				is_used = true
				if is_other_included then return { applied_declared_state_change_id = nil, target_application_outcomes = {} }, nil end
				begin_call()
				local merged_version_id, save_error = other_version_id, nil --: is(merged_version_id, Optional(String)); is(save_error, Optional(versioned_text_files.TextFileSaveError))
				if can_advance then
					local is_advanced, advance_error = exchange.advance_to_text_file_version(current_version_id, other_version_id)
					if not is_advanced then merged_version_id, save_error = nil, advance_error end
				else merged_version_id, save_error = save_declarations(current_version_id, declarations.loaded_declaration_files, new_files, context.planned_change_description, other_version_id) end
				end_call()
				if not merged_version_id then return nil, save_error or engines.declared_state_outdated end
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
		--: is(plan, Function({}, { engines.DeclaredStateChangePlan, Nil }, { Nil, DeclaredStatePlanningError }))
		--: returns(engines.DeclaredStateChangePlan, Nil)
		--: returns(Nil, DeclaredStatePlanningError)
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
					planned_version_changes = {}, planned_entry_placements = {}, fails_with_target = false,
				})
			end)
		end,
		plan_entry_declarations = function(requests, new_layers, context) return run_planning(function() return plan_entry_declarations(requests, new_layers, context) end) end,
		plan_target_version_change = function(target_key, version_change, context)
			return run_planning(function()
				local engine_target = engine_target_by_key[target_key]
				if not engine_target or not engine_target.versions_of_engine_target then return nil, { discriminator = "declaration rejected", rejected_declaration_reason = "this computer has no target with versions that is named " .. target_key } end
				local declarations, load_error = load_declarations()
				if not declarations then return nil, load_error end
				local scope = { compared_entry_keys = {}, decided_entry_keys = {}, target_entry_reversions = {}, lists_undeclared_entries = false } --: is(scope, TargetComparisonScope)
				return plan_change({
					planned_context = context, planned_from_declarations = declarations, planned_declaration_files = declarations.loaded_declaration_files, planned_declaration_conflicts = {},
					planned_scopes = { [target_key] = scope }, planned_version_changes = { [target_key] = version_change }, planned_entry_placements = {}, fails_with_target = true,
				})
			end)
		end,
		plan_change_reversal = function(change_id, context) return run_planning(function() return plan_change_reversal(change_id, context) end) end,
		plan_declaration_merge = function(other_version_id, decisions, context) return run_planning(function() return plan_declaration_merge(other_version_id, decisions, context) end) end,
		list_declared_state_changes = list_changes,
	}
end

return M

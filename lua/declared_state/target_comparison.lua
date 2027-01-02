-- Compares a target with what is declared about it and what both last agreed on, and lists what has to happen. Changes nothing.
local declaration_layers = require("declared_state.declaration_layers")
local declared_value_merge = require("declared_state.declared_value_merge")
local engines = require("declared_state.declared_state_engine")
local entry_documents = require("declared_state.declared_entry_document")
local entry_states = require("declared_state.declared_entry_state")
local target_entry_decision = require("declared_state.target_entry_decision")
local target_state_by_entry = require("declared_state.target_state_by_entry")
local targets = require("declared_state.declared_state_target")

local M = {}

--: local DeclaredEntryState = entry_states.DeclaredEntryState
--: local EntryPathWithState = entry_states.EntryPathWithState
-- engine_target_key: the same on every computer for the same thing, and unique here.
-- versions_of_engine_target: the same target, if it has versions.
--: EngineTarget = { engine_target_key = String, state_of_engine_target = targets.DeclaredStateTarget, versions_of_engine_target = Optional(targets.VersionedStateTarget) }
-- Both nil: nothing is agreed on.
--: AgreementUpdate = { agreement_entry_path = List(String), new_agreed_state = Optional(DeclaredEntryState), new_original_state = Optional(DeclaredEntryState) }
-- agreement_once_written: for when the target has the new state.
--: PlannedTargetWrite = { written_entry_path = List(String), target_state_before_write = DeclaredEntryState, target_state_after_write = DeclaredEntryState, agreement_once_written = AgreementUpdate }
--: CapturedTargetEntry = { captured_entry_path = List(String), captured_target_state = DeclaredEntryState, capturing_layer_name = String }
-- started_agreement_updates: for what the plan changes, and what to store before the target is changed. settled_agreement_updates: where the plan changes nothing.
--: TargetComparison = {
--:   compared_target = EngineTarget, compared_target_state_id = String, planned_target_writes = List(PlannedTargetWrite), captured_target_entries = List(CapturedTargetEntry),
--:   settled_agreement_updates = List(AgreementUpdate), started_agreement_updates = List(AgreementUpdate),
--:   compared_target_conflicts = List(engines.TargetEntryConflict), compared_blocked_entries = List(engines.BlockedDeclaredEntry), compared_undeclared_entries = List(engines.UndeclaredTargetEntry),
--: }
-- An earlier state of an entry that undoing a change brings back. expected_reverted_state: what the change wrote.
--: TargetEntryReversion = { reverted_entry_path = List(String), reverted_target_state = DeclaredEntryState, expected_reverted_state = DeclaredEntryState }
-- compared_entry_keys: nil for all. decided_entry_keys: the person has chosen the declared state, having seen the target's.
--: TargetComparisonScope = { compared_entry_keys = Optional(Set(String)), decided_entry_keys = Set(String), target_entry_reversions = List(TargetEntryReversion), lists_undeclared_entries = Boolean }

-- Changes nothing. agreed, original: what is stored for this target.
function M.compare_target(formats, engine_target, snapshot, declarations, agreed, original, scope)
	--: is(formats, entry_documents.DeclaredEntryDocumentFormats); is(engine_target, EngineTarget); is(snapshot, targets.TargetSnapshot); is(declarations, declaration_layers.EffectiveTargetDeclarations)
	--: is(agreed, entry_documents.DeclaredEntryDocument); is(original, entry_documents.DeclaredEntryDocument); is(scope, TargetComparisonScope)
	--: returns(TargetComparison)
	local target_key, compared_keys = engine_target.engine_target_key, scope.compared_entry_keys
	local comparison = {
		compared_target = engine_target, compared_target_state_id = snapshot.target_state_id, planned_target_writes = {}, captured_target_entries = {}, settled_agreement_updates = {}, started_agreement_updates = {},
		compared_target_conflicts = {}, compared_blocked_entries = {}, compared_undeclared_entries = {},
	} --: is(comparison, TargetComparison)
	local function block(entry_path, cause, reason)
		--: is(entry_path, List(String)); is(cause, engines.EntryBlockCause); is(reason, String)
		--: returns()
		comparison.compared_blocked_entries[#comparison.compared_blocked_entries + 1] = { blocked_target_key = target_key, blocked_entry_path = entry_path, entry_block_cause = cause, entry_block_reason = reason }
	end
	local function add_write(entry_path, state_before, state_after, agreement)
		--: is(entry_path, List(String)); is(state_before, DeclaredEntryState); is(state_after, DeclaredEntryState); is(agreement, AgreementUpdate)
		--: returns()
		comparison.planned_target_writes[#comparison.planned_target_writes + 1] = { written_entry_path = entry_path, target_state_before_write = state_before, target_state_after_write = state_after, agreement_once_written = agreement }
	end
	local function normalize(state)
		--: is(state, DeclaredEntryState)
		--: returns(DeclaredEntryState)
		return target_state_by_entry.normalize_entry_state(snapshot, state)
	end
	local function read_stored_state(document, entry_key)
		--: is(document, entry_documents.DeclaredEntryDocument); is(entry_key, String)
		--: returns(Optional(DeclaredEntryState))
		local entry = document.stated_entry_by_key[entry_key]
		local state = entry and entry.stated_entry_state
		return state and normalize(state)
	end
	local effective_by_key, entry_path_by_key, known_states = declarations.effective_declaration_by_entry_key, {}, {} --: is(entry_path_by_key, Map(String, List(String))); is(known_states, List(EntryPathWithState))
	for _, document in ipairs({ original, agreed }) do for _, entry in pairs(document.stated_entry_by_key) do known_states[#known_states + 1] = entry end end
	for entry_key, entry in pairs(agreed.stated_entry_by_key) do entry_path_by_key[entry_key] = entry.stated_entry_path end
	for entry_key, declaration in pairs(effective_by_key) do
		entry_path_by_key[entry_key] = declaration.effective_declared_entry_path
		known_states[#known_states + 1] = { stated_entry_path = declaration.effective_declared_entry_path, stated_entry_state = declaration.effective_declared_state }
	end
	for _, reversion in ipairs(scope.target_entry_reversions) do
		for _, state in ipairs({ reversion.reverted_target_state, reversion.expected_reverted_state }) do known_states[#known_states + 1] = { stated_entry_path = reversion.reverted_entry_path, stated_entry_state = state } end
	end
	local target_states, target_paths, unreadable_paths = {}, entry_states.create_entry_path_set(), entry_states.create_entry_path_set() --: is(target_states, Map(String, DeclaredEntryState))
	local undeclared_keys = {} --: is(undeclared_keys, List(String))
	local set_states = target_state_by_entry.read_target_states(snapshot, known_states)
	for entry_key, set_state in pairs(set_states) do
		local target_entry = set_state.target_entry
		entry_states.add_entry_path(target_paths, set_state.target_state_path)
		-- What is only there because something else needs it, such as a dependency, isn't set by anybody. Declaring it is a change, as it stays then.
		if not target_entry or target_entry.is_entry_chosen_by_person ~= false then target_states[entry_key] = set_state.target_entry_state end
		if target_entry and not effective_by_key[entry_key] and not entry_states.has_same_ancestor_or_descendant(declarations.uncertain_declaration_paths, set_state.target_state_path) then undeclared_keys[#undeclared_keys + 1] = entry_key end
	end
	for _, entry in ipairs(snapshot.unreadable_snapshot_entries) do entry_states.add_entry_path(unreadable_paths, entry.unreadable_entry_path) end
	for _, blocked in ipairs(declarations.blocked_declarations) do comparison.compared_blocked_entries[#comparison.compared_blocked_entries + 1] = blocked end
	if scope.lists_undeclared_entries then
		table.sort(undeclared_keys)
		for _, entry_key in ipairs(undeclared_keys) do
			local set_state = set_states[entry_key]
			local target_entry = set_state and set_state.target_entry
			if target_entry then comparison.compared_undeclared_entries[#comparison.compared_undeclared_entries + 1] = { undeclared_entry_target_key = target_key, undeclared_target_entry = target_entry } end
		end
	end

	local is_reverted = {} --: is(is_reverted, Set(String))
	for _, reversion in ipairs(scope.target_entry_reversions) do
		local entry_path, entry_key = reversion.reverted_entry_path, entry_states.entry_key_from_path(reversion.reverted_entry_path)
		local target_state, declaration = target_states[entry_key] or entry_states.entry_is_absent, effective_by_key[entry_key]
		if not declaration and entry_states.has_same_ancestor_or_descendant(declarations.uncertain_declaration_paths, entry_path) then continue end
		if entry_states.has_same_ancestor_or_descendant(unreadable_paths, entry_path) then
			is_reverted[entry_key] = true
			block(entry_path, "target entry unreadable", "its state is unknown")
		elseif not entry_states.are_entry_states_equal(target_state, normalize(reversion.expected_reverted_state)) or entry_states.has_ancestor_or_descendant(target_paths, entry_path) then
			-- If the declaration goes back too, it's merged with the target below like any other change.
			if not compared_keys or compared_keys[entry_key] then continue end
			is_reverted[entry_key] = true
			block(entry_path, "target entry changed later", "it doesn't have the state any more that the change gave it")
		else
			is_reverted[entry_key] = true
			local reverted_state = normalize(reversion.reverted_target_state)
			local agreement_before, agreement_after = { agreement_entry_path = entry_path }, { agreement_entry_path = entry_path } --: is(agreement_before, AgreementUpdate); is(agreement_after, AgreementUpdate)
			if declaration and entry_states.are_entry_states_equal(normalize(declaration.effective_declared_state), reverted_state) then
				local original_state = read_stored_state(original, entry_key) or target_state
				agreement_before = { agreement_entry_path = entry_path, new_agreed_state = target_state, new_original_state = original_state } --: is(agreement_before, AgreementUpdate)
				agreement_after = { agreement_entry_path = entry_path, new_agreed_state = reverted_state, new_original_state = original_state } --: is(agreement_after, AgreementUpdate)
			end
			-- Otherwise nothing is agreed on from the start: an agreement on the state that is taken back would make the earlier state look like a change by a program.
			comparison.started_agreement_updates[#comparison.started_agreement_updates + 1] = agreement_before
			add_write(entry_path, target_state, reverted_state, agreement_after)
		end
	end

	local entry_keys = {} --: is(entry_keys, List(String))
	for entry_key in pairs(entry_path_by_key) do entry_keys[#entry_keys + 1] = entry_key end
	table.sort(entry_keys)
	for _, entry_key in ipairs(entry_keys) do
		local entry_path, declaration = entry_path_by_key[entry_key] or {}, effective_by_key[entry_key]
		if is_reverted[entry_key] or compared_keys and not compared_keys[entry_key] then continue end
		if not declaration and entry_states.has_same_ancestor_or_descendant(declarations.uncertain_declaration_paths, entry_path) then continue end
		if entry_states.has_same_ancestor_or_descendant(unreadable_paths, entry_path) then
			block(entry_path, "target entry unreadable", "its state is unknown")
			continue
		end
		local declared_state = declaration and normalize(declaration.effective_declared_state)
		local no_agreement = { agreement_entry_path = entry_path, new_agreed_state = nil, new_original_state = nil } --: is(no_agreement, AgreementUpdate)
		if entry_states.has_ancestor_or_descendant(target_paths, entry_path) then
			if declared_state then block(entry_path, "value and record at the same path", "the target has a record where a value is declared, or a value where a record is declared")
			else comparison.settled_agreement_updates[#comparison.settled_agreement_updates + 1] = no_agreement end
			continue
		end
		local target_state = target_states[entry_key] or entry_states.entry_is_absent
		local agreed_state, original_state = read_stored_state(agreed, entry_key), read_stored_state(original, entry_key)
		if scope.decided_entry_keys[entry_key] then agreed_state = target_state end
		local decision = target_entry_decision.decide_target_entry({ current_declared_state = declared_state, current_target_state = target_state, agreed_entry_state = agreed_state, state_before_declaration = original_state })
		local agreement_on_target_state = { agreement_entry_path = entry_path, new_agreed_state = target_state, new_original_state = original_state or target_state } --: is(agreement_on_target_state, AgreementUpdate)
		if decision == "already in agreement" then comparison.settled_agreement_updates[#comparison.settled_agreement_updates + 1] = agreement_on_target_state
		elseif decision == "forget agreement" then comparison.settled_agreement_updates[#comparison.settled_agreement_updates + 1] = no_agreement
		elseif decision == "restore state before declaration" then
			if original_state then add_write(entry_path, target_state, original_state, no_agreement) end
		elseif not declaration or not declared_state then continue
		else
			local unwritable_reason = entry_documents.find_unwritable_state_reason(formats, target_state)
			if unwritable_reason then
				block(entry_path, "declaration can't have the value", unwritable_reason)
				continue
			end
			local function capture(captured_state)
				--: is(captured_state, DeclaredEntryState)
				--: returns()
				comparison.captured_target_entries[#comparison.captured_target_entries + 1] = { captured_entry_path = entry_path, captured_target_state = captured_state, capturing_layer_name = declaration.effective_declaration_layer_name }
			end
			if decision == "write to target" then
				comparison.started_agreement_updates[#comparison.started_agreement_updates + 1] = agreement_on_target_state
				add_write(entry_path, target_state, declared_state, { agreement_entry_path = entry_path, new_agreed_state = declared_state, new_original_state = original_state or target_state })
			elseif decision == "declare target state" then
				comparison.started_agreement_updates[#comparison.started_agreement_updates + 1] = agreement_on_target_state
				capture(target_state)
			else
				local merged_declared, merged_target, merged_agreed, is_in_conflict = declared_state, target_state, agreed_state, true --: is(merged_agreed, Optional(DeclaredEntryState)); is(is_in_conflict, Boolean)
				if agreed_state and agreed_state.expected_entry_value ~= nil and declared_state.expected_entry_value ~= nil and target_state.expected_entry_value ~= nil then
					local merged = declared_value_merge.merge_declared_values(agreed_state.expected_entry_value, declared_state.expected_entry_value, target_state.expected_entry_value)
					merged_declared, merged_target = normalize({ expected_entry_value = merged.merged_current_value }), normalize({ expected_entry_value = merged.merged_other_value })
					merged_agreed = normalize({ expected_entry_value = merged.merged_common_value })
					is_in_conflict = not declared_value_merge.is_completely_merged(merged)
				end
				local changes_declaration, changes_target = not entry_states.are_entry_states_equal(merged_declared, declared_state), not entry_states.are_entry_states_equal(merged_target, target_state)
				if changes_declaration then capture(merged_declared) end
				if changes_declaration or changes_target then
					-- Until the target has the merged state, the old agreement stays, so that the same is merged again after a crash.
					local merged_agreement = { agreement_entry_path = entry_path, new_agreed_state = merged_agreed, new_original_state = original_state or target_state } --: is(merged_agreement, AgreementUpdate)
					if changes_target then add_write(entry_path, target_state, merged_target, merged_agreement) else comparison.started_agreement_updates[#comparison.started_agreement_updates + 1] = merged_agreement end
				end
				if is_in_conflict then
					comparison.compared_target_conflicts[#comparison.compared_target_conflicts + 1] = {
						conflicting_target_key = target_key, conflicting_target_entry_path = entry_path, conflicting_declaration_layer_name = declaration.effective_declaration_layer_name,
						conflicting_declared_state = merged_declared, conflicting_target_state = merged_target, last_agreed_entry_state = merged_agreed,
					}
				end
			end
		end
	end
	return comparison
end

local function contains_path(path_set, entry_path)
	--: is(path_set, entry_states.EntryPathSet); is(entry_path, List(String))
	--: returns(Boolean)
	return path_set.contained_path_keys[entry_states.entry_key_from_path(entry_path)] == true
end

-- The comparison with other writes, for when the target can't make all of them.
function M.replace_planned_writes(comparison, planned_writes)
	--: is(comparison, TargetComparison); is(planned_writes, List(PlannedTargetWrite))
	--: returns(TargetComparison)
	return {
		compared_target = comparison.compared_target, compared_target_state_id = comparison.compared_target_state_id, planned_target_writes = planned_writes, captured_target_entries = comparison.captured_target_entries,
		settled_agreement_updates = comparison.settled_agreement_updates, started_agreement_updates = comparison.started_agreement_updates, compared_target_conflicts = comparison.compared_target_conflicts,
		compared_blocked_entries = comparison.compared_blocked_entries, compared_undeclared_entries = comparison.compared_undeclared_entries,
	}
end

-- The comparison as if these entries hadn't been compared.
function M.leave_out_entries(comparison, entry_paths)
	--: is(comparison, TargetComparison); is(entry_paths, List(List(String)))
	--: returns(TargetComparison)
	local left_out_paths = entry_states.create_entry_path_set()
	for _, entry_path in ipairs(entry_paths) do entry_states.add_entry_path(left_out_paths, entry_path) end
	local writes, captured_entries, started_updates = {}, {}, {} --: is(writes, List(PlannedTargetWrite)); is(captured_entries, List(CapturedTargetEntry)); is(started_updates, List(AgreementUpdate))
	for _, write in ipairs(comparison.planned_target_writes) do if not contains_path(left_out_paths, write.written_entry_path) then writes[#writes + 1] = write end end
	for _, captured in ipairs(comparison.captured_target_entries) do if not contains_path(left_out_paths, captured.captured_entry_path) then captured_entries[#captured_entries + 1] = captured end end
	for _, update in ipairs(comparison.started_agreement_updates) do if not contains_path(left_out_paths, update.agreement_entry_path) then started_updates[#started_updates + 1] = update end end
	return {
		compared_target = comparison.compared_target, compared_target_state_id = comparison.compared_target_state_id, planned_target_writes = writes, captured_target_entries = captured_entries,
		settled_agreement_updates = comparison.settled_agreement_updates, started_agreement_updates = started_updates, compared_target_conflicts = comparison.compared_target_conflicts,
		compared_blocked_entries = comparison.compared_blocked_entries, compared_undeclared_entries = comparison.compared_undeclared_entries,
	}
end

return M

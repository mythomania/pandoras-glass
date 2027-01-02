-- Keeps the targets of this computer and what is declared about them the same, whichever of the two changed (docs/declared_state.md).
--
-- Every change is planned first. A plan shows all that it would do, and applying it does exactly that, or nothing if something has changed since. All functions can wait, so they are called from
-- a task (lua/coroutine_tasks.lua). Calls run one after the other.
local cancellation_signals = require("cancellation_signal")
local entry_documents = require("declared_state.declared_entry_document")
local entry_states = require("declared_state.declared_entry_state")
local progress_reporters = require("progress_reporter")
local results = require("results")
local targets = require("declared_state.declared_state_target")
local versioned_text_files = require("declared_state.versioned_text_files")

local M = {}

--: local DeclaredEntryState = entry_states.DeclaredEntryState
--: local EntryStateAlternative = entry_documents.EntryStateAlternative

-- requested_entry_state: nil withdraws the declaration. The target then gets back what it had before the entry was first declared, unless it has been changed there since.
-- requested_declaration_layer_name: a layer that exists, or one that is defined in the same call.
-- requested_target_placement_id: one of possible_entry_placements, if the target has several places for the entry.
--: DeclaredEntryRequest = {
--:   requested_target_key = String, requested_declared_entry_path = List(String), requested_entry_state = Optional(DeclaredEntryState), requested_declaration_layer_name = String,
--:   requested_target_placement_id = Optional(String),
--: }
-- declaration_layer_priority: a layer with a higher one overrides the others. Layers with the same one are ordered by name.
-- declaration_layer_computer_ids: nil if it applies to every computer.
--: DeclarationLayer = { declaration_layer_name = String, declaration_layer_priority = Number, declaration_layer_computer_ids = Optional(List(String)) }

-- declaration_layer_name_of_effect: nil if the effect is on the layers themselves, whose target key is "".
-- undecided_states_before_change, undecided_states_after_change: what the person has to choose from then. The states are nil in that case.
--: PreviewedDeclarationEffect = {
--:   declaration_effect_target_key = String, declaration_effect_entry_path = List(String), declaration_layer_name_of_effect = Optional(String),
--:   declared_state_before_change = Optional(DeclaredEntryState), declared_state_after_change = Optional(DeclaredEntryState),
--:   undecided_states_before_change = Optional(List(EntryStateAlternative)), undecided_states_after_change = Optional(List(EntryStateAlternative)),
--: }
--: PreviewedTargetChange = { previewed_target_key = String, previewed_target_entry_changes = List(targets.TargetEntryChange), previewed_target_change = targets.TargetChangePreview }
-- Both sides have changed since they last agreed, or never agreed. Neither is changed until the person decides, by requesting one of the states or another one.
-- Items of a list that don't conflict are merged: these are the states after that, which differ only in the items that do.
-- last_agreed_entry_state: nil if they never agreed.
--: TargetEntryConflict = {
--:   conflicting_target_key = String, conflicting_target_entry_path = List(String), conflicting_declaration_layer_name = String,
--:   conflicting_declared_state = DeclaredEntryState, conflicting_target_state = DeclaredEntryState, last_agreed_entry_state = Optional(DeclaredEntryState),
--: }
-- Two versions of the declarations changed the same entry differently. After merging with another computer, the declaration is undecided: it has the states of both versions, and no computer changes the
-- entry until the person decides by requesting a state for it in the same layer. When a change is undone, the entry was changed again later, and the later change stays.
-- conflicting_file_entry_path: {} for the whole file, which both changed and which can't be merged by entry. It has the text of both then. The alternatives are {} in that case.
-- alternatives_in_common_version and the others: several if the version was undecided itself.
--: DeclarationVersionConflict = {
--:   conflicting_declaration_file_path = String, conflicting_file_entry_path = List(String), alternatives_in_common_version = List(EntryStateAlternative),
--:   alternatives_in_current_version = List(EntryStateAlternative), alternatives_in_other_version = List(EntryStateAlternative),
--: }
-- Nothing is done about the entry in the target. All other entries are treated as if it weren't there. entry_block_reason: for display.
-- "declaration undecided": see DeclarationVersionConflict. blocking_layer_name is the layer, and undecided_entry_states what the person can choose from.
-- "value and record at the same path": one side has a value where the other one has a record.
-- "declaration can't have the value": the files of the declarations can't express what the target has.
-- "target can't make change": the target refuses the change of this entry. What is declared stays, and is tried again by the next synchronization.
-- "target placement required": the person has to choose one of possible_entry_placements.
-- "target entry changed later": the change that is undone wrote it, and something else has written it since.
--: EntryBlockCause = OneOf(
--:   "target unreadable", "target entry unreadable", "declaration unreadable", "declaration undecided", "declarations contradict each other", "declaration can't have the value",
--:   "value and record at the same path", "target can't make change", "target placement required", "target entry changed later")
-- blocked_entry_path: {} for the whole target.
--: BlockedDeclaredEntry = {
--:   blocked_target_key = String, blocked_entry_path = List(String), entry_block_cause = EntryBlockCause, entry_block_reason = String,
--:   blocking_layer_name = Optional(String), undecided_entry_states = Optional(List(EntryStateAlternative)), possible_entry_placements = Optional(List(targets.TargetPlacement)),
--: }
-- The target can't make any change now. What is declared stays, and is tried again by the next synchronization.
--: FailedTargetPlan = { failed_plan_target_key = String, failed_plan_error = targets.TargetPlanningError }
--: UndeclaredTargetEntry = { undeclared_entry_target_key = String, undeclared_target_entry = targets.TargetEntry }
-- previewed_declaration_file_edits: paths are relative to the root of the declarations.
-- undeclared_target_entries, target_keys_missing_on_this_computer: only from plan_synchronization().
-- has_only_requested_reversible_effects: whether the targets would only change in ways that were declared and can be undone, and nothing is removed.
--: DeclaredStateChangePreview = {
--:   previewed_declaration_effects = List(PreviewedDeclarationEffect), previewed_declaration_file_edits = List(targets.PreviewedFileEdit), previewed_target_changes = List(PreviewedTargetChange),
--:   target_entry_conflicts = List(TargetEntryConflict), declaration_version_conflicts = List(DeclarationVersionConflict), blocked_declared_entries = List(BlockedDeclaredEntry),
--:   failed_target_plans = List(FailedTargetPlan), undeclared_target_entries = List(UndeclaredTargetEntry), target_keys_missing_on_this_computer = List(String),
--:   has_only_requested_reversible_effects = Boolean,
--: }

-- target_application_error: nil if the target was changed as planned. The entries that weren't put into effect are planned again by the next plan_synchronization().
--: TargetApplicationOutcome = { applied_target_key = String, applied_target_change = Optional(targets.AppliedTargetChange), target_application_error = Optional(targets.TargetApplicationError) }
-- applied_declared_state_change_id: nil if there was nothing to change.
--: AppliedDeclaredStateChange = { applied_declared_state_change_id = Optional(String), target_application_outcomes = List(TargetApplicationOutcome) }
-- declared_state_change_description: as given when the change was planned.
-- changed_declarations: whether it changed what is declared, which other computers see too. Otherwise it only changed this computer, such as by an upgrade.
--: DeclaredStateChange = { declared_state_change_id = String, declared_state_change_description = results.Content(String), declared_state_changed_at_unix_seconds = Number, declared_state_change_author = String, changed_declarations = Boolean }

-- Why nothing was planned or applied. declared_state_error_description: for display.
-- "declared state outdated": something has changed since the change was planned. Plan it again.
-- "layer list unreadable": nothing that is declared can be relied on without the list of layers.
-- "declaration rejected": the declarations can't say what was requested.
-- "change incomplete": the change with incomplete_declared_state_change_id was recorded, but this computer's own record of it couldn't be completed. plan_synchronization() finds out what was applied.
-- underlying_storage_error: with "storage failed" and "change incomplete".
--: DeclaredStateError = {
--:   declared_state_error_cause = OneOf("storage failed", "target unreadable", "layer list unreadable", "declaration rejected", "change reversal impossible", "declared state outdated", "user agreement missing", "change incomplete", "canceled"),
--:   declared_state_error_description = String, underlying_storage_error = Optional(versioned_text_files.TextFileStorageError), incomplete_declared_state_change_id = Optional(String),
--: }

local DeclaredStateChangePlan = {} --: is_interface(DeclaredStateChangePlan)
DeclaredStateChangePlan.declared_state_change_preview = {} --: is_interface_field(DeclaredStateChangePlan.declared_state_change_preview, DeclaredStateChangePreview)
-- Does exactly what the preview shows. Works once. The declarations are saved first, so if it's interrupted, plan_synchronization() plans what is missing.
-- accepted_agreement_ids_by_target_key: the user_agreement_id of everything that the person has agreed to.
function DeclaredStateChangePlan.apply_declared_state_change(accepted_agreement_ids_by_target_key, change_progress_reporter, change_cancellation_signal)
	--: is(accepted_agreement_ids_by_target_key, Map(String, List(String))); is(change_progress_reporter, progress_reporters.ProgressReporter)
	--: is(change_cancellation_signal, cancellation_signals.CancellationSignal)
	--: returns(AppliedDeclaredStateChange, Nil)
	--: returns(Nil, DeclaredStateError)
end
-- Deletes what the targets have stored for the plan. Does nothing after the plan was applied.
function DeclaredStateChangePlan.discard_declared_state_change_plan()
	--: returns()
end

-- Shared by the functions that plan. planned_change_description: what the person reads in the list of changes.
--: PlannedChangeContext = { planned_change_description = String, planned_change_progress_reporter = progress_reporters.ProgressReporter, planned_change_cancellation_signal = cancellation_signals.CancellationSignal }

local DeclaredStateEngine = {} --: is_interface(DeclaredStateEngine)
-- Merges the declarations and every target: what changed on one side since both last agreed goes to the other. Nothing else is touched. A change that a program made in a target goes to the
-- layer that declares the entry.
function DeclaredStateEngine.plan_synchronization(synchronization_context)
	--: is(synchronization_context, PlannedChangeContext)
	--: returns(DeclaredStateChangePlan, Nil)
	--: returns(Nil, DeclaredStateError)
end
-- Declares entries, or withdraws that. The person has seen the current state, so this also decides conflicts: requesting the declared state overwrites the target's, and requesting a state for an
-- undecided entry decides it. What a target can't do is listed in the preview, and the rest can still be applied.
-- defined_declaration_layers: layers that are added, or whose priority and computers are replaced, which also decides an undecided layer.
function DeclaredStateEngine.plan_entry_declarations(declared_entry_requests, defined_declaration_layers, declaration_context)
	--: is(declared_entry_requests, List(DeclaredEntryRequest)); is(defined_declaration_layers, List(DeclarationLayer)); is(declaration_context, PlannedChangeContext)
	--: returns(DeclaredStateChangePlan, Nil)
	--: returns(Nil, DeclaredStateError)
end
-- upgraded_target_key: of a target with versions.
function DeclaredStateEngine.plan_target_version_change(upgraded_target_key, requested_version_change, version_change_context)
	--: is(upgraded_target_key, String); is(requested_version_change, targets.TargetVersionChange); is(version_change_context, PlannedChangeContext)
	--: returns(DeclaredStateChangePlan, Nil)
	--: returns(Nil, DeclaredStateError)
end
-- Undoes one change, and nothing that came later. What was changed again later is listed and stays. Undoing is a change too, so it can be undone.
function DeclaredStateEngine.plan_change_reversal(reversed_change_id, reversal_context)
	--: is(reversed_change_id, String); is(reversal_context, PlannedChangeContext)
	--: returns(DeclaredStateChangePlan, Nil)
	--: returns(Nil, DeclaredStateError)
end
-- Merges another version of the declarations, such as that of another computer, into the current one, entry by entry, and lists item by item. This always succeeds: where both changed the same, the
-- entry is undecided afterwards, which plan_synchronization() lists. Targets aren't changed: plan_synchronization() does that afterwards.
-- other_declaration_version_id: from TextFileVersionExchange.fetch_newest_version_of_copy().
function DeclaredStateEngine.plan_declaration_merge(other_declaration_version_id, merge_context)
	--: is(other_declaration_version_id, String); is(merge_context, PlannedChangeContext)
	--: returns(DeclaredStateChangePlan, Nil)
	--: returns(Nil, DeclaredStateError)
end
-- The newest first.
function DeclaredStateEngine.list_declared_state_changes(max_listed_change_count)
	--: is(max_listed_change_count, Number)
	--: returns(List(DeclaredStateChange), Nil)
	--: returns(Nil, versioned_text_files.TextFileStorageError)
end

M.DeclaredStateChangePlan, M.DeclaredStateEngine = DeclaredStateChangePlan, DeclaredStateEngine
M.declared_state_engine_function_effects = {
	[DeclaredStateEngine.list_declared_state_changes] = { changes_nothing_observable = true },
	[DeclaredStateChangePlan.discard_declared_state_change_plan] = { is_safe_to_repeat = true },
}
--: is(M.declared_state_engine_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M

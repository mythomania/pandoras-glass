-- Keeps the targets of this computer and what is declared about them the same, whichever of the two changed (docs/declared_state.md).
--
-- Every change is planned first. A plan shows all that it would do, and applying it does exactly that, or nothing if something has changed since. All functions can wait, so they are called from
-- a task (lua/coroutine_tasks.lua). Calls run one after the other.
local cancellation_signals = require("cancellation_signal")
local entry_states = require("declared_state.declared_entry_state")
local progress_reporters = require("progress_reporter")
local results = require("results")
local targets = require("declared_state.declared_state_target")
local versioned_text_files = require("declared_state.versioned_text_files")

local M = {}

--: local DeclaredEntryState = entry_states.DeclaredEntryState

-- requested_entry_state: nil withdraws the declaration. The target then gets back what it had before the entry was first declared, unless it has been changed there since.
-- requested_declaration_layer_name: a layer that exists, or one of the new ones.
-- requested_target_placement_id: for a target that answered with TargetPlacementRequired.
--: DeclaredEntryRequest = {
--:   requested_target_key = String, requested_declared_entry_path = List(String), requested_entry_state = Optional(DeclaredEntryState), requested_declaration_layer_name = String,
--:   requested_target_placement_id = Optional(String),
--: }
-- declaration_layer_priority: a layer with a higher one overrides the others. Layers with the same one are ordered by name.
-- declaration_layer_computer_ids: nil if it applies to every computer.
--: DeclarationLayer = { declaration_layer_name = String, declaration_layer_priority = Number, declaration_layer_computer_ids = Optional(List(String)) }
-- merged_declaration_entry_path: {} for the whole file.
-- kept_declaration_version: whose state the entry gets.
--: DeclarationMergeDecision = { merged_declaration_file_path = String, merged_declaration_entry_path = List(String), kept_declaration_version = OneOf("current version", "other version") }

-- declaration_layer_name_of_effect: nil if the effect is on the layers themselves, whose target key is "".
--: PreviewedDeclarationEffect = {
--:   declaration_effect_target_key = String, declaration_effect_entry_path = List(String), declaration_layer_name_of_effect = Optional(String),
--:   declared_state_before_change = Optional(DeclaredEntryState), declared_state_after_change = Optional(DeclaredEntryState),
--: }
--: PreviewedTargetChange = { previewed_target_key = String, previewed_target_entry_changes = List(targets.TargetEntryChange), previewed_target_change = targets.TargetChangePreview }
-- Both sides have changed since they last agreed, or never agreed. Neither is changed until the person decides, by requesting one of the states or another one.
-- last_agreed_entry_state: nil if they never agreed.
--: TargetEntryConflict = {
--:   conflicting_target_key = String, conflicting_target_entry_path = List(String), conflicting_declaration_layer_name = String,
--:   conflicting_declared_state = DeclaredEntryState, conflicting_target_state = DeclaredEntryState, last_agreed_entry_state = Optional(DeclaredEntryState),
--: }
-- Two versions of the declarations changed the same entry. When a change is undone, the entry was changed again later, so the later change stays.
-- conflicting_file_entry_path: {} for the whole file, whose states are nil then.
--: DeclarationVersionConflict = {
--:   conflicting_declaration_file_path = String, conflicting_file_entry_path = List(String),
--:   entry_state_in_common_version = Optional(DeclaredEntryState), entry_state_in_current_version = Optional(DeclaredEntryState), entry_state_in_other_version = Optional(DeclaredEntryState),
--: }
-- Nothing is done about the entry, because its state is unknown or can't be reached. entry_block_reason: for display.
-- "target entry changed later": the change that is undone wrote it, and something else has written it since.
--: BlockedDeclaredEntry = {
--:   blocked_target_key = String, blocked_entry_path = List(String),
--:   entry_block_cause = OneOf("target unreadable", "target entry unreadable", "declaration unreadable", "declarations contradict each other", "value and record at the same path", "target entry changed later"),
--:   entry_block_reason = String,
--: }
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

-- Something has changed since the change was planned, so nothing was done. Plan it again.
--: DeclaredStateOutdated = { discriminator = "declared state outdated" }
M.declared_state_outdated = { discriminator = "declared state outdated" } --: is(M.declared_state_outdated, DeclaredStateOutdated)
-- The declarations say nothing that can be relied on. unreadable_declaration_reason: for display.
--: DeclarationsUnreadable = { discriminator = "declarations unreadable", unreadable_declaration_file_path = String, unreadable_declaration_reason = String }
-- The declarations can't say this. rejected_declaration_reason: for display.
--: DeclarationRejected = { discriminator = "declaration rejected", rejected_declaration_reason = String }
-- impossible_reversal_reason: for display.
--: ChangeReversalImpossible = { discriminator = "change reversal impossible", impossible_reversal_reason = String }
-- A target can't do what was requested, so nothing is changed anywhere.
--: RequestedTargetPlanFailed = { discriminator = "requested target plan failed", requested_failed_target_plan = FailedTargetPlan }
-- The declarations of two versions can only be merged once all their conflicts are decided.
--: DeclarationMergeUndecided = { discriminator = "declaration merge undecided" }
M.declaration_merge_undecided = { discriminator = "declaration merge undecided" } --: is(M.declaration_merge_undecided, DeclarationMergeUndecided)
-- The change was recorded, but this computer's own record of it couldn't be completed. plan_synchronization() finds out what was applied.
--: DeclaredStateChangeIncomplete = { discriminator = "declared state change incomplete", incomplete_declared_state_change_id = String, incomplete_change_storage_error = versioned_text_files.TextFileSaveError }
--: DeclaredStatePlanningError = OneOf(versioned_text_files.TextFileSaveError, DeclarationsUnreadable, DeclarationRejected, ChangeReversalImpossible, RequestedTargetPlanFailed, cancellation_signals.TaskCanceled)
--: DeclaredStateApplicationError = OneOf(versioned_text_files.TextFileSaveError, DeclaredStateOutdated, DeclarationMergeUndecided, targets.UserAgreementMissing, DeclaredStateChangeIncomplete, cancellation_signals.TaskCanceled)

local DeclaredStateChangePlan = {} --: is_interface(DeclaredStateChangePlan)
DeclaredStateChangePlan.declared_state_change_preview = {} --: is_interface_field(DeclaredStateChangePlan.declared_state_change_preview, DeclaredStateChangePreview)
-- Does exactly what the preview shows. Works once. The declarations are saved first, so if it's interrupted, plan_synchronization() plans what is missing.
-- accepted_agreement_ids_by_target_key: the user_agreement_id of everything that the person has agreed to.
function DeclaredStateChangePlan.apply_declared_state_change(accepted_agreement_ids_by_target_key, change_progress_reporter, change_cancellation_signal)
	--: is(accepted_agreement_ids_by_target_key, Map(String, List(String))); is(change_progress_reporter, progress_reporters.ProgressReporter)
	--: is(change_cancellation_signal, cancellation_signals.CancellationSignal)
	--: returns(AppliedDeclaredStateChange, Nil)
	--: returns(Nil, DeclaredStateApplicationError)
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
	--: returns(Nil, DeclaredStatePlanningError)
end
-- Declares entries, or withdraws that. The person has seen the current state, so this also decides conflicts: requesting the declared state overwrites the target's.
function DeclaredStateEngine.plan_entry_declarations(declared_entry_requests, new_declaration_layers, declaration_context)
	--: is(declared_entry_requests, List(DeclaredEntryRequest)); is(new_declaration_layers, List(DeclarationLayer)); is(declaration_context, PlannedChangeContext)
	--: returns(DeclaredStateChangePlan, Nil)
	--: returns(Nil, DeclaredStatePlanningError)
end
-- upgraded_target_key: of a target with versions.
function DeclaredStateEngine.plan_target_version_change(upgraded_target_key, requested_version_change, version_change_context)
	--: is(upgraded_target_key, String); is(requested_version_change, targets.TargetVersionChange); is(version_change_context, PlannedChangeContext)
	--: returns(DeclaredStateChangePlan, Nil)
	--: returns(Nil, DeclaredStatePlanningError)
end
-- Undoes one change, and nothing that came later. What was changed again later is listed and stays. Undoing is a change too, so it can be undone.
function DeclaredStateEngine.plan_change_reversal(reversed_change_id, reversal_context)
	--: is(reversed_change_id, String); is(reversal_context, PlannedChangeContext)
	--: returns(DeclaredStateChangePlan, Nil)
	--: returns(Nil, DeclaredStatePlanningError)
end
-- Merges another version of the declarations, such as that of another computer, into the current one, entry by entry. Targets aren't changed: plan_synchronization() does that afterwards.
-- other_declaration_version_id: from TextFileVersionExchange.fetch_newest_version_of_copy().
function DeclaredStateEngine.plan_declaration_merge(other_declaration_version_id, declaration_merge_decisions, merge_context)
	--: is(other_declaration_version_id, String); is(declaration_merge_decisions, List(DeclarationMergeDecision)); is(merge_context, PlannedChangeContext)
	--: returns(DeclaredStateChangePlan, Nil)
	--: returns(Nil, DeclaredStatePlanningError)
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

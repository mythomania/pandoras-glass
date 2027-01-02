-- Something whose state a person can declare, such as a configuration file, a package manager or a NixOS configuration (docs/declared_state.md).
-- A target only knows its own state. Comparing it with what is declared, and deciding what to change, is up to whoever uses it.
local cancellation_signals = require("cancellation_signal")
local failures = require("failures")
local json = require("web.json")
local progress_reporters = require("progress_reporter")
local results = require("results")

local M = {}

-- Numbers that were written as integers stay exact at any size. declared_date_time_text: as in TOML.
--: DeclaredInteger = { discriminator = "integer", decimal_integer_text = String }
--: DeclaredDateTime = { discriminator = "date time", declared_date_time_text = String }
--: DeclaredList = { discriminator = "declared list", declared_list_items = List(DeclaredValue) }
--: DeclaredRecord = { discriminator = "declared record", declared_record_fields = Map(String, DeclaredValue) }
-- JsonNull: the entry is set, but to nothing, as null in JSON and YAML, or a name without a value in an INI file. That differs from an entry that isn't there.
--: DeclaredValue = OneOf(String, Number, Boolean, json.JsonNull, DeclaredInteger, DeclaredDateTime, DeclaredList, DeclaredRecord)

-- target_entry_path: such as { "decoration", "blur", "size" }, or { "firefox" }.
-- is_entry_chosen_by_person: nil if the target can't tell, as when it doesn't record which packages are only dependencies.
-- entry_placement_id: where in the target it's written, if it has several places.
--: TargetEntry = {
--:   target_entry_path = List(String), target_entry_value = results.Content(DeclaredValue), is_entry_chosen_by_person = Optional(Boolean), entry_placement_id = Optional(String),
--: }
-- unreadable_entry_path: {} for the whole target.
--: UnreadableTargetEntry = { unreadable_entry_path = List(String), unreadable_entry_reason = String }
-- target_state_id: differs from that of another snapshot if anything has changed in between, also whether a program that would overwrite a change is running.
-- snapshot_entries: only what is set. What is missing has its default, unless it's in unreadable_snapshot_entries.
-- writes_lists_as_repeated_names: whether the target has lists only as names that occur several times, as INI files do. A list with one item can't be told from that item then, so the snapshot has
--   the item: a value, or the entries of a record.
--: TargetSnapshot = {
--:   target_state_id = String, snapshot_entries = List(TargetEntry), unreadable_snapshot_entries = List(UnreadableTargetEntry), writes_lists_as_repeated_names = Boolean,
--: }

-- requested_entry_value: nil removes the entry, so that its default applies.
-- requested_placement_id: nil leaves an entry where it is. A new one needs it if the target has several places.
--: TargetEntryChange = { changed_entry_path = List(String), requested_entry_value = Optional(results.Content(DeclaredValue)), requested_placement_id = Optional(String) }
-- The exact versions of everything in the target, by names that only the target needs to understand. It can be stored.
--: TargetVersionRecord = Map(String, String)
-- TargetEntriesUpgrade: only these get their newest version. TargetVersionRestoration: everything gets the version in the record.
--: TargetEntriesUpgrade = { discriminator = "upgrade entries", upgraded_entry_paths = List(List(String)) }
--: TargetVersionRestoration = { discriminator = "restore versions", restored_target_versions = TargetVersionRecord }
--: TargetVersionChange = OneOf("keep versions", "upgrade everything", TargetEntriesUpgrade, TargetVersionRestoration)

-- is_effect_requested: false for what comes along, such as a dependency.
-- effect_value_before, effect_value_after: for display, such as a version. nil if there is none or nobody knows.
--: PreviewedTargetEffect = {
--:   affected_item_name = String, target_effect_kind = OneOf("added", "changed", "removed"), is_effect_requested = Boolean,
--:   effect_value_before = Optional(String), effect_value_after = Optional(String),
--: }
-- file_text_before_edit: nil if the file is new. file_text_after_edit: nil if it's deleted.
--: PreviewedFileEdit = { edited_file_path = String, file_text_before_edit = Optional(results.Content(String)), file_text_after_edit = Optional(results.Content(String)) }
-- Something that the person has to agree to, such as a license.
--: RequiredUserAgreement = { user_agreement_id = String, user_agreement_title = String, user_agreement_text = String }
-- irreversible_effect_descriptions, unknown_effect_descriptions, newly_granted_permission_descriptions: for display.
-- unknown_effect_descriptions: what nobody can know in advance, such as what an installer does. If it's empty, the preview is complete.
-- is_change_postponed_until_program_ends: applying would change nothing now, because a running program would overwrite it.
--: TargetChangePreview = {
--:   previewed_target_effects = List(PreviewedTargetEffect), previewed_file_edits = List(PreviewedFileEdit),
--:   irreversible_effect_descriptions = List(String), unknown_effect_descriptions = List(String), newly_granted_permission_descriptions = List(String),
--:   required_user_agreements = List(RequiredUserAgreement), required_download_size_bytes = Optional(Number), disk_usage_change_bytes = Optional(Number),
--:   requires_administrator_rights = Boolean, required_restart_scope = Optional(OneOf("program", "session", "computer")),
--:   is_change_postponed_until_program_ends = Boolean,
--: }

-- "waiting for program to end": it wasn't written, because the running program would overwrite it. It has to be planned again later.
--: EntryApplicationStatus = OneOf("in effect", "in effect after restart", "waiting for program to end", "application failed")
--: EntryApplicationResult = { applied_entry_path = List(String), entry_application_status = EntryApplicationStatus, entry_application_failure_reason = Optional(String) }
-- applied_target_versions: nil if the target has no versions.
--: AppliedTargetChange = { applied_target_state_id = String, entry_application_results = List(EntryApplicationResult), applied_target_versions = Optional(TargetVersionRecord) }

-- The target has changed since the snapshot or plan, so nothing was done.
--: TargetStateOutdated = { discriminator = "target state outdated" }
M.target_state_outdated = { discriminator = "target state outdated" } --: is(M.target_state_outdated, TargetStateOutdated)
-- impossible_entry_reason: for display.
--: ImpossibleEntryChange = { impossible_entry_path = List(String), impossible_entry_reason = String }
-- The change can't be made, as when two packages exclude each other, or a configuration doesn't build. change_rejection_reasons: for display.
-- impossible_entry_changes: the requested changes to leave out, so that the others can be planned again without them. {} if none of them is possible, or it can't be told which one isn't.
--: TargetChangeImpossible = { discriminator = "target change impossible", change_rejection_reasons = List(String), impossible_entry_changes = List(ImpossibleEntryChange) }
-- The person has to choose a place for a new entry. target_placement_label: for display. The other changes can be planned without it.
--: TargetPlacement = { target_placement_id = String, target_placement_label = String }
--: TargetPlacementRequired = { discriminator = "target placement required", unplaced_entry_path = List(String), possible_target_placements = List(TargetPlacement) }
--: UserAgreementMissing = { discriminator = "user agreement missing" }
M.user_agreement_missing = { discriminator = "user agreement missing" } --: is(M.user_agreement_missing, UserAgreementMissing)
-- Applying stopped halfway. The target has to be read again to know its state.
--: TargetChangeIncomplete = { discriminator = "target change incomplete", incomplete_change_reason = String }
--: TargetReadError = OneOf(failures.AccessRevoked, failures.ServiceUnavailable, failures.OutcomeUnknown, failures.PermissionDenied, failures.RequestRejected)
--: TargetPlanningError = OneOf(TargetReadError, TargetStateOutdated, TargetChangeImpossible, TargetPlacementRequired, cancellation_signals.TaskCanceled)
--: TargetApplicationError = OneOf(TargetReadError, TargetStateOutdated, UserAgreementMissing, TargetChangeIncomplete, cancellation_signals.TaskCanceled)

local TargetChangePlan = {} --: is_interface(TargetChangePlan)
TargetChangePlan.target_change_preview = {} --: is_interface_field(TargetChangePlan.target_change_preview, TargetChangePreview)
-- Makes exactly the planned changes. Works once. Returns TaskCanceled only if nothing was changed: a step that can't be interrupted is finished first.
function TargetChangePlan.apply_target_change(accepted_user_agreement_ids, application_progress_reporter, application_cancellation_signal)
	--: is(accepted_user_agreement_ids, List(String)); is(application_progress_reporter, progress_reporters.ProgressReporter)
	--: is(application_cancellation_signal, cancellation_signals.CancellationSignal)
	--: returns(AppliedTargetChange, Nil)
	--: returns(Nil, TargetApplicationError)
end
-- Deletes what is stored for the plan, such as a built system. Does nothing after the plan was applied.
function TargetChangePlan.discard_target_change_plan()
	--: returns(True, Nil)
	--: returns(Nil, TargetReadError)
end

local DeclaredStateTarget = {} --: is_interface(DeclaredStateTarget)
function DeclaredStateTarget.read_target_snapshot()
	--: returns(TargetSnapshot, Nil)
	--: returns(Nil, TargetReadError)
end
-- Returns the new state's ID as soon as it differs from known_target_state_id, which can be at once.
function DeclaredStateTarget.await_target_state_change(known_target_state_id)
	--: is(known_target_state_id, String)
	--: returns(String, Nil)
	--: returns(Nil, TargetReadError)
end
-- Finds out what the changes would do, together, without changing the target. This can take minutes, as when a system is built for it.
function DeclaredStateTarget.plan_target_entry_changes(planned_from_state_id, target_entry_changes, planning_progress_reporter, planning_cancellation_signal)
	--: is(planned_from_state_id, String); is(target_entry_changes, List(TargetEntryChange))
	--: is(planning_progress_reporter, progress_reporters.ProgressReporter); is(planning_cancellation_signal, cancellation_signals.CancellationSignal)
	--: returns(TargetChangePlan, Nil)
	--: returns(Nil, TargetPlanningError)
end

-- A target whose entries have versions that change without the entries changing, such as a package manager.
local VersionedStateTarget = {} --: is_interface(VersionedStateTarget); extends(VersionedStateTarget, DeclaredStateTarget)
VersionedStateTarget.read_target_snapshot = DeclaredStateTarget.read_target_snapshot
VersionedStateTarget.await_target_state_change = DeclaredStateTarget.await_target_state_change
VersionedStateTarget.plan_target_entry_changes = DeclaredStateTarget.plan_target_entry_changes
-- false: only everything can be upgraded together.
VersionedStateTarget.can_upgrade_single_entries = {} --: is_interface_field(VersionedStateTarget.can_upgrade_single_entries, Boolean)
function VersionedStateTarget.read_target_versions()
	--: returns(TargetVersionRecord, Nil)
	--: returns(Nil, TargetReadError)
end
-- Like plan_target_entry_changes(), and changes versions in the same step, so that undoing restores both together.
-- Returns TargetChangeImpossible if a version can't be obtained anymore.
function VersionedStateTarget.plan_entry_and_version_changes(versions_planned_from_state_id, entry_changes_with_versions, target_version_change, version_planning_progress_reporter, version_planning_cancellation_signal)
	--: is(versions_planned_from_state_id, String); is(entry_changes_with_versions, List(TargetEntryChange)); is(target_version_change, TargetVersionChange)
	--: is(version_planning_progress_reporter, progress_reporters.ProgressReporter); is(version_planning_cancellation_signal, cancellation_signals.CancellationSignal)
	--: returns(TargetChangePlan, Nil)
	--: returns(Nil, TargetPlanningError)
end

M.TargetChangePlan, M.DeclaredStateTarget, M.VersionedStateTarget = TargetChangePlan, DeclaredStateTarget, VersionedStateTarget
M.declared_state_target_function_effects = {
	[DeclaredStateTarget.read_target_snapshot] = { changes_nothing_observable = true },
	[DeclaredStateTarget.await_target_state_change] = { changes_nothing_observable = true },
	[DeclaredStateTarget.plan_target_entry_changes] = { is_safe_to_repeat = true },
	[VersionedStateTarget.read_target_versions] = { changes_nothing_observable = true },
	[VersionedStateTarget.plan_entry_and_version_changes] = { is_safe_to_repeat = true },
	[TargetChangePlan.discard_target_change_plan] = { is_safe_to_repeat = true },
}
--: is(M.declared_state_target_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M

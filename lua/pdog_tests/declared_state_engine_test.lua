-- The engine for declared state (declared_state.merging_declared_state_engine), with storage and targets in memory.
local cancellation_signals = require("cancellation_signal")
local coroutine_condition_variable = require("coroutine_condition_variable")
local coroutine_tasks = require("coroutine_tasks")
local data_file_entries = require("declared_state.data_file_entries")
local entry_states = require("declared_state.declared_entry_state")
local languages = require("data.languages")
local merging_declared_state_engine = require("declared_state.merging_declared_state_engine")
local targets = require("declared_state.declared_state_target")
local versioned_text_files = require("declared_state.versioned_text_files")
local support = ...
-- Describes a value with everything in it, so that two tables can be compared.
local function describe(compared_value)
	if type(compared_value) ~= "table" then return type(compared_value) == "string" and ("%q"):format(compared_value) or tostring(compared_value) end
	local lines = {}
	for key, item in pairs(compared_value) do lines[#lines + 1] = tostring(key) .. " = " .. describe(item) end
	table.sort(lines)
	return "{ " .. table.concat(lines, ", ") .. " }"
end
local function eq(got, want, what) support.eq(describe(got), describe(want), what) end
local T = {}

local TOML_FORMAT = assert(data_file_entries.find_data_file_format("toml", assert(languages.find_format_by_file_name("a.toml")).language))
local absent, value = entry_states.entry_is_absent, entry_states.create_value_state
local next_number = 0

local function copy(map)
	local copied = {}
	for key, item in pairs(map) do copied[key] = item end
	return copied
end

-- Steps are counted, and the task stops for good before the step stop_before_step, as in a crash.
local function create_step_counter() return { count = 0, stop_before_step = nil } end
local function pass_step(steps)
	steps.count = steps.count + 1
	if steps.count == steps.stop_before_step then coroutine_tasks.await(function() end) end
end

-- shared_versions: of all copies that can exchange versions.
local function create_memory_files(shared_versions, steps)
	local files = { newest = "", remotes = {} }
	local function save(parents, texts, description)
		next_number = next_number + 1
		local id = ("%040x"):format(next_number)
		shared_versions[id] = { text_file_version_id = id, parent_text_file_version_ids = parents, text_file_version_description = description, text_file_version_author = "Ann", text_file_version_saved_at_unix_seconds = next_number, texts = texts }
		files.newest = id
		return id
	end
	local function list_ancestors(id)
		local is_ancestor, waiting = {}, { id }
		while #waiting > 0 do
			local next_id = table.remove(waiting)
			if next_id ~= "" and not is_ancestor[next_id] then
				is_ancestor[next_id] = true
				for _, parent in ipairs(shared_versions[next_id].parent_text_file_version_ids) do waiting[#waiting + 1] = parent end
			end
		end
		return is_ancestor
	end
	files.versions = {
		find_newest_text_file_version_id = function() return files.newest end,
		read_text_files_of_version = function(id, prefixes)
			local read = {}
			for path, text in pairs(id == "" and {} or shared_versions[id].texts) do for _, prefix in ipairs(prefixes) do if path:sub(1, #prefix) == prefix then read[path] = text end end end
			return read
		end,
		list_text_file_versions = function(id, max)
			local listed = {}
			while id and id ~= "" and #listed < max do
				listed[#listed + 1] = shared_versions[id]
				id = shared_versions[id].parent_text_file_version_ids[1]
			end
			return listed
		end,
		save_text_file_version = function(request)
			pass_step(steps)
			if files.failure then return nil, files.failure end
			if request.expected_newest_version_id ~= files.newest then return nil, versioned_text_files.newest_text_file_version_outdated end
			local texts = files.newest == "" and {} or copy(shared_versions[files.newest].texts)
			for path, text in pairs(request.replaced_text_files) do texts[path] = text end
			for _, path in ipairs(request.removed_text_file_paths) do texts[path] = nil end
			return save({ files.newest ~= "" and files.newest or nil, request.joined_version_id }, texts, request.requested_version_description)
		end,
	}
	files.exchange = {
		list_newest_common_version_ids = function(first, second)
			local first_ancestors, second_ancestors, newest = list_ancestors(first), list_ancestors(second), nil
			for id in pairs(first_ancestors) do if second_ancestors[id] and (not newest or id > newest) then newest = id end end
			return { newest }
		end,
		advance_to_text_file_version = function(expected, id)
			if files.newest ~= expected then return nil, versioned_text_files.newest_text_file_version_outdated end
			files.newest = id
			return true
		end,
	}
	function files.text(path) return files.newest ~= "" and shared_versions[files.newest].texts[path] or nil end
	function files.replace_text(path, text)
		local texts = files.newest == "" and {} or copy(shared_versions[files.newest].texts)
		texts[path] = text
		save({ files.newest ~= "" and files.newest or nil }, texts, "by hand")
	end
	return files
end

-- entries: values by name. versions: nil for a target without versions.
local function create_memory_target(steps, entries, versions)
	local target = { entries = entries, versions = versions, unreadable = {}, effects_removed = false }
	local function get_state_id()
		local parts = { target.is_postponed and "postponed" or "" }
		for _, map in ipairs({ target.entries, target.versions or {} }) do
			local names = {}
			for name in pairs(map) do names[#names + 1] = name end
			table.sort(names)
			for _, name in ipairs(names) do parts[#parts + 1] = name .. "=" .. tostring(map[name]) end
		end
		return table.concat(parts, "\n")
	end
	local function plan(state_id, changes, version_change)
		if target.planning_error then return nil, target.planning_error end
		if state_id ~= get_state_id() then return nil, targets.target_state_outdated end
		local effects = {}
		for i, change in ipairs(changes) do effects[i] = { affected_item_name = change.changed_entry_path[1], target_effect_kind = change.requested_entry_value == nil and "removed" or target.entries[change.changed_entry_path[1]] == nil and "added" or "changed", is_effect_requested = true } end
		return {
			target_change_preview = {
				previewed_target_effects = effects, previewed_file_edits = {}, irreversible_effect_descriptions = {}, unknown_effect_descriptions = {}, newly_granted_permission_descriptions = {},
				required_user_agreements = target.agreements or {}, requires_administrator_rights = false, is_change_postponed_until_program_ends = target.is_postponed or false,
			},
			apply_target_change = function()
				if state_id ~= get_state_id() then return nil, targets.target_state_outdated end
				if target.application_error then return nil, target.application_error end
				local application_results = {}
				for i, change in ipairs(changes) do
					pass_step(steps)
					local name = change.changed_entry_path[1]
					if not target.is_postponed then
						target.entries[name] = change.requested_entry_value
						if target.versions then target.versions[name] = change.requested_entry_value ~= nil and "1" or nil end
					end
					application_results[i] = { applied_entry_path = change.changed_entry_path, entry_application_status = target.is_postponed and "waiting for program to end" or "in effect" }
				end
				if version_change == "upgrade everything" then for name, version in pairs(target.versions) do target.versions[name] = tostring(tonumber(version) + 1) end
				elseif type(version_change) == "table" then for name in pairs(target.versions) do target.versions[name] = version_change.restored_target_versions[name] or target.versions[name] end end
				pass_step(steps)
				return { applied_target_state_id = get_state_id(), entry_application_results = application_results, applied_target_versions = target.versions and copy(target.versions) }
			end,
			discard_target_change_plan = function() return true end,
		}
	end
	local state = {
		read_target_snapshot = function()
			if target.read_error then return nil, target.read_error end
			local snapshot_entries = {}
			for name, entry_value in pairs(target.entries) do snapshot_entries[#snapshot_entries + 1] = { target_entry_path = { name }, target_entry_value = entry_value, is_entry_chosen_by_person = target.chosen and target.chosen[name] } end
			return { target_state_id = get_state_id(), snapshot_entries = snapshot_entries, unreadable_snapshot_entries = target.unreadable }
		end,
		plan_target_entry_changes = function(state_id, changes) return plan(state_id, changes, nil) end,
	}
	target.state = state
	target.versioned_state = {
		read_target_snapshot = state.read_target_snapshot, plan_target_entry_changes = state.plan_target_entry_changes, can_upgrade_single_entries = false,
		read_target_versions = function() return copy(target.versions) end, plan_entry_and_version_changes = plan,
	}
	return target
end

local progress_reporter, never_canceled = { report_task_progress = function() end }, { is_cancellation_requested = function() return false end, await_cancellation_request = function() end }
local function create_context(description) return { planned_change_description = description, planned_change_progress_reporter = progress_reporter, planned_change_cancellation_signal = never_canceled } end

-- Runs body, which has to return without waiting.
local function run(body)
	local results = nil
	coroutine_tasks.start_task(function() results = { body() } end)
	assert(results, "the task still waits")
	return unpack(results, 1, 2)
end

-- shared: { versions, declarations }, to have a second computer.
local function create_computer(name, entries, versions, shared_versions)
	local computer = { steps = create_step_counter() }
	computer.declarations, computer.records = create_memory_files(shared_versions or {}, computer.steps), create_memory_files({}, computer.steps)
	computer.target = create_memory_target(computer.steps, entries, versions)
	function computer.restart()
		computer.steps.stop_before_step = nil
		computer.engine = merging_declared_state_engine.create_merging_declared_state_engine({
			engine_targets = { { engine_target_key = "app", state_of_engine_target = computer.target.state, versions_of_engine_target = versions and computer.target.versioned_state or nil } },
			declaration_files = computer.declarations.versions, declaration_version_exchange = computer.declarations.exchange, this_computer_files = computer.records.versions, this_computer_id = name,
			toml_format_of_declarations = TOML_FORMAT, create_condition_variable = coroutine_condition_variable.create_condition_variable,
			create_unique_change_id_suffix = function()
				next_number = next_number + 1
				return ("%032x"):format(next_number)
			end,
		})
	end
	computer.restart()
	function computer.apply(plan) return run(function() return plan.apply_declared_state_change({}, progress_reporter, never_canceled) end) end
	function computer.plan_sync() return run(function() return computer.engine.plan_synchronization(create_context("sync")) end) end
	function computer.sync()
		local plan = assert(computer.plan_sync())
		local applied = assert(computer.apply(plan))
		return plan.declared_state_change_preview, applied
	end
	function computer.plan_declare(states, layer, new_layers)
		local requests = {}
		for entry_name, state in pairs(states) do requests[#requests + 1] = { requested_target_key = "app", requested_declared_entry_path = { entry_name }, requested_entry_state = state or nil, requested_declaration_layer_name = layer or "everywhere" } end
		table.sort(requests, function(a, b) return a.requested_declared_entry_path[1] < b.requested_declared_entry_path[1] end)
		return run(function() return computer.engine.plan_entry_declarations(requests, new_layers or {}, create_context("declare")) end)
	end
	function computer.declare(states, layer, new_layers)
		local plan = assert(computer.plan_declare(states, layer, new_layers))
		return assert(computer.apply(plan)).applied_declared_state_change_id, plan.declared_state_change_preview
	end
	function computer.undo(change_id)
		local plan = assert(run(function() return computer.engine.plan_change_reversal(change_id, create_context("undo")) end))
		return assert(computer.apply(plan)).applied_declared_state_change_id, plan.declared_state_change_preview
	end
	function computer.pull(other, decisions)
		local plan = assert(run(function() return computer.engine.plan_declaration_merge(other.declarations.newest, decisions or {}, create_context("merge")) end))
		local applied, apply_error = computer.apply(plan)
		return plan.declared_state_change_preview, applied, apply_error
	end
	return computer
end

local EVERYWHERE = { { declaration_layer_name = "everywhere", declaration_layer_priority = 0 } }

function T.declaring_and_undoing()
	local computer = create_computer("a", { theme = "light", other = "mine" })
	local _, preview = computer.declare({ theme = value("dark"), font = value("Sans") }, nil, EVERYWHERE)
	eq(computer.target.entries, { theme = "dark", font = "Sans", other = "mine" })
	eq(computer.declarations.text("layers/everywhere/app.toml"), '[entries]\nfont = "Sans"\ntheme = "dark"\n')
	eq(#preview.previewed_declaration_effects, 3)
	local font_change = computer.declare({ font = value("Serif") })
	computer.declare({ theme = value("black") })
	computer.undo(font_change)
	eq(computer.target.entries, { theme = "black", font = "Sans", other = "mine" })
	-- Withdrawing gives back what was there before.
	computer.declare({ theme = false, font = false })
	eq(computer.target.entries, { theme = "light", other = "mine" })
	eq(#computer.sync().previewed_target_changes, 0)
	eq(#assert(run(function() return computer.engine.list_declared_state_changes(3) end)), 3)
end

function T.undoing_an_undo()
	local computer = create_computer("a", { theme = "light" })
	local change = computer.declare({ theme = value("dark") }, nil, EVERYWHERE)
	local undo = computer.undo(change)
	eq(computer.target.entries, { theme = "light" })
	computer.undo(undo)
	eq(computer.target.entries, { theme = "dark" })
	eq(#computer.sync().previewed_target_changes, 0)
	computer.declare({ theme = false })
	eq(computer.target.entries, { theme = "light" })
end

function T.a_layer_stays_while_something_is_declared_in_it()
	local computer = create_computer("a", {})
	local change = computer.declare({ theme = value("dark") }, nil, EVERYWHERE)
	computer.declare({ font = value("Sans") })
	computer.undo(change)
	eq(computer.target.entries, { font = "Sans" })
	eq(computer.declarations.text("layers.toml"), "[everywhere]\npriority = 0\n")
	eq(computer.declarations.text("layers/everywhere/app.toml"), '[entries]\nfont = "Sans"\n')
end

function T.undoing_a_decision_opens_the_conflict_again()
	local computer = create_computer("a", { theme = "light" })
	computer.declarations.replace_text("layers.toml", "[everywhere]\npriority = 0\n")
	computer.declarations.replace_text("layers/everywhere/app.toml", '[entries]\ntheme = "dark"\n')
	local decision = computer.declare({ theme = value("blue") })
	eq(computer.target.entries, { theme = "blue" })
	computer.undo(decision)
	eq(computer.target.entries, { theme = "light" })
	eq(#computer.sync().target_entry_conflicts, 1)
end

function T.undoing_what_a_program_changed_later()
	local computer = create_computer("a", {})
	computer.declare({ theme = value("light") }, nil, EVERYWHERE)
	local change = computer.declare({ theme = value("dark") })
	computer.target.entries.theme = "program"
	local _, preview = computer.undo(change)
	eq({ computer.target.entries.theme, #preview.target_entry_conflicts }, { "program", 1 })
end

function T.a_later_change_of_the_same_entry_stays()
	local computer = create_computer("a", {})
	computer.declare({ theme = value("a"), font = value("a") }, nil, EVERYWHERE)
	local change = computer.declare({ theme = value("b"), font = value("b") })
	computer.declare({ theme = value("c") })
	local _, preview = computer.undo(change)
	eq(computer.target.entries, { theme = "c", font = "a" })
	eq(#preview.declaration_version_conflicts, 1)
	eq(preview.declaration_version_conflicts[1].conflicting_file_entry_path, { "theme" })
end

function T.changes_on_both_sides()
	local computer = create_computer("a", {})
	computer.declare({ a = value("1"), b = value("1"), c = value("1") }, nil, EVERYWHERE)
	computer.target.entries.a, computer.target.entries.c, computer.target.entries.d = "program", "program", "undeclared"
	computer.declarations.replace_text("layers/everywhere/app.toml", '# mine\n[entries]\na = "1"\nb = "2" # why\nc = "3"\n')
	local preview = computer.sync()
	eq(computer.target.entries, { a = "program", b = "2", c = "program", d = "undeclared" })
	eq(computer.declarations.text("layers/everywhere/app.toml"), '# mine\n[entries]\na = "program"\nb = "2" # why\nc = "3"\n')
	eq(#preview.target_entry_conflicts, 1)
	eq(preview.undeclared_target_entries[1].undeclared_target_entry.target_entry_path, { "d" })
	-- It stays a conflict until the person decides, and the decision can be undone although the declarations don't change.
	eq(#computer.sync().target_entry_conflicts, 1)
	local decision = computer.declare({ c = value("3") })
	eq(decision:sub(1, 6), "local-")
	eq(computer.target.entries.c, "3")
	eq(#computer.sync().target_entry_conflicts, 0)
	computer.undo(decision)
	eq(computer.target.entries.c, "program")
	eq(#computer.sync().target_entry_conflicts, 1)
	computer.declare({ c = value("program") })
	eq(#computer.sync().target_entry_conflicts, 0)
	eq(computer.target.entries.c, "program")
end

function T.never_agreed_differences_are_conflicts()
	local computer = create_computer("a", { theme = "light" })
	computer.declarations.replace_text("layers.toml", "[everywhere]\npriority = 0\n")
	computer.declarations.replace_text("layers/everywhere/app.toml", '[entries]\ntheme = "dark"\nfont = "Sans"\n')
	local preview = computer.sync()
	eq(#preview.target_entry_conflicts, 1)
	eq(computer.target.entries, { theme = "light", font = "Sans" })
end

function T.a_removed_entry_is_declared_absent()
	local computer = create_computer("a", {})
	computer.declare({ theme = value("dark") }, nil, EVERYWHERE)
	computer.target.entries.theme = nil
	computer.sync()
	eq(computer.declarations.text("layers/everywhere/app.toml"):find("dark"), nil)
	eq(computer.target.entries, {})
	eq(#computer.sync().previewed_declaration_effects, 0)
	local _, preview = computer.declare({ theme = value("dark") })
	eq(preview.has_only_requested_reversible_effects, true)
	_, preview = computer.declare({ theme = absent })
	eq(preview.has_only_requested_reversible_effects, false)
	eq(computer.target.entries, {})
end

function T.what_is_unknown_stays()
	local computer = create_computer("a", {})
	computer.declare({ a = value("1"), b = value("1") }, nil, EVERYWHERE)
	computer.target.entries.a = nil
	computer.target.unreadable = { { unreadable_entry_path = { "a" }, unreadable_entry_reason = "syntax" } }
	computer.declarations.replace_text("layers/everywhere/app.toml", '[entries]\na = "2"\nb = "2"\n')
	local preview = computer.sync()
	eq(computer.target.entries, { b = "2" })
	eq(preview.blocked_declared_entries[1].entry_block_cause, "target entry unreadable")
	computer.target.read_error = { discriminator = "service unavailable" }
	eq(computer.sync().blocked_declared_entries[1].entry_block_cause, "target unreadable")
	computer.target.read_error = nil
	-- A broken list of layers says nothing, rather than that nothing is declared.
	computer.declarations.replace_text("layers.toml", "[everywhere\n")
	local _, planning_error = computer.plan_sync()
	eq(planning_error.discriminator, "declarations unreadable")
	computer.declarations.replace_text("layers.toml", "")
	_, planning_error = computer.plan_sync()
	eq(planning_error.discriminator, "declarations unreadable")
	computer.declarations.replace_text("layers.toml", "[everywhere]\npriority = 0\n")
	computer.declarations.replace_text("layers/everywhere/app.toml", "[entries]\nb = \n")
	eq(#computer.sync().previewed_target_changes, 0)
	eq(computer.target.entries, { b = "2" })
end

function T.layers()
	local computer = create_computer("a", {})
	computer.declare({ theme = value("light"), font = value("Sans") }, nil, { EVERYWHERE[1], { declaration_layer_name = "a only", declaration_layer_priority = 1, declaration_layer_computer_ids = { "a" } }, { declaration_layer_name = "b only", declaration_layer_priority = 2, declaration_layer_computer_ids = { "b" } } })
	computer.declare({ theme = value("dark"), font = absent }, "a only")
	computer.declare({ theme = value("red") }, "b only")
	eq(computer.target.entries, { theme = "dark" })
	-- What a program changes goes to the layer that decides.
	computer.target.entries.theme = "black"
	computer.sync()
	eq(computer.declarations.text("layers/a only/app.toml"), nil)
	eq(computer.declarations.text("layers/a%20only/app.toml"), '[absent]\nfont = true\n\n[entries]\ntheme = "black"\n')
	computer.declare({ theme = false, font = false }, "a only")
	eq(computer.target.entries, { theme = "light", font = "Sans" })
end

function T.two_computers()
	local shared_versions = {}
	local first, second = create_computer("a", {}, nil, shared_versions), create_computer("b", { theme = "mine" }, nil, shared_versions)
	first.declare({ font = value("Sans"), size = value("1") }, nil, EVERYWHERE)
	second.pull(first)
	second.sync()
	eq(second.target.entries, { theme = "mine", font = "Sans", size = "1" })
	first.declare({ font = value("Serif"), size = value("2") })
	second.declare({ theme = value("dark"), size = value("3") })
	local preview, applied, apply_error = second.pull(first)
	eq(#preview.declaration_version_conflicts, 1)
	eq(applied, nil)
	eq(apply_error.discriminator, "declaration merge undecided")
	local conflict = preview.declaration_version_conflicts[1]
	eq(conflict.conflicting_file_entry_path, { "size" })
	preview, applied = second.pull(first, { { merged_declaration_file_path = conflict.conflicting_declaration_file_path, merged_declaration_entry_path = { "size" }, kept_declaration_version = "other version" } })
	assert(applied)
	eq(#preview.declaration_version_conflicts, 0)
	second.sync()
	eq(second.target.entries, { theme = "dark", font = "Serif", size = "2" })
	first.pull(second)
	first.sync()
	eq(first.target.entries, second.target.entries)
	eq(first.declarations.newest, second.declarations.newest)
	-- Undoing on one computer reaches the other, which gets back what it had.
	local withdrawal = first.declare({ theme = false })
	second.pull(first)
	second.sync()
	eq(second.target.entries.theme, "mine")
	eq(first.target.entries.theme, nil)
	first.undo(withdrawal)
	second.pull(first)
	eq(#second.sync().target_entry_conflicts, 1)
	eq(second.target.entries.theme, "mine")
end

function T.versions()
	local computer = create_computer("a", { firefox = true, libc = true }, { firefox = "1", libc = "1" })
	computer.target.chosen = { libc = false }
	local plan = assert(run(function() return computer.engine.plan_target_version_change("app", "upgrade everything", create_context("upgrade")) end))
	local upgrade = assert(computer.apply(plan)).applied_declared_state_change_id
	eq(computer.target.versions, { firefox = "2", libc = "2" })
	computer.declare({ gimp = value(true) }, nil, EVERYWHERE)
	computer.undo(upgrade)
	eq(computer.target.versions, { firefox = "1", libc = "1", gimp = "1" })
	eq(computer.target.entries.gimp, true)
	local changes = assert(run(function() return computer.engine.list_declared_state_changes(10) end))
	eq({ changes[1].declared_state_change_description, changes[2].declared_state_change_description, changes[3].declared_state_change_description, #changes }, { "undo", "declare", "upgrade", 3 })
	eq({ changes[2].changed_declarations, changes[3].changed_declarations }, { true, false })
end

function T.nothing_is_done_with_an_outdated_plan()
	local computer = create_computer("a", { theme = "light" })
	local plan = assert(computer.plan_declare({ theme = value("dark") }, nil, EVERYWHERE))
	computer.target.entries.theme = "blue"
	local _, apply_error = computer.apply(plan)
	eq(apply_error.discriminator, "declared state outdated")
	eq({ computer.target.entries.theme, computer.declarations.newest }, { "blue", "" })
	plan = assert(computer.plan_declare({ theme = value("dark") }, nil, EVERYWHERE))
	computer.declarations.replace_text("note.txt", "")
	_, apply_error = computer.apply(plan)
	eq(apply_error.discriminator, "declared state outdated")
	plan = assert(computer.plan_declare({ theme = value("dark") }, nil, EVERYWHERE))
	assert(computer.apply(plan))
	_, apply_error = computer.apply(plan)
	eq(apply_error.discriminator, "declared state outdated")
end

function T.a_license_has_to_be_accepted()
	local computer = create_computer("a", {})
	computer.target.agreements = { { user_agreement_id = "l", user_agreement_title = "License", user_agreement_text = "" } }
	local plan = assert(computer.plan_declare({ theme = value("dark") }, nil, EVERYWHERE))
	local _, apply_error = computer.apply(plan)
	eq({ apply_error.discriminator, computer.declarations.newest }, { "user agreement missing", "" })
	eq(plan.declared_state_change_preview.has_only_requested_reversible_effects, false)
	assert(run(function() return plan.apply_declared_state_change({ app = { "l" } }, progress_reporter, never_canceled) end))
	eq(computer.target.entries, { theme = "dark" })
end

function T.failures_and_postponement()
	local computer = create_computer("a", { theme = "light" })
	computer.target.planning_error = { discriminator = "target change impossible", change_rejection_reasons = { "no" } }
	local _, planning_error = computer.plan_declare({ theme = value("dark") }, nil, EVERYWHERE)
	eq({ planning_error.discriminator, computer.declarations.newest }, { "requested target plan failed", "" })
	computer.target.planning_error = nil
	computer.target.application_error = { discriminator = "target change incomplete", incomplete_change_reason = "no" }
	local plan = assert(computer.plan_declare({ theme = value("dark") }, nil, EVERYWHERE))
	eq(assert(computer.apply(plan)).target_application_outcomes[1].target_application_error.discriminator, "target change incomplete")
	eq(computer.target.entries, { theme = "light" })
	computer.target.application_error = nil
	computer.target.is_postponed = true
	eq(computer.sync().previewed_target_changes[1].previewed_target_change.is_change_postponed_until_program_ends, true)
	eq(computer.target.entries, { theme = "light" })
	computer.target.is_postponed = false
	computer.sync()
	eq(computer.target.entries, { theme = "dark" })
	computer.declarations.failure = { discriminator = "request rejected", rejection_message = "disk full" }
	plan = assert(computer.plan_declare({ theme = value("blue") }))
	_, planning_error = computer.apply(plan)
	eq({ planning_error.discriminator, computer.target.entries.theme }, { "request rejected", "dark" })
end

-- Stops for good before every step of a change, starts again, and synchronizes. The change has happened completely then, or not at all, and an undo gives back what was there.
function T.a_crash_at_every_step_loses_nothing()
	local stopped_count = 0
	for step = 1, 20 do
		local computer = create_computer("a", { theme = "light", size = "1", other = "mine" }, {})
		computer.declare({ size = value("2") }, nil, EVERYWHERE)
		computer.target.entries.size = "3"
		local plan = assert(computer.plan_declare({ theme = value("dark"), size = value("4"), font = value("Sans") }))
		computer.steps.count, computer.steps.stop_before_step = 0, step
		local is_finished = false
		coroutine_tasks.start_task(function()
			assert(plan.apply_declared_state_change({}, progress_reporter, never_canceled))
			is_finished = true
		end)
		if is_finished then break end
		stopped_count = stopped_count + 1
		computer.restart()
		local is_declared = computer.declarations.text("layers/everywhere/app.toml"):find("dark", 1, true) ~= nil
		local preview = computer.sync()
		eq(computer.target.entries.other, "mine")
		if not is_declared then
			eq(computer.target.entries, { theme = "light", size = "3", other = "mine" }, "step " .. step)
			continue
		end
		if #preview.target_entry_conflicts > 0 then
			-- Nothing says any more that the person saw the target's state.
			eq(step, 2)
			for _, conflict in ipairs(preview.target_entry_conflicts) do computer.declare({ [conflict.conflicting_target_entry_path[1]] = conflict.conflicting_declared_state }) end
		end
		eq(computer.target.entries, { theme = "dark", size = "4", font = "Sans", other = "mine" }, "step " .. step)
		eq(#computer.sync().previewed_target_changes, 0)
		eq(next(computer.records.versions.read_text_files_of_version(computer.records.newest, { "unfinished/" })), nil)
		local change_id = computer.declarations.newest
		computer.undo(change_id)
		eq({ computer.target.entries.theme, computer.target.entries.font, computer.target.entries.other }, { "light", nil, "mine" }, "undo after step " .. step)
	end
	eq(stopped_count, 7)
end

function T.a_call_waits_for_the_one_before()
	local computer = create_computer("a", {})
	local plan = assert(computer.plan_declare({ theme = value("dark") }, nil, EVERYWHERE))
	local continue_read, second_plan, second_error = nil, nil, nil
	local read = computer.target.state.read_target_snapshot
	computer.target.state.read_target_snapshot = function()
		coroutine_tasks.await(function(continue) continue_read = continue end)
		return read()
	end
	coroutine_tasks.start_task(function() assert(plan.apply_declared_state_change({}, progress_reporter, never_canceled)) end)
	-- Only after the first change is there a layer to declare something in.
	coroutine_tasks.start_task(function()
		second_plan, second_error = computer.engine.plan_entry_declarations({ { requested_target_key = "app", requested_declared_entry_path = { "font" }, requested_entry_state = value("Sans"), requested_declaration_layer_name = "everywhere" } }, {}, create_context("second"))
	end)
	eq({ second_plan, second_error }, {})
	computer.target.state.read_target_snapshot = read
	continue_read()
	assert(computer.apply(assert(second_plan)))
	eq(computer.target.entries, { theme = "dark", font = "Sans" })
end

function T.canceling()
	local computer = create_computer("a", {})
	local plan = assert(computer.plan_declare({ theme = value("dark") }, nil, EVERYWHERE))
	local _, apply_error = run(function() return plan.apply_declared_state_change({}, progress_reporter, { is_cancellation_requested = function() return true end }) end)
	eq(apply_error, cancellation_signals.task_canceled)
	eq({ computer.declarations.newest, next(computer.target.entries) }, { "" })
end

return T

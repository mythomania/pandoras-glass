-- The entries of a target in the form in which they are declared, for targets that have lists only as names that occur several times (TargetSnapshot.writes_lists_as_repeated_names).
--
-- There, a list with one value is that value, and an empty one is an entry that isn't there. Records with the same name are a list of records, but a single one can't be told from a record whose
-- entries are declared one by one. So it's taken as a list with one record only where a list of records was declared or agreed on.
local entry_states = require("declared_state.declared_entry_state")
local data_file_entries = require("declared_state.data_file_entries")
local targets = require("declared_state.declared_state_target")

local M = {}

--: local DeclaredEntryState = entry_states.DeclaredEntryState
-- target_entry: nil for a list that was put together from several entries.
--: TargetEntryState = { target_state_path = List(String), target_entry_state = DeclaredEntryState, target_entry = Optional(targets.TargetEntry) }

-- The form that the state has after it was written to the target.
function M.normalize_entry_state(snapshot, state)
	--: is(snapshot, targets.TargetSnapshot); is(state, DeclaredEntryState)
	--: returns(DeclaredEntryState)
	local value = state.expected_entry_value
	if not snapshot.writes_lists_as_repeated_names or value == nil then return state end
	local unwrapped_value = entry_states.unwrap_single_items(value)
	if type(unwrapped_value) == "table" then
		if unwrapped_value.discriminator == "declared list" and #unwrapped_value.declared_list_items == 0 then return entry_states.entry_is_absent else return entry_states.create_value_state(unwrapped_value) end
	end
	return entry_states.create_value_state(unwrapped_value)
end

local function is_list_of_records(state)
	--: is(state, Optional(DeclaredEntryState))
	--: returns(Boolean)
	local value = state and state.expected_entry_value
	if type(value) ~= "table" then return false end
	if value.discriminator ~= "declared list" then return false
	else
		local first_item = value.declared_list_items[1]
		if type(first_item) ~= "table" then return false end
		return first_item.discriminator == "declared record"
	end
end

-- Returns what is set in the target, by entry key. known_states: what was declared about it or agreed on.
function M.read_target_states(snapshot, known_states)
	--: is(snapshot, targets.TargetSnapshot); is(known_states, List(entry_states.EntryPathWithState))
	--: returns(Map(String, TargetEntryState))
	local state_by_key, unreadable_paths = {}, entry_states.create_entry_path_set() --: is(state_by_key, Map(String, TargetEntryState))
	for _, entry in ipairs(snapshot.snapshot_entries) do state_by_key[entry_states.entry_key_from_path(entry.target_entry_path)] = { target_state_path = entry.target_entry_path, target_entry_state = entry_states.create_value_state(entry.target_entry_value), target_entry = entry } end
	if not snapshot.writes_lists_as_repeated_names then return state_by_key end
	for _, unreadable in ipairs(snapshot.unreadable_snapshot_entries) do entry_states.add_entry_path(unreadable_paths, unreadable.unreadable_entry_path) end
	for _, known in ipairs(known_states) do
		local list_path, list_key = known.stated_entry_path, entry_states.entry_key_from_path(known.stated_entry_path)
		if state_by_key[list_key] or not is_list_of_records(known.stated_entry_state) or entry_states.has_same_ancestor_or_descendant(unreadable_paths, list_path) then continue end
		local fields, field_keys = {}, {} --: is(fields, Map(String, targets.DeclaredValue)); is(field_keys, List(String))
		for entry_key, target_state in pairs(state_by_key) do
			local value = target_state.target_entry_state.expected_entry_value
			if value == nil or entry_key:sub(1, #list_key + 1) ~= list_key .. "/" then continue end
			data_file_entries.set_nested_record_field(fields, target_state.target_state_path, #list_path + 1, value)
			field_keys[#field_keys + 1] = entry_key
		end
		if #field_keys == 0 then continue end
		for _, field_key in ipairs(field_keys) do state_by_key[field_key] = nil end
		local list = { discriminator = "declared list", declared_list_items = { { discriminator = "declared record", declared_record_fields = fields } } } --: is(list, targets.DeclaredList)
		state_by_key[list_key] = { target_state_path = list_path, target_entry_state = entry_states.create_value_state(list), target_entry = nil }
	end
	return state_by_key
end

return M

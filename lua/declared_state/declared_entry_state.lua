-- Entry paths and declared values as keys and texts that can be compared, and what can be declared about an entry.
local targets = require("declared_state.declared_state_target")

local M = {}

--: local DeclaredValue = targets.DeclaredValue
-- "entry has value": the entry has exactly this value. "entry is absent": the entry isn't set, so that its default applies.
-- Where a state is Optional, nil means that nothing is declared about the entry.
--: EntryHasValue = { discriminator = "entry has value", expected_entry_value = DeclaredValue }
--: EntryIsAbsent = { discriminator = "entry is absent" }
--: DeclaredEntryState = OneOf(EntryHasValue, EntryIsAbsent)
--: EntryPathWithState = { stated_entry_path = List(String), stated_entry_state = Optional(DeclaredEntryState) }
M.entry_is_absent = { discriminator = "entry is absent" } --: is(M.entry_is_absent, EntryIsAbsent)

function M.create_value_state(declared_value)
	--: is(declared_value, DeclaredValue)
	--: returns(DeclaredEntryState)
	return { discriminator = "entry has value", expected_entry_value = declared_value }
end

-- A JSON Pointer (RFC 6901): "" for {}, "/a/b" for { "a", "b" }.
function M.entry_key_from_path(entry_path)
	--: is(entry_path, List(String))
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	for i, name in ipairs(entry_path) do parts[i] = "/" .. name:gsub("~", "~0"):gsub("/", "~1") end
	return table.concat(parts)
end

-- The same text exactly for equal values. An integer differs from a number with a fraction part, as it does in TOML.
function M.canonical_text_from_declared_value(declared_value)
	--: is(declared_value, DeclaredValue)
	--: returns(String)
	if type(declared_value) == "string" then return ("s%d:"):format(#declared_value) .. declared_value end
	if type(declared_value) == "number" then return ("n%.17g;"):format(declared_value == 0 and 0 or declared_value) end
	if type(declared_value) == "boolean" then return declared_value and "true;" or "false;" end
	if declared_value.discriminator == "integer" then return "i" .. declared_value.decimal_integer_text .. ";" end
	if declared_value.discriminator == "date time" then return ("d%d:"):format(#declared_value.declared_date_time_text) .. declared_value.declared_date_time_text end
	local parts = {} --: is(parts, List(String))
	if declared_value.discriminator == "declared list" then
		for i, item in ipairs(declared_value.declared_list_items) do parts[i] = M.canonical_text_from_declared_value(item) end
		return "[" .. table.concat(parts) .. "]"
	end
	local names = {} --: is(names, List(String))
	for name in pairs(declared_value.declared_record_fields) do names[#names + 1] = name end
	table.sort(names)
	for i, name in ipairs(names) do
		local field_value = declared_value.declared_record_fields[name]
		if field_value ~= nil then parts[i] = ("%d:"):format(#name) .. name .. M.canonical_text_from_declared_value(field_value) end
	end
	return "{" .. table.concat(parts) .. "}"
end

function M.are_entry_states_equal(first_state, second_state)
	--: is(first_state, Optional(DeclaredEntryState)); is(second_state, Optional(DeclaredEntryState))
	--: returns(Boolean)
	if first_state == nil or second_state == nil then return first_state == second_state end
	if first_state.discriminator == "entry is absent" or second_state.discriminator == "entry is absent" then return first_state.discriminator == second_state.discriminator end
	return M.canonical_text_from_declared_value(first_state.expected_entry_value) == M.canonical_text_from_declared_value(second_state.expected_entry_value)
end

-- Tells whether an entry path is the same as one of a set of paths, lies below one, or has one below it, in time that depends only on the length of the path.
--: EntryPathSet = { contained_path_keys = Set(String), ancestor_path_keys = Set(String) }
function M.create_entry_path_set()
	--: returns(EntryPathSet)
	return { contained_path_keys = {}, ancestor_path_keys = {} }
end

function M.add_entry_path(entry_path_set, entry_path)
	--: is(entry_path_set, EntryPathSet); is(entry_path, List(String))
	--: returns()
	local key = ""
	for _, name in ipairs(entry_path) do
		entry_path_set.ancestor_path_keys[key] = true
		key = key .. M.entry_key_from_path({ name })
	end
	entry_path_set.contained_path_keys[key] = true
end

function M.has_ancestor_or_descendant(entry_path_set, entry_path)
	--: is(entry_path_set, EntryPathSet); is(entry_path, List(String))
	--: returns(Boolean)
	local key = ""
	for _, name in ipairs(entry_path) do
		if entry_path_set.contained_path_keys[key] then return true end
		key = key .. M.entry_key_from_path({ name })
	end
	return entry_path_set.ancestor_path_keys[key] == true
end

function M.has_same_ancestor_or_descendant(entry_path_set, entry_path)
	--: is(entry_path_set, EntryPathSet); is(entry_path, List(String))
	--: returns(Boolean)
	return entry_path_set.contained_path_keys[M.entry_key_from_path(entry_path)] == true or M.has_ancestor_or_descendant(entry_path_set, entry_path)
end

return M

-- Entry paths and declared values as keys and texts that can be compared, and what can be declared about an entry.
local targets = require("declared_state.declared_state_target")

local M = {}

--: local DeclaredValue = targets.DeclaredValue
-- expected_entry_value: the entry has exactly this value. nil: the entry isn't set, so that its default applies.
-- Where a state is Optional, nil means that nothing is declared about the entry.
--: DeclaredEntryState = { expected_entry_value = Optional(DeclaredValue) }
--: EntryPathWithState = { stated_entry_path = List(String), stated_entry_state = Optional(DeclaredEntryState) }
M.entry_is_absent = { expected_entry_value = nil } --: is(M.entry_is_absent, DeclaredEntryState)

function M.create_value_state(declared_value)
	--: is(declared_value, DeclaredValue)
	--: returns(DeclaredEntryState)
	return { expected_entry_value = declared_value }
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
	if declared_value.discriminator == "null" then return "null;" end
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

-- The form that a value has after it was written as names that can occur several times, where a list with one item can't be told from the item: the item instead of the list, also in records.
-- Only an entry keeps a list with one record, as the value of an entry can't be a record.
function M.unwrap_single_items(declared_value)
	--: is(declared_value, DeclaredValue)
	--: returns(DeclaredValue)
	if type(declared_value) ~= "table" then return declared_value end
	if declared_value.discriminator == "declared list" then
		local items = {} --: is(items, List(DeclaredValue))
		for i, item in ipairs(declared_value.declared_list_items) do items[i] = M.unwrap_single_items(item) end
		local single_item = #items == 1 and items[1] or nil
		if single_item and not (type(single_item) == "table" and single_item.discriminator == "declared record") then return single_item end
		return { discriminator = "declared list", declared_list_items = items }
	elseif declared_value.discriminator == "declared record" then
		local fields = {} --: is(fields, Map(String, DeclaredValue))
		for name, field_value in pairs(declared_value.declared_record_fields) do
			local unwrapped_value = M.unwrap_single_items(field_value)
			local single_item = nil --: is(single_item, Optional(DeclaredValue))
			if type(unwrapped_value) == "table" then
				if unwrapped_value.discriminator == "declared list" and #unwrapped_value.declared_list_items == 1 then single_item = unwrapped_value.declared_list_items[1] else single_item = nil end
			end
			fields[name] = single_item or unwrapped_value
		end
		return { discriminator = "declared record", declared_record_fields = fields }
	else return declared_value end
end

-- The same text exactly for equal states, also if nothing is declared.
function M.canonical_text_from_entry_state(state)
	--: is(state, Optional(DeclaredEntryState))
	--: returns(String)
	if not state then return "undeclared;" end
	local value = state.expected_entry_value
	if value == nil then return "absent;" end
	return M.canonical_text_from_declared_value(value)
end

function M.are_entry_states_equal(first_state, second_state)
	--: is(first_state, Optional(DeclaredEntryState)); is(second_state, Optional(DeclaredEntryState))
	--: returns(Boolean)
	return M.canonical_text_from_entry_state(first_state) == M.canonical_text_from_entry_state(second_state)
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

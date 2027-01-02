-- A TOML text that says for entries which value they have, or that they are absent. What it doesn't name isn't declared.
--
--   [entries.decoration.blur]
--   size = 8
--
--   [absent.decoration]
--   shadow = true
--
-- It can be edited by hand: comments, order and formatting stay when single entries are changed.
local data_file_entries = require("declared_state.data_file_entries")
local entry_states = require("declared_state.declared_entry_state")
local targets = require("declared_state.declared_state_target")

local M = {}

--: local EntryPathWithState = entry_states.EntryPathWithState
-- stated_entry_by_key: by entry_key_from_path().
-- undecidable_stated_entries: what the text says about these can't be read, or contradicts itself. {} for the whole text.
--: DeclaredEntryDocument = { stated_entry_by_key = Map(String, EntryPathWithState), undecidable_stated_entries = List(targets.UnreadableTargetEntry) }

local VALUE_TABLE_NAME, ABSENT_TABLE_NAME = "entries", "absent"

function M.read_declared_entry_document(toml_data_file_format, document_text)
	--: is(toml_data_file_format, data_file_entries.DataFileFormat); is(document_text, String)
	--: returns(DeclaredEntryDocument)
	local file_entries = data_file_entries.read_data_file_entries(toml_data_file_format, document_text)
	local document = { stated_entry_by_key = {}, undecidable_stated_entries = {} } --: is(document, DeclaredEntryDocument)
	local function report_undecidable(entry_path, reason)
		--: is(entry_path, List(String)); is(reason, String)
		--: returns()
		document.undecidable_stated_entries[#document.undecidable_stated_entries + 1] = { unreadable_entry_path = entry_path, unreadable_entry_reason = reason }
	end
	for _, unreadable in ipairs(file_entries.unreadable_data_file_entries) do
		local path = { unpack(unreadable.unreadable_entry_path, 2) } --: is(path, List(String))
		report_undecidable(path, unreadable.unreadable_entry_reason)
	end
	local absent_paths = entry_states.create_entry_path_set()
	for _, entry in ipairs(file_entries.readable_data_file_entries) do
		local section, path = entry.data_file_entry_path[1] or "", { unpack(entry.data_file_entry_path, 2) } --: is(path, List(String))
		local key = entry_states.entry_key_from_path(path)
		if section ~= VALUE_TABLE_NAME and section ~= ABSENT_TABLE_NAME or #path == 0 then report_undecidable({}, "only tables named entries and absent are allowed, not " .. section)
		elseif section == ABSENT_TABLE_NAME then
			entry_states.add_entry_path(absent_paths, path)
			if entry.data_file_entry_value ~= true then report_undecidable(path, "an absent entry has to be true")
			else document.stated_entry_by_key[key] = { stated_entry_path = path, stated_entry_state = entry_states.entry_is_absent } end
		end
	end
	for _, entry in ipairs(file_entries.readable_data_file_entries) do
		local path = { unpack(entry.data_file_entry_path, 2) } --: is(path, List(String))
		if entry.data_file_entry_path[1] ~= VALUE_TABLE_NAME or #path == 0 then continue end
		if entry_states.has_same_ancestor_or_descendant(absent_paths, path) then report_undecidable(path, "the entry has a value and is absent")
		else document.stated_entry_by_key[entry_states.entry_key_from_path(path)] = { stated_entry_path = path, stated_entry_state = entry_states.create_value_state(entry.data_file_entry_value) } end
	end
	return document
end

-- Returns the text with these states instead, or nil and the reason why it can't say them. A state of nil takes the entry out of the text.
function M.edit_declared_entry_document(toml_data_file_format, document_text, new_states)
	--: is(toml_data_file_format, data_file_entries.DataFileFormat); is(document_text, String); is(new_states, List(EntryPathWithState))
	--: returns(String, Nil)
	--: returns(Nil, String)
	local changes = {} --: is(changes, List(data_file_entries.DataFileEntryChange))
	for _, new_state in ipairs(new_states) do
		local state, value, is_absent = new_state.stated_entry_state, nil, false --: is(value, Optional(targets.DeclaredValue)); is(is_absent, Boolean)
		if state and state.discriminator == "entry has value" then value = state.expected_entry_value elseif state then is_absent = true end
		changes[#changes + 1] = { edited_entry_path = { VALUE_TABLE_NAME, unpack(new_state.stated_entry_path) }, new_entry_value = value }
		changes[#changes + 1] = { edited_entry_path = { ABSENT_TABLE_NAME, unpack(new_state.stated_entry_path) }, new_entry_value = is_absent and true or nil }
	end
	local edited_text, edit_error = data_file_entries.edit_data_file_entries(toml_data_file_format, document_text, changes)
	if not edited_text then return nil, edit_error end
	local document = M.read_declared_entry_document(toml_data_file_format, edited_text)
	for _, new_state in ipairs(new_states) do
		local written = document.stated_entry_by_key[entry_states.entry_key_from_path(new_state.stated_entry_path)]
		if not entry_states.are_entry_states_equal(written and written.stated_entry_state, new_state.stated_entry_state) then return nil, "the entry contradicts another one in the text" end
	end
	return edited_text, nil
end

return M

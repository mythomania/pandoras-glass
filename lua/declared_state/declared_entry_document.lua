-- A TOML text that says for entries which value they have, or that they are absent. What it doesn't name isn't declared.
--
--   [entries.decoration.blur]
--   size = 8
--
--   [absent.decoration]
--   shadow = true
--
--   [json]                  Values with null, which TOML doesn't have, as the text of JSON.
--   proxy = "null"
--
--   [undecided]             Two computers declared something different, and the person hasn't decided yet. An alternative has one of these: value, json, absent = true, or undeclared = true.
--   theme = [{ value = "dark" }, { absent = true }]
--
-- It can be edited by hand: comments, order and formatting stay when single entries are changed.
local data_file_entries = require("declared_state.data_file_entries")
local entry_states = require("declared_state.declared_entry_state")
local targets = require("declared_state.declared_state_target")

local M = {}

--: local DeclaredEntryState = entry_states.DeclaredEntryState
--: local DeclaredValue = targets.DeclaredValue
--: local EntryPathWithState = entry_states.EntryPathWithState
--: DeclaredEntryDocumentFormats = { toml_document_format = data_file_entries.DataFileFormat, json_document_format = data_file_entries.DataFileFormat }
-- alternative_entry_state: nil if the alternative is to declare nothing.
--: EntryStateAlternative = { alternative_entry_state = Optional(DeclaredEntryState) }
--: UndecidedEntry = { undecided_entry_path = List(String), entry_state_alternatives = List(EntryStateAlternative) }
-- stated_entry_by_key, undecided_entry_by_key: by entry_key_from_path(). No entry is in both.
-- undecidable_stated_entries: what the text says about these can't be read, or contradicts itself. {} for the whole text.
--: DeclaredEntryDocument = {
--:   stated_entry_by_key = Map(String, EntryPathWithState), undecided_entry_by_key = Map(String, UndecidedEntry), undecidable_stated_entries = List(targets.UnreadableTargetEntry),
--: }

local VALUE_TABLE_NAME, ABSENT_TABLE_NAME, JSON_TABLE_NAME, UNDECIDED_TABLE_NAME = "entries", "absent", "json", "undecided"
local TABLE_NAMES = { VALUE_TABLE_NAME, ABSENT_TABLE_NAME, JSON_TABLE_NAME, UNDECIDED_TABLE_NAME }

local function has_null(value)
	--: is(value, DeclaredValue)
	--: returns(Boolean)
	if type(value) ~= "table" then return false end
	if value.discriminator == "null" then return true
	elseif value.discriminator == "declared list" then
		for _, item in ipairs(value.declared_list_items) do if has_null(item) then return true end end
	elseif value.discriminator == "declared record" then
		for _, field_value in pairs(value.declared_record_fields) do if has_null(field_value) then return true end end
	else return false end
	return false
end

-- A record is declared as its entries, so that each of them can be merged and overridden by itself. Returns the single entry if the state isn't a record with something in it.
local function split_record_state(entry_path, state)
	--: is(entry_path, List(String)); is(state, Optional(DeclaredEntryState))
	--: returns(List(EntryPathWithState))
	local value = state and state.expected_entry_value
	local split_states = {} --: is(split_states, List(EntryPathWithState))
	if type(value) == "table" then
		if value.discriminator == "declared record" then
			for name, field_value in pairs(value.declared_record_fields) do
				local field_path = { unpack(entry_path) } --: is(field_path, List(String))
				field_path[#field_path + 1] = name
				for _, field_state in ipairs(split_record_state(field_path, entry_states.create_value_state(field_value))) do split_states[#split_states + 1] = field_state end
			end
		else return { { stated_entry_path = entry_path, stated_entry_state = state } } end
	end
	if #split_states == 0 then split_states[1] = { stated_entry_path = entry_path, stated_entry_state = state } end
	return split_states
end

-- Returns the reason why no document can have this state, or nil if one can.
function M.find_unwritable_state_reason(formats, state)
	--: is(formats, DeclaredEntryDocumentFormats); is(state, DeclaredEntryState)
	--: returns(Optional(String))
	local value = state.expected_entry_value
	if value == nil then return nil end
	local text, unwritable_reason = data_file_entries.write_declared_value(has_null(value) and formats.json_document_format or formats.toml_document_format, value)
	return not text and unwritable_reason or nil
end

local function read_json_state(formats, json_text)
	--: is(formats, DeclaredEntryDocumentFormats); is(json_text, DeclaredValue)
	--: returns(Optional(DeclaredEntryState))
	if type(json_text) ~= "string" then return nil end
	local value = data_file_entries.read_declared_json_value(formats.json_document_format, json_text)
	if value == nil then return nil end
	return entry_states.create_value_state(value)
end

local function read_alternatives(formats, value)
	--: is(formats, DeclaredEntryDocumentFormats); is(value, DeclaredValue)
	--: returns(Optional(List(EntryStateAlternative)))
	if type(value) ~= "table" then return nil end
	if value.discriminator ~= "declared list" then return nil
	else
		local alternatives = {} --: is(alternatives, List(EntryStateAlternative))
		for i, item in ipairs(value.declared_list_items) do
			if type(item) ~= "table" then return nil end
			if item.discriminator ~= "declared record" then return nil
			else
				local fields, field_count = item.declared_record_fields, 0
				for _ in pairs(fields) do field_count = field_count + 1 end
				local stated_value, json_text = fields.value, fields.json
				local json_state = json_text ~= nil and read_json_state(formats, json_text) or nil
				if field_count ~= 1 then return nil
				elseif stated_value ~= nil then alternatives[i] = { alternative_entry_state = entry_states.create_value_state(stated_value) }
				elseif json_state then alternatives[i] = { alternative_entry_state = json_state }
				elseif fields.absent == true then alternatives[i] = { alternative_entry_state = entry_states.entry_is_absent }
				elseif fields.undeclared == true then alternatives[i] = { alternative_entry_state = nil }
				else return nil end
			end
		end
		return #alternatives > 0 and alternatives or nil
	end
end

function M.read_declared_entry_document(formats, document_text)
	--: is(formats, DeclaredEntryDocumentFormats); is(document_text, String)
	--: returns(DeclaredEntryDocument)
	local file_entries = data_file_entries.read_data_file_entries(formats.toml_document_format, document_text)
	local document = { stated_entry_by_key = {}, undecided_entry_by_key = {}, undecidable_stated_entries = {} } --: is(document, DeclaredEntryDocument)
	local function report_undecidable(entry_path, reason)
		--: is(entry_path, List(String)); is(reason, String)
		--: returns()
		document.undecidable_stated_entries[#document.undecidable_stated_entries + 1] = { unreadable_entry_path = entry_path, unreadable_entry_reason = reason }
	end
	for _, unreadable in ipairs(file_entries.unreadable_data_file_entries) do
		local path = { unpack(unreadable.unreadable_entry_path, 2) } --: is(path, List(String))
		report_undecidable(path, unreadable.unreadable_entry_reason)
	end
	local paths_by_table = {} --: is(paths_by_table, Map(String, entry_states.EntryPathSet))
	for _, table_name in ipairs(TABLE_NAMES) do paths_by_table[table_name] = entry_states.create_entry_path_set() end
	for _, entry in ipairs(file_entries.readable_data_file_entries) do
		local table_name, path = entry.data_file_entry_path[1] or "", { unpack(entry.data_file_entry_path, 2) } --: is(path, List(String))
		local table_paths = paths_by_table[table_name]
		if not table_paths or #path == 0 then report_undecidable({}, "only tables named entries, absent, json and undecided are allowed, not " .. table_name) else entry_states.add_entry_path(table_paths, path) end
	end
	for _, entry in ipairs(file_entries.readable_data_file_entries) do
		local table_name, path, value = entry.data_file_entry_path[1] or "", { unpack(entry.data_file_entry_path, 2) }, entry.data_file_entry_value --: is(path, List(String))
		if not paths_by_table[table_name] or #path == 0 then continue end
		local key, is_contradicted = entry_states.entry_key_from_path(path), false
		for other_name, other_paths in pairs(paths_by_table) do is_contradicted = is_contradicted or other_name ~= table_name and entry_states.has_same_ancestor_or_descendant(other_paths, path) end
		if is_contradicted then report_undecidable(path, "the text says two different things about the entry")
		elseif table_name == VALUE_TABLE_NAME then document.stated_entry_by_key[key] = { stated_entry_path = path, stated_entry_state = entry_states.create_value_state(value) }
		elseif table_name == ABSENT_TABLE_NAME then
			if value ~= true then report_undecidable(path, "an absent entry has to be true") else document.stated_entry_by_key[key] = { stated_entry_path = path, stated_entry_state = entry_states.entry_is_absent } end
		elseif table_name == JSON_TABLE_NAME then
			local state = read_json_state(formats, value)
			if not state then report_undecidable(path, "the text isn't a value in JSON") end
			for _, entry in ipairs(state and split_record_state(path, state) or {}) do document.stated_entry_by_key[entry_states.entry_key_from_path(entry.stated_entry_path)] = entry end
		else
			local alternatives = read_alternatives(formats, value)
			if not alternatives then report_undecidable(path, "the alternatives can't be read") else document.undecided_entry_by_key[key] = { undecided_entry_path = path, entry_state_alternatives = alternatives } end
		end
	end
	return document
end

-- Returns the text with these states and undecided entries instead, or nil and the reason why it can't say them. A state of nil takes the entry out of the text. A record replaces all entries below its path.
function M.edit_declared_entry_document(formats, document_text, new_states, new_undecided_entries)
	--: is(formats, DeclaredEntryDocumentFormats); is(document_text, String); is(new_states, List(EntryPathWithState)); is(new_undecided_entries, List(UndecidedEntry))
	--: returns(String, Nil)
	--: returns(Nil, String)
	local changes = {} --: is(changes, List(data_file_entries.DataFileEntryChange))
	local function change_entry(entry_path, values_by_table)
		--: is(entry_path, List(String)); is(values_by_table, Map(String, DeclaredValue))
		--: returns()
		for _, table_name in ipairs(TABLE_NAMES) do changes[#changes + 1] = { edited_entry_path = { table_name, unpack(entry_path) }, new_entry_value = values_by_table[table_name] } end
	end
	local split_states = {} --: is(split_states, List(EntryPathWithState))
	local old_document = M.read_declared_entry_document(formats, document_text)
	for _, new_state in ipairs(new_states) do
		local record_states, is_new_key = split_record_state(new_state.stated_entry_path, new_state.stated_entry_state), {} --: is(is_new_key, Set(String))
		for _, record_state in ipairs(record_states) do
			split_states[#split_states + 1] = record_state
			is_new_key[entry_states.entry_key_from_path(record_state.stated_entry_path)] = true
		end
		local record_key = entry_states.entry_key_from_path(new_state.stated_entry_path)
		if is_new_key[record_key] then continue end
		-- The path itself can have had another value, or have been undecided.
		split_states[#split_states + 1] = { stated_entry_path = new_state.stated_entry_path, stated_entry_state = nil }
		for entry_key, entry in pairs(old_document.stated_entry_by_key) do if entry_key:sub(1, #record_key + 1) == record_key .. "/" and not is_new_key[entry_key] then split_states[#split_states + 1] = { stated_entry_path = entry.stated_entry_path, stated_entry_state = nil } end end
		for entry_key, entry in pairs(old_document.undecided_entry_by_key) do if entry_key:sub(1, #record_key + 1) == record_key .. "/" and not is_new_key[entry_key] then split_states[#split_states + 1] = { stated_entry_path = entry.undecided_entry_path, stated_entry_state = nil } end end
	end
	for _, new_state in ipairs(split_states) do
		local state = new_state.stated_entry_state
		local value = state and state.expected_entry_value
		if not state then change_entry(new_state.stated_entry_path, {})
		elseif value == nil then change_entry(new_state.stated_entry_path, { [ABSENT_TABLE_NAME] = true })
		elseif has_null(value) then
			local json_text, unwritable_reason = data_file_entries.write_declared_value(formats.json_document_format, value)
			if not json_text then return nil, unwritable_reason end
			change_entry(new_state.stated_entry_path, { [JSON_TABLE_NAME] = json_text })
		else change_entry(new_state.stated_entry_path, { [VALUE_TABLE_NAME] = value }) end
	end
	for _, undecided in ipairs(new_undecided_entries) do
		local items = {} --: is(items, List(DeclaredValue))
		for i, alternative in ipairs(undecided.entry_state_alternatives) do
			local state, fields = alternative.alternative_entry_state, {} --: is(fields, Map(String, DeclaredValue))
			local value = state and state.expected_entry_value
			if not state then fields.undeclared = true
			elseif value == nil then fields.absent = true
			elseif has_null(value) then
				local json_text, unwritable_reason = data_file_entries.write_declared_value(formats.json_document_format, value)
				if not json_text then return nil, unwritable_reason end
				fields.json = json_text
			else fields.value = value end
			items[i] = { discriminator = "declared record", declared_record_fields = fields }
		end
		change_entry(undecided.undecided_entry_path, { [UNDECIDED_TABLE_NAME] = { discriminator = "declared list", declared_list_items = items } })
	end
	local edited_text, edit_error = data_file_entries.edit_data_file_entries(formats.toml_document_format, document_text, changes)
	if not edited_text then return nil, edit_error end
	local document = M.read_declared_entry_document(formats, edited_text)
	for _, new_state in ipairs(split_states) do
		local written = document.stated_entry_by_key[entry_states.entry_key_from_path(new_state.stated_entry_path)]
		if not entry_states.are_entry_states_equal(written and written.stated_entry_state, new_state.stated_entry_state) then return nil, "the entry contradicts another one in the text" end
	end
	for _, undecided in ipairs(new_undecided_entries) do
		if not document.undecided_entry_by_key[entry_states.entry_key_from_path(undecided.undecided_entry_path)] then return nil, "the entry contradicts another one in the text" end
	end
	return edited_text, nil
end

return M

-- Reads the entries of a data file, such as TOML, INI, JSON or YAML, and changes single entries in its text. Every other byte stays: comments, order and formatting.
-- An entry is a value that isn't a record, with the names of the records around it. A list is one entry, but only its items that differ are changed in the text.
--
-- In a format that only has texts, such as INI, a name can occur several times, as ExecStart in a systemd unit or bind in Hyprland. It is one entry then, whose value is the list of its values in
-- the order of the file. Records that have the same name, such as the [Peer] sections of WireGuard, are one entry too: a list of records. What occurs once isn't a list.
--
-- What can't be read without doubt is reported as unreadable, and an edit that would touch it fails:
--   a file with a syntax error, several documents in one file, or text that isn't UTF-8
--   a name that occurs several times in another format, where programs disagree on which one counts, or that is both a value and a record
--   nan, which a DeclaredValue can't have, and an integer that isn't decimal and is over 2^53
--   YAML tags and aliases, a value that an alias refers to, and a record with a merge key ("<<"), as its other entries come from elsewhere
--   lines that only count under a condition
local entry_states = require("declared_state.declared_entry_state")
local data_languages = require("data.language")
local document_diff = require("documents.document_diff")
local edit_parts = require("data.edit_parts")
local json = require("web.json")
local targets = require("declared_state.declared_state_target")

local M = {}

--: local DeclaredValue = targets.DeclaredValue
--: local DataFileNode = data_languages.Entry
--: local Doc = data_languages.Doc

-- has_only_text_values: the format doesn't tell numbers from text, as INI. Every value is a String then, and names can occur several times.
-- record_name_separator: what stands between a name and a value within braces. infinity_text: nil if the format has no infinity. has_date_times: whether a date and time is a type of its own.
-- is_record_written_as_in_toml: {a = 1} is written as { a = 1 }, with quotes only around names that need them.
-- null_source: nil if the format has no null. write_empty_record: the text of an empty record with this name, where has_only_text_values.
--: DataFileFormat = {
--:   data_file_language = data_languages.Language, has_only_text_values = Boolean, record_name_separator = String, infinity_text = Optional(String), has_date_times = Boolean,
--:   null_source = Optional(String), write_empty_record = Optional(Function({ String }, { String })), is_record_written_as_in_toml = Optional(True),
--: }
--: DataFileEntry = { data_file_entry_path = List(String), data_file_entry_value = DeclaredValue }
--: DataFileEntries = { readable_data_file_entries = List(DataFileEntry), unreadable_data_file_entries = List(targets.UnreadableTargetEntry) }
-- new_entry_value: nil removes the entry.
--: DataFileEntryChange = { edited_entry_path = List(String), new_entry_value = Optional(DeclaredValue) }

local function write_empty_section(name)
	--: is(name, String)
	--: returns(String)
	return "[" .. name .. "]\n"
end
local function write_empty_category(name)
	--: is(name, String)
	--: returns(String)
	return name .. " {\n}\n"
end

-- language_format_id: of data.languages, or "hyprland" for data.hyprland_configuration. Returns nil for a format that holds no single record, such as JSON Lines.
function M.find_data_file_format(language_format_id, data_language)
	--: is(language_format_id, String); is(data_language, data_languages.Language)
	--: returns(Optional(DataFileFormat))
	if language_format_id == "toml" then return { data_file_language = data_language, has_only_text_values = false, record_name_separator = " = ", infinity_text = "inf", has_date_times = true, is_record_written_as_in_toml = true } end
	if language_format_id == "yaml" then return { data_file_language = data_language, has_only_text_values = false, record_name_separator = ": ", infinity_text = ".inf", has_date_times = false, null_source = "null" } end
	if language_format_id == "json" or language_format_id == "jsonc" then return { data_file_language = data_language, has_only_text_values = false, record_name_separator = ": ", infinity_text = nil, has_date_times = false, null_source = "null" } end
	-- A name without a value is a mistake in the others, or means an empty text.
	if language_format_id == "ini" then return { data_file_language = data_language, has_only_text_values = true, record_name_separator = "=", infinity_text = nil, has_date_times = false, null_source = "\n", write_empty_record = write_empty_section } end
	if language_format_id == "desktop" or language_format_id == "unit" or language_format_id == "properties" or language_format_id == "env" then
		return { data_file_language = data_language, has_only_text_values = true, record_name_separator = "=", infinity_text = nil, has_date_times = false, write_empty_record = write_empty_section }
	end
	if language_format_id == "hyprland" then return { data_file_language = data_language, has_only_text_values = true, record_name_separator = "=", infinity_text = nil, has_date_times = false, write_empty_record = write_empty_category } end
	return nil
end

local function append_to_list(list_by_key, key, item)
	--: is(list_by_key, Map(String, List(T))); is(key, String); is(item, T)
	--: returns()
	local list = list_by_key[key]
	if list then list[#list + 1] = item else list_by_key[key] = { item } end
end

-- Reading ------------------------------------------------------------------------------------------

local function number_from_source(number_source)
	--: is(number_source, String)
	--: returns(DeclaredValue, Nil)
	--: returns(Nil, String)
	local plain = number_source:gsub("_", ""):gsub("^%+", "")
	local sign, digits = plain:match("^(%-?)(%d+)$")
	if digits then
		if #digits > 1 and digits:sub(1, 1) == "0" then return nil, "programs disagree on what a number with a leading zero means" end
		return { discriminator = "integer", decimal_integer_text = digits == "0" and "0" or (sign or "") .. digits }, nil
	end
	local base, other_digits = plain:match("^0([xob])(%x+)$")
	if base and other_digits then
		local integer = tonumber(other_digits, base == "x" and 16 or base == "o" and 8 or 2)
		if not integer or integer >= 2 ^ 53 then return nil, "the integer is too large" end
		return { discriminator = "integer", decimal_integer_text = ("%.0f"):format(integer) }, nil
	end
	local infinity_sign = plain:lower():match("^(%-?)%.?inf$")
	if infinity_sign then return infinity_sign == "-" and -math.huge or math.huge, nil end
	local number = tonumber(plain)
	if not number or number ~= number or number == math.huge or number == -math.huge then return nil, "the number can't be represented" end
	return number, nil
end

-- The nodes in a record by name, and the names in the order of the file.
--: NamedDataFileNodes = { nodes_by_name = Map(String, List(DataFileNode)), ordered_node_names = List(String) }
local function group_nodes_by_name(nodes)
	--: is(nodes, List(DataFileNode))
	--: returns(NamedDataFileNodes)
	local nodes_by_name, ordered_names = {}, {} --: is(nodes_by_name, Map(String, List(DataFileNode))); is(ordered_names, List(String))
	for _, node in ipairs(nodes) do
		local name = node.name or ""
		if not nodes_by_name[name] then ordered_names[#ordered_names + 1] = name end
		append_to_list(nodes_by_name, name, node)
	end
	return { nodes_by_name = nodes_by_name, ordered_node_names = ordered_names }
end

local function list_child_nodes(doc, holder_node)
	--: is(doc, Doc); is(holder_node, DataFileNode)
	--: returns(List(DataFileNode))
	return data_languages.entries(doc.get_container_content(holder_node.value_from, holder_node.key))
end

local read_value

-- same_name_nodes: all that have one name in a record.
local function read_named_value(format, doc, same_name_nodes)
	--: is(format, DataFileFormat); is(doc, Doc); is(same_name_nodes, List(DataFileNode))
	--: returns(DeclaredValue, Nil)
	--: returns(Nil, String)
	local first_node, record_count = same_name_nodes[1], 0
	if not first_node then return nil, "the value can't be read" end
	if #same_name_nodes == 1 then return read_value(format, doc, first_node) end
	if not format.has_only_text_values then return nil, "the name occurs several times" end
	local items = {} --: is(items, List(DeclaredValue))
	for i, node in ipairs(same_name_nodes) do
		if node.node_type == "record" then record_count = record_count + 1 end
		local item, unreadable_reason = read_value(format, doc, node)
		if item == nil then return nil, unreadable_reason end
		items[i] = item
	end
	if record_count > 0 and record_count < #same_name_nodes then return nil, "the name is both a value and a record" end
	return { discriminator = "declared list", declared_list_items = items }, nil
end

function read_value(format, doc, node)
	--: is(format, DataFileFormat); is(doc, Doc); is(node, DataFileNode)
	--: returns(DeclaredValue, Nil)
	--: returns(Nil, String)
	if (node.uses or 0) > 0 then return nil, "other places in the file refer to this value" end
	local source = doc.get_text_range(node.value_from, node.value_to)
	if not format.has_only_text_values and source:sub(1, 1) == "!" then return nil, "the value has a YAML tag" end
	if node.node_type == "list" then
		local items = {} --: is(items, List(DeclaredValue))
		for i, item_node in ipairs(list_child_nodes(doc, node)) do
			local item, unreadable_reason = read_value(format, doc, item_node)
			if item == nil then return nil, unreadable_reason end
			items[i] = item
		end
		return { discriminator = "declared list", declared_list_items = items }, nil
	elseif node.node_type == "record" then
		local fields = {} --: is(fields, Map(String, DeclaredValue))
		local children = group_nodes_by_name(list_child_nodes(doc, node))
		for _, name in ipairs(children.ordered_node_names) do
			if name == "<<" and not format.has_only_text_values then return nil, "the record has a YAML merge key" end
			local field_value, unreadable_reason = read_named_value(format, doc, children.nodes_by_name[name] or {})
			if field_value == nil then return nil, unreadable_reason end
			fields[name] = field_value
		end
		return { discriminator = "declared record", declared_record_fields = fields }, nil
	elseif node.node_type == "text" then
		local typed_text, is_source, meant_text = format.data_file_language.typed_of(doc, node)
		if meant_text then return meant_text, nil end
		if is_source then return nil, "the text can't be read" end
		return typed_text, nil
	elseif node.node_type == "number" then return number_from_source(source)
	elseif node.node_type == "yes or no" then return source:lower() == "true", nil
	elseif node.node_type == "date" and format.has_date_times then return { discriminator = "date time", declared_date_time_text = source }, nil
	elseif node.node_type == "nothing" then
		if not format.null_source then return nil, "the entry has no value" end
		return { discriminator = "null" }, nil
	elseif node.node_type == "conditional" then return nil, "whether the line counts depends on a condition"
	elseif node.node_type == "same" then return nil, "the value is a YAML alias" end
	return nil, "the value can't be read"
end

--: LocatedDataFileNode = { located_data_file_node = DataFileNode, located_node_path = List(String), located_node_value = DeclaredValue }
--: LocatedDataFileRecord = { record_container_content = data_languages.ContainerContent, record_container_node = DataFileNode }
-- readable_node_by_entry_key, record_by_entry_key: by entry key. The first node of a name that occurs several times.
--: ParsedDataFile = { data_file_entries = DataFileEntries, data_file_doc = Doc, readable_node_by_entry_key = Map(String, LocatedDataFileNode), record_by_entry_key = Map(String, LocatedDataFileRecord) }

local function create_unreadable_data_file(doc, unreadable_reason)
	--: is(doc, Doc); is(unreadable_reason, String)
	--: returns(ParsedDataFile)
	return { data_file_entries = { readable_data_file_entries = {}, unreadable_data_file_entries = { { unreadable_entry_path = {}, unreadable_entry_reason = unreadable_reason } } }, data_file_doc = doc, readable_node_by_entry_key = {}, record_by_entry_key = {} }
end

local function parse_data_file(format, file_text)
	--: is(format, DataFileFormat); is(file_text, String)
	--: returns(ParsedDataFile)
	local doc = data_languages.read_text(format.data_file_language, json.is_utf8(file_text) and file_text or "")
	if not json.is_utf8(file_text) then return create_unreadable_data_file(doc, "the file isn't UTF-8") end
	local file = { data_file_entries = { readable_data_file_entries = {}, unreadable_data_file_entries = {} }, data_file_doc = doc, readable_node_by_entry_key = {}, record_by_entry_key = {} } --: is(file, ParsedDataFile)
	local readable, unreadable, nodes, containers = file.data_file_entries.readable_data_file_entries, file.data_file_entries.unreadable_data_file_entries, file.readable_node_by_entry_key, file.record_by_entry_key
	local mistake = doc.mistakes(nil)[1]
	if mistake and file_text:find("%S") then
		local _, line_break_count = file_text:sub(1, mistake.byte_offset):gsub("\n", "")
		return create_unreadable_data_file(doc, ("line %d: %s"):format(line_break_count + 1, mistake.error_message))
	end
	local top_level = doc.get_container_content(data_languages.WHOLE, "")
	local top_node = top_level.entry(1)
	if not top_node then
		return file_text:find("%S") and create_unreadable_data_file(doc, "the file has no record") or file
	end
	if top_level.count > 1 then return create_unreadable_data_file(doc, "the file has several documents") end
	if top_node.node_type ~= "record" then return create_unreadable_data_file(doc, "the file isn't a record") end

	local function collect(record_node, record_path)
		--: is(record_node, DataFileNode); is(record_path, List(String))
		--: returns()
		containers[entry_states.entry_key_from_path(record_path)] = { record_container_content = doc.get_container_content(record_node.value_from, record_node.key), record_container_node = record_node }
		local children = group_nodes_by_name(list_child_nodes(doc, record_node))
		for _, name in ipairs(children.ordered_node_names) do
			local path, same_name_nodes = { unpack(record_path) }, children.nodes_by_name[name] or {} --: is(path, List(String))
			path[#path + 1] = name
			local node = same_name_nodes[1]
			if name == "<<" and not format.has_only_text_values then unreadable[#unreadable + 1] = { unreadable_entry_path = record_path, unreadable_entry_reason = "the record has a YAML merge key" }
			elseif node and #same_name_nodes == 1 and node.node_type == "record" and (node.uses or 0) == 0 then collect(node, path)
			else
				local value, unreadable_reason = read_named_value(format, doc, same_name_nodes)
				if value == nil or not node then unreadable[#unreadable + 1] = { unreadable_entry_path = path, unreadable_entry_reason = unreadable_reason or "" }
				else
					readable[#readable + 1] = { data_file_entry_path = path, data_file_entry_value = value }
					nodes[entry_states.entry_key_from_path(path)] = { located_data_file_node = node, located_node_path = path, located_node_value = value }
				end
			end
		end
	end
	collect(top_node, {})
	return file
end

function M.read_data_file_entries(data_file_format, file_text)
	--: is(data_file_format, DataFileFormat); is(file_text, String)
	--: returns(DataFileEntries)
	return parse_data_file(data_file_format, file_text).data_file_entries
end

-- Writing ------------------------------------------------------------------------------------------

local function source_from_number(format, number)
	--: is(format, DataFileFormat); is(number, Number)
	--: returns(Optional(String))
	if number ~= number then return nil end
	if number == math.huge or number == -math.huge then return format.infinity_text and (number < 0 and "-" or "") .. format.infinity_text or nil end
	for _, text in ipairs({ ("%.15g"):format(number), ("%.16g"):format(number), ("%.17g"):format(number) }) do
		if tonumber(text) == number then
			-- Without a fraction or an exponent it would be read as an integer.
			if text:find("^%-?%d+$") then return text .. ".0" end
			return (text:gsub("^(%-?%d+)e", "%1.0e"))
		end
	end
	return nil
end

local function source_from_value(format, value)
	--: is(format, DataFileFormat); is(value, DeclaredValue)
	--: returns(String, Nil)
	--: returns(Nil, String)
	if type(value) == "table" and value.discriminator == "null" then
		if not format.null_source then return nil, "this format has no null" end
		return format.null_source, nil
	end
	if format.has_only_text_values then
		if type(value) ~= "string" then return nil, "this format only has text values" end
		return value, nil
	end
	if type(value) == "string" then
		if not json.is_utf8(value) then return nil, "the text isn't UTF-8" end
		return edit_parts.quoted(value), nil
	elseif type(value) == "number" then
		local source = source_from_number(format, value)
		if not source then return nil, "this format can't represent the number" end
		return source, nil
	elseif type(value) == "boolean" then return value and "true" or "false", nil
	elseif value.discriminator == "integer" then return value.decimal_integer_text, nil
	elseif value.discriminator == "date time" then
		if not format.has_date_times then return nil, "this format has no dates" end
		return value.declared_date_time_text, nil
	end
	local parts = {} --: is(parts, List(String))
	if value.discriminator == "declared list" then
		for i, item in ipairs(value.declared_list_items) do
			local source, impossible_reason = source_from_value(format, item)
			if not source then return nil, impossible_reason end
			parts[i] = source
		end
		return "[" .. table.concat(parts, ", ") .. "]", nil
	end
	local names = {} --: is(names, List(String))
	for name in pairs(value.declared_record_fields) do names[#names + 1] = name end
	table.sort(names)
	for i, name in ipairs(names) do
		local source, impossible_reason = source_from_value(format, value.declared_record_fields[name] or "")
		if not source then return nil, impossible_reason end
		local written_name = format.is_record_written_as_in_toml and name:find("^[%w_%-]+$") and name or edit_parts.quoted(name)
		parts[i] = written_name .. format.record_name_separator .. source
	end
	if format.is_record_written_as_in_toml and #parts > 0 then return "{ " .. table.concat(parts, ", ") .. " }", nil end
	return "{" .. table.concat(parts, ", ") .. "}", nil
end

-- The value as the format writes it within a list. Returns nil and the reason if the format can't say it.
function M.write_declared_value(data_file_format, value)
	--: is(data_file_format, DataFileFormat); is(value, DeclaredValue)
	--: returns(String, Nil)
	--: returns(Nil, String)
	return source_from_value(data_file_format, value)
end

-- Reads what write_declared_value() returned for JSON. Returns nil if it isn't exactly one value.
function M.read_declared_json_value(json_data_file_format, value_text)
	--: is(json_data_file_format, DataFileFormat); is(value_text, String)
	--: returns(Optional(DeclaredValue))
	local entries = parse_data_file(json_data_file_format, '{"value": [' .. value_text .. "]}").data_file_entries
	local entry = entries.readable_data_file_entries[1]
	if not entry or #entries.readable_data_file_entries > 1 or #entries.unreadable_data_file_entries > 0 then return nil end
	local list = entry.data_file_entry_value
	if type(list) ~= "table" then return nil end
	if list.discriminator == "declared list" and #list.declared_list_items == 1 then return list.declared_list_items[1] else return nil end
end

-- Sets the value at entry_path below the record with these fields, whose own path has first_name_index - 1 names. Creates the records on the way.
function M.set_nested_record_field(fields, entry_path, first_name_index, value)
	--: is(fields, Map(String, DeclaredValue)); is(entry_path, List(String)); is(first_name_index, Number); is(value, DeclaredValue)
	--: returns()
	local name = entry_path[first_name_index] or ""
	if first_name_index >= #entry_path then
		fields[name] = value
		return
	end
	local inner_record = fields[name]
	local inner_fields = type(inner_record) == "table" and inner_record.discriminator == "declared record" and inner_record.declared_record_fields or {} --: is(inner_fields, Map(String, DeclaredValue))
	M.set_nested_record_field(inner_fields, entry_path, first_name_index + 1, value)
	fields[name] = { discriminator = "declared record", declared_record_fields = inner_fields }
end

local function apply_edit(file_text, edit)
	--: is(file_text, String); is(edit, data_languages.Edit)
	--: returns(Optional(String))
	return edit_parts.apply_parts(file_text, edit.parts)
end

local function copy_keys(map)
	--: is(map, Map(String, T))
	--: returns(Set(String))
	local keys = {} --: is(keys, Set(String))
	for key in pairs(map) do keys[key] = true end
	return keys
end

local function canonical_text_from_optional_value(value)
	--: is(value, Optional(DeclaredValue))
	--: returns(String)
	return value == nil and "" or entry_states.canonical_text_from_declared_value(value)
end

local EDIT_FAILED = "the file's format doesn't allow this change"

-- Changes single items of lists and fields of records, each in the text as the change before left it.
--: DataFileEditor = { edited_format = DataFileFormat, data_file_text_with_edits = String, edited_doc = Doc }
--: NodeLocator = Function({}, { Optional(DataFileNode) })

local function create_editor(format, file_text)
	--: is(format, DataFileFormat); is(file_text, String)
	--: returns(DataFileEditor)
	return { edited_format = format, data_file_text_with_edits = file_text, edited_doc = data_languages.read_text(format.data_file_language, file_text) }
end
local function set_editor_text(editor, file_text)
	--: is(editor, DataFileEditor); is(file_text, String)
	--: returns()
	editor.data_file_text_with_edits, editor.edited_doc = file_text, data_languages.read_text(editor.edited_format.data_file_language, file_text)
end
local function apply_editor_edit(editor, edit, edit_error)
	--: is(editor, DataFileEditor); is(edit, Optional(data_languages.Edit)); is(edit_error, Optional(String))
	--: returns(True, Nil)
	--: returns(Nil, String)
	local new_text = edit and apply_edit(editor.data_file_text_with_edits, edit)
	if not new_text then return nil, edit_error or EDIT_FAILED end
	set_editor_text(editor, new_text)
	return true, nil
end

-- Those with this name, or all if item_name is nil.
local function list_named_nodes(editor, locate_holder, item_name)
	--: is(editor, DataFileEditor); is(locate_holder, NodeLocator); is(item_name, Optional(String))
	--: returns(List(DataFileNode))
	local holder_node, named_nodes = locate_holder(), {} --: is(named_nodes, List(DataFileNode))
	if not holder_node then return named_nodes end
	for _, node in ipairs(list_child_nodes(editor.edited_doc, holder_node)) do if not item_name or node.name == item_name then named_nodes[#named_nodes + 1] = node end end
	return named_nodes
end

local change_items, change_fields

-- locate_node: finds the node, which has old_value now.
local function change_value(editor, locate_node, old_value, new_value)
	--: is(editor, DataFileEditor); is(locate_node, NodeLocator); is(old_value, DeclaredValue); is(new_value, DeclaredValue)
	--: returns(True, Nil)
	--: returns(Nil, String)
	if canonical_text_from_optional_value(old_value) == canonical_text_from_optional_value(new_value) then return true, nil end
	local text_before = editor.data_file_text_with_edits
	if type(old_value) == "table" and type(new_value) == "table" then
		local is_changed = nil --: is(is_changed, Optional(True))
		if old_value.discriminator == "declared list" and new_value.discriminator == "declared list" and not editor.edited_format.has_only_text_values then
			is_changed = change_items(editor, locate_node, nil, old_value.declared_list_items, new_value.declared_list_items)
		elseif old_value.discriminator == "declared record" and new_value.discriminator == "declared record" then
			is_changed = change_fields(editor, locate_node, old_value.declared_record_fields, new_value.declared_record_fields)
		else is_changed = nil end
		if is_changed then return true, nil end
		set_editor_text(editor, text_before)
	end
	local node = locate_node()
	local source, impossible_reason = source_from_value(editor.edited_format, new_value)
	if not source then return nil, impossible_reason end
	if not node then return nil, EDIT_FAILED end
	return apply_editor_edit(editor, editor.edited_doc.set(node, source))
end

-- An empty record with this name as a data language adds it.
local function create_empty_record_entry(format, name)
	--: is(format, DataFileFormat); is(name, String)
	--: returns(data_languages.New, Nil)
	--: returns(Nil, String)
	local write_empty_record = format.write_empty_record
	if not write_empty_record then return nil, EDIT_FAILED end
	local pieces, piece_error = format.data_file_language.pieces(write_empty_record(name), true)
	local piece = pieces and pieces[1]
	if not piece then return nil, piece_error or EDIT_FAILED end
	return { name = name, source = piece.source, allows_repeated_name = true }, nil
end

-- Changes old_items into new_items. Items that both have stay untouched, with their comments and their place among other names.
-- locate_holder: finds the list, or the record in which item_name occurs once for each item.
function change_items(editor, locate_holder, item_name, old_items, new_items)
	--: is(editor, DataFileEditor); is(locate_holder, NodeLocator); is(item_name, Optional(String)); is(old_items, List(DeclaredValue)); is(new_items, List(DeclaredValue))
	--: returns(True, Nil)
	--: returns(Nil, String)
	local format, old_texts, new_texts = editor.edited_format, {}, {} --: is(old_texts, List(String)); is(new_texts, List(String))
	for i, item in ipairs(old_items) do old_texts[i] = entry_states.canonical_text_from_declared_value(item) end
	for i, item in ipairs(new_items) do new_texts[i] = entry_states.canonical_text_from_declared_value(item) end
	local new_index_by_old_index = document_diff.map_unchanged_items(old_texts, new_texts)
	local function create_item_locator(item_index)
		--: is(item_index, Number)
		--: returns(NodeLocator)
		return function() return list_named_nodes(editor, locate_holder, item_name)[item_index] end
	end

	-- The items after old_index and up to old_end, and the same for the new ones, are between two that stay.
	local function change_section(old_index, old_end, new_index, new_end)
		--: is(old_index, Number); is(old_end, Number); is(new_index, Number); is(new_end, Number)
		--: returns(True, Nil)
		--: returns(Nil, String)
		local pair_count = math.min(old_end - old_index, new_end - new_index)
		local added_entries, added_records = {}, {} --: is(added_entries, List(data_languages.New)); is(added_records, List(targets.DeclaredRecord))
		for i = new_index + pair_count + 1, new_end do
			local item, added_entry = new_items[i], nil --: is(added_entry, Optional(data_languages.New))
			if item == nil then continue end
			if item_name and type(item) == "table" and item.discriminator == "declared record" then
				local record_entry, record_error = create_empty_record_entry(format, item_name)
				if not record_entry then return nil, record_error end
				added_records[#added_records + 1], added_entry = item, record_entry
			else
				local source, impossible_reason = source_from_value(format, item)
				if not source then return nil, impossible_reason end
				added_entry = { name = item_name, source = source, allows_repeated_name = item_name and true or nil }
			end
			added_entries[#added_entries + 1] = added_entry
		end
		if #added_entries > 0 then
			local holder_node, item_nodes = locate_holder(), list_named_nodes(editor, locate_holder, item_name)
			if not holder_node then return nil, EDIT_FAILED end
			local content = editor.edited_doc.get_container_content(holder_node.value_from, holder_node.key)
			local preceding_node, following_node, preceding_count = item_nodes[old_index + pair_count], item_nodes[old_index + pair_count + 1], content.count
			if preceding_node then preceding_count = preceding_node.index elseif following_node then preceding_count = following_node.index - 1 end
			local is_added, add_error = apply_editor_edit(editor, editor.edited_doc.add(content.at, content.key, preceding_count, added_entries))
			if not is_added then return nil, add_error end
			for i, record in ipairs(added_records) do
				local is_filled, fill_error = change_fields(editor, create_item_locator(old_index + pair_count + i), {}, record.declared_record_fields)
				if not is_filled then return nil, fill_error end
			end
		elseif old_end - old_index > pair_count then
			-- One by one, as the editor of INI files takes away the empty lines before the last section only if that is the last one before the edit.
			for i = old_end, old_index + pair_count + 1, -1 do
				local is_removed, remove_error = apply_editor_edit(editor, editor.edited_doc.remove({ create_item_locator(i)() }))
				if not is_removed then return nil, remove_error end
			end
		end
		for i = pair_count, 1, -1 do
			local old_item, new_item = old_items[old_index + i], new_items[new_index + i]
			if old_item == nil or new_item == nil then return nil, EDIT_FAILED end
			local is_changed, change_error = change_value(editor, create_item_locator(old_index + i), old_item, new_item)
			if not is_changed then return nil, change_error end
		end
		return true, nil
	end
	-- From the last to the first, so that the index of an item that is still to be changed stays the same.
	local old_end, new_end = #old_items, #new_items
	for old_index = #old_items, 0, -1 do
		local new_index = old_index == 0 and 0 or new_index_by_old_index[old_index]
		if not new_index then continue end
		local is_changed, change_error = change_section(old_index, old_end, new_index, new_end)
		if not is_changed then return nil, change_error end
		old_end, new_end = old_index - 1, new_index - 1
	end
	return true, nil
end

-- What a name has, as one item for each time that it occurs.
local function list_occurrences(value)
	--: is(value, Optional(DeclaredValue))
	--: returns(List(DeclaredValue))
	if value == nil then return {} end
	if type(value) == "table" and value.discriminator == "declared list" then return value.declared_list_items end
	return { value }
end

-- Changes what a name has in a record of a format in which names can occur several times. nil: it doesn't occur.
local function change_named_value(editor, locate_record, name, old_value, new_value)
	--: is(editor, DataFileEditor); is(locate_record, NodeLocator); is(name, String); is(old_value, Optional(DeclaredValue)); is(new_value, Optional(DeclaredValue))
	--: returns(True, Nil)
	--: returns(Nil, String)
	local old_items, new_items, text_before = list_occurrences(old_value), list_occurrences(new_value), editor.data_file_text_with_edits
	if new_value ~= nil and #new_items == 0 then return nil, "this format can't tell an empty list from an entry that isn't there" end
	local is_changed = change_items(editor, locate_record, name, old_items, new_items)
	if is_changed then return true, nil end
	set_editor_text(editor, text_before)
	local is_removed, remove_error = change_items(editor, locate_record, name, old_items, {})
	if not is_removed then return nil, remove_error end
	return change_items(editor, locate_record, name, {}, new_items)
end

function change_fields(editor, locate_record, old_fields, new_fields)
	--: is(editor, DataFileEditor); is(locate_record, NodeLocator); is(old_fields, Map(String, DeclaredValue)); is(new_fields, Map(String, DeclaredValue))
	--: returns(True, Nil)
	--: returns(Nil, String)
	local names, is_listed = {}, {} --: is(names, List(String)); is(is_listed, Set(String))
	for _, fields in ipairs({ old_fields, new_fields }) do
		for name in pairs(fields) do
			if not is_listed[name] then is_listed[name], names[#names + 1] = true, name end
		end
	end
	-- Values come before records, as what follows a section in an INI file belongs to it.
	local function holds_records(name)
		--: is(name, String)
		--: returns(Boolean)
		local first_item = list_occurrences(new_fields[name])[1]
		return type(first_item) == "table" and first_item.discriminator == "declared record"
	end
	table.sort(names, function(a, b)
		local a_holds_records, b_holds_records = holds_records(a), holds_records(b)
		if a_holds_records ~= b_holds_records then return b_holds_records end
		return a < b
	end)
	for _, name in ipairs(names) do
		local old_value, new_value = old_fields[name], new_fields[name]
		if canonical_text_from_optional_value(old_value) == canonical_text_from_optional_value(new_value) then continue end
		if editor.edited_format.has_only_text_values then
			local is_changed, change_error = change_named_value(editor, locate_record, name, old_value, new_value)
			if not is_changed then return nil, change_error end
			continue
		end
		local function locate_field() return list_named_nodes(editor, locate_record, name)[1] end --: is(locate_field, NodeLocator)
		if old_value ~= nil and new_value ~= nil then
			local is_changed, change_error = change_value(editor, locate_field, old_value, new_value)
			if not is_changed then return nil, change_error end
		elseif new_value ~= nil then
			local record_node, source, impossible_reason = locate_record(), source_from_value(editor.edited_format, new_value)
			if not source then return nil, impossible_reason end
			if not record_node then return nil, EDIT_FAILED end
			local content = editor.edited_doc.get_container_content(record_node.value_from, record_node.key)
			local is_added, add_error = apply_editor_edit(editor, editor.edited_doc.add(content.at, content.key, content.count, { { name = name, source = source } }))
			if not is_added then return nil, add_error end
		else
			local is_removed, remove_error = apply_editor_edit(editor, editor.edited_doc.remove({ locate_field() }))
			if not is_removed then return nil, remove_error end
		end
	end
	return true, nil
end

-- Makes the changes in a format in which names can occur several times, one after the other.
local function change_entries_of_text_format(format, file_text, entry_changes)
	--: is(format, DataFileFormat); is(file_text, String); is(entry_changes, List(DataFileEntryChange))
	--: returns(String, Nil)
	--: returns(Nil, String)
	local editor = create_editor(format, file_text)
	local function create_record_locator(record_path)
		--: is(record_path, List(String))
		--: returns(NodeLocator)
		return function()
			local node = editor.edited_doc.get_container_content(data_languages.WHOLE, "").entry(1)
			for _, name in ipairs(record_path) do
				local found_node = nil --: is(found_node, Optional(DataFileNode))
				for _, child_node in ipairs(node and list_child_nodes(editor.edited_doc, node) or {}) do if child_node.name == name and child_node.node_type == "record" then found_node = found_node or child_node end end
				node = found_node
			end
			return node
		end
	end
	local ordered_changes = {} --: is(ordered_changes, List(DataFileEntryChange))
	for _, change in ipairs(entry_changes) do if change.new_entry_value == nil then ordered_changes[#ordered_changes + 1] = change end end
	-- Entries outside of a section come first, as what follows a section belongs to it.
	for _, is_outside in ipairs({ true, false }) do
		for _, change in ipairs(entry_changes) do if change.new_entry_value ~= nil and (#change.edited_entry_path == 1) == is_outside then ordered_changes[#ordered_changes + 1] = change end end
	end
	for _, change in ipairs(ordered_changes) do
		local path, new_value = change.edited_entry_path, change.new_entry_value
		local record_path = {} --: is(record_path, List(String))
		for i = 1, #path - 1 do
			local locate_outer_record, name = create_record_locator({ unpack(record_path) }), path[i] or ""
			record_path[i] = name
			if create_record_locator(record_path)() or new_value == nil then continue end
			local record_entry, record_error = create_empty_record_entry(format, name)
			if not record_entry then return nil, record_error end
			local outer_node = locate_outer_record()
			if not outer_node then return nil, EDIT_FAILED end
			local content = editor.edited_doc.get_container_content(outer_node.value_from, outer_node.key)
			local is_added, add_error = apply_editor_edit(editor, editor.edited_doc.add(content.at, content.key, content.count, { record_entry }))
			if not is_added then return nil, add_error end
		end
		local locate_record, name, old_value = create_record_locator(record_path), path[#path] or "", nil --: is(old_value, Optional(DeclaredValue))
		local same_name_nodes = list_named_nodes(editor, locate_record, name)
		if #same_name_nodes > 0 then
			local read_old_value, unreadable_reason = read_named_value(format, editor.edited_doc, same_name_nodes)
			if read_old_value == nil then return nil, unreadable_reason end
			old_value = read_old_value
		end
		local is_changed, change_error = change_named_value(editor, locate_record, name, old_value, new_value)
		if not is_changed then return nil, change_error end
	end
	-- Records in which nothing is left.
	for _, change in ipairs(entry_changes) do
		if change.new_entry_value ~= nil then continue end
		for depth = #change.edited_entry_path - 1, 1, -1 do
			local record_node = create_record_locator({ unpack(change.edited_entry_path, 1, depth) })()
			-- size also counts comments.
			if not record_node or editor.edited_doc.get_container_content(record_node.value_from, record_node.key).size > 0 then break end
			local is_removed, remove_error = apply_editor_edit(editor, editor.edited_doc.remove({ record_node }))
			if not is_removed then return nil, remove_error end
		end
	end
	return editor.data_file_text_with_edits, nil
end

-- Makes the changes in a format that tells types apart. Each of them changes something.
local function change_entries_of_typed_format(format, file_text, parsed_file, replaced, removed, added)
	--: is(format, DataFileFormat); is(file_text, String); is(parsed_file, ParsedDataFile)
	--: is(replaced, List(DataFileEntryChange)); is(removed, List(DataFileEntryChange)); is(added, List(DataFileEntryChange))
	--: returns(String, Nil)
	--: returns(Nil, String)
	local text, file = file_text, parsed_file
	local values, list_changes = {}, {} --: is(values, List(data_languages.Value)); is(list_changes, List(DataFileEntryChange))
	for _, change in ipairs(replaced) do
		local found, new_value = file.readable_node_by_entry_key[entry_states.entry_key_from_path(change.edited_entry_path)], change.new_entry_value
		if not found or new_value == nil then return nil, EDIT_FAILED end
		if type(new_value) == "table" and new_value.discriminator == "declared list" then
			list_changes[#list_changes + 1] = change
			continue
		end
		local source, impossible_reason = source_from_value(format, new_value)
		if not source then return nil, impossible_reason end
		values[#values + 1] = { entry = found.located_data_file_node, source = source }
	end
	if #values > 0 then
		local edit, edit_error = file.data_file_doc.set_all(values)
		local edited_text = edit and apply_edit(text, edit)
		if not edited_text then return nil, edit_error or EDIT_FAILED end
		text = edited_text
		file = parse_data_file(format, text)
	end
	if #list_changes > 0 then
		local editor = create_editor(format, text)
		for _, change in ipairs(list_changes) do
			local path, new_value = change.edited_entry_path, change.new_entry_value
			local found = file.readable_node_by_entry_key[entry_states.entry_key_from_path(path)]
			if not found or new_value == nil then return nil, EDIT_FAILED end
			local is_changed, change_error = change_value(editor, function()
				local node = editor.edited_doc.get_container_content(data_languages.WHOLE, "").entry(1)
				for _, name in ipairs(path) do
					local found_node = nil --: is(found_node, Optional(DataFileNode))
					for _, child_node in ipairs(node and list_child_nodes(editor.edited_doc, node) or {}) do if child_node.name == name then found_node = child_node end end
					node = found_node
				end
				return node
			end, found.located_node_value, new_value)
			if not is_changed then return nil, change_error end
		end
		text = editor.data_file_text_with_edits
		file = parse_data_file(format, text)
	end

	if #removed > 0 then
		local removed_counts, removed_nodes = {}, {} --: is(removed_counts, Map(String, Number)); is(removed_nodes, Map(String, DataFileNode))
		for _, change in ipairs(removed) do
			local path = { unpack(change.edited_entry_path) } --: is(path, List(String))
			local found = file.readable_node_by_entry_key[entry_states.entry_key_from_path(path)]
			local node = found and found.located_data_file_node
			while node do
				removed_nodes[entry_states.entry_key_from_path(path)] = node
				path[#path] = nil
				local record_key = entry_states.entry_key_from_path(path)
				local container, removed_count = file.record_by_entry_key[record_key], (removed_counts[record_key] or 0) + 1
				removed_counts[record_key] = removed_count
				-- size also counts comments.
				if #path == 0 or not container or container.record_container_content.size > removed_count then break end
				node = container.record_container_node
			end
		end
		local nodes = {} --: is(nodes, List(DataFileNode))
		for _, node in pairs(removed_nodes) do nodes[#nodes + 1] = node end
		table.sort(nodes, function(a, b) return a.start_byte < b.start_byte end)
		local edit, edit_error = file.data_file_doc.remove(nodes)
		local edited_text = edit and apply_edit(text, edit)
		if not edited_text then return nil, edit_error or EDIT_FAILED end
		text = edited_text
		file = parse_data_file(format, text)
	end

	if #added > 0 then
		if not text:find("%S") and not file.record_by_entry_key[""] then
			text = "{}\n"
			file = parse_data_file(format, text)
		end
		-- By the innermost record that exists: first the values in it, then the records that have to be made for the others.
		local function add_to_records(is_adding_records)
			--: is(is_adding_records, Boolean)
			--: returns(True, Nil)
			--: returns(Nil, String)
			local new_by_container, container_keys, new_records = {}, {}, {}
			--: is(new_by_container, Map(String, List(data_languages.New))); is(container_keys, List(String)); is(new_records, Map(String, Map(String, DeclaredValue)))
			for _, change in ipairs(added) do
				local path, new_value = change.edited_entry_path, change.new_entry_value
				local depth, container_path = #path - 1, { unpack(path, 1, #path - 1) } --: is(container_path, List(String))
				while depth > 0 and not file.record_by_entry_key[entry_states.entry_key_from_path(container_path)] do
					container_path[depth] = nil
					depth = depth - 1
				end
				if new_value == nil or file.readable_node_by_entry_key[entry_states.entry_key_from_path(path)] or (depth < #path - 1) ~= is_adding_records then continue end
				local container_key, name = entry_states.entry_key_from_path(container_path), path[depth + 1] or ""
				if not new_by_container[container_key] then container_keys[#container_keys + 1] = container_key end
				if not is_adding_records then
					local source, impossible_reason = source_from_value(format, new_value)
					if not source then return nil, impossible_reason end
					local new_entry = { name = name, source = source } --: is(new_entry, data_languages.New)
					append_to_list(new_by_container, container_key, new_entry)
				else
					local record_key = container_key .. entry_states.entry_key_from_path({ name })
					if not new_records[record_key] then
						-- The source is filled in below, when all fields are known.
						local new_entry = { name = name, source = "" } --: is(new_entry, data_languages.New)
						append_to_list(new_by_container, container_key, new_entry)
					end
					local fields = new_records[record_key] or {}
					M.set_nested_record_field(fields, path, depth + 2, new_value)
					new_records[record_key] = fields
				end
			end
			if #container_keys == 0 then return true, nil end
			local places = {} --: is(places, List(data_languages.Place))
			for i, container_key in ipairs(container_keys) do
				local container, new_entries = file.record_by_entry_key[container_key], new_by_container[container_key] or {}
				if not container then return nil, EDIT_FAILED end
				if is_adding_records then
					for _, new_entry in ipairs(new_entries) do
						local record = { discriminator = "declared record", declared_record_fields = new_records[container_key .. entry_states.entry_key_from_path({ new_entry.name or "" })] or {} } --: is(record, targets.DeclaredRecord)
						local source, impossible_reason = source_from_value(format, record)
						if not source then return nil, impossible_reason end
						new_entry.source = source
					end
				end
				local content = container.record_container_content
				places[i] = { at = content.at, key = content.key, after = content.count, new = new_entries }
			end
			local edit, edit_error = file.data_file_doc.add_all(places)
			local edited_text = edit and apply_edit(text, edit)
			if not edited_text then return nil, edit_error or EDIT_FAILED end
			text = edited_text
			file = parse_data_file(format, text)
			return true, nil
		end
		local has_values, value_error = add_to_records(false)
		if not has_values then return nil, value_error end
		local has_records, record_error = add_to_records(true)
		if not has_records then return nil, record_error end
	end
	return text, nil
end

-- What the file says, by entry key. A record in a format in which names can occur several times is its entries, as it's read.
local function add_expected_texts(format, expected, paths, entry_path, value)
	--: is(format, DataFileFormat); is(expected, Map(String, String)); is(paths, Map(String, List(String))); is(entry_path, List(String)); is(value, DeclaredValue)
	--: returns()
	local single_value = format.has_only_text_values and #list_occurrences(value) == 1 and list_occurrences(value)[1] or nil
	if type(single_value) == "table" and single_value.discriminator == "declared record" then
		for name, field_value in pairs(single_value.declared_record_fields) do
			local field_path = { unpack(entry_path) } --: is(field_path, List(String))
			field_path[#field_path + 1] = name
			add_expected_texts(format, expected, paths, field_path, field_value)
		end
		return
	end
	local entry_key = entry_states.entry_key_from_path(entry_path)
	expected[entry_key], paths[entry_key] = entry_states.canonical_text_from_declared_value(value), entry_path
end

-- Returns the text with exactly these changes, or nil and the reason why it can't have them. Removing an entry also removes the records that only it was in.
-- In a format in which names can occur several times, a list with one item is the same as the item, and removing or replacing a path with a record below it replaces that record.
-- The result is read again and compared with what it has to say, so a mistake of an editor can't reach a file.
function M.edit_data_file_entries(data_file_format, file_text, entry_changes)
	--: is(data_file_format, DataFileFormat); is(file_text, String); is(entry_changes, List(DataFileEntryChange))
	--: returns(String, Nil)
	--: returns(Nil, String)
	local format, file = data_file_format, parse_data_file(data_file_format, file_text)
	local expected, readable_paths, unreadable_texts, unreadable_paths = {}, {}, {}, entry_states.create_entry_path_set()
	--: is(expected, Map(String, String)); is(readable_paths, Map(String, List(String))); is(unreadable_texts, Map(String, String))
	for _, entry in ipairs(file.data_file_entries.readable_data_file_entries) do add_expected_texts(format, expected, readable_paths, entry.data_file_entry_path, entry.data_file_entry_value) end
	for _, entry in ipairs(file.data_file_entries.unreadable_data_file_entries) do
		entry_states.add_entry_path(unreadable_paths, entry.unreadable_entry_path)
		unreadable_texts[entry_states.entry_key_from_path(entry.unreadable_entry_path)] = entry.unreadable_entry_reason
	end
	local replaced, removed, added = {}, {}, {}
	--: is(replaced, List(DataFileEntryChange)); is(removed, List(DataFileEntryChange)); is(added, List(DataFileEntryChange))
	for _, change in ipairs(entry_changes) do
		local key, new_value, path = entry_states.entry_key_from_path(change.edited_entry_path), change.new_entry_value, change.edited_entry_path
		if new_value ~= nil and format.has_only_text_values then new_value = entry_states.unwrap_single_items(new_value) end
		if #path == 0 then return nil, EDIT_FAILED end
		if entry_states.has_same_ancestor_or_descendant(unreadable_paths, path) then return nil, key .. " can't be read, so it can't be changed" end
		if new_value == nil then
			if readable_paths[key] then removed[#removed + 1] = change end
		else
			if not readable_paths[key] then added[#added + 1] = change elseif expected[key] ~= entry_states.canonical_text_from_declared_value(new_value) then replaced[#replaced + 1] = change end
		end
		if format.has_only_text_values then
			for other_key in pairs(copy_keys(readable_paths)) do if other_key:sub(1, #key + 1) == key .. "/" then readable_paths[other_key], expected[other_key] = nil, nil end end
		end
		readable_paths[key], expected[key] = nil, nil
		if new_value ~= nil then add_expected_texts(format, expected, readable_paths, path, new_value) end
	end
	local remaining_paths = entry_states.create_entry_path_set()
	for _, path in pairs(readable_paths) do entry_states.add_entry_path(remaining_paths, path) end
	for key, path in pairs(readable_paths) do if entry_states.has_ancestor_or_descendant(remaining_paths, path) then return nil, key .. " can't be both a value and a record" end end

	local new_text, edit_error = nil, nil --: is(new_text, Optional(String)); is(edit_error, Optional(String))
	if format.has_only_text_values then new_text, edit_error = change_entries_of_text_format(format, file_text, entry_changes)
	else
		new_text, edit_error = change_entries_of_typed_format(format, file_text, file, replaced, removed, added)
		-- The editor of YAML doesn't replace a list that has comments with a single value.
		if not new_text and #entry_changes == 1 and #replaced == 1 then new_text, edit_error = change_entries_of_typed_format(format, file_text, file, {}, replaced, replaced) end
	end
	if not new_text then return nil, edit_error or EDIT_FAILED end
	local new_entries = M.read_data_file_entries(format, new_text)
	for _, entry in ipairs(new_entries.readable_data_file_entries) do
		local key = entry_states.entry_key_from_path(entry.data_file_entry_path)
		if expected[key] ~= entry_states.canonical_text_from_declared_value(entry.data_file_entry_value) then return nil, EDIT_FAILED end
		expected[key] = nil
	end
	for _, entry in ipairs(new_entries.unreadable_data_file_entries) do
		local key = entry_states.entry_key_from_path(entry.unreadable_entry_path)
		if unreadable_texts[key] ~= entry.unreadable_entry_reason then return nil, EDIT_FAILED end
		unreadable_texts[key] = nil
	end
	if next(expected) ~= nil or next(unreadable_texts) ~= nil then return nil, EDIT_FAILED end
	return new_text, nil
end

return M

-- Reads the entries of a data file, such as TOML, INI, JSON or YAML, and changes single entries in its text. Every other byte stays: comments, order and formatting.
-- An entry is a value that isn't a record, with the names of the records around it. A list is one value.
--
-- What can't be read without doubt is reported as unreadable, and an edit that would touch it fails:
--   a file with a syntax error, several documents in one file, or text that isn't UTF-8
--   a name that occurs several times, as in a systemd unit
--   null and nan, which a DeclaredValue can't have, and an integer that isn't decimal and is over 2^53
--   YAML tags and aliases, a value that an alias refers to, and a record with a merge key ("<<"), as its other entries come from elsewhere
local entry_states = require("declared_state.declared_entry_state")
local data_languages = require("data.language")
local edit_parts = require("data.edit_parts")
local json = require("web.json")
local targets = require("declared_state.declared_state_target")

local M = {}

--: local DeclaredValue = targets.DeclaredValue
--: local DataFileNode = data_languages.Entry
--: local Doc = data_languages.Doc

-- has_only_text_values: the format doesn't tell numbers from text, as INI. Every value is a String then.
-- record_name_separator: what stands between a name and a value within braces. infinity_text: nil if the format has no infinity. has_date_times: whether a date and time is a type of its own.
--: DataFileFormat = { data_file_language = data_languages.Language, has_only_text_values = Boolean, record_name_separator = String, infinity_text = Optional(String), has_date_times = Boolean }
--: DataFileEntry = { data_file_entry_path = List(String), data_file_entry_value = DeclaredValue }
--: DataFileEntries = { readable_data_file_entries = List(DataFileEntry), unreadable_data_file_entries = List(targets.UnreadableTargetEntry) }
-- new_entry_value: nil removes the entry.
--: DataFileEntryChange = { edited_entry_path = List(String), new_entry_value = Optional(DeclaredValue) }

-- language_format_id: of data.languages. Returns nil for a format that holds no single record, such as JSON Lines.
function M.find_data_file_format(language_format_id, data_language)
	--: is(language_format_id, String); is(data_language, data_languages.Language)
	--: returns(Optional(DataFileFormat))
	if language_format_id == "toml" then return { data_file_language = data_language, has_only_text_values = false, record_name_separator = " = ", infinity_text = "inf", has_date_times = true } end
	if language_format_id == "yaml" then return { data_file_language = data_language, has_only_text_values = false, record_name_separator = ": ", infinity_text = ".inf", has_date_times = false } end
	if language_format_id == "json" or language_format_id == "jsonc" then return { data_file_language = data_language, has_only_text_values = false, record_name_separator = ": ", infinity_text = nil, has_date_times = false } end
	if language_format_id == "ini" or language_format_id == "desktop" or language_format_id == "unit" or language_format_id == "properties" or language_format_id == "env" then
		return { data_file_language = data_language, has_only_text_values = true, record_name_separator = "=", infinity_text = nil, has_date_times = false }
	end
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

local function read_value(format, doc, node)
	--: is(format, DataFileFormat); is(doc, Doc); is(node, DataFileNode)
	--: returns(DeclaredValue, Nil)
	--: returns(Nil, String)
	if (node.uses or 0) > 0 then return nil, "other places in the file refer to this value" end
	local source = doc.get_text_range(node.value_from, node.value_to)
	if not format.has_only_text_values and source:sub(1, 1) == "!" then return nil, "the value has a YAML tag" end
	if node.node_type == "list" then
		local items = {} --: is(items, List(DeclaredValue))
		for i, item_node in ipairs(data_languages.entries(doc.get_container_content(node.value_from, node.key))) do
			local item, unreadable_reason = read_value(format, doc, item_node)
			if item == nil then return nil, unreadable_reason end
			items[i] = item
		end
		return { discriminator = "declared list", declared_list_items = items }, nil
	elseif node.node_type == "record" then
		local fields = {} --: is(fields, Map(String, DeclaredValue))
		for _, field_node in ipairs(data_languages.entries(doc.get_container_content(node.value_from, node.key))) do
			local name = field_node.name or ""
			if fields[name] ~= nil then return nil, "a name occurs several times" end
			if name == "<<" then return nil, "the record has a YAML merge key" end
			local field_value, unreadable_reason = read_value(format, doc, field_node)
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
	elseif node.node_type == "nothing" then return nil, "the entry has no value"
	elseif node.node_type == "same" then return nil, "the value is a YAML alias" end
	return nil, "the value can't be read"
end


--: LocatedDataFileNode = { located_data_file_node = DataFileNode, located_node_path = List(String) }
--: LocatedDataFileRecord = { record_container_content = data_languages.ContainerContent, record_container_node = DataFileNode, record_container_path = List(String) }
-- readable_node_by_entry_key, record_by_entry_key: by entry key. A record that occurs several times, such as an INI section, has its first place here.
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

	-- All nodes of a path, in the order of the file.
	local nodes_by_key, paths_by_key, ordered_keys = {}, {}, {}
	--: is(nodes_by_key, Map(String, List(DataFileNode))); is(paths_by_key, Map(String, List(String))); is(ordered_keys, List(String))
	local function collect(record_node, record_path)
		--: is(record_node, DataFileNode); is(record_path, List(String))
		--: returns()
		local record_key, content = entry_states.entry_key_from_path(record_path), doc.get_container_content(record_node.value_from, record_node.key)
		if not containers[record_key] then containers[record_key] = { record_container_content = content, record_container_node = record_node, record_container_path = record_path } end
		for _, node in ipairs(data_languages.entries(content)) do
			local path = { unpack(record_path) } --: is(path, List(String))
			path[#path + 1] = node.name or ""
			local key = entry_states.entry_key_from_path(path)
			if not nodes_by_key[key] then paths_by_key[key], ordered_keys[#ordered_keys + 1] = path, key end
			append_to_list(nodes_by_key, key, node)
			if node.node_type == "record" and (node.uses or 0) == 0 then collect(node, path) end
		end
	end
	collect(top_node, {})
	for _, key in ipairs(ordered_keys) do
		local path, path_nodes = paths_by_key[key] or {}, nodes_by_key[key] or {}
		local record_count, first_node = 0, path_nodes[1]
		for _, node in ipairs(path_nodes) do if node.node_type == "record" then record_count = record_count + 1 end end
		local function report_unreadable(entry_path, unreadable_reason)
			--: is(entry_path, List(String)); is(unreadable_reason, String)
			--: returns()
			unreadable[#unreadable + 1] = { unreadable_entry_path = entry_path, unreadable_entry_reason = unreadable_reason }
		end
		if path[#path] == "<<" and not format.has_only_text_values then
			local record_path = { unpack(path, 1, #path - 1) } --: is(record_path, List(String))
			report_unreadable(record_path, "the record has a YAML merge key")
		elseif not first_node or record_count > 0 and record_count < #path_nodes or record_count == 0 and #path_nodes > 1 then report_unreadable(path, "the name occurs several times")
		elseif record_count > 0 then
			for _, node in ipairs(path_nodes) do if (node.uses or 0) > 0 then report_unreadable(path, "other places in the file refer to this value") end end
		else
			local value, unreadable_reason = read_value(format, doc, first_node)
			if value == nil then report_unreadable(path, unreadable_reason or "")
			else
				readable[#readable + 1] = { data_file_entry_path = path, data_file_entry_value = value }
				nodes[key] = { located_data_file_node = first_node, located_node_path = path }
			end
		end
	end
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
		parts[i] = edit_parts.quoted(name) .. format.record_name_separator .. source
	end
	return "{" .. table.concat(parts, ", ") .. "}", nil
end

-- Creates the records on the way.
local function set_record_field(fields, entry_path, first_name_index, value)
	--: is(fields, Map(String, DeclaredValue)); is(entry_path, List(String)); is(first_name_index, Number); is(value, DeclaredValue)
	--: returns()
	local name = entry_path[first_name_index] or ""
	if first_name_index >= #entry_path then
		fields[name] = value
		return
	end
	local inner_record = fields[name]
	local inner_fields = type(inner_record) == "table" and inner_record.discriminator == "declared record" and inner_record.declared_record_fields or {} --: is(inner_fields, Map(String, DeclaredValue))
	set_record_field(inner_fields, entry_path, first_name_index + 1, value)
	fields[name] = { discriminator = "declared record", declared_record_fields = inner_fields }
end

local function apply_edit(file_text, edit)
	--: is(file_text, String); is(edit, data_languages.Edit)
	--: returns(Optional(String))
	return edit_parts.apply_parts(file_text, edit.parts)
end

local function describe_state(entries)
	--: is(entries, DataFileEntries)
	--: returns(Map(String, String))
	local texts = {} --: is(texts, Map(String, String))
	for _, entry in ipairs(entries.readable_data_file_entries) do texts[entry_states.entry_key_from_path(entry.data_file_entry_path)] = entry_states.canonical_text_from_declared_value(entry.data_file_entry_value) end
	for _, entry in ipairs(entries.unreadable_data_file_entries) do texts["unreadable " .. entry_states.entry_key_from_path(entry.unreadable_entry_path)] = entry.unreadable_entry_reason end
	return texts
end

local EDIT_FAILED = "the file's format doesn't allow this change"

-- Returns the text with exactly these changes, or nil and the reason why it can't have them. Removing an entry also removes the records that only it was in.
-- The result is read again and compared with what it has to say, so a mistake of an editor can't reach a file.
function M.edit_data_file_entries(data_file_format, file_text, entry_changes)
	--: is(data_file_format, DataFileFormat); is(file_text, String); is(entry_changes, List(DataFileEntryChange))
	--: returns(String, Nil)
	--: returns(Nil, String)
	local format, text = data_file_format, file_text
	local file = parse_data_file(format, text)
	local expected = describe_state(file.data_file_entries)
	local unreadable_paths, remaining_paths = entry_states.create_entry_path_set(), entry_states.create_entry_path_set()
	local readable_paths = {} --: is(readable_paths, Map(String, List(String)))
	for _, entry in ipairs(file.data_file_entries.unreadable_data_file_entries) do entry_states.add_entry_path(unreadable_paths, entry.unreadable_entry_path) end
	for key, node in pairs(file.readable_node_by_entry_key) do readable_paths[key] = node.located_node_path end
	local replaced, removed, added = {}, {}, {}
	--: is(replaced, List(DataFileEntryChange)); is(removed, List(DataFileEntryChange)); is(added, List(DataFileEntryChange))
	for _, change in ipairs(entry_changes) do
		local key, new_value = entry_states.entry_key_from_path(change.edited_entry_path), change.new_entry_value
		if #change.edited_entry_path == 0 then return nil, EDIT_FAILED end
		if entry_states.has_same_ancestor_or_descendant(unreadable_paths, change.edited_entry_path) then return nil, key .. " can't be read, so it can't be changed" end
		if new_value == nil then
			if readable_paths[key] then removed[#removed + 1] = change end
			readable_paths[key], expected[key] = nil, nil
		else
			local new_text = entry_states.canonical_text_from_declared_value(new_value)
			if not readable_paths[key] then added[#added + 1] = change elseif expected[key] ~= new_text then replaced[#replaced + 1] = change end
			readable_paths[key], expected[key] = change.edited_entry_path, new_text
		end
	end
	for _, path in pairs(readable_paths) do entry_states.add_entry_path(remaining_paths, path) end
	for key, path in pairs(readable_paths) do if entry_states.has_ancestor_or_descendant(remaining_paths, path) then return nil, key .. " can't be both a value and a record" end end

	if #replaced > 0 then
		local values = {} --: is(values, List(data_languages.Value))
		for i, change in ipairs(replaced) do
			local found, new_value = file.readable_node_by_entry_key[entry_states.entry_key_from_path(change.edited_entry_path)], change.new_entry_value
			if not found or new_value == nil then return nil, EDIT_FAILED end
			local source, impossible_reason = source_from_value(format, new_value)
			if not source then return nil, impossible_reason end
			values[i] = { entry = found.located_data_file_node, source = source }
		end
		local edit, edit_error = file.data_file_doc.set_all(values)
		local edited_text = edit and apply_edit(text, edit)
		if not edited_text then return nil, edit_error or EDIT_FAILED end
		text = edited_text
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
		if not text:find("%S") and not format.has_only_text_values and not file.record_by_entry_key[""] then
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
					set_record_field(fields, path, depth + 2, new_value)
					new_records[record_key] = fields
				end
			end
			if #container_keys == 0 then return true, nil end
			local places = {} --: is(places, List(data_languages.Place))
			for i, container_key in ipairs(container_keys) do
				local container, new_entries = file.record_by_entry_key[container_key], new_by_container[container_key] or {}
				if not container then return nil, EDIT_FAILED end
				if is_adding_records and not format.has_only_text_values then
					for _, new_entry in ipairs(new_entries) do
						local record = { discriminator = "declared record", declared_record_fields = new_records[container_key .. entry_states.entry_key_from_path({ new_entry.name or "" })] or {} } --: is(record, targets.DeclaredRecord)
						local source, impossible_reason = source_from_value(format, record)
						if not source then return nil, impossible_reason end
						new_entry.source = source
					end
				elseif is_adding_records then
					local sections, section_error = {}, nil --: is(sections, List(data_languages.New)); is(section_error, Optional(String))
					for j, new_entry in ipairs(new_entries) do
						local pieces, piece_error = format.data_file_language.pieces("[" .. (new_entry.name or "") .. "]\n", true)
						local section = pieces and pieces[1]
						if section then sections[j] = section else section_error = piece_error or EDIT_FAILED end
					end
					if section_error then return nil, section_error end
					new_entries = sections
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
		-- A new INI section is still empty, and its values are written like those of the other sections.
		if format.has_only_text_values then
			local has_section_values, section_value_error = add_to_records(false)
			if not has_section_values then return nil, section_value_error end
		end
	end

	local actual = describe_state(file.data_file_entries)
	for key, value_text in pairs(expected) do if actual[key] ~= value_text then return nil, EDIT_FAILED end end
	for key in pairs(actual) do if expected[key] == nil then return nil, EDIT_FAILED end end
	return text, nil
end

return M

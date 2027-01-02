-- Merges versions of the files that say what is declared: entry by entry, and lists item by item.
local data_file_entries = require("declared_state.data_file_entries")
local declaration_layers = require("declared_state.declaration_layers")
local declared_value_merge = require("declared_state.declared_value_merge")
local engines = require("declared_state.declared_state_engine")
local entry_documents = require("declared_state.declared_entry_document")
local entry_states = require("declared_state.declared_entry_state")
local targets = require("declared_state.declared_state_target")
local text_merge = require("documents.text_merge")
local versioned_text_files = require("declared_state.versioned_text_files")

local M = {}

--: local DeclarationVersionConflict = engines.DeclarationVersionConflict
--: local DeclaredEntryDocument = entry_documents.DeclaredEntryDocument
--: local DeclaredEntryDocumentFormats = entry_documents.DeclaredEntryDocumentFormats
--: local EntryPathWithState = entry_states.EntryPathWithState
--: local EntryStateAlternative = entry_documents.EntryStateAlternative
--: local TextFileByPath = versioned_text_files.TextFileByPath
--: local UndecidedEntry = entry_documents.UndecidedEntry
-- "declare alternatives": an entry that both versions changed differently has both states as alternatives afterwards. "keep current state": it keeps that of the current version.
--: DeclarationConflictHandling = OneOf("declare alternatives", "keep current state")
-- merged_declaration_files: a file that is missing here is missing in the merged version.
--: DeclarationMergeResult = { merged_declaration_files = TextFileByPath, declaration_merge_conflicts = List(DeclarationVersionConflict) }
-- merged_declaration_text: nil if the file doesn't exist in the merged version.
--: DeclarationFileMergeResult = { merged_declaration_text = Optional(String), file_merge_conflicts = List(DeclarationVersionConflict) }
--: MergedAlternatives = { merged_entry_alternatives = List(EntryStateAlternative), are_alternatives_in_conflict = Boolean }

-- What a document says about an entry: one alternative if that is decided.
local function get_alternatives(document, entry_key)
	--: is(document, DeclaredEntryDocument); is(entry_key, String)
	--: returns(List(EntryStateAlternative))
	local undecided, stated = document.undecided_entry_by_key[entry_key], document.stated_entry_by_key[entry_key]
	if undecided then return undecided.entry_state_alternatives end
	return { { alternative_entry_state = stated and stated.stated_entry_state } }
end

-- Each alternative once, in an order that depends only on what is in them, so that every computer writes the same.
local function join_alternatives(first_alternatives, second_alternatives)
	--: is(first_alternatives, List(EntryStateAlternative)); is(second_alternatives, List(EntryStateAlternative))
	--: returns(List(EntryStateAlternative))
	local alternative_by_text, texts, joined_alternatives = {}, {}, {} --: is(alternative_by_text, Map(String, EntryStateAlternative)); is(texts, List(String)); is(joined_alternatives, List(EntryStateAlternative))
	for _, alternatives in ipairs({ first_alternatives, second_alternatives }) do
		for _, alternative in ipairs(alternatives) do
			local text = entry_states.canonical_text_from_entry_state(alternative.alternative_entry_state)
			if not alternative_by_text[text] then alternative_by_text[text], texts[#texts + 1] = alternative, text end
		end
	end
	table.sort(texts)
	for i, text in ipairs(texts) do joined_alternatives[i] = alternative_by_text[text] end
	return joined_alternatives
end

local function canonical_text_from_alternatives(alternatives)
	--: is(alternatives, List(EntryStateAlternative))
	--: returns(String)
	local texts = {} --: is(texts, List(String))
	for i, alternative in ipairs(join_alternatives(alternatives, {})) do texts[i] = entry_states.canonical_text_from_entry_state(alternative.alternative_entry_state) end
	return table.concat(texts)
end

-- common_alternatives: nil if it isn't known what the common version says.
local function merge_alternatives(common_alternatives, current_alternatives, other_alternatives, conflict_handling)
	--: is(common_alternatives, Optional(List(EntryStateAlternative))); is(current_alternatives, List(EntryStateAlternative)); is(other_alternatives, List(EntryStateAlternative))
	--: is(conflict_handling, DeclarationConflictHandling)
	--: returns(MergedAlternatives)
	local common_text = common_alternatives and canonical_text_from_alternatives(common_alternatives)
	local current_text, other_text = canonical_text_from_alternatives(current_alternatives), canonical_text_from_alternatives(other_alternatives)
	if current_text == other_text or other_text == common_text then return { merged_entry_alternatives = current_alternatives, are_alternatives_in_conflict = false } end
	if current_text == common_text then return { merged_entry_alternatives = other_alternatives, are_alternatives_in_conflict = false } end
	local common_state = common_alternatives and #common_alternatives == 1 and common_alternatives[1] and common_alternatives[1].alternative_entry_state
	local current_state, other_state = #current_alternatives == 1 and current_alternatives[1] and current_alternatives[1].alternative_entry_state, #other_alternatives == 1 and other_alternatives[1] and other_alternatives[1].alternative_entry_state
	local merged_current, merged_other = current_alternatives, other_alternatives
	if common_state and current_state and other_state and common_state.expected_entry_value ~= nil and current_state.expected_entry_value ~= nil and other_state.expected_entry_value ~= nil then
		local merged = declared_value_merge.merge_declared_values(common_state.expected_entry_value, current_state.expected_entry_value, other_state.expected_entry_value)
		merged_current = { { alternative_entry_state = { expected_entry_value = merged.merged_current_value } } } --: is(merged_current, List(EntryStateAlternative))
		merged_other = { { alternative_entry_state = { expected_entry_value = merged.merged_other_value } } } --: is(merged_other, List(EntryStateAlternative))
		if declared_value_merge.is_completely_merged(merged) then return { merged_entry_alternatives = merged_current, are_alternatives_in_conflict = false } end
	end
	if conflict_handling == "keep current state" then return { merged_entry_alternatives = merged_current, are_alternatives_in_conflict = true } end
	return { merged_entry_alternatives = join_alternatives(merged_current, merged_other), are_alternatives_in_conflict = true }
end

-- The reasons why entries can't be read, by entry key. nil if that concerns all of the document.
local function read_undecidable_reasons(document)
	--: is(document, DeclaredEntryDocument)
	--: returns(Optional(Map(String, String)))
	local reason_by_key = {} --: is(reason_by_key, Map(String, String))
	for _, undecidable in ipairs(document.undecidable_stated_entries) do
		if #undecidable.unreadable_entry_path == 0 then return nil end
		reason_by_key[entry_states.entry_key_from_path(undecidable.unreadable_entry_path)] = undecidable.unreadable_entry_reason
	end
	return reason_by_key
end

-- For a file that can't be read as entries. It gets both texts with the marks that git uses, in an order that is the same on every computer, and can't be read until somebody edits it. The texts aren't
-- merged by line or word, as nothing could tell whether the result says what either of them said.
local function keep_both_texts(file_path, current_text, other_text, conflict_handling)
	--: is(file_path, String); is(current_text, Optional(String)); is(other_text, Optional(String)); is(conflict_handling, DeclarationConflictHandling)
	--: returns(DeclarationFileMergeResult)
	local conflict = { conflicting_declaration_file_path = file_path, conflicting_file_entry_path = {}, alternatives_in_common_version = {}, alternatives_in_current_version = {}, alternatives_in_other_version = {} } --: is(conflict, DeclarationVersionConflict)
	if conflict_handling == "keep current state" then return { merged_declaration_text = current_text, file_merge_conflicts = { conflict } } end
	-- One removed what the other one changed.
	if not current_text or not other_text then return { merged_declaration_text = current_text or other_text, file_merge_conflicts = { conflict } } end
	local first_text, second_text = current_text, other_text
	if second_text < first_text then first_text, second_text = second_text, first_text end
	local function end_line(text)
		--: is(text, String)
		--: returns(String)
		return text:find("[^\n]$") and text .. "\n" or text
	end
	return { merged_declaration_text = "<<<<<<<\n" .. end_line(first_text) .. "=======\n" .. end_line(second_text) .. ">>>>>>>\n", file_merge_conflicts = { conflict } }
end

-- What a version says about a path where the other version has a record instead of a value, or the other way round: the alternatives for its value, or for the record of all values below it. If entries
-- in the record are undecided, there are as many records as the entry with the most alternatives has. Absent entries are left out, as a record can't say that.
local function read_value_or_record(document, entry_path)
	--: is(document, DeclaredEntryDocument); is(entry_path, List(String))
	--: returns(List(EntryStateAlternative))
	local entry_key = entry_states.entry_key_from_path(entry_path)
	if document.stated_entry_by_key[entry_key] or document.undecided_entry_by_key[entry_key] then return get_alternatives(document, entry_key) end
	local path_by_key, record_count = {}, 1 --: is(path_by_key, Map(String, List(String))); is(record_count, Number)
	for key, entry in pairs(document.stated_entry_by_key) do if key:sub(1, #entry_key + 1) == entry_key .. "/" then path_by_key[key] = entry.stated_entry_path end end
	for key, entry in pairs(document.undecided_entry_by_key) do
		if key:sub(1, #entry_key + 1) ~= entry_key .. "/" then continue end
		path_by_key[key] = entry.undecided_entry_path
		record_count = math.max(record_count, #entry.entry_state_alternatives)
	end
	local alternatives = {} --: is(alternatives, List(EntryStateAlternative))
	for i = 1, record_count do
		local fields = {} --: is(fields, Map(String, targets.DeclaredValue))
		for key, path in pairs(path_by_key) do
			local field_alternatives = join_alternatives(get_alternatives(document, key), {})
			local field_alternative = field_alternatives[math.min(i, #field_alternatives)]
			local state = field_alternative and field_alternative.alternative_entry_state
			local value = state and state.expected_entry_value
			if value ~= nil then data_file_entries.set_nested_record_field(fields, path, #entry_path + 1, value) end
		end
		if next(fields) ~= nil then alternatives[#alternatives + 1] = { alternative_entry_state = entry_states.create_value_state({ discriminator = "declared record", declared_record_fields = fields }) } end
	end
	if #alternatives == 0 then return { { alternative_entry_state = nil } } end
	return join_alternatives(alternatives, {})
end

local function has_layer(document, layer_name)
	--: is(document, DeclaredEntryDocument); is(layer_name, String)
	--: returns(Boolean)
	for _, entry in pairs(document.stated_entry_by_key) do if entry.stated_entry_path[1] == layer_name then return true end end
	for _, entry in pairs(document.undecided_entry_by_key) do if entry.undecided_entry_path[1] == layer_name then return true end end
	return false
end

-- common_text: "" if the file didn't exist.
local function merge_declaration_file(formats, file_path, common_text, current_text, other_text, conflict_handling)
	--: is(formats, DeclaredEntryDocumentFormats); is(file_path, String); is(common_text, String); is(current_text, Optional(String)); is(other_text, Optional(String)); is(conflict_handling, DeclarationConflictHandling)
	--: returns(DeclarationFileMergeResult)
	local current_source, other_source = current_text or "", other_text or ""
	if current_text == other_text or common_text == other_source then return { merged_declaration_text = current_text, file_merge_conflicts = {} } end
	if common_text == current_source then return { merged_declaration_text = other_text, file_merge_conflicts = {} } end
	local common, current, other = declaration_layers.read_declaration_file(formats, file_path, common_text), declaration_layers.read_declaration_file(formats, file_path, current_source), declaration_layers.read_declaration_file(formats, file_path, other_source)
	local common_reasons, current_reasons, other_reasons = common and read_undecidable_reasons(common), current and read_undecidable_reasons(current), other and read_undecidable_reasons(other)
	if not common or not current or not other or not common_reasons or not current_reasons or not other_reasons then return keep_both_texts(file_path, current_text, other_text, conflict_handling) end

	local entry_path_by_key, entry_keys = {}, {} --: is(entry_path_by_key, Map(String, List(String))); is(entry_keys, List(String))
	for _, document in ipairs({ common, current, other }) do
		for entry_key, entry in pairs(document.stated_entry_by_key) do entry_path_by_key[entry_key] = entry.stated_entry_path end
		for entry_key, entry in pairs(document.undecided_entry_by_key) do entry_path_by_key[entry_key] = entry.undecided_entry_path end
		for _, undecidable in ipairs(document.undecidable_stated_entries) do entry_path_by_key[entry_states.entry_key_from_path(undecidable.unreadable_entry_path)] = undecidable.unreadable_entry_path end
	end
	for entry_key in pairs(entry_path_by_key) do entry_keys[#entry_keys + 1] = entry_key end
	table.sort(entry_keys)

	-- An entry that only one version can read was either corrected there or broken in the other one. Broken, it stays in the text as it is, as only its text is known.
	local unknown_common_paths, kept_unreadable_paths, paths_corrected_in_current, paths_corrected_in_other = entry_states.create_entry_path_set(), entry_states.create_entry_path_set(), entry_states.create_entry_path_set(), entry_states.create_entry_path_set()
	local kept_unreadable_reasons, corrected_keys = {}, {} --: is(kept_unreadable_reasons, Map(String, String)); is(corrected_keys, Set(String))
	for _, entry_key in ipairs(entry_keys) do
		local entry_path, common_reason, current_reason, other_reason = entry_path_by_key[entry_key] or {}, common_reasons[entry_key], current_reasons[entry_key], other_reasons[entry_key]
		if common_reason then entry_states.add_entry_path(unknown_common_paths, entry_path) end
		local reason = current_reason or other_reason
		if not reason then continue end
		if current_reason ~= other_reason and (not current_reason or not other_reason) and reason == common_reason then
			corrected_keys[entry_key] = true
			entry_states.add_entry_path(current_reason and paths_corrected_in_other or paths_corrected_in_current, entry_path)
		else
			entry_states.add_entry_path(kept_unreadable_paths, entry_path)
			kept_unreadable_reasons[entry_key] = reason
		end
	end

	local conflicts, merged_by_key = {}, {} --: is(conflicts, List(DeclarationVersionConflict)); is(merged_by_key, Map(String, List(EntryStateAlternative)))
	for _, entry_key in ipairs(entry_keys) do
		local entry_path = entry_path_by_key[entry_key] or {}
		local common_alternatives, current_alternatives, other_alternatives = get_alternatives(common, entry_key), get_alternatives(current, entry_key), get_alternatives(other, entry_key)
		if entry_states.has_same_ancestor_or_descendant(kept_unreadable_paths, entry_path) then
			-- If the version that can read the entry changed it, both are needed to decide.
			local common_statement = canonical_text_from_alternatives(common_alternatives)
			local is_current_changed, is_other_changed = canonical_text_from_alternatives(current_alternatives) ~= common_statement, canonical_text_from_alternatives(other_alternatives) ~= common_statement
			if is_current_changed and not current_reasons[entry_key] and other_reasons[entry_key] or is_other_changed and not other_reasons[entry_key] and current_reasons[entry_key] then return keep_both_texts(file_path, current_text, other_text, conflict_handling) end
			continue
		end
		local is_corrected_in_current, is_corrected_in_other = entry_states.has_same_ancestor_or_descendant(paths_corrected_in_current, entry_path), entry_states.has_same_ancestor_or_descendant(paths_corrected_in_other, entry_path)
		if is_corrected_in_current ~= is_corrected_in_other then
			merged_by_key[entry_key] = is_corrected_in_other and other_alternatives or current_alternatives
			continue
		end
		local is_common_known = not entry_states.has_same_ancestor_or_descendant(unknown_common_paths, entry_path)
		local merged = merge_alternatives(is_common_known and common_alternatives or nil, current_alternatives, other_alternatives, conflict_handling)
		local layer_name = entry_path[1] or ""
		if merged.are_alternatives_in_conflict and file_path == declaration_layers.LAYER_LIST_PATH and has_layer(current, layer_name) ~= has_layer(other, layer_name) then
			-- One removed the layer that the other one changed. Without it, nothing that is declared in it could be relied on, so it stays as it was changed.
			merged = { merged_entry_alternatives = has_layer(current, layer_name) and current_alternatives or other_alternatives, are_alternatives_in_conflict = false } --: is(merged, MergedAlternatives)
		end
		if merged.are_alternatives_in_conflict then
			conflicts[#conflicts + 1] = {
				conflicting_declaration_file_path = file_path, conflicting_file_entry_path = entry_path, alternatives_in_common_version = common_alternatives,
				alternatives_in_current_version = current_alternatives, alternatives_in_other_version = other_alternatives,
			}
		end
		merged_by_key[entry_key] = merged.merged_entry_alternatives
	end

	-- One version can have a value where the other one has a record. A file can't have both, so the path of the value is undecided then, with the value and the whole record as alternatives.
	local merged_paths = entry_states.create_entry_path_set()
	for entry_key, alternatives in pairs(merged_by_key) do if canonical_text_from_alternatives(alternatives) ~= "undeclared;" then entry_states.add_entry_path(merged_paths, entry_path_by_key[entry_key] or {}) end end
	for _, entry_key in ipairs(entry_keys) do
		local entry_path = entry_path_by_key[entry_key] or {}
		if not merged_by_key[entry_key] or not merged_paths.ancestor_path_keys[entry_key] or not merged_paths.contained_path_keys[entry_key] then continue end
		local current_alternatives, other_alternatives = read_value_or_record(current, entry_path), read_value_or_record(other, entry_path)
		local remaining_conflicts = {} --: is(remaining_conflicts, List(DeclarationVersionConflict))
		for _, conflict in ipairs(conflicts) do
			local conflict_key = entry_states.entry_key_from_path(conflict.conflicting_file_entry_path)
			if conflict_key ~= entry_key and conflict_key:sub(1, #entry_key + 1) ~= entry_key .. "/" then remaining_conflicts[#remaining_conflicts + 1] = conflict end
		end
		remaining_conflicts[#remaining_conflicts + 1] = {
			conflicting_declaration_file_path = file_path, conflicting_file_entry_path = entry_path, alternatives_in_common_version = read_value_or_record(common, entry_path),
			alternatives_in_current_version = current_alternatives, alternatives_in_other_version = other_alternatives,
		}
		conflicts = remaining_conflicts
		for _, other_key in ipairs(entry_keys) do
			if other_key ~= entry_key and other_key:sub(1, #entry_key + 1) ~= entry_key .. "/" then continue end
			if conflict_handling == "keep current state" then merged_by_key[other_key] = get_alternatives(current, other_key)
			else merged_by_key[other_key] = other_key == entry_key and join_alternatives(current_alternatives, other_alternatives) or { { alternative_entry_state = nil } } end
		end
	end

	local function says_merged_entries(text)
		--: is(text, String)
		--: returns(Boolean)
		local document = declaration_layers.read_declaration_file(formats, file_path, text)
		local reasons = document and read_undecidable_reasons(document)
		if not document or not reasons then return false end
		for entry_key, reason in pairs(kept_unreadable_reasons) do if reasons[entry_key] ~= reason then return false end end
		for entry_key in pairs(reasons) do if not kept_unreadable_reasons[entry_key] then return false end end
		for entry_key in pairs(document.stated_entry_by_key) do if not entry_path_by_key[entry_key] then return false end end
		for entry_key in pairs(document.undecided_entry_by_key) do if not entry_path_by_key[entry_key] then return false end end
		for entry_key, alternatives in pairs(merged_by_key) do if canonical_text_from_alternatives(get_alternatives(document, entry_key)) ~= canonical_text_from_alternatives(alternatives) then return false end end
		return true
	end
	local function edit_entries(text, document)
		--: is(text, String); is(document, DeclaredEntryDocument)
		--: returns(Optional(String))
		local new_states, new_undecided_entries = {}, {} --: is(new_states, List(EntryPathWithState)); is(new_undecided_entries, List(UndecidedEntry))
		for _, entry_key in ipairs(entry_keys) do
			local entry_path, alternatives = entry_path_by_key[entry_key] or {}, merged_by_key[entry_key]
			if not alternatives or not corrected_keys[entry_key] and canonical_text_from_alternatives(get_alternatives(document, entry_key)) == canonical_text_from_alternatives(alternatives) then continue end
			local single_alternative = alternatives[1]
			if #alternatives == 1 and single_alternative then new_states[#new_states + 1] = { stated_entry_path = entry_path, stated_entry_state = single_alternative.alternative_entry_state }
			else new_undecided_entries[#new_undecided_entries + 1] = { undecided_entry_path = entry_path, entry_state_alternatives = alternatives } end
		end
		return (declaration_layers.edit_declaration_file(formats, file_path, text, new_states, new_undecided_entries))
	end
	-- Merged as text, the file keeps the comments of both, but that can also mix up entries. Written from nothing, it has no comments, but one entry that can't be edited doesn't make the others unreadable.
	local merged_text = text_merge.merge_texts(common_text, current_source, other_source)
	if not merged_text or not says_merged_entries(merged_text) then merged_text = edit_entries(current_source, current) end
	if not merged_text or not says_merged_entries(merged_text) then merged_text = edit_entries(other_source, other) end
	if not merged_text or not says_merged_entries(merged_text) then merged_text = edit_entries("", { stated_entry_by_key = {}, undecided_entry_by_key = {}, undecidable_stated_entries = {} }) end
	if not merged_text or not says_merged_entries(merged_text) then return keep_both_texts(file_path, current_text, other_text, conflict_handling) end
	-- A file that doesn't exist, and in which nothing is declared after merging, isn't created.
	local resulting_text = merged_text --: is(resulting_text, Optional(String))
	if not current_text and merged_text == "" then resulting_text = nil end
	return { merged_declaration_text = resulting_text, file_merge_conflicts = conflicts }
end

-- One version can have removed a layer in which another one has declared something since. Without the layer, that couldn't be relied on, so the layer stays.
local function keep_used_layers(formats, merged_files, source_versions)
	--: is(formats, DeclaredEntryDocumentFormats); is(merged_files, TextFileByPath); is(source_versions, List(TextFileByPath))
	--: returns()
	local layer_list_path = declaration_layers.LAYER_LIST_PATH
	local merged_document = declaration_layers.read_declaration_file(formats, layer_list_path, merged_files[layer_list_path] or "")
	local is_missing, empty_file_paths = {}, {} --: is(is_missing, Set(String)); is(empty_file_paths, List(String))
	for file_path, text in pairs(merged_files) do
		local location = declaration_layers.declaration_location_from_file_path(file_path)
		if not location or not merged_document or has_layer(merged_document, location.located_declaration_layer_name) then continue end
		if text:find("%S") then is_missing[location.located_declaration_layer_name] = true else empty_file_paths[#empty_file_paths + 1] = file_path end
	end
	for _, file_path in ipairs(empty_file_paths) do merged_files[file_path] = nil end
	for _, source_files in ipairs(source_versions) do
		local source_document = declaration_layers.read_declaration_file(formats, layer_list_path, source_files[layer_list_path] or "")
		local kept_states, kept_undecided, kept_layer_names = {}, {}, {} --: is(kept_states, List(EntryPathWithState)); is(kept_undecided, List(UndecidedEntry)); is(kept_layer_names, Set(String))
		for _, entry in pairs(source_document and source_document.stated_entry_by_key or {}) do
			local layer_name = entry.stated_entry_path[1] or ""
			if is_missing[layer_name] then kept_states[#kept_states + 1], kept_layer_names[layer_name] = entry, true end
		end
		for _, undecided in pairs(source_document and source_document.undecided_entry_by_key or {}) do
			local layer_name = undecided.undecided_entry_path[1] or ""
			if is_missing[layer_name] then kept_undecided[#kept_undecided + 1], kept_layer_names[layer_name] = undecided, true end
		end
		if next(kept_layer_names) == nil then continue end
		table.sort(kept_states, function(a, b) return entry_states.entry_key_from_path(a.stated_entry_path) < entry_states.entry_key_from_path(b.stated_entry_path) end)
		local layers_text = declaration_layers.edit_declaration_file(formats, layer_list_path, merged_files[layer_list_path] or "", kept_states, kept_undecided)
		if layers_text then merged_files[layer_list_path] = layers_text end
		for layer_name in pairs(kept_layer_names) do is_missing[layer_name] = nil end
	end
end

-- common_files: what both versions were made from; {} if they have nothing in common.
function M.merge_declaration_versions(formats, common_files, current_files, other_files, conflict_handling)
	--: is(formats, DeclaredEntryDocumentFormats); is(common_files, TextFileByPath); is(current_files, TextFileByPath); is(other_files, TextFileByPath); is(conflict_handling, DeclarationConflictHandling)
	--: returns(DeclarationMergeResult)
	local file_paths, is_listed = {}, {} --: is(file_paths, List(String)); is(is_listed, Set(String))
	for _, files in ipairs({ current_files, other_files }) do
		for file_path in pairs(files) do
			if not is_listed[file_path] then is_listed[file_path], file_paths[#file_paths + 1] = true, file_path end
		end
	end
	table.sort(file_paths)
	local merged_files, conflicts = {}, {} --: is(merged_files, TextFileByPath); is(conflicts, List(DeclarationVersionConflict))
	for _, file_path in ipairs(file_paths) do
		local merged = merge_declaration_file(formats, file_path, common_files[file_path] or "", current_files[file_path], other_files[file_path], conflict_handling)
		merged_files[file_path] = merged.merged_declaration_text
		for _, conflict in ipairs(merged.file_merge_conflicts) do conflicts[#conflicts + 1] = conflict end
	end
	keep_used_layers(formats, merged_files, { current_files, other_files })
	return { merged_declaration_files = merged_files, declaration_merge_conflicts = conflicts }
end

return M

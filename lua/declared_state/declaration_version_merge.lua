-- Merges versions of the files that say what is declared, entry by entry.
local data_file_entries = require("declared_state.data_file_entries")
local declaration_layers = require("declared_state.declaration_layers")
local engines = require("declared_state.declared_state_engine")
local entry_states = require("declared_state.declared_entry_state")
local text_merge = require("documents.text_merge")
local versioned_text_files = require("declared_state.versioned_text_files")

local M = {}

--: local DeclarationVersionConflict = engines.DeclarationVersionConflict
--: local DeclaredEntryState = entry_states.DeclaredEntryState
--: local EntryPathWithState = entry_states.EntryPathWithState
--: local TextFileByPath = versioned_text_files.TextFileByPath
-- merged_declaration_files: a file that is missing here is missing in the merged version.
--: DeclarationMergeResult = { merged_declaration_files = TextFileByPath, remaining_declaration_conflicts = List(DeclarationVersionConflict) }
-- merged_declaration_text: nil if the file doesn't exist in the merged version.
--: DeclarationFileMergeResult = { merged_declaration_text = Optional(String), remaining_file_conflicts = List(DeclarationVersionConflict) }

local function create_decision_key(file_path, entry_key)
	--: is(file_path, String); is(entry_key, String)
	--: returns(String)
	return file_path .. "\0" .. entry_key
end

local function state_from_entry(entry)
	--: is(entry, Optional(EntryPathWithState))
	--: returns(Optional(DeclaredEntryState))
	return entry and entry.stated_entry_state
end

-- common_texts: at least one; an item is "" where the file didn't exist.
local function merge_declaration_file(toml_data_file_format, file_path, common_texts, current_text, other_text, kept_version_by_decision_key)
	--: is(toml_data_file_format, data_file_entries.DataFileFormat); is(file_path, String); is(common_texts, List(String)); is(current_text, Optional(String)); is(other_text, Optional(String))
	--: is(kept_version_by_decision_key, Map(String, OneOf("current version", "other version")))
	--: returns(DeclarationFileMergeResult)
	local function keep(text)
		--: is(text, Optional(String))
		--: returns(DeclarationFileMergeResult)
		return { merged_declaration_text = text, remaining_file_conflicts = {} }
	end
	if current_text == other_text then return keep(current_text) end
	local is_current_unchanged, is_other_unchanged = true, true
	for _, common_text in ipairs(common_texts) do
		is_current_unchanged = is_current_unchanged and common_text == (current_text or "")
		is_other_unchanged = is_other_unchanged and common_text == (other_text or "")
	end
	if is_other_unchanged then return keep(current_text) end
	if is_current_unchanged then return keep(other_text) end
	local kept_file_version = kept_version_by_decision_key[create_decision_key(file_path, "")]
	if kept_file_version then return keep(kept_file_version == "current version" and current_text or kept_file_version == "other version" and other_text or nil) end

	local current_source, other_source = current_text or "", other_text or ""
	local merged_text = text_merge.merge_texts(common_texts[1] or "", current_source, other_source)
	local function report_file_conflict()
		--: returns(DeclarationFileMergeResult)
		return { merged_declaration_text = current_text, remaining_file_conflicts = { { conflicting_declaration_file_path = file_path, conflicting_file_entry_path = {} } } }
	end
	local current_document, other_document = declaration_layers.read_declaration_file(toml_data_file_format, file_path, current_source), declaration_layers.read_declaration_file(toml_data_file_format, file_path, other_source)
	if not current_document or not other_document then
		if merged_text and #common_texts == 1 then return keep(merged_text) end
		return report_file_conflict()
	end
	if #current_document.undecidable_stated_entries > 0 or #other_document.undecidable_stated_entries > 0 then return report_file_conflict() end
	local entry_path_by_key = {} --: is(entry_path_by_key, Map(String, List(String)))
	local common_entries = {} --: is(common_entries, List(Map(String, EntryPathWithState)))
	local function add_paths(entries)
		--: is(entries, Map(String, EntryPathWithState))
		--: returns()
		for entry_key, entry in pairs(entries) do entry_path_by_key[entry_key] = entry.stated_entry_path end
	end
	add_paths(current_document.stated_entry_by_key)
	add_paths(other_document.stated_entry_by_key)
	for i, common_text in ipairs(common_texts) do
		local document = declaration_layers.read_declaration_file(toml_data_file_format, file_path, common_text)
		if not document or #document.undecidable_stated_entries > 0 then return report_file_conflict() end
		common_entries[i] = document.stated_entry_by_key
		add_paths(document.stated_entry_by_key)
	end

	local conflicts, merged_states = {}, {} --: is(conflicts, List(DeclarationVersionConflict)); is(merged_states, List(EntryPathWithState))
	for entry_key, entry_path in pairs(entry_path_by_key) do
		local current_state, other_state = state_from_entry(current_document.stated_entry_by_key[entry_key]), state_from_entry(other_document.stated_entry_by_key[entry_key])
		-- With several common versions, one that is older in this entry than another could make a change look like none, so all have to give the same answer.
		local keeps_current, keeps_other = true, true
		for _, entries in ipairs(common_entries) do
			local common_state = state_from_entry(entries[entry_key])
			keeps_current = keeps_current and entry_states.are_entry_states_equal(other_state, common_state)
			keeps_other = keeps_other and entry_states.are_entry_states_equal(current_state, common_state)
		end
		local kept_version = kept_version_by_decision_key[create_decision_key(file_path, entry_key)]
		if keeps_current or entry_states.are_entry_states_equal(current_state, other_state) then kept_version = "current version" elseif keeps_other then kept_version = "other version" end
		if not kept_version then
			local first_common_entries = common_entries[1] or {} --: is(first_common_entries, Map(String, EntryPathWithState))
			conflicts[#conflicts + 1] = {
				conflicting_declaration_file_path = file_path, conflicting_file_entry_path = entry_path, entry_state_in_common_version = state_from_entry(first_common_entries[entry_key]),
				entry_state_in_current_version = current_state, entry_state_in_other_version = other_state,
			}
		end
		local merged_state = current_state
		if kept_version == "other version" then merged_state = other_state end
		merged_states[#merged_states + 1] = { stated_entry_path = entry_path, stated_entry_state = merged_state }
	end
	table.sort(conflicts, function(a, b) return entry_states.entry_key_from_path(a.conflicting_file_entry_path) < entry_states.entry_key_from_path(b.conflicting_file_entry_path) end)
	table.sort(merged_states, function(a, b) return entry_states.entry_key_from_path(a.stated_entry_path) < entry_states.entry_key_from_path(b.stated_entry_path) end)

	-- Merged as text, the file keeps the comments of both, but only counts if it says what the merged entries say.
	local merged_document = merged_text and #conflicts == 0 and declaration_layers.read_declaration_file(toml_data_file_format, file_path, merged_text) or nil
	local is_text_correct = merged_document ~= nil and #merged_document.undecidable_stated_entries == 0
	for _, merged in ipairs(merged_states) do
		is_text_correct = is_text_correct and merged_document ~= nil and entry_states.are_entry_states_equal(state_from_entry(merged_document.stated_entry_by_key[entry_states.entry_key_from_path(merged.stated_entry_path)]), merged.stated_entry_state)
	end
	if merged_text and is_text_correct then return keep(merged_text) end
	local edited_text = declaration_layers.edit_declaration_file(toml_data_file_format, file_path, current_source, merged_states)
	if not edited_text then return report_file_conflict() end
	-- A file that doesn't exist, and in which nothing is declared after merging, isn't created.
	local resulting_text = edited_text --: is(resulting_text, Optional(String))
	if not current_text and edited_text == "" then resulting_text = nil end
	return { merged_declaration_text = resulting_text, remaining_file_conflicts = conflicts }
end

local function read_layer_entries(toml_data_file_format, files)
	--: is(toml_data_file_format, data_file_entries.DataFileFormat); is(files, TextFileByPath)
	--: returns(List(EntryPathWithState))
	local document, entries = declaration_layers.read_declaration_file(toml_data_file_format, declaration_layers.LAYER_LIST_PATH, files[declaration_layers.LAYER_LIST_PATH] or ""), {} --: is(entries, List(EntryPathWithState))
	if not document then return entries end
	for _, entry in pairs(document.stated_entry_by_key) do entries[#entries + 1] = entry end
	table.sort(entries, function(a, b) return entry_states.entry_key_from_path(a.stated_entry_path) < entry_states.entry_key_from_path(b.stated_entry_path) end)
	return entries
end

-- One version can have removed a layer in which another one has declared something since. Without the layer, nothing that is declared could be relied on, so the layer stays.
local function keep_used_layers(toml_data_file_format, merged_files, source_versions)
	--: is(toml_data_file_format, data_file_entries.DataFileFormat); is(merged_files, TextFileByPath); is(source_versions, List(TextFileByPath))
	--: returns()
	local is_listed, is_missing = {}, {} --: is(is_listed, Set(String)); is(is_missing, Set(String))
	for _, entry in ipairs(read_layer_entries(toml_data_file_format, merged_files)) do is_listed[entry.stated_entry_path[1] or ""] = true end
	local empty_file_paths = {} --: is(empty_file_paths, List(String))
	for file_path, text in pairs(merged_files) do
		local location = declaration_layers.declaration_location_from_file_path(file_path)
		if not location or is_listed[location.located_declaration_layer_name] then continue end
		if text:find("%S") then is_missing[location.located_declaration_layer_name] = true else empty_file_paths[#empty_file_paths + 1] = file_path end
	end
	for _, file_path in ipairs(empty_file_paths) do merged_files[file_path] = nil end
	for _, source_files in ipairs(source_versions) do
		local kept_entries, kept_layer_names = {}, {} --: is(kept_entries, List(EntryPathWithState)); is(kept_layer_names, Set(String))
		for _, entry in ipairs(read_layer_entries(toml_data_file_format, source_files)) do
			local layer_name = entry.stated_entry_path[1] or ""
			if is_missing[layer_name] then kept_entries[#kept_entries + 1], kept_layer_names[layer_name] = entry, true end
		end
		if #kept_entries == 0 then continue end
		local layers_text = declaration_layers.edit_declaration_file(toml_data_file_format, declaration_layers.LAYER_LIST_PATH, merged_files[declaration_layers.LAYER_LIST_PATH] or "", kept_entries)
		if layers_text then merged_files[declaration_layers.LAYER_LIST_PATH] = layers_text end
		for layer_name in pairs(kept_layer_names) do is_missing[layer_name] = nil end
	end
end

-- common_versions: what both were made from; {} if they have nothing in common. Where a conflict remains, the merged file has the state of the current version.
function M.merge_declaration_versions(toml_data_file_format, common_versions, current_files, other_files, merge_decisions)
	--: is(toml_data_file_format, data_file_entries.DataFileFormat); is(common_versions, List(TextFileByPath)); is(current_files, TextFileByPath); is(other_files, TextFileByPath)
	--: is(merge_decisions, List(engines.DeclarationMergeDecision))
	--: returns(DeclarationMergeResult)
	local kept_versions, file_paths, is_listed = {}, {}, {} --: is(kept_versions, Map(String, OneOf("current version", "other version"))); is(file_paths, List(String)); is(is_listed, Set(String))
	for _, decision in ipairs(merge_decisions) do
		kept_versions[create_decision_key(decision.merged_declaration_file_path, entry_states.entry_key_from_path(decision.merged_declaration_entry_path))] = decision.kept_declaration_version
	end
	for _, files in ipairs({ current_files, other_files }) do
		for file_path in pairs(files) do
			if not is_listed[file_path] then is_listed[file_path], file_paths[#file_paths + 1] = true, file_path end
		end
	end
	table.sort(file_paths)
	local merged_files, conflicts = {}, {} --: is(merged_files, TextFileByPath); is(conflicts, List(DeclarationVersionConflict))
	for _, file_path in ipairs(file_paths) do
		local common_texts = {} --: is(common_texts, List(String))
		for i, common_files in ipairs(common_versions) do common_texts[i] = common_files[file_path] or "" end
		if #common_texts == 0 then common_texts[1] = "" end
		local merged = merge_declaration_file(toml_data_file_format, file_path, common_texts, current_files[file_path], other_files[file_path], kept_versions)
		merged_files[file_path] = merged.merged_declaration_text
		for _, conflict in ipairs(merged.remaining_file_conflicts) do conflicts[#conflicts + 1] = conflict end
	end
	keep_used_layers(toml_data_file_format, merged_files, { current_files, other_files })
	return { merged_declaration_files = merged_files, remaining_declaration_conflicts = conflicts }
end

return M

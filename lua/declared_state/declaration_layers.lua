-- The text files that say what is declared, and what they say for one computer.
--
--   layers.toml                     a table for each layer: priority, and computers if it doesn't apply to all
--   layers/<layer>/<target>.toml    what the layer declares about the entries of a target (declared_state.declared_entry_document)
--
-- If two computers changed the priority or the computers of a layer differently, layers.toml has a list with both until the person decides, with `true` for a missing one: priority = [1, 2], or
-- computers = [["laptop"], true]. The layer is unreadable until then.
--
-- A name in a path has letters, digits, "-", "_" and "." as they are, and every other byte as "%" and two hexadecimal digits.
local data_file_entries = require("declared_state.data_file_entries")
local engines = require("declared_state.declared_state_engine")
local entry_documents = require("declared_state.declared_entry_document")
local entry_states = require("declared_state.declared_entry_state")
local targets = require("declared_state.declared_state_target")
local versioned_text_files = require("declared_state.versioned_text_files")

local M = {}

--: local DeclarationLayer = engines.DeclarationLayer
--: local DeclaredEntryDocument = entry_documents.DeclaredEntryDocument
--: local DeclaredEntryDocumentFormats = entry_documents.DeclaredEntryDocumentFormats
--: local EntryPathWithState = entry_states.EntryPathWithState
--: local UndecidedEntry = entry_documents.UndecidedEntry
--: local TextFileByPath = versioned_text_files.TextFileByPath
-- readable_declaration_layers: the one that overrides all others last. unreadable_layer_reasons: by the name of the layer.
--: DeclarationLayerList = { readable_declaration_layers = List(DeclarationLayer), unreadable_layer_reasons = Map(String, String) }
-- effective_declaration_layer_name: the layer that decides.
--: EffectiveDeclaration = { effective_declared_entry_path = List(String), effective_declared_state = entry_states.DeclaredEntryState, effective_declaration_layer_name = String }
-- What applies to one computer. effective_declaration_by_entry_key: without the entries of which it isn't known what is declared, which are in blocked_declarations.
-- uncertain_declaration_paths: an entry without an effective declaration that is one of these, or is above or below one, may be declared.
--: EffectiveTargetDeclarations = { effective_declaration_by_entry_key = Map(String, EffectiveDeclaration), blocked_declarations = List(engines.BlockedDeclaredEntry), uncertain_declaration_paths = entry_states.EntryPathSet }
--: DeclarationFileLocation = { located_declaration_layer_name = String, located_declaration_target_key = String }

M.LAYER_LIST_PATH, M.LAYER_DIRECTORY_PATH = "layers.toml", "layers/"

function M.encode_file_name(name)
	--: is(name, String)
	--: returns(String)
	return (name:gsub("[^%w._-]", function(character) return ("%%%02X"):format(character:byte() or 0) end):gsub("^%.", "%%2E"))
end

local function decode_file_name(file_name)
	--: is(file_name, String)
	--: returns(String)
	return (file_name:gsub("%%(%x%x)", function(digits)
		--: is(digits, String)
		return string.char(tonumber(digits, 16) or 0)
	end))
end

function M.declaration_file_path_from_location(location)
	--: is(location, DeclarationFileLocation)
	--: returns(String)
	return M.LAYER_DIRECTORY_PATH .. M.encode_file_name(location.located_declaration_layer_name) .. "/" .. M.encode_file_name(location.located_declaration_target_key) .. ".toml"
end

-- Returns nil for any other file.
function M.declaration_location_from_file_path(file_path)
	--: is(file_path, String)
	--: returns(Optional(DeclarationFileLocation))
	local layer_name, target_name = file_path:match("^layers/([^/]+)/([^/]+)%.toml$")
	if not layer_name or not target_name then return nil end
	return { located_declaration_layer_name = decode_file_name(layer_name), located_declaration_target_key = decode_file_name(target_name) }
end

-- What is undecided about a layer: a list with the alternatives, instead of a priority or a list of computers.
local function read_undecided_layer_field(field_path, value)
	--: is(field_path, List(String)); is(value, targets.DeclaredValue)
	--: returns(Optional(UndecidedEntry))
	if type(value) ~= "table" then return nil end
	if value.discriminator ~= "declared list" then return nil
	else
		local alternatives, is_undecided = {}, field_path[2] == "priority" --: is(alternatives, List(entry_documents.EntryStateAlternative)); is(is_undecided, Boolean)
		for i, item in ipairs(value.declared_list_items) do
			is_undecided = is_undecided or type(item) ~= "string"
			local state = nil --: is(state, Optional(entry_states.DeclaredEntryState))
			if item ~= true then state = entry_states.create_value_state(item) end
			alternatives[i] = { alternative_entry_state = state }
		end
		if not is_undecided or #alternatives == 0 then return nil end
		return { undecided_entry_path = field_path, entry_state_alternatives = alternatives }
	end
end

-- What a file says, entry by entry: that of a layer about a target, or the list of layers, whose entries are { <layer>, "priority" } and { <layer>, "computers" }.
-- Returns nil for any other file.
function M.read_declaration_file(formats, file_path, file_text)
	--: is(formats, DeclaredEntryDocumentFormats); is(file_path, String); is(file_text, String)
	--: returns(Optional(DeclaredEntryDocument))
	if M.declaration_location_from_file_path(file_path) then return entry_documents.read_declared_entry_document(formats, file_text) end
	if file_path ~= M.LAYER_LIST_PATH then return nil end
	local file_entries = data_file_entries.read_data_file_entries(formats.toml_document_format, file_text)
	local document = { stated_entry_by_key = {}, undecided_entry_by_key = {}, undecidable_stated_entries = file_entries.unreadable_data_file_entries } --: is(document, DeclaredEntryDocument)
	for _, entry in ipairs(file_entries.readable_data_file_entries) do
		local path, undecided = entry.data_file_entry_path, read_undecided_layer_field(entry.data_file_entry_path, entry.data_file_entry_value)
		if undecided then document.undecided_entry_by_key[entry_states.entry_key_from_path(path)] = undecided
		else document.stated_entry_by_key[entry_states.entry_key_from_path(path)] = { stated_entry_path = path, stated_entry_state = entry_states.create_value_state(entry.data_file_entry_value) } end
	end
	return document
end

-- As edit_declared_entry_document(), for each file that read_declaration_file() reads.
function M.edit_declaration_file(formats, file_path, file_text, new_states, new_undecided_entries)
	--: is(formats, DeclaredEntryDocumentFormats); is(file_path, String); is(file_text, String); is(new_states, List(EntryPathWithState)); is(new_undecided_entries, List(UndecidedEntry))
	--: returns(String, Nil)
	--: returns(Nil, String)
	if M.declaration_location_from_file_path(file_path) then return entry_documents.edit_declared_entry_document(formats, file_text, new_states, new_undecided_entries) end
	local changes = {} --: is(changes, List(data_file_entries.DataFileEntryChange))
	for i, new_state in ipairs(new_states) do
		local state = new_state.stated_entry_state
		if state and state.expected_entry_value == nil then return nil, "the list of layers has no absent entries" end
		changes[i] = { edited_entry_path = new_state.stated_entry_path, new_entry_value = state and state.expected_entry_value }
	end
	for _, undecided in ipairs(new_undecided_entries) do
		local items = {} --: is(items, List(targets.DeclaredValue))
		for i, alternative in ipairs(undecided.entry_state_alternatives) do
			local state = alternative.alternative_entry_state
			local value = state and state.expected_entry_value
			if value == nil then items[i] = true else items[i] = value end
		end
		changes[#changes + 1] = { edited_entry_path = undecided.undecided_entry_path, new_entry_value = { discriminator = "declared list", declared_list_items = items } }
	end
	return data_file_entries.edit_data_file_entries(formats.toml_document_format, file_text, changes)
end

-- Returns nil and the reason if nothing in the list can be read. A single layer that can't be read only affects what is declared in it.
function M.read_declaration_layers(formats, layer_list_text)
	--: is(formats, DeclaredEntryDocumentFormats); is(layer_list_text, String)
	--: returns(DeclarationLayerList, Nil)
	--: returns(Nil, String)
	local document = M.read_declaration_file(formats, M.LAYER_LIST_PATH, layer_list_text)
	local unreadable_reasons = {} --: is(unreadable_reasons, Map(String, String))
	for _, unreadable in ipairs(document and document.undecidable_stated_entries or {}) do
		local layer_name = unreadable.unreadable_entry_path[1]
		if not layer_name then return nil, unreadable.unreadable_entry_reason end
		unreadable_reasons[layer_name] = unreadable.unreadable_entry_reason
	end
	local priorities, computer_lists, names = {}, {}, {} --: is(priorities, Map(String, Number)); is(computer_lists, Map(String, List(String))); is(names, Set(String))
	for _, undecided in pairs(document and document.undecided_entry_by_key or {}) do
		local layer_name = undecided.undecided_entry_path[1] or ""
		unreadable_reasons[layer_name] = "two computers changed the " .. (undecided.undecided_entry_path[2] or "") .. " of the layer differently"
	end
	for _, entry in pairs(document and document.stated_entry_by_key or {}) do
		local path, state = entry.stated_entry_path, entry.stated_entry_state
		local layer_name, field_name, value = path[1] or "", path[2], state and state.expected_entry_value
		local is_valid = false
		names[layer_name] = true
		if #path == 2 and type(value) == "table" then
			if value.discriminator == "integer" and field_name == "priority" then priorities[layer_name], is_valid = tonumber(value.decimal_integer_text), true
			elseif value.discriminator == "declared list" and field_name == "computers" then
				local computer_ids = {} --: is(computer_ids, List(String))
				for i, item in ipairs(value.declared_list_items) do if type(item) == "string" then computer_ids[i] = item end end
				computer_lists[layer_name], is_valid = computer_ids, true
			else is_valid = false end
		end
		if not is_valid then unreadable_reasons[layer_name] = entry_states.entry_key_from_path(path) .. " isn't the priority or the computers of a layer" end
	end
	local layers = {} --: is(layers, List(DeclarationLayer))
	for layer_name in pairs(names) do
		local priority = priorities[layer_name]
		if unreadable_reasons[layer_name] then continue end
		if not priority then unreadable_reasons[layer_name] = "the layer has no priority"
		else layers[#layers + 1] = { declaration_layer_name = layer_name, declaration_layer_priority = priority, declaration_layer_computer_ids = computer_lists[layer_name] } end
	end
	table.sort(layers, function(a, b)
		if a.declaration_layer_priority ~= b.declaration_layer_priority then return a.declaration_layer_priority < b.declaration_layer_priority end
		return a.declaration_layer_name < b.declaration_layer_name
	end)
	return { readable_declaration_layers = layers, unreadable_layer_reasons = unreadable_reasons }, nil
end

local function does_layer_apply_to_computer(layer, computer_id)
	--: is(layer, DeclarationLayer); is(computer_id, String)
	--: returns(Boolean)
	local computer_ids = layer.declaration_layer_computer_ids
	if not computer_ids then return true end
	for _, listed_computer_id in ipairs(computer_ids) do if listed_computer_id == computer_id then return true end end
	return false
end

-- Layers are applied from the lowest to the highest, so an entry is only blocked if what can't be read or isn't decided is in the layer that would decide it, or in one above that.
-- A layer that isn't in the list, or that can't be read there, counts as the highest one, as nobody knows better.
function M.resolve_target_declarations(formats, text_files, layer_list, computer_id, target_key)
	--: is(formats, DeclaredEntryDocumentFormats); is(text_files, TextFileByPath); is(layer_list, DeclarationLayerList); is(computer_id, String); is(target_key, String)
	--: returns(EffectiveTargetDeclarations)
	local effective_by_key, blocked_by_key = {}, {} --: is(effective_by_key, Map(String, EffectiveDeclaration)); is(blocked_by_key, Map(String, engines.BlockedDeclaredEntry))
	local uncertain_paths = entry_states.create_entry_path_set()
	local function block(blocked)
		--: is(blocked, engines.BlockedDeclaredEntry)
		--: returns()
		local blocked_path, related_paths = blocked.blocked_entry_path, entry_states.create_entry_path_set()
		entry_states.add_entry_path(related_paths, blocked_path)
		entry_states.add_entry_path(uncertain_paths, blocked_path)
		for entry_key, declaration in pairs(effective_by_key) do if entry_states.has_same_ancestor_or_descendant(related_paths, declaration.effective_declared_entry_path) then effective_by_key[entry_key] = nil end end
		blocked_by_key[entry_states.entry_key_from_path(blocked_path)] = blocked
	end
	local function block_undecided_entries(document, layer_name, file_path)
		--: is(document, DeclaredEntryDocument); is(layer_name, String); is(file_path, String)
		--: returns()
		for _, undecidable in ipairs(document.undecidable_stated_entries) do
			block({ blocked_target_key = target_key, blocked_entry_path = undecidable.unreadable_entry_path, entry_block_cause = "declaration unreadable", entry_block_reason = file_path .. ": " .. undecidable.unreadable_entry_reason, blocking_layer_name = layer_name })
		end
		for _, undecided in pairs(document.undecided_entry_by_key) do
			block({
				blocked_target_key = target_key, blocked_entry_path = undecided.undecided_entry_path, entry_block_cause = "declaration undecided", entry_block_reason = "two computers declared something different in " .. file_path,
				blocking_layer_name = layer_name, undecided_entry_states = undecided.entry_state_alternatives,
			})
		end
	end

	local is_readable_layer = {} --: is(is_readable_layer, Set(String))
	for _, layer in ipairs(layer_list.readable_declaration_layers) do
		local layer_name = layer.declaration_layer_name
		is_readable_layer[layer_name] = true
		if not does_layer_apply_to_computer(layer, computer_id) then continue end
		local file_path = M.declaration_file_path_from_location({ located_declaration_layer_name = layer_name, located_declaration_target_key = target_key })
		local document = entry_documents.read_declared_entry_document(formats, text_files[file_path] or "")
		block_undecided_entries(document, layer_name, file_path)
		for entry_key, entry in pairs(document.stated_entry_by_key) do
			local state = entry.stated_entry_state
			if not state then continue end
			effective_by_key[entry_key] = { effective_declared_entry_path = entry.stated_entry_path, effective_declared_state = state, effective_declaration_layer_name = layer_name }
			blocked_by_key[entry_key] = nil
		end
	end
	for file_path, file_text in pairs(text_files) do
		local location = M.declaration_location_from_file_path(file_path)
		if not location or location.located_declaration_target_key ~= target_key or is_readable_layer[location.located_declaration_layer_name] then continue end
		local layer_name, document = location.located_declaration_layer_name, entry_documents.read_declared_entry_document(formats, file_text)
		block_undecided_entries(document, layer_name, file_path)
		local reason = file_path .. ": " .. (layer_list.unreadable_layer_reasons[layer_name] or "its layer isn't in " .. M.LAYER_LIST_PATH)
		for _, entry in pairs(document.stated_entry_by_key) do block({ blocked_target_key = target_key, blocked_entry_path = entry.stated_entry_path, entry_block_cause = "declaration unreadable", entry_block_reason = reason, blocking_layer_name = layer_name }) end
	end
	local declared_paths, contradicting = entry_states.create_entry_path_set(), {} --: is(contradicting, List(EffectiveDeclaration))
	for _, declaration in pairs(effective_by_key) do entry_states.add_entry_path(declared_paths, declaration.effective_declared_entry_path) end
	for _, declaration in pairs(effective_by_key) do if entry_states.has_ancestor_or_descendant(declared_paths, declaration.effective_declared_entry_path) then contradicting[#contradicting + 1] = declaration end end
	for _, declaration in ipairs(contradicting) do
		block({
			blocked_target_key = target_key, blocked_entry_path = declaration.effective_declared_entry_path, entry_block_cause = "declarations contradict each other",
			entry_block_reason = "one layer declares a value where another one declares a record", blocking_layer_name = declaration.effective_declaration_layer_name,
		})
	end
	local blocked_declarations = {} --: is(blocked_declarations, List(engines.BlockedDeclaredEntry))
	for _, blocked in pairs(blocked_by_key) do blocked_declarations[#blocked_declarations + 1] = blocked end
	table.sort(blocked_declarations, function(a, b) return entry_states.entry_key_from_path(a.blocked_entry_path) < entry_states.entry_key_from_path(b.blocked_entry_path) end)
	return { effective_declaration_by_entry_key = effective_by_key, blocked_declarations = blocked_declarations, uncertain_declaration_paths = uncertain_paths }
end

return M

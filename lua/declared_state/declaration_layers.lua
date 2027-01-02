-- The text files that say what is declared, and what they say for one computer.
--
--   layers.toml                     a table for each layer: priority, and computers if it doesn't apply to all
--   layers/<layer>/<target>.toml    what the layer declares about the entries of a target (declared_state.declared_entry_document)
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
--: local EntryPathWithState = entry_states.EntryPathWithState
--: local TextFileByPath = versioned_text_files.TextFileByPath
-- What applies to this computer. effective_declaration_layer_name: the layer that decides.
--: EffectiveDeclaration = { effective_declared_entry_path = List(String), effective_declared_state = entry_states.DeclaredEntryState, effective_declaration_layer_name = String }
-- blocked_declaration_paths: of blocked_declarations.
--: EffectiveTargetDeclarations = { effective_declaration_by_entry_key = Map(String, EffectiveDeclaration), blocked_declarations = List(engines.BlockedDeclaredEntry), blocked_declaration_paths = entry_states.EntryPathSet }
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

-- What a file says, entry by entry: that of a layer about a target, or the list of layers, whose entries are { <layer>, "priority" } and { <layer>, "computers" }.
-- Returns nil for any other file.
function M.read_declaration_file(toml_data_file_format, file_path, file_text)
	--: is(toml_data_file_format, data_file_entries.DataFileFormat); is(file_path, String); is(file_text, String)
	--: returns(Optional(entry_documents.DeclaredEntryDocument))
	if M.declaration_location_from_file_path(file_path) then return entry_documents.read_declared_entry_document(toml_data_file_format, file_text) end
	if file_path ~= M.LAYER_LIST_PATH then return nil end
	local file_entries = data_file_entries.read_data_file_entries(toml_data_file_format, file_text)
	local document = { stated_entry_by_key = {}, undecidable_stated_entries = file_entries.unreadable_data_file_entries } --: is(document, entry_documents.DeclaredEntryDocument)
	for _, entry in ipairs(file_entries.readable_data_file_entries) do
		document.stated_entry_by_key[entry_states.entry_key_from_path(entry.data_file_entry_path)] = { stated_entry_path = entry.data_file_entry_path, stated_entry_state = entry_states.create_value_state(entry.data_file_entry_value) }
	end
	return document
end

-- As edit_declared_entry_document(), for each file that read_declaration_file() reads.
function M.edit_declaration_file(toml_data_file_format, file_path, file_text, new_states)
	--: is(toml_data_file_format, data_file_entries.DataFileFormat); is(file_path, String); is(file_text, String); is(new_states, List(EntryPathWithState))
	--: returns(String, Nil)
	--: returns(Nil, String)
	if M.declaration_location_from_file_path(file_path) then return entry_documents.edit_declared_entry_document(toml_data_file_format, file_text, new_states) end
	local changes = {} --: is(changes, List(data_file_entries.DataFileEntryChange))
	for i, new_state in ipairs(new_states) do
		local state, value = new_state.stated_entry_state, nil --: is(value, Optional(targets.DeclaredValue))
		if state then
			if state.discriminator == "entry is absent" then return nil, "the list of layers has no absent entries" end
			value = state.expected_entry_value
		end
		changes[i] = { edited_entry_path = new_state.stated_entry_path, new_entry_value = value }
	end
	return data_file_entries.edit_data_file_entries(toml_data_file_format, file_text, changes)
end

-- Returns the layers, the one that overrides all others last, or nil and the reason why the list can't be relied on.
function M.read_declaration_layers(toml_data_file_format, layer_list_text)
	--: is(toml_data_file_format, data_file_entries.DataFileFormat); is(layer_list_text, String)
	--: returns(List(DeclarationLayer), Nil)
	--: returns(Nil, String)
	local file_entries = data_file_entries.read_data_file_entries(toml_data_file_format, layer_list_text)
	local unreadable = file_entries.unreadable_data_file_entries[1]
	if unreadable then return nil, unreadable.unreadable_entry_reason end
	local priorities, computer_lists, names = {}, {}, {} --: is(priorities, Map(String, Number)); is(computer_lists, Map(String, List(String))); is(names, Set(String))
	for _, entry in ipairs(file_entries.readable_data_file_entries) do
		local layer_name, field_name, value = entry.data_file_entry_path[1] or "", entry.data_file_entry_path[2], entry.data_file_entry_value
		names[layer_name] = true
		if #entry.data_file_entry_path == 2 and field_name == "priority" and type(value) == "table" and value.discriminator == "integer" then priorities[layer_name] = tonumber(value.decimal_integer_text)
		elseif #entry.data_file_entry_path == 2 and field_name == "computers" and type(value) == "table" and value.discriminator == "declared list" then
			local computer_ids = {} --: is(computer_ids, List(String))
			for i, item in ipairs(value.declared_list_items) do
				if type(item) ~= "string" then return nil, "computers of the layer " .. layer_name .. " has to be a list of texts" end
				computer_ids[i] = item
			end
			computer_lists[layer_name] = computer_ids
		else return nil, entry_states.entry_key_from_path(entry.data_file_entry_path) .. " isn't the priority or the computers of a layer" end
	end
	local layers = {} --: is(layers, List(DeclarationLayer))
	for layer_name in pairs(names) do
		local priority = priorities[layer_name]
		if not priority then return nil, "the layer " .. layer_name .. " has no priority" end
		layers[#layers + 1] = { declaration_layer_name = layer_name, declaration_layer_priority = priority, declaration_layer_computer_ids = computer_lists[layer_name] }
	end
	table.sort(layers, function(a, b)
		if a.declaration_layer_priority ~= b.declaration_layer_priority then return a.declaration_layer_priority < b.declaration_layer_priority end
		return a.declaration_layer_name < b.declaration_layer_name
	end)
	return layers, nil
end

function M.does_layer_apply_to_computer(layer, computer_id)
	--: is(layer, DeclarationLayer); is(computer_id, String)
	--: returns(Boolean)
	local computer_ids = layer.declaration_layer_computer_ids
	if not computer_ids then return true end
	for _, listed_computer_id in ipairs(computer_ids) do if listed_computer_id == computer_id then return true end end
	return false
end

-- applicable_layers: those that apply to the computer, in the order of read_declaration_layers().
function M.resolve_target_declarations(toml_data_file_format, text_files, applicable_layers, target_key)
	--: is(toml_data_file_format, data_file_entries.DataFileFormat); is(text_files, TextFileByPath); is(applicable_layers, List(DeclarationLayer)); is(target_key, String)
	--: returns(EffectiveTargetDeclarations)
	local resolved = { effective_declaration_by_entry_key = {}, blocked_declarations = {}, blocked_declaration_paths = entry_states.create_entry_path_set() } --: is(resolved, EffectiveTargetDeclarations)
	local function block(entry_path, cause, reason)
		--: is(entry_path, List(String)); is(cause, OneOf("declaration unreadable", "declarations contradict each other")); is(reason, String)
		--: returns()
		resolved.blocked_declarations[#resolved.blocked_declarations + 1] = { blocked_target_key = target_key, blocked_entry_path = entry_path, entry_block_cause = cause, entry_block_reason = reason }
		entry_states.add_entry_path(resolved.blocked_declaration_paths, entry_path)
	end
	local declared_paths = entry_states.create_entry_path_set()
	for _, layer in ipairs(applicable_layers) do
		local file_path = M.declaration_file_path_from_location({ located_declaration_layer_name = layer.declaration_layer_name, located_declaration_target_key = target_key })
		local document = entry_documents.read_declared_entry_document(toml_data_file_format, text_files[file_path] or "")
		for _, undecidable in ipairs(document.undecidable_stated_entries) do block(undecidable.unreadable_entry_path, "declaration unreadable", file_path .. ": " .. undecidable.unreadable_entry_reason) end
		for entry_key, entry in pairs(document.stated_entry_by_key) do
			local state = entry.stated_entry_state
			if not state then continue end
			resolved.effective_declaration_by_entry_key[entry_key] = { effective_declared_entry_path = entry.stated_entry_path, effective_declared_state = state, effective_declaration_layer_name = layer.declaration_layer_name }
			entry_states.add_entry_path(declared_paths, entry.stated_entry_path)
		end
	end
	for _, declaration in pairs(resolved.effective_declaration_by_entry_key) do
		if entry_states.has_ancestor_or_descendant(declared_paths, declaration.effective_declared_entry_path) then
			block(declaration.effective_declared_entry_path, "declarations contradict each other", "one layer declares a value where another one declares a record")
		end
	end
	return resolved
end

return M

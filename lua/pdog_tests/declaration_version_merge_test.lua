-- Merging versions of the files that say what is declared (declared_state.declaration_version_merge), and deciding single entries (declared_state.target_entry_decision).
local data_file_entries = require("declared_state.data_file_entries")
local declaration_layers = require("declared_state.declaration_layers")
local declaration_version_merge = require("declared_state.declaration_version_merge")
local entry_documents = require("declared_state.declared_entry_document")
local entry_states = require("declared_state.declared_entry_state")
local languages = require("data.languages")
local target_entry_decision = require("declared_state.target_entry_decision")
local support = ...
local eq = support.eq
local T = {}

local TOML_FORMAT = assert(data_file_entries.find_data_file_format("toml", assert(languages.find_format_by_file_name("a.toml")).language))
local PATH, LAYERS = "layers/everywhere/app.toml", "[everywhere]\npriority = 0\n"

-- Takes the texts of one file in each version. common: a list. Returns the merged text and the keys of the entries in conflict.
local function merge(common, current, other, decisions)
	local common_versions = {}
	for i, text in ipairs(common) do common_versions[i] = { ["layers.toml"] = LAYERS, [PATH] = text or nil } end
	local merged = declaration_version_merge.merge_declaration_versions(TOML_FORMAT, common_versions, { ["layers.toml"] = LAYERS, [PATH] = current }, { ["layers.toml"] = LAYERS, [PATH] = other }, decisions or {})
	local keys = {}
	for i, conflict in ipairs(merged.remaining_declaration_conflicts) do keys[i] = entry_states.entry_key_from_path(conflict.conflicting_file_entry_path) end
	return merged.merged_declaration_files[PATH], table.concat(keys, " ")
end

function T.both_sides_keep_their_comments()
	local text, conflicts = merge({ "[entries]\na = 1\nb = 1\nc = 1\nd = 1\n" }, "# mine\n[entries]\na = 2\nb = 1\nc = 1\nd = 1\n", "[entries]\na = 1\nb = 1\nc = 1\nd = 2 # theirs\n")
	eq(text, "# mine\n[entries]\na = 2\nb = 1\nc = 1\nd = 2 # theirs\n")
	eq(conflicts, "")
	-- Lines next to each other can't be merged as text, but entries can.
	text, conflicts = merge({ "[entries]\na = 1\nb = 1\n" }, "# mine\n[entries]\na = 2\nb = 1\n", "[entries]\na = 1\nb = 2\n")
	eq(text, "# mine\n[entries]\na = 2\nb = 2\n")
	eq(conflicts, "")
end

function T.the_same_entry_changed_twice()
	local common, current, other = { "[entries]\na = 1\nb = 1\n" }, "[entries]\na = 2\nb = 1\n", "[entries]\na = 3\nb = 3\n"
	local _, conflicts = merge(common, current, other)
	eq(conflicts, "/a")
	local text
	text, conflicts = merge(common, current, other, { { merged_declaration_file_path = PATH, merged_declaration_entry_path = { "a" }, kept_declaration_version = "other version" } })
	eq(text, "[entries]\na = 3\nb = 3\n")
	eq(conflicts, "")
	_, conflicts = merge(common, current, "[absent]\na = true\n\n[entries]\nb = 1\n")
	eq(conflicts, "/a")
end

-- With two common versions, an entry that equals only one of them isn't unchanged.
function T.several_common_versions_have_to_agree()
	local _, conflicts = merge({ "[entries]\na = 1\n", "[entries]\na = 2\n" }, "[entries]\na = 1\n", "[entries]\na = 2\n")
	eq(conflicts, "/a")
	_, conflicts = merge({ "[entries]\na = 1\n", "[entries]\na = 1\nb = 1\n" }, "[entries]\na = 1\nb = 1\n", "[entries]\na = 2\nb = 1\n")
	eq(conflicts, "")
end

function T.files_that_cannot_be_read_or_were_deleted()
	local text, conflicts = merge({ "[entries]\na = 1\n" }, "[entries]\na = \n", "[entries]\na = 2\n")
	eq(text, "[entries]\na = \n")
	eq(conflicts, "")
	text, conflicts = merge({ "[entries]\na = 1\n" }, nil, "[entries]\na = 2\n")
	eq(text, nil)
	eq(conflicts, "/a")
	text, conflicts = merge({ "[entries]\na = 1\n" }, nil, "[entries]\na = 1\n")
	eq(text, nil)
	eq(conflicts, "")
end

function T.file_names_are_safe()
	for _, name in ipairs({ "a/b", "..", ".git", "ä b", "100%", "A" }) do
		local path = declaration_layers.declaration_file_path_from_location({ located_declaration_layer_name = name, located_declaration_target_key = name })
		assert(path:find("^layers/[%w_-][%w._%%-]*/[%w._%%-]+%.toml$") or path:find("^layers/%%[%w._%%-]*/[%w._%%-]+%.toml$"), path)
		local location = assert(declaration_layers.declaration_location_from_file_path(path))
		eq(location.located_declaration_layer_name, name) eq(location.located_declaration_target_key, name)
	end
end

function T.documents_keep_their_formatting()
	local value = entry_states.create_value_state
	local text = "# top\n[entries]\na = 1 # one\n\n[entries.t]\n  b  = 'x'\n"
	local function edit(source, path, state) return assert(entry_documents.edit_declared_entry_document(TOML_FORMAT, source, { { stated_entry_path = path, stated_entry_state = state } })) end
	eq(edit(text, { "t", "b" }, value("y")), (text:gsub("'x'", "'y'")))
	local added = edit(text, { "c" }, entry_states.entry_is_absent)
	eq(edit(added, { "c" }, nil), text)
	local document = entry_documents.read_declared_entry_document(TOML_FORMAT, added)
	eq(document.stated_entry_by_key["/c"].stated_entry_state.discriminator, "entry is absent")
	-- The same entry with a value and absent.
	document = entry_documents.read_declared_entry_document(TOML_FORMAT, "[entries]\na = 1\n[absent]\na = true\n")
	eq(entry_states.entry_key_from_path(document.undecidable_stated_entries[1].unreadable_entry_path), "/a")
end

-- D: declared, T: target, A: agreed, O: original. "-" is absent, "" is nothing.
function T.every_situation_of_an_entry()
	local function state(text)
		if text == "" then return nil end
		return text == "-" and entry_states.entry_is_absent or entry_states.create_value_state(text)
	end
	for _, row in ipairs({
		{ "x", "x", "", "", "already in agreement" }, { "x", "x", "y", "y", "already in agreement" }, { "-", "-", "x", "x", "already in agreement" },
		{ "x", "-", "", "", "write to target" }, { "x", "y", "", "", "conflict" }, { "-", "y", "", "", "conflict" },
		{ "x", "y", "y", "-", "write to target" }, { "-", "y", "y", "-", "write to target" }, { "x", "-", "-", "-", "write to target" },
		{ "x", "y", "x", "-", "declare target state" }, { "x", "-", "x", "-", "declare target state" },
		{ "x", "y", "z", "-", "conflict" }, { "x", "-", "z", "-", "conflict" }, { "-", "y", "z", "-", "conflict" },
		{ "", "x", "x", "y", "restore state before declaration" }, { "", "x", "x", "-", "restore state before declaration" }, { "", "-", "-", "y", "restore state before declaration" },
		{ "", "x", "x", "x", "forget agreement" }, { "", "y", "x", "-", "forget agreement" }, { "", "y", "x", "", "forget agreement" }, { "", "x", "x", "", "forget agreement" },
	}) do
		eq(target_entry_decision.decide_target_entry({ current_declared_state = state(row[1]), current_target_state = state(row[2]), agreed_entry_state = state(row[3]), state_before_declaration = state(row[4]) }), row[5], table.concat(row, "|"))
	end
end

return T

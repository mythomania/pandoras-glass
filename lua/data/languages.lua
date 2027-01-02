-- Which language a file with data is in, by its name, and what is pasted from another one.
--
--   languages.of(name) -> the Format of such a file, or nil if nothing here can read it. languages.formats: all of them
--     Format: id; label: what people call it; language: a Language (data.language); is_large(content): whether opening it as a tree or a change there would take long: a quarter of a second or more
local language = require("data.language")
local format_names = require("data.format_names")
local new_ini = require("data.ini")
local new_json = require("data.json")
local parts = require("data.edit_parts")
local pieces = require("text.piece_tree")
local split = require("data.incremental_tree")
local toml = require("data.toml")
local tree = require("data.syntax_tree")
local yaml = require("data.yaml")

local M = {}

--: local Language = language.Language
--: local Node = tree.Node
--: local Inline = tree.Inline

-- A value of any language as JSON.
local function json_inline(node)
	--: is(node, Node)
	local out = {} --: is(out, List(String))
	if node.node_type == "record" or node.node_type == "list" then
		for i, one in ipairs(node.items) do
			local own, why = json_inline(one)
			if not own then return nil, why end
			out[i] = node.node_type == "record" and parts.quoted(one.entry.name or "") .. ": " .. own or own
		end
		if node.node_type == "list" then return "[" .. table.concat(out, ", ") .. "]", nil end
		return #out == 0 and "{}" or "{ " .. table.concat(out, ", ") .. " }", nil
	elseif node.node_type == "nothing" then return "null", nil
	elseif node.node_type == "yes or no" then return node.value:lower(), nil
	elseif node.node_type == "same" then
		local other = node.alias_target
		if not other then return nil, "JSON has no aliases: *" .. node.value .. "." end
		return json_inline(other)
	elseif node.node_type == "number" then
		local source = node.value:gsub("_", ""):gsub("^%+", "")
		if source:find("^%-?0$") or source:find("^%-?[1-9]%d*$") or source:find("^%-?%d+%.%d+$") and not source:find("^%-?0%d") or source:find("^%-?[1-9]%d*%.?%d*[eE][-+]?%d+$") and not source:find("%.[eE]") then return source, nil end
		return nil, "JSON has no number like " .. node.value .. "."
	elseif node.node_type == "mistake" then return nil, node.entry.error_message or "" end
	return parts.quoted(node.value), nil
end
--: is(json_inline, Inline)

-- The same language, which also takes what is written as YAML (and so as JSON) or as TOML.
local function open_to_others(own, inline)
	--: is(own, Language); is(inline, Inline)
	--: returns(Language)
	local pieces = own.pieces
	local out = { read = own.read, source_of = own.source_of, typed_of = own.typed_of, glimpse = own.glimpse, copied = own.copied, pieces = function(pasted, needs_names)
		--: is(pasted, String); is(needs_names, Boolean)
		local known, why = pieces(pasted, needs_names)
		if known then return known, nil end
		for _, nodes in ipairs({ toml.nodes, yaml.nodes }) do
			local read = nodes(pasted)
			local top = read and read.root.items[1]
			if not top or not tree.is_holder(top) or #top.items == 0 or needs_names and top.node_type ~= "record" then continue end
			local new = {} --: is(new, List(language.New))
			for i, one in ipairs(needs_names and top.items or { top }) do
				local source, no = inline(one)
				if not source then return nil, no end
				new[i] = { name = needs_names and one.entry.name or nil, source = source }
			end
			return new, nil
		end
		return nil, why
	end } --: is(out, Language)
	return out
end

-- YAML, TOML and INI are quick up to here if they can be read in parts.
local MOST = 4 * 2 ^ 20
--: Format = { id = String, label = String, language = Language, is_large = Function({ pieces.PieceTree }, { Boolean }) }
local formats = {} --: is(formats, List(Format))
local by_ending, by_name = {}, {}
--: is(by_ending, Map(String, Format)); is(by_name, Map(String, Format))
local function add(id, most_bytes, language_, endings, names)
	--: is(id, String); is(most_bytes, Number); is(language_, Language); is(endings, String); is(names, String)
	--: returns(Format)
	local label = id
	for _, one in ipairs(format_names.formats) do if one.id == id then label = one.label end end
	local own = { id = id, label = label, language = language_, is_large = function(content)
		local size = content.byte_count
		return size > most_bytes and (size > MOST or not split.can_split_text(language_, pieces.get_text(content)))
	end } --: is(own, Format)
	formats[#formats + 1] = own
	for one in endings:gmatch("%S+") do by_ending[one] = own end
	for one in names:gmatch("%S+") do by_name[one] = own end
	return own
end
-- Measured with lists of small records on a Ryzen 9 9900X, reading, changing one value and reading again. JSON is only read where it's looked at: a change takes 2 ms in 57 MB, but 0.3 s in 4 MB with 70,000 names in one record.
local JSON, YAML, TOML, INI = MOST, 4.5e5, 3.5e5, 7.5e5

add("json", JSON, open_to_others(new_json({ has_lines = false, is_loose = false }), json_inline), "json geojson topojson jsonld webmanifest ipynb har gltf webapp avsc", "flake.lock")
-- JSON Lines: https://jsonlines.org
add("jsonl", JSON, open_to_others(new_json({ has_lines = true, is_loose = false }), json_inline), "jsonl ndjson", "")
add("jsonc", JSON, open_to_others(new_json({ has_lines = false, is_loose = true }), json_inline), "jsonc code-workspace", "")
add("yaml", YAML, open_to_others(yaml.language, yaml.inline), "yaml yml", ".clang-format .clang-tidy")
add("toml", TOML, open_to_others(toml.language, toml.inline), "toml", "cargo.lock poetry.lock uv.lock pdm.lock")

local ini = new_ini({ comments = "#;", sections = true, equals = " = ", separators = "=:", is_shell = false, continues = false, is_indented = true })
add("ini", INI, ini, "ini cfg", ".editorconfig .gitmodules .gitconfig .npmrc")
-- https://specifications.freedesktop.org/desktop-entry-spec/latest/
add("desktop", INI, new_ini({ comments = "#", sections = true, equals = "=", separators = "=", is_shell = false, continues = false, is_indented = false }), "desktop directory theme", "")
-- systemd.syntax(7)
add("unit", INI, new_ini({ comments = "#;", sections = true, equals = "=", separators = "=", is_shell = false, continues = true, is_indented = false }), "service socket timer mount automount swap target path slice scope network netdev link nspawn", "")
add("properties", INI, new_ini({ comments = "#!", sections = false, equals = "=", separators = "=:", is_shell = false, continues = true, is_indented = false }), "properties", "")
local env = add("env", INI, new_ini({ comments = "#", sections = false, equals = "=", separators = "=", is_shell = true, continues = false, is_indented = false }), "env", "")

function M.find_format_by_file_name(name)
	--: is(name, String)
	--: returns(Optional(Format))
	name = (name:match("[^/]*$") or name):lower()
	local known = by_name[name] or by_ending[name:match("%.([%w%-]+)$") or ""]
	if known then return known end
	-- .env.local, .env.production
	return name:find("^%.env%.") and env or nil
end

M.formats = formats

return M

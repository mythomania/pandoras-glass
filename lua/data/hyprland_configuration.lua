-- Hyprland's hyprland.conf, as a Language (data.language). Hyprland reads it before version 0.57, the later versions read hyprland.lua.
-- Follows CConfig::parseLine and getNextLine of https://github.com/hyprwm/hyprlang/blob/main/src/config.cpp
--
--   name = value     A name can be there several times, as bind. All values are texts. Variables such as $mod aren't replaced.
--   category {       A record. Categories can be nested. The opening brace ends its line, and the closing one has a line of its own.
--   }
--   # comment        Also at the end of a line. ## stands for a # in a value.
--   \ at the end of a line goes on in the next.
--
-- What stands between `# hyprlang if VARIABLE` and `# hyprlang endif` has the node type "conditional": whether it counts is only known when Hyprland runs.
--
-- The source of a value is the value, and ## is only written in the file. The source of a category is "{", its lines, and "}".
local data_languages = require("data.language")
local parts = require("data.edit_parts")

local M = {}

--: local tree = require("data.syntax_tree")
--: local New = data_languages.New
--: local Node = tree.Node
--: local Span = tree.Span
-- All from data.syntax_tree: new, finish and language.
--: HyprlandConfigurationLanguageDependencies = {
--:   create_syntax_node = Function({ String, Number, Number }, { Node }),
--:   finish_syntax_tree = Function({ String, Node, List(Span), Optional(String), Optional(Function({}, {})) }, { tree.Read }),
--:   create_language_from_specification = Function({ tree.Spec }, { data_languages.Language }),
--: }
--: is_data_type(HyprlandConfigurationLanguageDependencies)

local create_part, FAILED = parts.create_part, parts.FAILED
local INDENTATION = "    "

local function trim(text)
	--: is(text, String)
	--: returns(String)
	return text:match("^%s*(.-)%s*$") or ""
end

-- Returns the line without its comment and with "#" for "##", and where the comment begins in the line, or nil if it has none.
local function split_off_comment(line)
	--: is(line, String)
	--: returns(String, Optional(Number))
	local text, removed_byte_count, position = line, 0, line:find("#", 1, true)
	while position do
		if text:sub(position + 1, position + 1) ~= "#" then return text:sub(1, position - 1), position + removed_byte_count end
		text, removed_byte_count = text:sub(1, position) .. text:sub(position + 2), removed_byte_count + 1
		position = text:find("#", position + 2, true)
	end
	return text, nil
end

-- Returns 1 if the comment begins a condition, -1 if it ends one, and 0 otherwise.
local function read_condition_change(comment_text)
	--: is(comment_text, String)
	--: returns(Number)
	local words = trim(comment_text)
	if words:sub(1, 8) ~= "hyprlang" then return 0 end
	for word in words:gmatch("%s+(%S+)") do
		if word == "noerror" then return 0 elseif word == "endif" then return -1 elseif word == "if" then return 1 end
	end
	return 0
end

local function find_source_mistake(source)
	--: is(source, String)
	--: returns(Optional(String))
	if source:find("[\r\n]") then return "Multiline values aren't supported here." end
	if source:find("^%s") or source:find("%s$") then return "Leading and trailing spaces aren't kept in this format." end
	if source:sub(-1) == "\\" then return "A value here can't end with \\." end
	return nil
end

local function is_category_source(source)
	--: is(source, String)
	--: returns(Boolean)
	return source:sub(1, 2) == "{\n"
end

local function write_entry(name, source, margin)
	--: is(name, String); is(source, String); is(margin, String)
	--: returns(String)
	if is_category_source(source) then return margin .. name .. " " .. (source:gsub("\n([^\n])", "\n" .. margin .. "%1")) end
	local value = source:gsub("#", "##")
	return margin .. name .. " =" .. (value == "" and "" or " " .. value)
end

function M.create_hyprland_configuration_language(dependencies)
	--: is(dependencies, HyprlandConfigurationLanguageDependencies)
	--: returns(data_languages.Language)
	local create_syntax_node = dependencies.create_syntax_node

	local function read(text, pause)
		--: is(text, String); is(pause, Optional(Function({}, {})))
		--: returns(tree.Read)
		local root, top, comments = create_syntax_node("file", 0, #text), create_syntax_node("record", 0, #text), {} --: is(comments, List(Span))
		top.style = "root"
		root.items[1] = top
		local open_records, condition_depth, position = { top }, 0, 1 --: is(open_records, List(Node))
		while position <= #text do
			if pause then pause() end
			local record = open_records[#open_records] or top
			-- The line with those that it goes on in, and where it ends.
			local line_end = (text:find("\n", position, true) or #text + 1) - 1
			local line, has_several_lines = text:sub(position, line_end), false
			while line:sub(-1) == "\\" and line_end < #text do
				local next_end = (text:find("\n", line_end + 2, true) or #text + 1) - 1
				line, line_end, has_several_lines = (line:sub(1, -2):gsub("%s+$", "")) .. text:sub(line_end + 2, next_end), next_end, true
			end
			local first = text:find("[^%s]", position)
			local next_position = line_end + 2
			if not first or first > line_end then
				position = next_position
				continue
			end
			local function add_comment(comment_from)
				--: is(comment_from, Number)
				--: returns()
				local comment = { from = comment_from - 1, to = comment_from - 1 + #(text:sub(comment_from, line_end):gsub("%s+$", "")) } --: is(comment, Span)
				comments[#comments + 1], record.comments[#record.comments + 1] = comment, comment
			end
			if text:sub(first, first) == "#" then
				add_comment(first)
				condition_depth = math.max(0, condition_depth + read_condition_change(trim(line):sub(2)))
				position = next_position
				continue
			end
			local content, comment_position = split_off_comment(line)
			local meaning = trim(content)
			local comment_from = not has_several_lines and comment_position and position + comment_position - 1 or nil
			local content_end = comment_from and comment_from - 1 or line_end
			while content_end >= first and text:find("^%s", content_end) do content_end = content_end - 1 end
			local equals, is_conditional = text:find("=", first, true), condition_depth > 0
			if meaning == "}" and #open_records > 1 then
				record.entry.value_to, record.entry.end_byte, record.entry.full_end_byte = content_end, content_end, content_end
				open_records[#open_records] = nil
				record = open_records[#open_records] or top
				if comment_from then add_comment(comment_from) end
				position = next_position
				continue
			end
			local node = nil --: is(node, Optional(Node))
			local name = nil --: is(name, Optional(String))
			local name_end = first
			if equals and equals <= content_end then
				local value_from = text:find("[^ \t\r]", equals + 1) or equals + 1
				if value_from > content_end then value_from = equals + 1 end
				name = trim(text:sub(first, equals - 1))
				name_end = first + #name
				-- A comment at the end of several lines would go with the value if that is replaced.
				local is_readable = not is_conditional and not (has_several_lines and comment_position)
				local value_node = create_syntax_node(is_readable and "text" or "conditional", value_from - 1, math.max(value_from - 1, content_end))
				value_node.value = trim(meaning:match("=(.*)$") or "")
				if name == "" then value_node.entry.error_message = "Missing name." end
				node = value_node
			elseif meaning:sub(-1) == "{" and not has_several_lines then
				name = trim(text:sub(first, content_end - 1))
				name_end = first + #name
				local category = create_syntax_node("record", content_end - 1, content_end)
				category.style = "flow"
				if is_conditional then
					-- What is in it is read, but belongs to nothing.
					node = create_syntax_node("conditional", content_end - 1, content_end)
				else node = category end
				open_records[#open_records + 1] = category
				category.entry.error_message = "Missing closing }."
			else
				node = create_syntax_node("mistake", first - 1, content_end)
				node.entry.error_message = meaning == "}" and "There is nothing to close here." or "A line needs a name, = and a value."
			end
			if node then
				local entry = node.entry
				entry.name, entry.name_from, entry.name_to = name, first - 1, name_end - 1
				entry.start_byte, entry.first = first - 1, first - 1
				entry.end_byte, entry.full_end_byte = math.max(entry.value_to, entry.name_to), math.max(entry.value_to, entry.name_to)
				record.items[#record.items + 1] = node
			end
			if comment_from then add_comment(comment_from) end
			position = next_position
		end
		-- Only those that are still open lack their closing brace.
		local function clear_closed(record)
			--: is(record, Node)
			--: returns()
			for _, item in ipairs(record.items) do
				if item.node_type ~= "record" then continue end
				local is_open = false
				for _, open_record in ipairs(open_records) do is_open = is_open or open_record == item end
				if not is_open then item.entry.error_message = nil end
				clear_closed(item)
			end
		end
		clear_closed(top)
		return dependencies.finish_syntax_tree(text, root, comments, nil, pause)
	end

	local spec = {
		read = read,
		value = function(source)
			--: is(source, String)
			--: returns(Optional(Node), Optional(String), Number)
			if is_category_source(source) then
				local category = read("category " .. source, nil)
				local record = category.root.items[1] and category.root.items[1].items[1]
				if not record or #category.mistakes > 0 then return nil, FAILED, 0 end
				return record, nil, #category.comments
			end
			local mistake = find_source_mistake(source)
			if mistake then return nil, mistake, 0 end
			local node = create_syntax_node("text", 0, #source)
			node.value = source
			return node, nil, 0
		end,
		set = function(_, node, source)
			--: is(_, String); is(node, Node); is(source, String)
			if node.node_type ~= "text" then return nil, FAILED end
			local mistake = find_source_mistake(source)
			if mistake then return nil, mistake end
			local entry = node.entry
			local space = entry.value_from == entry.value_to and source ~= "" and " " or ""
			return { create_part(_, entry.value_from, entry.value_to, space .. source:gsub("#", "##")) }, nil
		end,
		rename = function(text, node, name)
			--: is(text, String); is(node, Node); is(name, String)
			if trim(name) ~= name or name == "" or name:find("[=#\r\n{}]") then return nil, "“" .. name .. "” isn't a valid name in this format." end
			return { create_part(text, node.entry.name_from, node.entry.name_to, name) }, nil
		end,
		move = function(text, first_node, second_node)
			--: is(text, String); is(first_node, Node); is(second_node, Node)
			local first, second = first_node.entry, second_node.entry
			return { create_part(text, first.first, first.full_end_byte, text:sub(second.first + 1, second.full_end_byte)), create_part(text, second.first, second.full_end_byte, text:sub(first.first + 1, first.full_end_byte)) }, nil
		end,
		remove = function(text, holder, removed_keys)
			--: is(text, String); is(holder, Node); is(removed_keys, Set(String))
			local inside = holder.inside
			if not inside then return nil, FAILED end
			local removed_parts = parts.comments_gone(text, inside, removed_keys)
			for _, item in ipairs(holder.items) do
				if not removed_keys[item.entry.key] then continue end
				local _, _, line_begin = parts.margin(text, item.entry.first)
				local line_end = text:find("\n", item.entry.full_end_byte + 1, true)
				removed_parts[#removed_parts + 1] = create_part(text, line_begin, line_end or #text, "")
			end
			return removed_parts, nil
		end,
		add = function(text, holder, preceding_entry_count, new_entries)
			--: is(text, String); is(holder, Node); is(preceding_entry_count, Number); is(new_entries, List(New))
			if holder.node_type ~= "record" then return nil, preceding_entry_count, FAILED end
			local preceding, following = holder.items[preceding_entry_count], holder.items[1]
			local sibling, margin = preceding or following, ""
			if sibling then margin = parts.margin(text, sibling.entry.start_byte)
			elseif holder.style ~= "root" then margin = parts.margin(text, holder.entry.start_byte) .. INDENTATION end
			local lines = {} --: is(lines, List(String))
			for i, new_entry in ipairs(new_entries) do
				if not is_category_source(new_entry.source) then
					local mistake = find_source_mistake(new_entry.source)
					if mistake then return nil, preceding_entry_count, mistake end
				end
				lines[i] = write_entry(new_entry.name or "", new_entry.source, margin)
			end
			local added_text = table.concat(lines, "\n")
			if preceding then
				local line_end = (text:find("\n", preceding.entry.full_end_byte + 1, true) or #text + 1) - 1
				return { create_part(text, line_end, line_end, "\n" .. added_text) }, preceding_entry_count, nil
			elseif following then
				local _, _, line_begin = parts.margin(text, following.entry.first)
				return { create_part(text, line_begin, line_begin, added_text .. "\n") }, 0, nil
			elseif holder.style ~= "root" then
				local line_end = (text:find("\n", holder.entry.value_from + 1, true) or #text + 1) - 1
				return { create_part(text, line_end, line_end, "\n" .. added_text) }, 0, nil
			end
			return { create_part(text, #text, #text, (text:find("[^\n]$") and "\n" or "") .. added_text .. "\n") }, 0, nil
		end,
		goes_with = function(node) return node end,
		source_of = function(typed_text, value_kind)
			--: is(typed_text, String); is(value_kind, String)
			if value_kind == "number" then return nil, "All values are strings in this format." end
			local mistake = find_source_mistake(typed_text)
			if mistake then return nil, mistake end
			return typed_text, "text"
		end,
		typed_of = function(text, entry)
			--: is(text, String); is(entry, data_languages.Entry)
			local written = text:sub(entry.value_from + 1, entry.value_to)
			if entry.node_type ~= "text" then return written, false, nil end
			local joined = written:gsub("%s*\\\n", "")
			return trim((split_off_comment(joined))), false, nil
		end,
		copied = function(text, copied_nodes)
			--: is(text, String); is(copied_nodes, List(Node))
			local copied_lines = {} --: is(copied_lines, List(String))
			for i, node in ipairs(copied_nodes) do copied_lines[i] = text:sub(node.entry.start_byte + 1, node.entry.end_byte) end
			return table.concat(copied_lines, "\n") .. "\n"
		end,
		pieces = function(pasted_text, _)
			--: is(pasted_text, String)
			local pasted = read((pasted_text:gsub("\r\n", "\n")), nil)
			local record, new_entries = pasted.root.items[1], {} --: is(new_entries, List(New))
			local mistake = pasted.mistakes[1]
			if mistake then return nil, "Can't paste: " .. mistake.error_message end
			for i, item in ipairs(record and record.items or {}) do
				if item.node_type == "conditional" then return nil, "Can't paste conditions." end
				new_entries[i] = { name = item.entry.name, source = item.node_type == "record" and pasted_text:sub(item.entry.value_from + 1, item.entry.value_to) or item.value }
			end
			if #new_entries == 0 then return nil, "Nothing to paste." end
			return new_entries, nil
		end,
	} --: is(spec, tree.Spec)
	return dependencies.create_language_from_specification(spec)
end

return M

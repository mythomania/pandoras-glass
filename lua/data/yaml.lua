-- YAML as a person has it in a file, for looking and changing (data.language). How it's read is in data.yaml_read.
--
--   yaml.language: a Language
--   yaml.text_source(text, like, in_brackets) -> how a text is written: plain where nobody can take it for something else, or in the quotes of `like` (tree.Node's styles). nil and why: YAML can't have it
--   yaml.name_source(name) -> how a name is written
--   yaml.inline: a tree.Inline, which always can
--   yaml.nodes(pasted) -> the Read of a text that somebody has pasted, or nil if it isn't YAML; and the text that its places are of
local cuts = require("data.cuts")
local edits = require("text.edit")
local json = require("web.json")
local language = require("data.language")
local parts = require("data.parts")
local split = require("data.split")
local reader = require("data.yaml_read")
local tree = require("data.tree")

local M = {}

--: local Entry = language.Entry
--: local New = language.New
--: local Node = tree.Node
--: local Part = edits.Part

local find, sub = string.find, string.sub
local part, FAILED = parts.part, parts.FAILED
local is_holder = tree.is_holder
local STEP = 2

-- Texts --------------------------------------------------------------------------------------------

local function is_plain(text, in_brackets)
	--: is(text, String); is(in_brackets, Boolean)
	if reader.kind_of(text) ~= "text" or reader.doubt(text) or reader.is_date(text) then return false end
	if find(text, "[%z\1-\31\127]") or find(text, "^[%s,%[%]{}#&*!|>'\"%%@`=]") or find(text, "%s$") or find(text, "^[-?:]$") or find(text, "^[-?:]%s") or find(text, "^%-%-%-") or find(text, "^%.%.%.") or text == "<<" then return false end
	if find(text, ":%s") or find(text, ":$") or find(text, "%s#") then return false end
	return not in_brackets or not find(text, "[,%[%]{}]") and not find(text, "^[-?:]")
end

function M.text_source(text, like, in_brackets)
	--: is(text, String); is(like, String); is(in_brackets, Boolean)
	if not json.is_utf8(text) then return nil, "It isn't UTF-8." end
	local has_control = find(text, "[%z\1-\8\11-\31\127]") ~= nil
	local lines = text:match("^(.-)\n*$") or text
	if (like == "|" or like == ">") and not in_brackets and not has_control and find(text, "\n", 1, true) and lines ~= "" and not find(lines, "^[ \t\n]") then
		local after, pad = #text - #lines, (" "):rep(STEP)
		return "|" .. (after == 0 and "-" or after > 1 and "+" or "") .. "\n" .. pad .. lines:gsub("\n([^\n])", "\n" .. pad .. "%1") .. ("\n"):rep(after - 1), nil
	end
	local single = "'" .. text:gsub("'", "''") .. "'"
	local can_be_single = not has_control and not find(text, "[\n\t]")
	if like == "'" and can_be_single then return single, nil end
	if like ~= '"' and is_plain(text, in_brackets) then return text, nil end
	if like ~= '"' and can_be_single and find(text, '["\\]') and not find(text, "'", 1, true) then return single, nil end
	-- A text of JSON is one of YAML.
	return parts.quoted(text), nil
end
--: is_function(M.text_source, { String, String, Boolean }, { Optional(String), Optional(String) })
local text_source = M.text_source

-- like: a name beside it, as it's written.
local function name_as(name, like, in_brackets)
	--: is(name, String); is(like, String); is(in_brackets, Boolean)
	local first = like:sub(1, 1)
	local is_quoted = first == '"' or first == "'"
	-- `8080:` beside `9090:`, and `on:`, which has always been written so.
	if not is_quoted and name ~= "" and (reader.kind_of(like) ~= "text" and reader.kind_of(like) == reader.kind_of(name) or like:lower() == name:lower() or reader.is_date(like) and reader.is_date(name)) then return name end
	return text_source(name, is_quoted and first or "plain", in_brackets) or parts.quoted(name)
end
--: is_function(name_as, { String, String, Boolean }, { String })
function M.name_source(name)
	--: is(name, String)
	return name_as(name, "", false)
end

local function inline(node)
	--: is(node, Node)
	local out = {} --: is(out, List(String))
	if node.kind == "record" then
		for i, one in ipairs(node.items) do out[i] = name_as(one.entry.name or "", "", true) .. ": " .. inline(one) end
		return #out == 0 and "{}" or "{ " .. table.concat(out, ", ") .. " }"
	elseif node.kind == "list" then
		for i, one in ipairs(node.items) do out[i] = inline(one) end
		return "[" .. table.concat(out, ", ") .. "]"
	elseif node.kind == "text" then return (node.tag ~= "" and node.tag .. " " or "") .. (text_source(node.value, node.style == "'" and "'" or "plain", true) or parts.quoted(node.value))
	elseif node.kind == "same" then return "*" .. node.value
	elseif node.kind == "nothing" then return "null" end
	return node.value
end
--: is_function(inline, { Node }, { String })
function M.inline(node) return inline(node), nil end
--: is(M.inline, tree.Inline)

-- Places ----------------------------------------------------------------------------------------------

-- How far into its line a place is.
local function column(text, at)
	--: is(text, String); is(at, Number)
	local _, _, from = parts.margin(text, at)
	return at - from
end
--: is_function(column, { String, Number }, { Number })

-- All lines but the first further in, or less.
local function shifted(source, by)
	--: is(source, String); is(by, Number)
	if by == 0 or not find(source, "\n", 1, true) then return source end
	if by > 0 then return (source:gsub("\n([^\r\n])", "\n" .. (" "):rep(by) .. "%1")) end
	return (source:gsub("\n( *)", function(space)
		--: is(space, String)
		return "\n" .. space:sub(1 - by)
	end))
end
--: is_function(shifted, { String, Number }, { String })

-- From where on what is behind the name or the "-" counts, where that line ends without its comment, and where with it.
local function head_of(text, node)
	--: is(text, String); is(node, Node)
	local entry = node.entry
	local from = entry.name and (find(text, ":", entry.name_to + 1, true) or entry.name_to) or entry.from + 1
	local last = (find(text, "[\r\n]", from + 1) or #text + 1) - 1
	local behind, ends = entry.behind, last
	local comment = behind and find(text, behind, from + 1, true)
	if comment and comment <= last then ends = comment - 1 end
	while ends > from and find(sub(text, ends, ends), "%s") do ends = ends - 1 end
	return from, ends, last
end
--: is_function(head_of, { String, Node }, { Number, Number, Number })

-- A value that begins in the line of its name, in the place of what is there now.
local function replaced(text, node, source)
	--: is(text, String); is(node, Node); is(source, String)
	local entry, over = node.entry, node.over
	if over and over.kind ~= "file" and over.style == "block" then
		local _, ends, last = head_of(text, node)
		if entry.value_from > last then return { part(text, ends, ends, " " .. source), part(text, last, entry.value_to, "") } end
	end
	-- Where nothing is written there is no space before it either.
	local gap = entry.value_from == entry.value_to and find(sub(text, entry.value_from, entry.value_from), "[^%s%[{,]") and " " or ""
	return { part(text, entry.value_from, entry.value_to, gap .. source) }
end
--: is_function(replaced, { String, Node, String }, { List(Part) })

local ALIAS = "^%*.* needs &"
local function value(source)
	--: is(source, String)
	local read = reader.read(source, nil)
	local one = read.root.items[1]
	for _, each in ipairs(read.mistakes) do if not each.why:find(ALIAS) then return nil, each.why, 0 end end
	if not one or #read.root.items ~= 1 then return nil, "Only one value can be here.", 0 end
	return one, nil, #read.comments
end
--: is_function(value, { String }, { Optional(Node), Optional(String), Number })

-- How texts are written there: as the first one that is.
local function style_in(holder)
	--: is(holder, Optional(Node))
	for _, one in ipairs(holder and holder.items or {}) do if one.kind == "text" and one.tag == "" and (one.style == "plain" or one.style == '"' or one.style == "'") then return one.style end end
	return "plain"
end
--: is_function(style_in, { Optional(Node) }, { String })

local function is_in_brackets(node)
	--: is(node, Optional(Node))
	return node ~= nil and (node.style == "flow" or node.style == "pair")
end

-- Whether days are written there without quotes, which nearly everybody wants to be read as days.
local function has_date(node)
	--: is(node, Optional(Node))
	if not node then return false end
	if node.style == "plain" and reader.is_date(node.value) then return true end
	for _, one in ipairs(node.items) do if one.style == "plain" and reader.is_date(one.value) then return true end end
	return false
end

-- A source as it's written among these.
local function fitted(source, holder, old)
	--: is(source, String); is(holder, Optional(Node)); is(old, Optional(Node))
	local new, why = value(source)
	if not new then return nil, why end
	local in_brackets = is_in_brackets(holder)
	if new.kind == "text" and new.tag == "" and (new.style ~= "|" and new.style ~= ">" or in_brackets) then
		local was_text = old and old.kind == "text" and old.tag == ""
		local is_quoted = new.style == '"' or new.style == "'"
		if not is_quoted and reader.is_date(new.value) and has_date(old or holder) then return new.value, nil end
		local like = was_text and old and old.style or style_in(holder)
		-- Whoever types quotes wants them.
		if like == "plain" and not was_text and is_quoted then like = new.style end
		return text_source(new.value, like, in_brackets)
	end
	if new.kind == "yes or no" and old and old.kind == new.kind then
		local as, said = old.value, new.value
		if as == as:upper() then return said:upper(), nil elseif as:find("^%u") then return said:sub(1, 1):upper() .. said:sub(2), nil end
	end
	if in_brackets and new.style == "block" and is_holder(new) then return inline(new), nil end
	return source, nil
end
--: is_function(fitted, { String, Optional(Node), Optional(Node) }, { Optional(String), Optional(String) })

-- A list or record in brackets as lines, as it's written among others in lines.
local function in_lines(node)
	--: is(node, Node)
	local out = {} --: is(out, List(String))
	for i, one in ipairs(node.items) do
		local source = inline(one)
		-- Nothing stands around it now that a text would have to be told from.
		if one.kind == "text" and one.tag == "" then source = text_source(one.value, one.style == "'" and "'" or "plain", false) or source end
		out[i] = (node.kind == "record" and name_as(one.entry.name or "", "", false) .. ": " or "- ") .. source
	end
	return table.concat(out, "\n")
end
--: is_function(in_lines, { Node }, { String })

-- How much further in what is below a name begins, as the first time in the file: lists, for which that can be 0, and records.
local function dash_in(text)
	--: is(text, String)
	for space, inner in ("\n" .. text):gmatch("\n( *)[^%s#%-][^\n]*:[ \t]*\r?\n( *)%-[ \t]") do return math.max(0, #inner - #space) end
	return STEP
end
local function step_in(text)
	--: is(text, String)
	for space, inner in ("\n" .. text):gmatch("\n( *)[^%s#%-][^\n]*:[ \t]*\r?\n( +)[^%s#%-]") do if #inner > #space then return #inner - #space end end
	return STEP
end

-- An entry of a list or record whose entries begin `col` bytes into their lines. name: as it's written, or nil.
local function entry_source(text, name, source, col)
	--: is(text, String); is(name, Optional(String)); is(source, String); is(col, Number)
	local new = value(source)
	if new and new.style == "block" and is_holder(new) and #new.items > 0 then
		if not name then return "- " .. shifted(source, col + 2) end
		local far = col + (new.kind == "list" and dash_in(text) or step_in(text))
		return name .. ":\n" .. (" "):rep(far) .. shifted(source, far)
	end
	return (name and name .. ": " or "- ") .. shifted(source, col)
end
--: is_function(entry_source, { String, Optional(String), String, Number }, { String })

local function name_like(text, holder)
	--: is(text, String); is(holder, Node)
	local first = holder.items[1]
	return first and first.entry.name and sub(text, first.entry.name_from + 1, first.entry.name_to) or ""
end
--: is_function(name_like, { String, Node }, { String })

-- A piece of a text by itself, as if its first line began at 0.
local function lifted(text, from, to)
	--: is(text, String); is(from, Number); is(to, Number)
	return shifted(sub(text, from + 1, to), -column(text, from))
end
--: is_function(lifted, { String, Number, Number }, { String })

local function nodes_of(pasted)
	--: is(pasted, String)
	-- What was taken from further in.
	local space = pasted:match("^\n*( +)[^%s]")
	if space then pasted = ("\n" .. pasted):gsub("\n" .. space, "\n"):sub(2) end
	local read = reader.read(pasted, nil)
	for _, one in ipairs(read.mistakes) do if not one.why:find(ALIAS) then return nil, pasted end end
	return read, pasted
end
--: is_function(nodes_of, { String }, { Optional(tree.Read), String })
M.nodes = nodes_of

local spec = { read = reader.read, value = value, set = function(text, node, source)
	--: is(text, String); is(node, Node); is(source, String)
	local over = node.over
	local fit, why = fitted(source, over, node)
	if not fit then return nil, why end
	local new = value(fit)
	if new and new.style == "block" and is_holder(new) and #new.items > 0 then fit = inline(new) end
	return replaced(text, node, shifted(fit, over and over.kind ~= "file" and column(text, node.entry.from) or 0)), nil
end, rename = function(text, node, name)
	--: is(text, String); is(node, Node); is(name, String)
	local entry = node.entry
	return { part(text, entry.name_from, entry.name_to, name_as(name, sub(text, entry.name_from + 1, entry.name_to), is_in_brackets(node.over))) }, nil
end, move = function(text, a, b)
	--: is(text, String); is(a, Node); is(b, Node)
	return parts.move(text, a.entry, b.entry), nil
end, remove = function(text, holder, gone)
	--: is(text, String); is(holder, Node); is(gone, Set(String))
	local inside = holder.inside
	if not inside or holder.style == "pair" then return nil, FAILED end
	if holder.style == "flow" then
		local own = parts.remove(text, inside, gone)
		return own, nil
	end
	local stays = nil --: is(stays, Optional(Node))
	for i = #holder.items, 1, -1 do
		local one = holder.items[i]
		if one and not gone[one.entry.key] then stays = one end
	end
	if not stays and #holder.items > 0 and holder.kind ~= "file" then return replaced(text, holder, holder.kind == "list" and "[]" or "{}"), nil end
	local out = parts.comments_gone(text, inside, gone)
	local first = holder.items[1]
	for _, one in ipairs(holder.items) do
		if not gone[one.entry.key] then continue end
		local _, begins = parts.margin(text, one.entry.first)
		if begins or not stays or stays.entry.from < one.entry.from then out[#out + 1] = parts.gone_from(text, one.entry.first, one.entry.last)
		-- In the line of a "-", the next one takes its place.
		elseif one == first then out[#out + 1] = part(text, one.entry.first, stays.entry.first, "") end
	end
	return out, nil
end, add = function(text, holder, after, new)
	--: is(text, String); is(holder, Node); is(after, Number); is(new, List(New))
	local inside, over = holder.inside, holder.over
	if not inside or not over or holder.style == "pair" then return nil, after, holder.kind == "file" and "Only one top-level value is allowed." or FAILED end
	local to_block = holder.style == "flow" and #inside.items == 0 and not is_in_brackets(over)
	local in_brackets = holder.style == "flow" and not to_block
	local col, first = 0, holder.items[1]
	if first then col = column(text, first.entry.from)
	elseif to_block and over.kind ~= "file" then col = column(text, holder.entry.from) + (holder.entry.name and (holder.kind == "list" and dash_in(text) or step_in(text)) or 2) end
	local like, sources = name_like(text, first and holder or over), {}
	--: is(sources, List(String))
	for i, one in ipairs(new) do
		local name = one.name and name_as(one.name, like, in_brackets) or nil
		local source, why = fitted(one.source, holder, nil)
		if not source then return nil, after, why end
		local fresh = value(source)
		if not in_brackets and fresh and fresh.style == "flow" and #fresh.items > 0 and fresh.tag == "" and fresh.anchor == "" then
			local are_in_lines = first == nil
			for _, each in ipairs(holder.items) do are_in_lines = are_in_lines or each.kind == fresh.kind and each.style == "block" end
			if are_in_lines then source = in_lines(fresh) end
		end
		sources[i] = in_brackets and (name and name .. ": " .. source or source) or entry_source(text, name, source, col)
	end
	if in_brackets then return parts.add(text, inside, after, sources, first and (parts.margin(text, first.entry.first)) or "", first ~= nil and parts.are_in_lines(text, inside)), after, nil end
	local pad = "\n" .. (" "):rep(col)
	local all = table.concat(sources, pad)
	if to_block then
		local entry = holder.entry
		if over.kind == "file" or not entry.name then return { part(text, entry.value_from, entry.value_to, all) }, after, nil end
		local from = entry.value_from
		while find(sub(text, from, from), "[ \t]") do from = from - 1 end
		local last = (find(text, "[\r\n]", entry.value_to + 1) or #text + 1) - 1
		return { part(text, from, entry.value_to, ""), part(text, last, last, pad .. all) }, after, nil
	end
	local before = holder.items[after]
	if before then
		local last = (find(text, "[\r\n]", before.entry.last + 1) or #text + 1) - 1
		return { part(text, last, last, pad .. all) }, after, nil
	elseif first then return { part(text, first.entry.first, first.entry.first, all .. pad) }, after, nil end
	return { part(text, #text, #text, (find(text, "[^\n]$") and "\n" or "") .. all .. "\n") }, after, nil
end, goes_with = function(node) return node end, source_of = function(typed, kind)
	--: is(typed, String); is(kind, String)
	local as_text, no = text_source(typed, "plain", false)
	-- How it's written is settled where it goes.
	if kind == "text" then return as_text and reader.is_date(typed) and typed or as_text, as_text and "text" or no end
	local bare = typed:match("^%s*(.-)%s*$") or typed
	if kind == "number" then
		if reader.kind_of(bare) == "number" then return bare, "number" end
		return nil, "“" .. typed .. "” isn't a valid number."
	end
	if find(bare, "^%*[%w_%-.]+$") then return bare, "same" end
	local new, why, comments = value(bare)
	if bare ~= "" and new and comments == 0 and not (is_holder(new) and new.style == "block") and new.anchor == "" then
		if new.kind == "text" and new.style == "plain" and new.tag == "" then return bare, "text" end
		return bare, new.kind
	end
	-- What looks like more than a text was meant as more.
	if find(bare, "^[%[{\"']") then return nil, why or "Invalid YAML." end
	return as_text, as_text and "text" or no
end, typed_of = function(text, entry)
	--: is(text, String); is(entry, Entry)
	local source = sub(text, entry.value_from + 1, entry.value_to)
	if entry.kind ~= "text" then return source, true end
	-- An entry ends before its last line break, which counts in a text in lines that keeps those at its end.
	local is_lines = find(source, "^[|>]") ~= nil
	local node = value(is_lines and source .. "\n" or source)
	if not node or node.tag ~= "" then return source, true end
	if find(node.value, "[%z\1-\31]") then return parts.quoted(node.value), true, node.value end
	return node.value, false
end, copied = function(text, nodes)
	--: is(text, String); is(nodes, List(Node))
	local out, first = {}, nodes[1]
	--: is(out, List(String))
	if first and #nodes == 1 and not first.entry.name then return lifted(text, first.entry.value_from, first.entry.value_to) end
	local have_names = true
	for _, one in ipairs(nodes) do have_names = have_names and one.entry.name ~= nil end
	for i, one in ipairs(nodes) do
		local entry = one.entry
		if not is_in_brackets(one.over) and have_names == (entry.name ~= nil) then out[i] = lifted(text, entry.from, entry.to)
		else out[i] = (have_names and entry.name and name_as(entry.name, "", false) .. ": " or "- ") .. inline(one) end
	end
	return table.concat(out, "\n") .. "\n"
end, pieces = function(given, needs_names)
	--: is(given, String); is(needs_names, Boolean)
	local read, pasted = nodes_of((given:gsub("\r\n", "\n")))
	if not read then return nil, "Can't paste: this isn't YAML." end
	local out = {} --: is(out, List(New))
	local function put(node)
		--: is(node, Node)
		local entry = node.entry
		local is_lines = node.style == "|" or node.style == ">"
		-- Such a text has to be further in than its name, and not than where it begins.
		local source = is_lines and shifted(sub(pasted, entry.value_from + 1, entry.value_to), -column(pasted, entry.from)) or lifted(pasted, entry.value_from, entry.value_to)
		out[#out + 1] = { name = needs_names and entry.name or nil, source = source == "" and "null" or source }
	end
	for _, top in ipairs(read.root.items) do
		if needs_names then
			if top.kind ~= "record" then return nil, "Can't paste here: entries need a name." end
			for _, one in ipairs(top.items) do put(one) end
		elseif top.kind == "list" and top.style == "block" then for _, one in ipairs(top.items) do put(one) end
		else put(top) end
	end
	if #out == 0 then return nil, "Nothing to paste." end
	return out, nil
end } --: is(spec, tree.Spec)

M.language = split.language(tree.language(spec), { cut = cuts.yaml, form = cuts.yaml_form, has_sections = false, is_alone = function(text) return not cuts.yaml_is_odd(text) end })

return M

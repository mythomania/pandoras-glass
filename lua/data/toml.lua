-- TOML as a person has it in a file, for looking and changing (data.language). How it's read is in data.toml_read.
--
--   toml.language: a Language
--   toml.inline(node) -> a value as it stands behind a "=", from the nodes of any language, or nil and why TOML can't have it
--   toml.nodes(pasted) -> the Read of a text that somebody has pasted, or nil if it isn't TOML; and the text that its places are of
--
-- What TOML decides itself: the lines of a table come before those of what is in it, and a list of tables or an implied table is only there as long as something is in it, so it goes with the last one.
local cuts = require("data.cuts")
local edits = require("text.edit")
local json = require("web.json")
local language = require("data.language")
local parts = require("data.parts")
local split = require("data.split")
local reader = require("data.toml_read")
local tree = require("data.tree")

local M = {}

--: local Entry = language.Entry
--: local New = language.New
--: local Node = tree.Node
--: local Part = edits.Part
--: local Span = tree.Span

local find, max, sub = string.find, math.max, string.sub
local part, FAILED = parts.part, parts.FAILED
local TABLES_LAST = "In TOML, values come before tables."

-- Writing ------------------------------------------------------------------------------------------

-- style: tree.Node's, of what was there.
local function text_source(text, style)
	--: is(text, String); is(style, String)
	if not json.is_utf8(text) then return nil, "It isn't UTF-8." end
	local has_control = find(text, "[%z\1-\8\11-\31\127]") ~= nil
	if style == "'" and not has_control and not find(text, "['\n]") then return "'" .. text .. "'", nil end
	if style == "'''" and not has_control and not find(text, "'''", 1, true) and not find(text, "'$") then return "'''" .. (find(text, "\n", 1, true) and "\n" or "") .. text .. "'''", nil end
	if (style == '"""' or style == "'''") and find(text, "\n", 1, true) then
		return '"""\n' .. parts.quoted(text):sub(2, -2):gsub("\\(.)", function(c)
			--: is(c, String)
			return c == "n" and "\n" or c == '"' and '"' or "\\" .. c
		end):gsub('"""', '""\\"'):gsub('"$', '\\"') .. '"""', nil
	end
	return (parts.quoted(text):gsub("\127", "\\u007f")), nil
end
--: is_function(text_source, { String, String }, { Optional(String), Optional(String) })

local function name_source(name) return find(name, "^[%w_%-]+$") and name or parts.quoted(name) end
--: is_function(name_source, { String }, { String })

local function number_source(source)
	--: is(source, String)
	if reader.is_number(source) then return source end
	-- As YAML has them.
	local own = source:lower():gsub("%.inf", "inf"):gsub("%.nan", "nan"):gsub("^([-+]?)%.(%d)", "%10.%2"):gsub("(%d)%.$", "%1.0"):gsub("(%d)%.e", "%1e"):gsub("^([-+]?)0+(%d)", "%1%2")
	return reader.is_number(own) and own or nil
end
--: is_function(number_source, { String }, { Optional(String) })

local function inline(node)
	--: is(node, Node)
	local out = {} --: is(out, List(String))
	if node.kind == "record" or node.kind == "list" then
		for i, one in ipairs(node.items) do
			local own, why = inline(one)
			if not own then return nil, why end
			out[i] = node.kind == "record" and name_source(one.entry.name or "") .. " = " .. own or own
		end
		if node.kind == "list" then return "[" .. table.concat(out, ", ") .. "]", nil end
		return #out == 0 and "{}" or "{ " .. table.concat(out, ", ") .. " }", nil
	elseif node.kind == "text" then return text_source(node.value, node.style == "'" and "'" or '"')
	elseif node.kind == "nothing" then return nil, "TOML has no null."
	elseif node.kind == "same" then
		local other = node.same
		if not other then return nil, "TOML has nothing like *" .. node.value .. "." end
		return inline(other)
	elseif node.kind == "yes or no" then return node.value:lower(), nil
	elseif node.kind == "number" then
		local own = number_source(node.value)
		return own, not own and "TOML has no number like " .. node.value .. "." or nil
	elseif node.kind == "mistake" then return nil, node.entry.why or FAILED end
	return node.value, nil
end
--: is(inline, tree.Inline)
M.inline = inline

local function value(source)
	--: is(source, String)
	local read = reader.read("x = " .. source, nil)
	local top = read.root.items[1]
	local one = top and top.items[1]
	local wrong = read.mistakes[1]
	if wrong then return nil, wrong.why, 0 end
	if not top or not one or #top.items ~= 1 then return nil, "Only one value can be here.", 0 end
	return one, nil, #read.comments
end
--: is_function(value, { String }, { Optional(Node), Optional(String), Number })

local function fitted(source, holder, old)
	--: is(source, String); is(holder, Node); is(old, Optional(Node))
	local new, why = value(source)
	if not new then return nil, why end
	if new.kind ~= "text" then return source, nil end
	local like = old and old.kind == "text" and old.style or new.style == "'" and "'" or '"'
	if not old then for _, one in ipairs(holder.items) do
		if one.kind == "text" and #one.style == 1 then
			like = one.style
			break
		end
	end end
	return text_source(new.value, like)
end
--: is_function(fitted, { String, Node, Optional(Node) }, { Optional(String), Optional(String) })

-- Places -------------------------------------------------------------------------------------------------

local function is_flow(node) return node.style == "flow" end
--: is_function(is_flow, { Node }, { Boolean })
-- Whether it's within brackets, or a dotted name there.
local function in_flow(node)
	--: is(node, Optional(Node))
	while node and node.style == "dotted" do node = node.over end
	return node ~= nil and is_flow(node)
end
--: is_function(in_flow, { Optional(Node) }, { Boolean })

local HEADED = { header = true, implied = true, tables = true, table = true } --: is(HEADED, Set(String))

-- From where to where all lines are that say something of it.
local function region(node)
	--: is(node, Node)
	local from, to = math.huge, 0
	for _, one in ipairs(node.spans) do from, to = math.min(from, one.from), max(to, one.to) end
	return from, to
end
--: is_function(region, { Node }, { Number, Number })

-- The way to it, as it's written in brackets.
local function path_of(node)
	--: is(node, Node)
	local out, now = {}, node --: is(out, List(String)); is(now, Optional(Node))
	while now do
		local name = now.entry.name
		if name then table.insert(out, 1, name_source(name)) end
		now = now.over
	end
	return table.concat(out, ".")
end
--: is_function(path_of, { Node }, { String })

-- A record as lines, or nil and why.
local function lines_of(node)
	--: is(node, Node)
	local out = {} --: is(out, List(String))
	for i, one in ipairs(node.items) do
		local own, why = inline(one)
		if not own then return nil, why end
		out[i] = name_source(one.entry.name or "") .. " = " .. own
	end
	return table.concat(out, "\n"), nil
end
--: is_function(lines_of, { Node }, { Optional(String), Optional(String) })

-- A record as a table with its name in brackets, and each record in it as a table of its own; or nil and why. Those have to come last, so what stands before a value stays in one line.
local function tables_of(path, node)
	--: is(path, String); is(node, Node)
	local lines, inner, last = {}, {}, 0
	--: is(lines, List(String)); is(inner, List(String)); is(last, Number)
	for i, one in ipairs(node.items) do if one.kind ~= "record" or #one.items == 0 then last = i end end
	for i, one in ipairs(node.items) do
		local name = name_source(one.entry.name or "")
		if i > last then
			local own, why = tables_of(path .. "." .. name, one)
			if not own then return nil, why end
			inner[#inner + 1] = own
		else
			local own, why = inline(one)
			if not own then return nil, why end
			lines[i] = name .. " = " .. own
		end
	end
	if #lines > 0 then table.insert(inner, 1, "[" .. path .. "]\n" .. table.concat(lines, "\n")) end
	return table.concat(inner, "\n\n"), nil
end
--: is_function(tables_of, { String, Node }, { Optional(String), Optional(String) })

local spec = { read = reader.read, value = value, set = function(text, node, source)
	--: is(text, String); is(node, Node); is(source, String)
	local over = node.over
	if not over or HEADED[node.style] then return nil, FAILED end
	local fit, why = fitted(source, over, node)
	if not fit then return nil, why end
	local entry = node.entry
	if entry.name and not find(sub(text, entry.name_to + 1, entry.value_from), "=", 1, true) then return { part(text, entry.name_to, entry.value_to, " = " .. fit) }, nil end
	return { part(text, entry.value_from, entry.value_to, fit) }, nil
end, rename = function(text, node, name)
	--: is(text, String); is(node, Node); is(name, String)
	local out = {} --: is(out, List(Part))
	for i, one in ipairs(node.spots) do out[i] = part(text, one.from, one.to, name_source(name)) end
	return out, nil
end, move = function(text, a, b)
	--: is(text, String); is(a, Node); is(b, Node)
	if in_flow(a.over) then
		if a.style == "dotted" or b.style == "dotted" then return nil, FAILED end
		return parts.move(text, a.entry, b.entry), nil
	end
	if (HEADED[a.style] ~= nil) ~= (HEADED[b.style] ~= nil) then return nil, TABLES_LAST end
	local a_from, a_to = region(a)
	local b_from, b_to = region(b)
	if a_from >= b_from or a_to > b_from then return nil, FAILED end
	return { part(text, a_from, a_to, sub(text, b_from + 1, b_to)), part(text, b_from, b_to, sub(text, a_from + 1, a_to)) }, nil
end, remove = function(text, holder, gone)
	--: is(text, String); is(holder, Node); is(gone, Set(String))
	local inside = holder.inside
	if not inside then return nil, FAILED end
	if in_flow(holder) then
		if not is_flow(holder) then return nil, FAILED end
		local own = parts.remove(text, inside, gone)
		return own, nil
	end
	local out = parts.comments_gone(text, inside, gone)
	for _, one in ipairs(holder.items) do
		if not gone[one.entry.key] then continue end
		if #one.spans == 0 then out[#out + 1] = parts.gone_from(text, one.entry.first, one.entry.last) end
		for _, span in ipairs(one.spans) do
			local cut = parts.gone_from(text, span.from, span.to)
			if HEADED[one.style] then
				-- With the empty lines behind it, or before it if it's the last one.
				local ends = cut.pos + #cut.removed
				local after = text:match("^[ \t\r\n]*\n()", ends + 1)
				if after then cut = part(text, cut.pos, after - 1, "") end
				if not find(text, "%S", (after or ends + 1)) then
					local from = cut.pos
					while from > 1 and find(sub(text, from - 1, from), "^[\r\n]\n$") do from = from - 1 end
					cut = part(text, from, #text, "")
				end
			end
			local last = out[#out]
			local taken, ends = last and last.pos + #last.removed or 0, cut.pos + #cut.removed
			if cut.pos < taken and ends > taken then cut = part(text, taken, ends, "") end
			if cut.pos >= taken then out[#out + 1] = cut end
		end
	end
	return out, nil
end, add = function(text, holder, after, new)
	--: is(text, String); is(holder, Node); is(after, Number); is(new, List(New))
	local inside = holder.inside
	if not inside or holder.kind == "file" then return nil, after, FAILED end
	-- In brackets --------------------------------------------------------------------------------
	if in_flow(holder) then
		if not is_flow(holder) then return nil, after, FAILED end
		local sources, first = {}, holder.items[1]
		--: is(sources, List(String))
		for i, one in ipairs(new) do
			local fit, why = fitted(one.source, holder, nil)
			if not fit then return nil, after, why end
			sources[i] = one.name and name_source(one.name) .. " = " .. fit or fit
		end
		if holder.kind == "record" and not first then
			sources[1] = " " .. (sources[1] or "")
			sources[#sources] = (sources[#sources] or "") .. " "
		end
		return parts.add(text, inside, after, sources, first and (parts.margin(text, first.entry.first)) or "", first ~= nil and parts.are_in_lines(text, inside)), after, nil
	end
	local path = path_of(holder)
	-- Of what is there, how many begin before a place.
	local function before(place)
		--: is(place, Number)
		local count = 0
		for _, one in ipairs(holder.items) do
			local from = region(one)
			if from < place then count = count + 1 end
		end
		return count
	end
	--: is_function(before, { Number }, { Number })
	local function whole_line(place)
		--: is(place, Number)
		return (find(text, "[\r\n]", place + 1) or #text + 1) - 1
	end
	--: is_function(whole_line, { Number }, { Number })
	-- Another one of `[[a]]` ------------------------------------------------------------------------
	if holder.style == "tables" then
		local blocks = {} --: is(blocks, List(String))
		for i, one in ipairs(new) do
			local node = value(one.source)
			if not node or node.kind ~= "record" then return nil, after, "Items here have to be tables: { name = \"…\" }." end
			local lines, why = lines_of(node)
			if not lines then return nil, after, why end
			blocks[i] = "[[" .. path .. "]]" .. (lines ~= "" and "\n" .. lines or "")
		end
		local all, one = table.concat(blocks, "\n\n"), holder.items[after]
		if one then
			local _, last = region(one)
			return { part(text, last, last, "\n\n" .. all) }, after, nil
		end
		local from = region(holder)
		return { part(text, from, from, all .. "\n\n") }, 0, nil
	end
	-- Lines, and tables for what has more in it ------------------------------------------------------
	local lines, tables = {}, {}
	--: is(lines, List(String)); is(tables, List(String))
	-- What a dotted name begins with.
	local prefix, over = "", holder --: is(over, Optional(Node))
	while over and over.style == "dotted" do
		prefix = name_source(over.entry.name or "") .. "." .. prefix
		over = over.over
	end
	local margin = ""
	for _, one in ipairs(holder.items) do
		if not HEADED[one.style] then
			local from = region(one)
			if from < math.huge then margin = parts.margin(text, from) end
			break
		end
	end
	for _, one in ipairs(new) do
		local node, why = value(one.source)
		if not node then return nil, after, why end
		local name = name_source(one.name or "")
		if node.kind == "record" and #node.items > 0 and prefix == "" then
			local own, no = tables_of((path ~= "" and path .. "." or "") .. name, node)
			if not own then return nil, after, no end
			tables[#tables + 1] = own
		else
			local fit, no = fitted(one.source, holder, nil)
			if not fit then return nil, after, no end
			lines[#lines + 1] = margin .. prefix .. name .. " = " .. fit
		end
	end
	if #lines > 0 and #tables > 0 then return nil, after, "Paste values and tables one after the other here." end
	if #tables > 0 then
		local _, last = region(holder)
		if holder.style == "root" then last = #text - #(text:match("%s*$") or "") end
		-- Before the next one, where that is meant.
		local next_ = holder.items[after + 1]
		if next_ and HEADED[next_.style] then
			local from = region(next_)
			return { part(text, from, from, table.concat(tables, "\n\n") .. "\n\n") }, before(from), nil
		end
		return { part(text, last, last, (last > 0 and "\n\n" or "") .. table.concat(tables, "\n\n") .. (last == #text and "\n" or "")) }, #holder.items, nil
	end
	local all = table.concat(lines, "\n")
	local near = nil --: is(near, Optional(Node))
	for i, one in ipairs(holder.items) do if not HEADED[one.style] and (i <= after or not near and after > 0) then near = one end end
	if near then
		local _, last = region(near)
		last = whole_line(last)
		return { part(text, last, last, "\n" .. all) }, before(last), nil
	end
	for _, one in ipairs(holder.items) do
		if not HEADED[one.style] then
			local from = region(one)
			from = from - #margin
			return { part(text, from, from, all .. "\n") }, 0, nil
		end
	end
	if holder.style == "header" or holder.style == "table" then
		-- Behind the line in brackets.
		local last = whole_line(holder.style == "header" and (holder.spots[#holder.spots] or { from = 0, to = 0 }).to or holder.entry.to)
		for _, one in ipairs(holder.spots) do if find(text, "^[ \t]*%]", one.to + 1) then last = whole_line(one.to) end end
		return { part(text, last, last, "\n" .. all) }, before(last), nil
	elseif holder.style == "implied" then
		local from = region(holder)
		return { part(text, from, from, "[" .. path .. "]\n" .. all .. "\n\n") }, 0, nil
	end
	local first = holder.items[1]
	if first then
		local from = region(first)
		return { part(text, from, from, all .. "\n\n") }, 0, nil
	end
	return { part(text, #text, #text, (find(text, "[^\n]$") and "\n" or "") .. all .. "\n") }, 0, nil
end, goes_with = function(node)
	--: is(node, Node)
	local over = node.over
	while over and #over.items == 1 and (over.style == "tables" or over.style == "implied" or over.style == "dotted") do
		node = over
		over = node.over
	end
	return node
end, source_of = function(typed, kind)
	--: is(typed, String); is(kind, String)
	local as_text, no = text_source(typed, '"')
	if kind == "text" then return as_text, as_text and "text" or no end
	local bare = typed:match("^%s*(.-)%s*$") or typed
	if kind == "number" then
		if reader.is_number(bare) then return bare, "number" end
		return nil, "“" .. typed .. "” isn't a valid number."
	end
	if bare == "null" then return nil, "TOML has no null. Delete the entry instead." end
	local new, why, comments = value(bare)
	if bare ~= "" and new and comments == 0 then return bare, new.kind end
	-- What looks like more than a text was meant as more.
	if find(bare, "^[%[{\"']") then return nil, why or "Invalid TOML." end
	return as_text, as_text and "text" or no
end, typed_of = function(text, entry)
	--: is(text, String); is(entry, Entry)
	local source = sub(text, entry.value_from + 1, entry.value_to)
	if entry.kind ~= "text" then return source, true end
	local node = value(source)
	if not node then return source, true end
	if find(node.value, "[%z\1-\31]") then return parts.quoted(node.value), true, node.value end
	return node.value, false
end, copied = function(_, nodes)
	--: is(nodes, List(Node))
	local out, tables, first = {}, {}, nodes[1]
	--: is(out, List(String)); is(tables, List(String))
	if first and #nodes == 1 and not first.entry.name then return (inline(first)) or "" end
	local have_names = true
	for _, one in ipairs(nodes) do have_names = have_names and one.entry.name ~= nil end
	for _, one in ipairs(nodes) do
		local name, own = name_source(one.entry.name or ""), inline(one) or ""
		if have_names and one.kind == "record" and not is_flow(one) and #one.items > 0 then tables[#tables + 1] = "[" .. name .. "]\n" .. (lines_of(one) or "")
		else out[#out + 1] = have_names and name .. " = " .. own or own end
	end
	if not have_names then return "[" .. table.concat(out, ", ") .. "]" end
	return table.concat(out, "\n") .. (#out > 0 and "\n" or "") .. (#out > 0 and #tables > 0 and "\n" or "") .. table.concat(tables, "\n\n") .. (#tables > 0 and "\n" or "")
end, pieces = function(given, needs_names)
	--: is(given, String); is(needs_names, Boolean)
	local pasted = given:gsub("\r\n", "\n")
	local out = {} --: is(out, List(New))
	local alone = value((pasted:gsub("%s+$", "")))
	if alone and not needs_names then
		-- Several that were copied from a list.
		return { { name = nil, source = (inline(alone)) or pasted } }, nil
	end
	local read = reader.read(pasted, nil)
	local top = alone or read.root.items[1]
	if not top or not alone and #read.mistakes > 0 then return nil, "Can't paste: this isn't TOML." end
	if needs_names and top.kind ~= "record" then return nil, "Can't paste here: entries need a name." end
	for _, one in ipairs(needs_names and top.items or { top }) do
		local own, why = inline(one)
		if not own then return nil, why end
		out[#out + 1] = { name = needs_names and one.entry.name or nil, source = own }
	end
	if #out == 0 then return nil, "Nothing to paste." end
	return out, nil
end } --: is(spec, tree.Spec)

local function nodes_of(pasted)
	--: is(pasted, String)
	local read = reader.read(pasted, nil)
	return #read.mistakes == 0 and read or nil, pasted
end
--: is_function(nodes_of, { String }, { Optional(tree.Read), String })
M.nodes = nodes_of

-- What is at the top of a text.
local function names_of(text)
	--: is(text, String)
	local out, top = {}, spec.read(text, nil).root.items[1] --: is(out, List(String))
	for i, one in ipairs(top and top.items or {}) do out[i] = one.entry.name or "" end
	return out
end
--: is_function(names_of, { String }, { List(String) })
M.language = split.language(tree.language(spec), { cut = function(text, pause) return cuts.toml(text, names_of, pause) end, form = cuts.toml_form, has_sections = true, is_alone = function(_) return true end })

return M

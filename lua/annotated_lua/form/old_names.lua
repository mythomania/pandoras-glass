-- Which names a change does away with, and where they still stand in its result. It asks nothing of how the change says so: whatever has such a name afterwards is told.
--
-- M.of_step(step, modules, note): calls note(name, status) for each name that `find` or `where` says and `write` doesn't. step: of changes.lua, with where_node and with_nodes
--   -> gone_of(bound, values, note): calls note(name) for each name at a place whose text a condition or `with` asks for and that `write` doesn't keep
--   status: "name"; "symbol": only what a symbol stands for has to change, so others can have the same name; "value": a text that is no name, so only in quotes is it the same;
--   "language": what the language provides, which code can also have as the name of a field
-- M.renamed(source, edits, modules, note): calls note(name) for each name that an edit replaces by another one, which is how a name is known that `with` or a hole brings. modules: { [name] = true }: what
--   stands for a module there
-- M.stronger(one, other) -> the status that counts for a name that has both
-- M.each(name, text, found): calls found(from, to) for each time that the name stands in a text as a whole
-- M.each_similar(name, text, found): the same for where it's a part of a longer name, or is written like `changedRows`, `changed-rows`, `changed rows`, `ChangedRows` or `CHANGED_ROWS`
-- M.token_at(ends, at) -> the index of the token that has this byte. ends: of a tree of syntax.lua
-- M.old_of(pieces) -> old_of(new_at): where the byte stood before, or nil if the change writes it. pieces: of rewrite.lua
local patterns = require("annotated_lua.form.patterns")
local syntax = require("annotated_lua.syntax")

local M = {}

-- The words of annotations. No change does away with them.
local WORDS = {}
for word in ("is returns extends String Number Boolean Function Method Optional List Map Set OneOf Rest Mutable Top"):gmatch("%S+") do WORDS[word] = true end
local STRENGTH = { value = 1, language = 1, symbol = 2, name = 3 }

function M.stronger(one, other)
	return one and (not other or STRENGTH[one] >= STRENGTH[other]) and one or other
end

function M.of_step(step, modules, note)
	if not step.write then return function() end end
	-- A name goes if `write` has it less often, too: `{ rows = rows }` can become `{ items = rows }`.
	local function count_names(node)
		local counts = {}
		patterns.walk(node, function(one)
			local name = (one.type == "Name" or one.type == "Id") and one.name or one.type == "String" and one.value
			if name then counts[name] = (counts[name] or 0) + 1 end
		end)
		return counts
	end
	local found, written = count_names(step.find.node), count_names(step.write.node)
	local function note_gone(name, status)
		if (written[name] or 0) < (found[name] or 1) and name:find("[%w_\128-\255]") then note(name, status) end
	end
	local gains_string = false
	patterns.walk(step.write.node, function(one) gains_string = gains_string or one.type == "String" and not found[one.value] end)
	local is_symbol = {}
	for _, symbol in ipairs(step.find.symbols) do
		local name = symbol.names[#symbol.names]
		if name then note_gone(name, symbol.global and "language" or "symbol") end
	end
	local function visit(part, is_key)
		if part.symbol then return end
		if part.type == "Name" and not WORDS[part.node.name] and not modules[part.node.name] or part.type == "Id" then note_gone(part.node.name, "name")
		elseif part.type == "String" then note_gone(part.node.value, (is_key or gains_string) and "name" or "value") end
		for index, kid in ipairs(part.kids or {}) do
			local is_name = part.fields[index] == "key" or part.fields[index] == "method"
			for _, inner in ipairs(kid and (kid.is_list and kid or { kid }) or {}) do visit(inner, is_name) end
		end
	end
	visit(step.find.root, false)

	-- A hole that `write` has stays, whatever a condition says about it.
	local function is_gone(argument)
		return argument and argument.type == "Name" and step.find.index_of[argument.name] and not step.write.index_of[argument.name] and argument.name or nil
	end
	local function each_condition(node, found)
		if node.type == "Paren" then return each_condition(node.expr, found) end
		if node.type == "Binary" and (node.op == "and" or node.op == "or") then
			each_condition(node.left, found)
			each_condition(node.right, found)
		else
			found(node)
		end
	end
	for _, symbol in ipairs(step.where_symbols or {}) do
		if is_gone(symbol.argument) then
			is_symbol[symbol.argument.name] = true
			note_gone(symbol.name, "symbol")
		end
	end
	if step.where_node then each_condition(step.where_node, function(node)
		if node.type ~= "Binary" or node.op ~= "==" then return end
		for _, sides in ipairs({ { node.left, node.right }, { node.right, node.left } }) do
			local call, text = sides[1], sides[2]
			local hole = call.type == "Call" and (call.callee.name == "text" or call.callee.name == "value") and text.type == "String" and is_gone(call.args[1])
			if hole and not is_symbol[hole] then note_gone(text.value, (call.callee.name == "text" or gains_string) and "name" or "value") end
		end
	end) end

	local asked = {}
	local function ask(node)
		local call = node.type == "Index" and node.key and node.key.type == "String" and node.key.value == "name" and node.object or node
		local is_asked = call ~= node and call.type == "Call" and call.callee.name == "declared" or call == node and node.type == "Call" and (node.callee.name == "text" or node.callee.name == "value")
		local hole = is_asked and is_gone(call.args[1])
		if hole and not is_symbol[hole] then asked[step.find.index_of[hole]] = true end
	end
	if step.where_node then patterns.walk(step.where_node, ask) end
	for _, node in ipairs(step.with_nodes or {}) do patterns.walk(node, ask) end
	return function(bound, values, tell)
		for index in pairs(asked) do
			local one = bound[index]
			local name = one and ((one.type == "Name" or one.type == "Id") and one.name or one.type == "String" and one.value)
			local is_kept = not name or name == "" or written[name] ~= nil
			for _, value in pairs(values) do is_kept = is_kept or value == name end
			if not is_kept then tell(name) end
		end
	end
end

function M.renamed(source, edits, modules, note)
	for _, edit in ipairs(edits) do
		local old, new = source:sub(edit.from, edit.to), {}
		for index, part in ipairs(edit.parts) do new[index] = type(part) == "string" and part or source:sub(part.from, part.to) end
		-- An edit takes the space before a token along.
		old, new = old:match("^%s*(.-)%s*$"), table.concat(new):match("^%s*(.-)%s*$")
		local old_text, new_text = old:match("^([\"'])(.*)%1$") and old:sub(2, -2), new:match("^([\"'])(.*)%1$") and new:sub(2, -2)
		if old_text and new_text and not old_text:find("[\"']") and not new_text:find("[\"']") then
			if old_text ~= new_text and old_text:find("[%w_\128-\255]") then note(old_text) end
		elseif old ~= new and not modules[new] and old:find("^[%a_\128-\255][%w_\128-\255]*$") and new:find("^[%a_\128-\255][%w_\128-\255]*$") then note(old) end
	end
end

-- Only these letters: a dash or a quotation mark beside a name has bytes above 127, and so can any byte of a file that isn't text.
local function is_word(text, at) return text:find("^[%w_]", at) ~= nil end
-- Whether what stands before this byte ends in an escape or a place for a value, as in "\nsize" and "%ssize", whose letter belongs to no name.
local function follows_escape(text, at)
	local before = text:sub(math.max(1, at - 4), at - 1)
	return before:find("[\\%%]%a$") ~= nil or before:find("\\x%x%x$") ~= nil or before:find("\\%d%d?%d?$") ~= nil
end

local ESCAPES = { ["\n"] = "\\n", ["\t"] = "\\t", ["\r"] = "\\r", ["\\"] = "\\\\" }
function M.each(name, text, found)
	local starts, ends = is_word(name, 1), is_word(name, #name)
	local spelled = { name }
	if name:find("[\n\t\r\\\"']") then
		-- As it can be written between quotes
		local escaped = name:gsub("[\n\t\r\\]", ESCAPES)
		for _, one in ipairs({ escaped, (escaped:gsub("\"", "\\\"")), (escaped:gsub("'", "\\'")) }) do
			if one ~= spelled[#spelled] and one ~= name then spelled[#spelled + 1] = one end
		end
	end
	for _, one in ipairs(spelled) do
		local from, to = text:find(one, 1, true)
		while from do
			if not (starts and from > 1 and is_word(text, from - 1) and not follows_escape(text, from)) and not (ends and is_word(text, to + 1)) then found(from, to) end
			from, to = text:find(one, from + 1, true)
		end
	end
end

function M.each_similar(name, text, found)
	local words = {}
	for word in name:gsub("(%l)(%u)", "%1_%2"):gmatch("[^_]+") do words[#words + 1] = word:lower() end
	if not words[1] then return end
	local capitals = {}
	for index, word in ipairs(words) do capitals[index] = word:gsub("^%l", string.upper) end
	local camel = words[1] .. table.concat(capitals, "", 2)
	local is_seen, spelled = {}, {}
	for _, one in ipairs({ name, table.concat(words, "_"), camel, table.concat(capitals), table.concat(words, "-"), table.concat(words, " "), table.concat(words, "_"):upper() }) do
		if not is_seen[one] then is_seen[one], spelled[#spelled + 1] = true, one end
	end
	for _, one in ipairs(spelled) do
		local from, to = text:find(one, 1, true)
		while from do
			local before, after = from > 1 and text:sub(from - 1, from - 1) or "", text:sub(to + 1, to + 1)
			-- A word of its own within a longer name, so "size" isn't in "resize".
			local starts = not before:find("%a") or before:find("%l") and one:find("^%u")
			local ends = not after:find("%a") or after:find("%u") and one:find("%l$")
			local is_exact = one == name and (not before:find("[%w_]") or follows_escape(text, from)) and not after:find("[%w_]")
			if starts and ends and not is_exact then found(from, to) end
			from, to = text:find(one, to + 1, true)
		end
	end
end

function M.old_of(pieces)
	local sorted = { unpack(pieces) }
	table.sort(sorted, function(one, other) return one.new_from < other.new_from end)
	return function(at)
		local low, high = 1, #sorted
		while low < high do
			local middle = math.ceil((low + high) / 2)
			if sorted[middle].new_from <= at then low = middle else high = middle - 1 end
		end
		local piece = sorted[low]
		local old = piece and piece.old_from + at - piece.new_from
		return old and at >= piece.new_from and old <= piece.old_to and old or nil
	end
end

-- The index of the token that has this byte. ends: of a tree of syntax.lua
function M.token_at(ends, at)
	local low, high = 1, #ends
	while low < high do
		local middle = math.floor((low + high) / 2)
		if ends[middle] >= at then high = middle else low = middle + 1 end
	end
	return low
end

return M

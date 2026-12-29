-- What still holds of a source that could be parsed, now that some lines were changed so that it can't be. It is about the names that these lines have
-- before or now, however they are meant; what else somebody will write there, nobody knows.
--
-- still_true(before, now, chunk, declarations) -> still. before: the source of chunk, a Chunk of syntax.lua, with the declarations of names.lua. now: the
--   changed one. Bytes count from 1
--   still.place_before(byte) -> the same place in `before`, or nil for one in the changed lines. still.place_now(byte): the other way
--   still.has(name): whether this name is in the changed lines, before or now. still.may_assign(name): whether something can be assigned to it there
--   still.is_same_name(name, from): whether a name that begins at this byte of `before`, outside of the changed lines and of annotations, still leads to the
--     same declaration, or to none if it led to none
--   still.is_same_type(name, from): the same for a type. Those are known in the whole file, so that also depends on what follows
--   still.has_same_annotations: whether all annotations are the same
--   still.is_apart(from, declared_from): whether both places are in one statement of the file, such as a function, that the changed lines aren't in. Then what
--     is known at the first of what is declared at the second, as after a test, is the same
--
-- Why this is right: what a name leads to is decided by the declarations of that name before it, the blocks that they are in, and where texts and comments end.
--   What is before the changed lines is read as it was. The changed lines are taken whole, so a text in quotes or a comment of one line ends in them
--   If something in them can begin or end a long text or comment, or if what they begin to declare can go on in the next line, nothing behind them is sure
--   They can only declare a name that is in them, and only after one of the words for that, or in a list that began before them
--   If they can begin or end a block, those that they are in may end somewhere else now, and what is declared in those may be seen from other places
local children = require("annotated_lua.syntax").children

local WORD = "[%a_\128-\255][%w_\128-\255]*"
local OF_BLOCKS = { ["do"] = true, ["then"] = true, ["function"] = true, ["end"] = true, ["if"] = true, ["for"] = true, ["while"] = true, ["repeat"] = true,
	["until"] = true, ["else"] = true, ["elseif"] = true }
local DECLARES = { ["local"] = true, ["function"] = true, ["for"] = true }
local HAS_BLOCK = { Function = true, Do = true, While = true, Repeat = true, If = true, Clause = true, NumericFor = true, GenericFor = true, FunctionDecl = true,
	LocalFunction = true }

-- The first byte that isn't the same in both, or one more than the shorter one has.
local function first_difference(first, second)
	local low, high = 0, math.min(#first, #second)
	if first:sub(1, high) == second:sub(1, high) then
		return high + 1
	end
	while high - low > 1 do
		local middle = math.floor((low + high) / 2)
		if first:sub(low + 1, middle) == second:sub(low + 1, middle) then
			low = middle
		else
			high = middle
		end
	end
	return high
end

return function(before, now, chunk, declarations)
	local start = first_difference(before, now)
	-- How many bytes are the same at the end, but for those before `start`.
	local most = math.min(#before, #now) - start + 1
	local same = 0
	if most > 0 then
		same = math.min(most, first_difference(before:reverse(), now:reverse()) - 1)
	end
	while start > 1 and not before:find("^[\r\n]", start - 1) do
		start = start - 1
	end
	-- The last byte of the changed lines, with their line end.
	local function last_of(text)
		local at = math.max(#text - same, start - 1)
		if at >= start and text:find("^[\r\n]", at) and not text:find("^\r\n", at) then
			return at
		end
		return text:find("[\r\n]", at + 1) or #text
	end
	local stop, stop_now = last_of(before), last_of(now)
	-- Both are followed by the same text, so the longer rest decides.
	local rest = math.min(#before - stop, #now - stop_now)
	stop, stop_now = #before - rest, #now - rest
	local shift = stop_now - stop

	-- words: those in the lines. declared: those that they can declare, before or now
	local words, assigned, declared, has_blocks, is_open, has_annotation = {}, {}, {}, false, false, false
	local new_lines = now:sub(start, stop_now)
	-- What a line is without its comment. A text with "--" in it only makes less sure.
	local function last_sign(text)
		return text:gsub("%-%-[^\r\n]*", ""):match("(%S)%s*$")
	end
	for _, lines in ipairs({ before:sub(start, stop), new_lines }) do
		for word, following in lines:gmatch("(" .. WORD .. ")%s*()") do
			words[word], has_blocks = true, has_blocks or OF_BLOCKS[word] or false
			assigned[word] = assigned[word] or following > #lines or lines:find("^,", following) ~= nil or lines:find("^=[^=]", following) ~= nil
				or lines:find("^=$", following) ~= nil or lines:find("^%-%-", following) ~= nil
		end
		is_open = is_open or lines:find("%[=*%[") ~= nil or lines:find("%]=*%]") ~= nil or lines:find("\\[\r\n]*$") ~= nil or lines:find("\\z") ~= nil
			-- The two halves of a bracket can come to stand beside each other.
			or lines:find("%[=*[\r\n]*$") ~= nil or lines:find("^=*[%[%]]") ~= nil
		has_annotation = has_annotation or lines:find("--:", 1, true) ~= nil
	end
	do
		local ends_with, continues = last_sign(new_lines), last_sign(before:sub(1, start - 1))
		local can_declare = continues == "," or continues == "("
		for word in new_lines:gmatch(WORD) do
			can_declare = can_declare or DECLARES[word] or false
		end
		-- An unfinished word for it is the last one before the lines.
		local word_before = before:sub(1, start - 1):gsub("%-%-[^\r\n]*", ""):match("(" .. WORD .. ")%s*$")
		can_declare = can_declare or DECLARES[word_before] or false
		if can_declare then
			for word in new_lines:gmatch(WORD) do
				declared[word] = true
			end
			local last_word = new_lines:gsub("%-%-[^\r\n]*", ""):match("(" .. WORD .. ")%s*$")
			local _, opened = new_lines:gsub("%(", "")
			local _, closed = new_lines:gsub("%)", "")
			is_open = is_open or ends_with == "," or ends_with == "(" or DECLARES[last_word] or opened ~= closed or now:find("^%s*[,(:.]", stop_now + 1) ~= nil
		end
	end

	-- The names that are declared in a block that the changed lines are in, or in the lines.
	local moved, nodes, insides = {}, { chunk }, { false }
	while #nodes > 0 do
		local node, is_inside = table.remove(nodes), table.remove(insides)
		is_inside = is_inside or HAS_BLOCK[node.type] and node.from <= stop and node.to >= start - 1
		if node.type == "Id" or node.type == "Name" and declarations[node] == node then
			moved[node.name] = moved[node.name] or is_inside
			declared[node.name] = declared[node.name] or node.from >= start and node.from <= stop
		elseif is_inside and node.type == "FunctionDecl" and node.method then
			moved.self = true
		end
		for _, field in ipairs(children[node.type]) do
			local child = node[field]
			for _, one in ipairs(child and (child.type and { child } or child) or {}) do
				nodes[#nodes + 1], insides[#insides + 1] = one, is_inside or false
			end
		end
	end

	local function is_sure(name)
		return not is_open and not declared[name] and not (has_blocks and moved[name])
	end
	return {
		is_apart = function(from, declared_from)
			for _, statement in ipairs(chunk.body) do
				if statement.from <= from and from <= statement.to then
					return statement.from <= declared_from and (statement.to < start or statement.from > stop)
				end
			end
			return false
		end,
		has_same_annotations = not has_annotation and not is_open,
		place_before = function(byte)
			if byte < start then
				return byte
			end
			return byte > stop_now and byte - shift or nil
		end,
		place_now = function(byte)
			if byte < start then
				return byte
			end
			return byte > stop and byte + shift or nil
		end,
		has = function(name)
			return words[name] or false
		end,
		may_assign = function(name)
			return assigned[name] or false
		end,
		is_same_name = function(name, from)
			return from < start or from > stop and is_sure(name)
		end,
		is_same_type = function(name, from)
			return not has_annotation and not (from >= start and from <= stop) and is_sure(name)
		end,
	}
end

-- The comments of a file, each of which is to be found once in what is made of it.
--
-- comments(facts) -> comments
--   take(from, to) -> the lines of those between two bytes that weren't taken yet; false where an empty line is between two
--   take_header() -> the lines of the one at the top that is about the file
--   take_trailing(node) -> those behind it on its last line, as one text, or nil. left() -> one that wasn't taken, or nil
--   split(lines) -> those behind the last false, and a list of the groups before
--   take_leading(from, node) -> the same for those before a node: what has an empty line behind it isn't about it
local kind_names = require("annotated_lua.syntax").kind_names

local EMPTY_LINE = "\n[ \t\r]*\n"

return function(facts)
	local source = facts.source
	local list, at, depth = {}, 1, 0
	for index = 1, #facts.chunk.kinds do
		local kind, to = kind_names[facts.chunk.kinds[index]], facts.chunk.ends[index]
		if kind == "annotation" then
			depth = depth + 1
		elseif kind == "annotation_end" then
			depth = depth - 1
		elseif depth == 0 and (kind == "comment" or kind == "long_comment") then
			local text = source:sub(at, to)
			text = kind == "comment" and text:gsub("^%-%-%s?", "") or text:gsub("^%-%-%[=*%[", ""):gsub("%]=*%]$", "")
			local lines = {}
			for line in (text .. "\n"):gmatch("(.-)\r?\n") do
				lines[#lines + 1] = line:gsub("%s+$", "")
			end
			list[#list + 1] = { from = at, to = to, lines = lines }
		end
		at = to + 1
	end

	local comments = {}
	function comments.take(from, to)
		local lines, last = {}, nil
		for _, one in ipairs(list) do
			if not one.is_taken and one.from >= from and one.to <= to then
				one.is_taken = true
				if last and source:sub(last, one.from):find(EMPTY_LINE) then
					lines[#lines + 1] = false
				end
				last = one.to
				for _, line in ipairs(one.lines) do
					lines[#lines + 1] = line
				end
			end
		end
		return lines
	end
	function comments.take_header()
		local first = facts.chunk.body[1]
		local last
		for _, one in ipairs(list) do
			if first and one.to < first.from and not (last and source:sub(last, one.from):find(EMPTY_LINE)) then
				last = one.to
			end
		end
		-- Right before the first statement it is about that one, unless that is only the beginning of a module.
		local is_header = last and (first.type == "Local" or first.type == "Return" or source:sub(last, first.from):find(EMPTY_LINE))
		return is_header and comments.take(1, last) or {}
	end
	function comments.split(lines)
		local groups, last = {}, {}
		for _, line in ipairs(lines) do
			if line then
				last[#last + 1] = line
			else
				groups[#groups + 1] = last
				last = {}
			end
		end
		return last, groups
	end
	function comments.take_leading(from, node)
		local lines = comments.take(from, node.from)
		if #lines > 0 and source:sub(1, node.from - 1):find(EMPTY_LINE .. "[ \t\r]*$") then
			lines[#lines + 1] = false
		end
		return comments.split(lines)
	end
	-- Those on the same line behind it, as one text, or nil.
	function comments.take_trailing(node)
		local lines = comments.take(node.to, source:find("\n", node.to, true) or #source + 1)
		return #lines > 0 and table.concat(lines, " ") or nil
	end
	-- The first that wasn't taken, as { from, to }, or nil.
	function comments.left()
		for _, one in ipairs(list) do
			if not one.is_taken then
				return one
			end
		end
	end
	return comments
end

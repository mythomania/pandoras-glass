-- top_of_body(source, func, statement, lines) -> the edits, as lua/text/source_edits.lua takes them, that write annotations at the top of the body of a function, behind the one that is there.
--   func: a Function that isn't an arrow. statement: what it is a part of, which the body is indented against. lines: without their "--: "
-- An annotation goes on to the end of its line, so code that follows the parameters on theirs moves to the next one.
return function(source, func, statement, lines)
	local function indentation(at)
		while at > 1 and source:byte(at - 1) ~= 10 do
			at = at - 1
		end
		return source:match("^[ \t]*", at), at
	end
	local outer = indentation(statement.from)
	local function written(indent)
		return "\n" .. indent .. "--: " .. table.concat(lines, "\n" .. indent .. "--: ")
	end
	local first = func.body[1]
	if first and first.type == "Annotation" then
		local own, line = indentation(first.to)
		return { { from_byte = first.to, to_byte = first.to, replacement = written(source:find("^%-%-:", line + #own) and own or outer .. "\t") } }
	end
	local last = func.params[#func.params]
	local close = source:find(")", last and last.to or func.from, true)
	if func.vararg then
		close = source:find(")", source:find("...", last and last.to or func.from, true), true)
	end
	local after = source:match("^[^\n]*", close + 1)
	if not after:find("%S") or after:find("^%s*%-%-") then
		return { { from_byte = close + #after, to_byte = close + #after, replacement = written(outer .. "\t") } }
	end
	local start = close + #after:match("^%s*")
	if start == func.to - 3 then
		return { { from_byte = close, to_byte = start, replacement = written(outer .. "\t") .. "\n" .. outer } }
	end
	local edits = { { from_byte = close, to_byte = start, replacement = written(outer .. "\t") .. "\n" .. outer .. "\t" } }
	if func.to <= close + #after then
		local ends = func.to - 3
		while source:byte(ends) == 32 or source:byte(ends) == 9 do
			ends = ends - 1
		end
		edits[2] = { from_byte = ends, to_byte = func.to - 3, replacement = "\n" .. outer }
	end
	return edits
end

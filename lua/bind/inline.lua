-- Functions that only exist in a header, `static inline` ones, can't be found in any library. This writes C that has one function of the library's kind for
-- each, so that a compiler makes a library of them. Macros with parameters have no types; a header of our own with an inline function that uses one brings it in.
--
--   inline(header, headers, wanted) -> C, and the names it has functions for. headers: as an #include names them. wanted(file) -> whether functions in that file
--     are asked for
-- A function `f` is there as `inline_f`.
local declarations = require("bind.declarations")
local expressions = require("bind.expressions")

--: local Header = declarations.Header

-- What says how a function is there, and not what it takes.
local DROPPED = { static = true, inline = true, __inline = true, __inline__ = true, extern = true, __extension__ = true, _Noreturn = true }

return function(header, headers, wanted)
	--: is(header, Header); is(headers, List(String)); is(wanted, Function({ String }, { Boolean }))
	local out, names = { "// Made by lua/bind/inline.lua from the headers below." }, {}
	--: is(names, List(String))
	for _, name in ipairs(headers) do out[#out + 1] = "#include <" .. name .. ">" end
	for name, fn in pairs(header.functions) do
		local at = header:place(fn.from, fn.to)
		if fn.is_inline and not fn.type.variadic and at and wanted(at.file) then names[#names + 1] = name end
	end
	table.sort(names)
	local done = {}
	--: is(done, List(String))
	for _, name in ipairs(names) do
		local fn = header.functions[name]
		local words, arguments, is_whole, depth = {}, {}, true, 0
		if fn then
			for index = fn.from, fn.to do
				local token = header.cursor.items[index]
				local text = token and token.text or ""
				-- The body.
				if text == "{" and depth == 0 then break end
				if text == "(" then depth = depth + 1 elseif text == ")" then depth = depth - 1 end
				-- `__attribute__((...))` in front stays: it can matter for how it is called.
				if not (depth == 0 and DROPPED[text]) then words[#words + 1] = text == name and depth == 0 and "inline_" .. name or text end
			end
			for index, param in ipairs(fn.type.params or {}) do
				arguments[index] = param.name or ""
				is_whole = is_whole and param.name ~= nil
			end
			local result = fn.type.to
			if is_whole and result then
				local returns = expressions.resolve(result).kind ~= "void" and "return " or ""
				out[#out + 1] = "__attribute__((visibility(\"default\"))) " .. table.concat(words, " ") .. " { " .. returns .. name .. "(" .. table.concat(arguments, ", ") .. "); }"
				done[#done + 1] = name
			end
		end
	end
	return table.concat(out, "\n") .. "\n", done
end

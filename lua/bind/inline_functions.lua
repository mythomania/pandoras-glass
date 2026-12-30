-- `static inline` functions only exist in headers, not in the library. This generates C with one exported function for
-- each, which a compiler turns into a library. Macros with parameters have no types; to include one, write a header with an inline function that uses it.
--
--   inline(header, headers, wanted) -> C, and the names of its functions. headers: as in an #include. wanted(file) -> whether to include the functions of that
--     file
-- A function `f` is exported as `inline_f`.
local declarations = require("bind.declarations")
local expressions = require("bind.expressions")

--: local Header = declarations.Header

-- Specifiers that aren't part of the type.
local DROPPED = { static = true, inline = true, __inline = true, __inline__ = true, extern = true, __extension__ = true, _Noreturn = true }

return function(header, headers, wanted)
	--: is(header, Header); is(headers, List(String)); is(wanted, Function({ String }, { Boolean }))
	local out, names = { "// Made by lua/bind/inline_functions.lua from the headers below." }, {}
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
				-- A leading `__attribute__((...))` stays, because it can affect the calling convention.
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

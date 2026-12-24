-- What a pattern or a format says about types, if it is written as a literal: typed by reading the text, as OCaml does
-- with the formats of `printf`. For a format that isn't a literal, library.lua has a type that fits any.
--
-- patterns(types) -> { signature, format }
--   signature(name, site) -> the type of string.<name> for a call; name: find, match, gmatch or gsub. site: of the
--     captures, with `pattern`: the node of it. If that isn't a literal, any number of captures can be of either type
--   format(text) -> the types of the arguments after the format, or nil and what is wrong
local messages = require("messages")

return function(types)
	local NUMBER, STRING, optional = types.NUMBER, types.STRING, types.optional

	-- The type of each capture: a String, or for `()` a Number, the position. The whole match counts as one if there are none.
	-- Reads the pattern as lj_str.c and lib_string.c of LuaJIT do: `%` with one character, `%b` with two, and sets.
	local function captures(pattern, without_whole)
		local list, position = {}, 1
		while position <= #pattern do
			local char, after = pattern:sub(position, position), pattern:sub(position + 1, position + 1)
			if char == "%" then
				position = position + (after == "b" and 4 or 2)
			elseif char == "[" then
				position = position + (after == "^" and 2 or 1)
				-- A "]" that comes first belongs to the set.
				repeat
					position = position + (pattern:sub(position, position) == "%" and 2 or 1)
				until position > #pattern or pattern:sub(position, position) == "]"
				position = position + 1
			else
				if char == "(" then
					list[#list + 1] = after == ")" and NUMBER or STRING
				end
				position = position + 1
			end
		end
		if #list == 0 and not without_whole then
			list[1] = STRING
		end
		return list
	end

	local function func(params, results)
		return { kind = "function", params = params, results = results, is_library = true }
	end

	local function signature(name, site)
		local text, start, found, any = types.union({ STRING, NUMBER }), optional(NUMBER), {}, types.var()
		if site.pattern and site.pattern.type == "String" then
			for index, type in ipairs(captures(site.pattern.value, name == "find")) do
				found[index] = name == "gsub" and type or optional(type)
			end
		else
			any.origin, found.rest = site, any
			types.constrain(text, any, site)
		end
		if name == "find" then
			-- With `true` as the fourth argument the pattern is plain text, and what would be captures are missing.
			return func({ STRING, STRING, start, optional(types.BOOLEAN) },
				{ start, start, sure = 1, rest = found.rest, unpack(found) })
		elseif name == "match" then
			found.sure = 1
			return func({ STRING, STRING, start }, found)
		elseif name == "gmatch" then
			found.sure = 0
			local iterator = func({ rest = types.TOP }, found)
			-- One match has all captures, so none is nil unless the first is.
			iterator.present_together = found[1] and #found
			return func({ STRING, STRING }, { iterator })
		end
		local replacement = types.union({ text, types.map(found[1] or any, text, false), func(found, { optional(text) }) })
		return func({ STRING, STRING, replacement, start }, { STRING, NUMBER })
	end

	-- lj_strfmt.c: a width and a precision have two digits at most. NUMBERS: the options that take a number. `%s` and `%q`
	-- take any value, but not none.
	local NUMBERS = "^[diuoxXcaAeEfFgG]$"

	local function format(text)
		local list = {}
		local position = text:find("%", 1, true)
		while position do
			local flags, after = text:match("^([-+ #0]*%d?%d?)()", position + 1)
			local precision = text:match("^%.%d?%d?", after) or ""
			flags, after = flags .. precision, after + #precision
			local option = text:sub(after, after)
			if option:find(NUMBERS) then
				list[#list + 1] = NUMBER
			elseif option == "s" or option == "q" or option == "p" then
				list[#list + 1] = types.TOP
			elseif flags .. option ~= "%" then
				return nil, messages.format_option("%" .. flags .. option)
			end
			position = text:find("%", after + 1, true)
		end
		return list
	end

	return { signature = signature, format = format }
end

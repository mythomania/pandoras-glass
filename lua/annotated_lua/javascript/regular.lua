-- regular(pattern, use) -> a Lua pattern as the source of a regular expression with the flags `s` and `u`, and the number of
-- its captures; or nil and why there is none.
--   use: "test" if only whether it matches counts, "text" if what it matches is used, "all" if all matches are, one after
--     the other
--
-- Lua's patterns match bytes, a regular expression with `u` matches characters. They agree on what is ASCII, and on any
-- number of other characters together, but not on a single one: `.` is only the first byte of "é".
--: PatternUse = OneOf("test", "text", "all")
local CLASSES = { a = "A-Za-z", c = "\\x00-\\x1f\\x7f", d = "0-9", l = "a-z", p = "!-\\/:-@\\[-`\\{-~", s = "\\t-\\r ", u = "A-Z",
	w = "A-Za-z0-9", x = "0-9A-Fa-f", z = "\\x00" }

-- What `%c` matches, by the character
local CONTROLS = { ["\127"] = "\\x7f" }
for byte = 0, 31 do CONTROLS[string.char(byte)] = ("\\x%02x"):format(byte) end
CONTROLS["\t"], CONTROLS["\n"], CONTROLS["\r"] = "\\t", "\\n", "\\r"

local SINGLE = "'.', '%A' or '[^...]' without '*' or '+' behind it, which is one byte in Lua and one letter in JavaScript"

local function regular(pattern, use)
	--: is(pattern, String); is(use, PatternUse)
	--: returns(Optional(String), OneOf(String, Number))
	if pattern:find("[\128-\255][*+?-]") then
		return nil, "a '*', '+', '-' or '?' after a non-ASCII character"
	end
	local parts, at, captures, can_be_empty, single = {}, 1, 0, true, false
	if pattern:sub(1, 1) == "^" then
		if use == "all" then
			return nil, "'^' in a search for all matches"
		end
		parts[1], at = "^", 2
	end

	-- A class such as %a: what it matches, and whether that is anything but some ASCII characters.
	local function class(letter)
		--: is(letter, String)
		--: returns(Optional(String), Boolean)
		local set = CLASSES[letter:lower()]
		return set, letter:find("%u") ~= nil
	end

	while at <= #pattern do
		local char = pattern:sub(at, at)
		-- item: matches one character. wide: also one that isn't ASCII
		local item, wide
		if char == "(" or char == ")" then
			if pattern:sub(at, at + 1) == "()" then
				return nil, "'()' position captures"
			end
			captures = captures + (char == "(" and 1 or 0)
			parts[#parts + 1], at = char, at + 1
		elseif char == "$" and at == #pattern then
			if single then
				return nil, SINGLE
			end
			parts[#parts + 1], at = "$", at + 1
		elseif char == "%" then
			local letter = pattern:sub(at + 1, at + 1)
			if letter:find("%w") then
				local set, is_not = class(letter)
				if not set then
					return nil, "'%" .. letter .. "'"
				end
				item, wide = "[" .. (is_not and "^" or "") .. set .. "]", is_not
			else
				item = (letter:find("[$^\\.*+?()%[%]{}|/]") and "\\" or "") .. letter
			end
			at = at + 2
		elseif char == "[" then
			at = at + 1
			local set = "["
			if pattern:sub(at, at) == "^" then
				set, wide, at = "[^", true, at + 1
			end
			local first = at
			while pattern:sub(at, at) ~= "]" or at == first do
				local one = pattern:sub(at, at)
				if one == "" then
					return nil, "a '[' without a ']'"
				elseif one:find("[\128-\255]") then
					return nil, "non-ASCII characters in '[]'"
				elseif one == "%" then
					local letter = pattern:sub(at + 1, at + 1)
					if letter:find("%w") then
						local inner, is_not = class(letter)
						if not inner or is_not then
							return nil, "'%" .. letter .. "' in '[]'"
						end
						set = set .. inner
					else
						set = set .. "\\" .. letter
						if not letter:find("[$^\\.*+?()%[%]{}|/%-]") then
							set = set:sub(1, -3) .. letter
						end
					end
					at = at + 2
				else
					set = set .. (one:find("[%[%]\\^/]") and "\\" or "") .. one
					at = at + 1
				end
			end
			item, at = set .. "]", at + 1
		else
			wide = char == "."
			item = char == "." and "." or (char:find("[$^\\*+?{}|/]") and "\\" or "") .. char
			at = at + 1
		end
		if item then
			local count = pattern:sub(at, at)
			local is_counted = count:find("^[*+?-]$") ~= nil
			if is_counted then
				item, at = item .. (count == "-" and "*?" or count), at + 1
			end
			if single or wide and (not is_counted or count == "?") and use ~= "test" then
				return nil, SINGLE
			end
			single = wide and (not is_counted or count == "?")
			can_be_empty = can_be_empty and is_counted and count ~= "+"
			parts[#parts + 1] = item
		end
	end
	if use == "all" and can_be_empty then
		return nil, "a pattern that can match an empty string"
	end
	-- A line can't end in a regular expression.
	local text = table.concat(parts):gsub("%c", CONTROLS)
	return text, captures
end
return regular

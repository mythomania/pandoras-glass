-- What a module of JavaScript that is written by hand gives out, as far as its text states it: nothing is run, and no type
-- is worked out. stands_in.lua holds that against the Lua module that it replaces in a page.
--
-- by_hand(source) -> module, or nil and { from, to, message } where the text can't be read
--   module: { exports = { [name] = thing }, types = { [name] = from } }. The export "default" is what `export default` gives.
--     types: what a JSDoc comment declares with @typedef or @callback, and the classes: the names that a type can be written with
--   thing: { kind, from, to, ... }, with the bytes of its name or, where it has none, of its beginning
--     "function": params = { count, has_rest }. count: how many it names, without a rest
--     "class": members = { [name] = thing }: its methods and fields, without the private ones, and those that a method sets
--       with `this.name =`; statics: the same of the class itself; new = the params of its constructor. is_open: it extends another, whose members
--       aren't known here
--     "object": members, of an object that is written there, or that `new` makes there of a class of the file. is_open: it
--       has more, from a `...` or a computed name
--     "nothing": `undefined`, or a field that is declared without a value
--     "value": anything else. Nothing is known of what it has
--     can_be_nothing: of a member that is nothing at one place and something at another
-- What isn't seen: members that are added later (`thing.name = `, Object.assign), what a call gives, what comes from another
-- file by `export ... from`, and whether a function reads `arguments`. A `/` after `)` or `]` is taken for a division.
local REGEX_AFTER = {}
for word in ("return typeof case in of delete void throw new else do yield await instanceof"):gmatch("%S+") do
	REGEX_AFTER[word] = true
end
local OPENS, CLOSES = { ["("] = ")", ["["] = "]", ["{"] = "}" }, { [")"] = true, ["]"] = true, ["}"] = true }
-- The longest first.
local SIGNS = { ">>>=", "...", "===", "!==", "**=", "<<=", ">>=", ">>>", "&&=", "||=", "??=", "=>", "==", "!=", "<=", ">=", "&&", "||", "??", "?.", "++", "--",
	"+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=", "**", "<<", ">>" }

local function failed(from, to, message) return nil, { from = from, to = to, message = message } end

-- tokens: { kind, text, from, to, docs? }[]. kind: "word", "private", "number", "text", "regex" or "sign". docs: the JSDoc comment
-- before it. comments: the texts of all JSDoc comments, with where each begins.
local function read_tokens(source)
	local tokens, comments, at, size = {}, {}, 1, #source
	local docs = nil
	-- The end of a text in backticks that begins at `from`; what is in ${} is code, which can have such texts itself.
	local skip_template
	local function skip_code(from)
		local depth, here = 0, from
		while here <= size do
			local char = source:sub(here, here)
			if char == "{" then
				depth = depth + 1
			elseif char == "}" then
				if depth == 0 then return here end
				depth = depth - 1
			elseif char == "`" then
				here = skip_template(here)
				if not here then return nil end
			elseif char == '"' or char == "'" then
				local _, last = source:find("^" .. char .. "[^" .. char .. "\\\n]*", here)
				while source:sub(last + 1, last + 1) == "\\" do
					_, last = source:find("^[^" .. char .. "\\\n]*", last + 3)
				end
				here = last + 1
			end
			here = here + 1
		end
		return nil
	end
	function skip_template(from)
		local here = from + 1
		while here <= size do
			local char = source:sub(here, here)
			if char == "\\" then
				here = here + 1
			elseif char == "`" then
				return here
			elseif char == "$" and source:sub(here + 1, here + 1) == "{" then
				here = skip_code(here + 2)
				if not here then return nil end
			end
			here = here + 1
		end
		return nil
	end
	local function add(kind, to)
		tokens[#tokens + 1] = { kind = kind, text = source:sub(at, to), from = at, to = to, docs = docs }
		docs, at = nil, to + 1
	end
	while at <= size do
		local char, two = source:sub(at, at), source:sub(at, at + 1)
		local before = tokens[#tokens]
		if char:find("%s") then
			at = at + 1
		elseif two == "//" then
			at = (source:find("\n", at, true) or size) + 1
		elseif two == "/*" then
			local last = source:find("*/", at + 2, true)
			if not last then return failed(at, at + 1, "a comment that doesn't end") end
			if source:sub(at, at + 2) == "/**" then
				docs = source:sub(at, last + 1)
				comments[#comments + 1] = { text = docs, from = at }
			end
			at = last + 2
		elseif char:find("[%a_$]") or char:byte() >= 128 then
			add("word", select(2, source:find("^[%w_$\128-\255]+", at)))
		elseif char == "#" and source:find("^[%a_$]", at + 1) then
			add("private", select(2, source:find("^#[%w_$]+", at)))
		elseif char:find("%d") or char == "." and source:find("^%d", at + 1) then
			add("number", select(2, source:find("^[%w_.]+", at)))
		elseif char == '"' or char == "'" then
			local here = at + 1
			while here <= size and source:sub(here, here) ~= char do
				if source:sub(here, here) == "\n" then return failed(at, at, "a text that doesn't end in its line") end
				here = here + (source:sub(here, here) == "\\" and 2 or 1)
			end
			if here > size then return failed(at, at, "a text that doesn't end") end
			add("text", here)
		elseif char == "`" then
			local last = skip_template(at)
			if not last then return failed(at, at, "a text in backticks that doesn't end") end
			add("text", last)
		elseif char == "/" and (not before or before.kind == "sign" and not (before.text == ")" or before.text == "]") or before.kind == "word" and REGEX_AFTER[before.text]) then
			local here, in_class = at + 1, false
			while here <= size do
				local one = source:sub(here, here)
				if one == "\n" then return failed(at, at, "a regular expression that doesn't end in its line") end
				if one == "\\" then
					here = here + 1
				elseif one == "[" then
					in_class = true
				elseif one == "]" then
					in_class = false
				elseif one == "/" and not in_class then
					break
				end
				here = here + 1
			end
			add("regex", select(2, source:find("^%a*", here + 1)))
		else
			local sign = char
			for _, one in ipairs(SIGNS) do
				if source:sub(at, at + #one - 1) == one then
					sign = one
					break
				end
			end
			add("sign", at + #sign - 1)
		end
	end
	return tokens, comments
end

return function(source)
	local tokens, comments = read_tokens(source)
	if not tokens then return nil, comments end
	-- match[i]: the token that closes or opens the bracket at i
	local match, open = {}, {}
	for index, token in ipairs(tokens) do
		if token.kind == "sign" and OPENS[token.text] then
			open[#open + 1] = index
		elseif token.kind == "sign" and CLOSES[token.text] then
			local first = table.remove(open)
			if not first or OPENS[tokens[first].text] ~= token.text then return failed(token.from, token.to, "a bracket that closes nothing") end
			match[first], match[index] = index, first
		end
	end
	if open[1] then return failed(tokens[open[#open]].from, tokens[open[#open]].to, "a bracket that isn't closed") end

	local function is(index, text) return tokens[index] ~= nil and tokens[index].text == text and tokens[index].kind ~= "text" end
	-- The parts between the commas inside the brackets that begin at `first`: { from, to }[], in tokens.
	local function parts(first)
		local list, from, at = {}, first + 1, first + 1
		local last = match[first]
		while at <= last do
			if at == last or is(at, ",") then
				if at > from then list[#list + 1] = { from = from, to = at - 1 } end
				from = at + 1
			elseif match[at] and match[at] > at then
				at = match[at]
			end
			at = at + 1
		end
		return list
	end
	local function params(first)
		local found = { count = 0, has_rest = false }
		for _, part in ipairs(parts(first)) do
			if is(part.from, "...") then found.has_rest = true else found.count = found.count + 1 end
		end
		return found
	end
	-- The token after an expression that begins at `at`: a comma or semicolon outside of brackets, or a bracket that closes.
	local function after(at)
		while tokens[at] and not is(at, ",") and not is(at, ";") and not (match[at] and match[at] < at) do
			at = (match[at] or at) + 1
		end
		return at
	end

	local read_value
	local function name_of(at)
		local token = tokens[at]
		if not token then return nil end
		if token.kind == "word" or token.kind == "number" then return token.text end
		if token.kind == "text" and not token.text:find("^`") then return token.text:sub(2, -2) end
		return nil
	end
	local MODIFIERS = { static = true, async = true, get = true, set = true, ["*"] = true }
	-- What stands before the name of a member at `at`, and where the name is. A word that is followed by what follows a name is one.
	local function modifiers(at, ends)
		local found = {}
		while tokens[at] and MODIFIERS[tokens[at].text] and tokens[at].kind ~= "text" and not ends[tokens[at + 1] and tokens[at + 1].text or ""] do
			found[tokens[at].text] = true
			at = at + 1
		end
		return found, at
	end
	local function read_object(first)
		local thing = { kind = "object", members = {}, from = tokens[first].from, to = tokens[first].to, is_open = false }
		for _, part in ipairs(parts(first)) do
			local how, at = modifiers(part.from, { ["("] = true, [":"] = true, [","] = true, ["}"] = true })
			local name = name_of(at)
			if not name or at > part.to then
				thing.is_open = true
			elseif is(at + 1, "(") then
				thing.members[name] = (how.get or how.set) and { kind = "value", from = tokens[at].from, to = tokens[at].to }
					or { kind = "function", params = params(at + 1), from = tokens[at].from, to = tokens[at].to }
			elseif is(at + 1, ":") then
				thing.members[name] = read_value(at + 2, tokens[at])
			else
				thing.members[name] = { kind = "value", from = tokens[at].from, to = tokens[at].to }
			end
		end
		return thing
	end
	-- Adds the fields that the code from `from` to `to` sets on `this`.
	local function read_sets(members, from, to)
		for at = from, to - 3 do
			if is(at, "this") and is(at + 1, ".") and tokens[at + 2].kind == "word" and is(at + 3, "=") and not (is(at - 1, ".") or is(at - 1, "?.")) then
				local name = tokens[at + 2]
				local before, now = members[name.text], read_value(at + 4, name)
				if not before then
					members[name.text] = now
				elseif (before.kind == "nothing") ~= (now.kind == "nothing") then
					if before.kind == "nothing" then members[name.text] = now end
					members[name.text].can_be_nothing = true
				end
			end
		end
	end
	-- first: the bracket that begins its body.
	local function read_class(first, named, is_open)
		local thing = { kind = "class", members = {}, statics = {}, new = { count = 0, has_rest = false }, from = named.from, to = named.to, is_open = is_open }
		local at, last = first + 1, match[first]
		local ENDS = { ["("] = true, ["="] = true, [";"] = true, ["}"] = true }
		while at < last do
			local how
			how, at = modifiers(at, ENDS)
			local token = tokens[at]
			local name = name_of(at)
			if is(at, ";") then
				at = at + 1
			elseif how.static and is(at, "{") then
				at = match[at] + 1
			elseif is(at, "[") then
				-- A computed name: what it is isn't known.
				thing.is_open = true
				at = match[at] + 1
				if is(at, "(") then at = match[match[at] + 1] + 1 else at = after(at) + 1 end
			elseif (name or token.kind == "private") and is(at + 1, "(") then
				local body = match[at + 1] + 1
				if not is(body, "{") then return failed(token.from, token.to, "a method without a body") end
				if name == "constructor" then
					thing.new = params(at + 1)
				elseif name then
					(how.static and thing.statics or thing.members)[name] = (how.get or how.set) and { kind = "value", from = token.from, to = token.to }
						or { kind = "function", params = params(at + 1), from = token.from, to = token.to }
				end
				read_sets(thing.members, body, match[body])
				at = match[body] + 1
			elseif name or token.kind == "private" then
				local ends = is(at + 1, "=") and after(at + 2) or at + 1
				if name then (how.static and thing.statics or thing.members)[name] = is(at + 1, "=") and read_value(at + 2, token) or { kind = "nothing", from = token.from, to = token.to } end
				if not is(ends, ";") then return failed(token.from, token.to, "a field that doesn't end with a semicolon") end
				at = ends + 1
			else
				return failed(token.from, token.to, "not a member of a class")
			end
		end
		return thing
	end
	-- What the names of the file are declared as, each read once it is asked for.
	local declared, found, unread = {}, {}, nil
	local function named(name)
		if found[name] == nil and declared[name] then
			found[name] = false
			local thing, problem = declared[name]()
			found[name], unread = thing or false, unread or problem
		end
		return found[name] or nil
	end
	-- The value that begins at the token `at`; by: the token that names it.
	function read_value(at, by)
		local opaque = { kind = "value", from = by.from, to = by.to }
		if is(at, "async") and (is(at + 1, "function") or is(at + 1, "(") or is(at + 2, "=>")) then at = at + 1 end
		if is(at, "function") then
			at = at + 1
			if is(at, "*") then at = at + 1 end
			if tokens[at] and tokens[at].kind == "word" then at = at + 1 end
			return is(at, "(") and { kind = "function", params = params(at), from = by.from, to = by.to } or opaque
		elseif is(at, "(") and is(match[at] + 1, "=>") then
			return { kind = "function", params = params(at), from = by.from, to = by.to }
		elseif tokens[at] and tokens[at].kind == "word" and is(at + 1, "=>") then
			return { kind = "function", params = { count = 1, has_rest = false }, from = by.from, to = by.to }
		elseif is(at, "class") then
			local first = at + 1
			while tokens[first] and not is(first, "{") do first = first + 1 end
			return tokens[first] and read_class(first, by, is(at + 1, "extends") or is(at + 2, "extends")) or opaque
		elseif is(at, "{") and (is(match[at] + 1, ";") or is(match[at] + 1, ",") or not tokens[match[at] + 1] or match[match[at] + 1]) then
			local thing = read_object(at)
			thing.from, thing.to = by.from, by.to
			return thing
		elseif is(at, "undefined") and (is(at + 1, ";") or is(at + 1, ",") or not tokens[at + 1] or match[at + 1] and match[at + 1] < at) then
			return { kind = "nothing", from = by.from, to = by.to }
		elseif is(at, "new") and tokens[at + 1] and tokens[at + 1].kind == "word" and is(at + 2, "(") and not is(match[at + 2] + 1, ".") and not is(match[at + 2] + 1, "[") then
			local class = named(tokens[at + 1].text)
			if class and class.kind == "class" then return { kind = "object", members = class.members, is_open = class.is_open, from = by.from, to = by.to } end
		elseif tokens[at] and tokens[at].kind == "word" and (is(at + 1, ";") or is(at + 1, ",") or not tokens[at + 1]) then
			local other = named(tokens[at].text)
			if other then
				local same = {}
				for key, value in pairs(other) do same[key] = value end
				same.from, same.to = by.from, by.to
				return same
			end
		end
		return opaque
	end

	local module = { exports = {}, types = {} }
	local wrong = nil
	-- What is given out is read once every name of the file is known: { name, read, token }[]
	local given = {}
	local at = 1
	while tokens[at] and not wrong do
		local is_exported, is_default = false, false
		if is(at, "export") then
			is_exported, at = true, at + 1
			if is(at, "default") then is_default, at = true, at + 1 end
		end
		local start = at
		local function give(name, read, token)
			if name then declared[name] = read end
			if is_exported then given[#given + 1] = { name = is_default and "default" or name, type = name, read = read, token = token } end
		end
		if is(at, "async") and is(at + 1, "function") then at = at + 1 end
		if is(at, "function") then
			local first = at + 1
			if is(first, "*") then first = first + 1 end
			local token = tokens[first]
			local has_name = token and token.kind == "word"
			local list = has_name and first + 1 or first
			if not is(list, "(") or not is(match[list] + 1, "{") then
				wrong = { from = tokens[at].from, to = tokens[at].to, message = "a function without parameters or a body" }
				break
			end
			give(has_name and token.text or nil, function() return { kind = "function", params = params(list), from = (token or tokens[at]).from, to = (token or tokens[at]).to } end, token)
			at = match[match[list] + 1] + 1
		elseif is(at, "class") then
			local token = tokens[at + 1]
			local has_name = token and token.kind == "word" and token.text ~= "extends"
			local first = at + 1
			while tokens[first] and not is(first, "{") do first = first + 1 end
			if not tokens[first] then
				wrong = { from = tokens[at].from, to = tokens[at].to, message = "a class without a body" }
				break
			end
			local by, is_open = has_name and token or tokens[at], is(at + 1, "extends") or is(at + 2, "extends")
			give(has_name and token.text or nil, function() return read_class(first, by, is_open) end, by)
			at = match[first] + 1
		elseif not is_default and (is(at, "const") or is(at, "let") or is(at, "var")) then
			-- Each name that it declares with a value.
			at = at + 1
			repeat
				local token = tokens[at]
				if token.kind == "word" and is(at + 1, "=") then
					local value = at + 2
					give(token.text, function() return read_value(value, token) end, token)
					at = after(value)
				elseif token.kind == "word" then
					give(token.text, function() return { kind = "value", from = token.from, to = token.to } end, token)
					at = after(at)
				else
					-- A pattern that takes a value apart: what its names are isn't said by one place.
					if is_exported then wrong = { from = token.from, to = token.to, message = "names that are given out are declared one by one" } end
					at = after(match[at] and match[at] + 1 or at)
				end
				local goes_on = is(at, ",")
				at = at + 1
			until not goes_on or wrong
		elseif is_exported and is_default then
			local token = tokens[at]
			local value = at
			give(nil, function() return read_value(value, token) end, token)
			at = after(at) + 1
		elseif is_exported and is(at, "{") then
			-- export { a, b as c }: what the file declares elsewhere, also further down.
			local last = match[at]
			if is(last + 1, "from") then
				wrong = { from = tokens[at - 1].from, to = tokens[at - 1].to, message = "what another file gives out isn't known here: import it and give it out by name" }
				break
			end
			local renames = {}
			for _, part in ipairs(parts(at)) do
				local token = tokens[part.from]
				local as = is(part.from + 1, "as") and name_of(part.from + 2) or token.text
				renames[#renames + 1] = { name = token.text, as = as, token = token }
			end
			module.renames = module.renames or {}
			for _, one in ipairs(renames) do module.renames[#module.renames + 1] = one end
			at = last + 1
		elseif is_exported then
			wrong = { from = tokens[start].from, to = tokens[start].to, message = "this way of giving something out isn't read" }
		else
			-- Any other statement: to its end, which is a semicolon outside of brackets, or a block.
			while tokens[at] and not is(at, ";") do
				if match[at] and match[at] < at then
					wrong = { from = tokens[at].from, to = tokens[at].to, message = "a bracket that closes nothing here" }
					break
				end
				local ends_statement = is(at, "{") and not is(match[at] + 1, ")") and not is(match[at] + 1, ",") and not is(match[at] + 1, ".") and not is(match[at] + 1, ";")
					and not is(match[at] + 1, "else") and not is(match[at] + 1, "catch") and not is(match[at] + 1, "finally") and not is(match[at] + 1, "while")
				at = (match[at] or at) + 1
				if ends_statement then
					at = at - 1
					break
				end
			end
			at = at + 1
		end
	end
	if wrong then return nil, wrong end
	for _, one in ipairs(given) do
		local thing, problem = nil, nil
		if one.type then thing = named(one.type) else thing, problem = one.read() end
		if not thing then return nil, problem or unread or { from = one.token.from, to = one.token.to, message = "what is given out here can't be read" } end
		module.exports[one.name] = thing
		if thing.kind == "class" and one.type then module.types[one.type] = one.token.from end
	end
	for _, one in ipairs(module.renames or {}) do
		local thing = named(one.name)
		if not thing then return failed(one.token.from, one.token.to, "gives out `" .. one.name .. "`, which the file doesn't declare at its top") end
		local same = {}
		for key, value in pairs(thing) do same[key] = value end
		same.from, same.to = one.token.from, one.token.to
		module.exports[one.as] = same
		if thing.kind == "class" then module.types[one.as] = one.token.from end
	end
	module.renames = nil
	for _, comment in ipairs(comments) do
		local from = 1
		while true do
			local tag_from, tag_to, tag = comment.text:find("@(%a+)", from)
			if not tag_from then break end
			from = tag_to + 1
			if tag == "typedef" or tag == "callback" then
				local rest = tag_to + 1
				-- The type in braces, which can have braces itself.
				local brace = comment.text:find("^%s*{", rest)
				if tag == "typedef" and brace then
					local depth, here = 0, comment.text:find("{", rest, true)
					repeat
						local char = comment.text:sub(here, here)
						depth = depth + (char == "{" and 1 or char == "}" and -1 or 0)
						here = here + 1
					until depth == 0 or here > #comment.text
					rest = here
				end
				local name = comment.text:match("^[%s*]*([%a_$][%w_$]*)", rest)
				if name then module.types[name] = comment.from + tag_from - 1 end
			end
		end
	end
	return module
end

-- Which files are left out by names with wildcards, as in .gitignore (gitignore(5)).
--
--   ignoring.parse(text) -> Rules: those of a .gitignore, one a line. ignoring.typed(text) -> Rules: those that somebody typed, separated by commas, in which {a,b} is either
--   ignoring.says(rules, path, is_folder) -> true: left out; false: one with "!" keeps it; nil: none is about it. path: relative to where the rules are from. The last one counts. Like Git, it doesn't look at
--     the folders that something is in, as whoever goes through the folders doesn't go into those that are left out
--   ignoring.is_in(rules, path, is_folder) -> whether it's true for this path or a folder that it's in
-- * is anything within a name, ? a character, [a-z] one of these, and **/ any number of folders. With a / that isn't at the end, a rule is about the whole path, and otherwise about any name.
local M = {}

-- text: a byte, to be there as it is. any: "?". many: "*". set: one of `ranges`.
--: Token = { is = String, byte = Number, is_not = Boolean, ranges = List(List(Number)) }
-- parts: nil for "**". names: the same as a text, if it has no wildcards.
--: Piece = { tokens = Optional(List(Token)), name = Optional(String) }
--: Rule = { pieces = List(Piece), is_not = Boolean, is_for_folders = Boolean, is_whole = Boolean }
--: Rules = List(Rule)

local function piece_of(text)
	--: is(text, String)
	if text == "**" then return { tokens = nil, name = nil } end
	local tokens, at, is_plain = {}, 1, true --: is(tokens, List(Token))
	local function add(is_, byte, is_not, ranges)
		--: is(is_, String); is(byte, Number); is(is_not, Boolean); is(ranges, List(List(Number)))
		tokens[#tokens + 1] = { is = is_, byte = byte, is_not = is_not, ranges = ranges }
	end
	--: is_function(add, { String, Number, Boolean, List(List(Number)) }, {})
	while at <= #text do
		local sign = text:sub(at, at)
		local inner = sign == "[" and text:match("^%[([!^]?%]?[^%]]*)%]", at) or nil
		if sign == "*" then
			is_plain = false
			local last = tokens[#tokens]
			if not last or last.is ~= "many" then add("many", 0, false, {}) end
		elseif sign == "?" then
			is_plain = false
			add("any", 0, false, {})
		elseif type(inner) == "string" and inner:find("[^!^]") then
			is_plain = false
			at = at + #inner + 1
			local is_not, ranges = inner:find("^[!^]") ~= nil, {} --: is(ranges, List(List(Number)))
			if is_not then inner = inner:sub(2) end
			local i = 1
			while i <= #inner do
				local from = inner:byte(i) or 0
				local to = from
				if inner:sub(i + 1, i + 1) == "-" and i + 2 <= #inner then to, i = inner:byte(i + 2) or 0, i + 2 end
				ranges[#ranges + 1] = { from, to }
				i = i + 1
			end
			add("set", 0, is_not, ranges)
		else
			if sign == "\\" and at < #text then at = at + 1 end
			add("text", text:byte(at) or 0, false, {})
		end
		at = at + 1
	end
	local name = {} --: is(name, List(String))
	if is_plain then for i, one in ipairs(tokens) do name[i] = string.char(one.byte) end end
	return { tokens = tokens, name = is_plain and table.concat(name) or nil }
end
--: is_function(piece_of, { String }, { Piece })

local function rule_of(line)
	--: is(line, String)
	local is_not = line:sub(1, 1) == "!"
	if is_not then line = line:sub(2) end
	local is_for_folders = line:sub(-1) == "/"
	if is_for_folders then line = line:gsub("/+$", "") end
	if line == "" then return nil end
	local is_whole = line:find("/", 1, true) ~= nil
	local pieces = {} --: is(pieces, List(Piece))
	for part in line:gmatch("[^/]+") do pieces[#pieces + 1] = piece_of(part) end
	return { pieces = pieces, is_not = is_not, is_for_folders = is_for_folders, is_whole = is_whole }
end
--: is_function(rule_of, { String }, { Optional(Rule) })

function M.parse(text)
	--: is(text, String)
	local out = {} --: is(out, Rules)
	for line in text:gmatch("[^\r\n]+") do
		if line:sub(1, 1) ~= "#" then
			-- Spaces at the end count only after a backslash.
			local rule = rule_of((line:gsub("([^\\ ]) +$", "%1")))
			if rule then out[#out + 1] = rule end
		end
	end
	return out
end
--: is_function(M.parse, { String }, { Rules })

-- So many rules can come from one text with braces.
local MOST_TYPED = 200

function M.typed(text)
	--: is(text, String)
	local all, depth, from = {}, 0, 1 --: is(all, List(String))
	for at = 1, #text + 1 do
		local sign = text:sub(at, at)
		if sign == "{" then depth = depth + 1 elseif sign == "}" then depth = math.max(0, depth - 1)
		elseif at > #text or sign == "," and depth == 0 then
			all[#all + 1] = text:sub(from, at - 1):match("^%s*(.-)%s*$")
			from = at + 1
		end
	end
	local out, i = {}, 1 --: is(out, Rules)
	while i <= #all and #all < MOST_TYPED do
		local one = all[i] or ""
		local before, inner, after = one:match("^(.-){([^{}]*)}(.*)$")
		if type(before) == "string" and type(inner) == "string" and type(after) == "string" then
			for part in (inner .. ","):gmatch("([^,]*),") do all[#all + 1] = before .. part .. after end
		else
			local rule = rule_of((one:gsub("^%./", "/")))
			if rule then out[#out + 1] = rule end
		end
		i = i + 1
	end
	return out
end
--: is_function(M.typed, { String }, { Rules })

-- Goes back to the last * only, which is enough, so that it can't take long.
local function fits(tokens, name)
	--: is(tokens, List(Token)); is(name, String)
	local at, i, star, star_at = 1, 1, nil, 1 --: is(star, Optional(Number))
	while at <= #name do
		local token, byte, size = tokens[i], name:byte(at) or 0, 0
		if token and token.is == "many" then
			star, star_at, i = i, at, i + 1
		else
			if token and token.is == "text" then size = token.byte == byte and 1 or 0
			elseif token then
				size = #(name:match("^[\192-\255]?[\128-\191]*", at) or "")
				if size == 0 then size = 1 end
				if token.is == "set" then
					local is_in = false
					for _, one in ipairs(token.ranges) do if byte >= (one[1] or 0) and byte <= (one[2] or 0) then is_in = true end end
					if is_in == token.is_not then size = 0 end
				end
			end
			if size > 0 then at, i = at + size, i + 1
			elseif star then
				star_at = star_at + 1
				at, i = star_at, star + 1
			else return false end
		end
	end
	local last = tokens[i]
	while last and last.is == "many" do
		i = i + 1
		last = tokens[i]
	end
	return last == nil
end
--: is_function(fits, { List(Token), String }, { Boolean })
local function fits_piece(piece, name)
	--: is(piece, Piece); is(name, String)
	local tokens = piece.tokens
	if piece.name then return piece.name == name end
	return tokens ~= nil and fits(tokens, name)
end
--: is_function(fits_piece, { Piece, String }, { Boolean })
-- Likewise for the names of a path, with ** in place of *.
local function fits_path(pieces, names)
	--: is(pieces, List(Piece)); is(names, List(String))
	local at, i, star, star_at = 1, 1, nil, 1 --: is(star, Optional(Number))
	while at <= #names do
		local piece = pieces[i]
		if piece and not piece.tokens then
			-- At the end it's what is in the folder, and not the folder itself.
			if i == #pieces then return true end
			star, star_at, i = i, at, i + 1
		elseif piece and fits_piece(piece, names[at] or "") then at, i = at + 1, i + 1
		elseif star then
			star_at = star_at + 1
			at, i = star_at, star + 1
		else return false end
	end
	return i > #pieces
end
--: is_function(fits_path, { List(Piece), List(String) }, { Boolean })

function M.says(rules, path, is_folder)
	--: is(rules, Rules); is(path, String); is(is_folder, Boolean)
	local name, names = path:match("[^/]*$") or path, nil --: is(names, Optional(List(String)))
	for i = #rules, 1, -1 do
		local rule = rules[i]
		if rule and (is_folder or not rule.is_for_folders) then
			local is_it, first = false, rule.pieces[1]
			if rule.is_whole then
				local all = names or {} --: is(all, List(String))
				if not names then for part in path:gmatch("[^/]+") do all[#all + 1] = part end end
				names = all
				is_it = fits_path(rule.pieces, all)
			elseif first then is_it = not first.tokens or fits_piece(first, name) end
			if is_it then return not rule.is_not end
		end
	end
	return nil
end
--: is_function(M.says, { Rules, String, Boolean }, { Optional(Boolean) })

function M.is_in(rules, path, is_folder)
	--: is(rules, Rules); is(path, String); is(is_folder, Boolean)
	if M.says(rules, path, is_folder) then return true end
	for at in path:gmatch("()/") do if M.says(rules, path:sub(1, at - 1), true) then return true end end
	return false
end
--: is_function(M.is_in, { Rules, String, Boolean }, { Boolean })

return M

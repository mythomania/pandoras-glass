-- Which JSON Schema a file with data goes by, as VS Code and its YAML extension have it: what the file names itself, then the person's settings, then a list that ships with the program. Only the highest that names one counts; if several of its
-- patterns fit, all their schemas apply.
--
--   names.in_file(format, text, named) -> the address or path that the file names, "none" if it says that it has none, or nil. text: its beginning. named: the value of "$schema" at its top, or nil
--   names.fits(patterns, path) -> whether they are for the file at this path. "*" is anything but "/", "**" any folders, "?" one character, "[a-z]" one of these, "{a,b}" either. They hold at any depth. "!" before one takes out what it fits; the last that fits counts
--   names.listed(list, path) -> the addresses for it in a list: a line for each, the address and its patterns, with tabs between; "#": a remark
local M = {}

-- The comment of the YAML extension, and that of the TOML ones (Taplo, Even Better TOML).
function M.in_file(format, text, named)
	--: is(format, String); is(text, String); is(named, Optional(String))
	if format == "yaml" then
		for line in text:gmatch("[^\n]+") do
			local said = line:match("^%s*#%s*yaml%-language%-server%s*:.-%$schema=(%S+)")
			if said then return said end
		end
	elseif format == "toml" then
		for line in text:gmatch("[^\n]+") do
			if line:find("^%s*[^%s#]") then break end
			local said = line:match("^%s*#:schema%s+(%S+)")
			if said then return said end
		end
	end
	return named
end
--: is_function(M.in_file, { String, String, Optional(String) }, { Optional(String) })

-- Nobody writes more braces than that; a pattern may be a stranger's.
local MOST_BRACES, MOST_STEPS = 64, 20000

local function without_braces(pattern, out)
	--: is(pattern, String); is(out, List(String))
	local before, inner, after = pattern:match("^([^{]*){([^{}]*)}(.*)$")
	if not before or not inner or not after or #out > MOST_BRACES then
		out[#out + 1] = pattern
		return
	end
	for one in (inner .. ","):gmatch("([^,]*),") do without_braces(before .. one .. after, out) end
end
--: is_function(without_braces, { String, List(String) }, {})

local steps = 0
local function fits(pattern, p, path, at)
	--: is(pattern, String); is(p, Number); is(path, String); is(at, Number)
	while p <= #pattern do
		steps = steps + 1
		if steps > MOST_STEPS then return false end
		if pattern:sub(p, p + 2) == "**/" then
			-- Any folders, also none.
			local from = at --: is(from, Optional(Number))
			while from do
				if fits(pattern, p + 3, path, from) then return true end
				local slash = path:find("/", from, true)
				from = slash and slash + 1
			end
			return false
		end
		local one = pattern:sub(p, p)
		if one == "*" then
			local is_all = pattern:sub(p, p + 1) == "**"
			local next_ = is_all and p + 2 or p + 1
			local last = is_all and #path + 1 or path:find("/", at, true) or #path + 1
			if next_ > #pattern then return last > #path end
			for i = at, last do if fits(pattern, next_, path, i) then return true end end
			return false
		end
		local own = path:sub(at, at)
		if own == "" then return false end
		local set, ends = pattern:match("^%[([^%]/]+)%]()", p)
		if set and ends then
			local is_not, is_in = set:find("^[!^]") ~= nil, false
			local rest = is_not and set:sub(2) or set
			local i = 1
			while i <= #rest do
				local low, high = rest:sub(i, i), nil --: is(high, Optional(String))
				if rest:sub(i + 1, i + 1) == "-" and i + 2 <= #rest then high = rest:sub(i + 2, i + 2) end
				is_in = is_in or own >= low and own <= (high or low)
				i = i + (high and 3 or 1)
			end
			if own == "/" or is_in == is_not then return false end
			p = tonumber(ends) or p
		else
			if one ~= own and not (one == "?" and own ~= "/") then return false end
			p = p + 1
		end
		at = at + 1
	end
	return at > #path
end
--: is_function(fits, { String, Number, String, Number }, { Boolean })

function M.fits(patterns, path)
	--: is(patterns, List(String)); is(path, String)
	local is_it, rest = false, path:gsub("^/", "")
	for _, one in ipairs(patterns) do
		local is_out = one:sub(1, 1) == "!"
		local all = {} --: is(all, List(String))
		without_braces("**/" .. (is_out and one:sub(2) or one):gsub("^/", ""), all)
		for _, each in ipairs(all) do
			steps = 0
			if fits(each, 1, rest, 1) then
				is_it = not is_out
				break
			end
		end
	end
	return is_it
end
--: is_function(M.fits, { List(String), String }, { Boolean })

function M.listed(list, path)
	--: is(list, String); is(path, String)
	local out, name = {}, path:match("[^/]*$") or path --: is(out, List(String))
	for line in list:gmatch("[^\n]+") do
		local address, rest = line:match("^([^#\t][^\t]*)\t(.*)$")
		if not address or not rest then continue end
		local patterns, is_near = {}, false --: is(patterns, List(String))
		for one in rest:gmatch("[^\t]+") do
			patterns[#patterns + 1] = one
			-- Nearly all of them end in what a name ends in, which is quicker to tell.
			local plain = one:match("[^/*?%]}]*$") or ""
			is_near = is_near or name:sub(-#plain) == plain or plain == ""
		end
		if is_near and M.fits(patterns, path) then out[#out + 1] = address end
	end
	return out
end
--: is_function(M.listed, { String, String }, { List(String) })

return M

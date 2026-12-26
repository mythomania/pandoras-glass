-- Takes out of the text of an RFC what is written for programs, for data/net:
--
--   bin/luajit tools/net/extract.lua <kind> <rfc.txt> [section...] > data/net/<name>
--
-- kind: abnf: all rules, or those of the sections, such as 9 or 3.8
--       dtd: all declarations of elements and attributes. After each, "<!-- property -->" if the text describes it as one of WebDAV's
--       methods: IANA's registry of HTTP's methods, as XML: each with whether it's safe and whether it's idempotent
--       rnc: a schema in RELAX NG's compact form, from the first "namespace" on
-- What looks like it and can't be read is told on stderr.
local root = arg[0]:match("^(.*)tools/net/[^/]*$")
local modules = dofile(root .. "lua/sandbox.lua").modules(root .. "lua/")
local abnf = modules.require("net.abnf")

local kind, path = arg[1], arg[2]
local file = assert(io.open(path, "rb"))
local text = file:read("*a"):gsub("\r", "")
file:close()

-- Pages have a line at each end, and blank lines around them.
text = text:gsub("\n+[^\n]*%[Page %d+%]\n+\f?\n?RFC[^\n]*\n+", "\n\n"):gsub("\n+[^\n]*%[Page %d+%][ \t\n\f]*$", "\n"):gsub("\f", "\n")

local lines = {}
for line in text:gmatch("([^\n]*)\n") do lines[#lines + 1] = line end

if #arg > 2 then
	local wanted, kept, is_in, depth = {}, {}, false, nil
	for i = 3, #arg do wanted[arg[i]] = true end
	for _, line in ipairs(lines) do
		local number = line:match("^([%dA-Z][%d.]*)%.?%s+%S")
		if number and line:find("^[%dA-Z][%d]*[.][%d.]*%s") then
			number = number:gsub("%.$", "")
			if depth and number ~= depth and number:sub(1, #depth + 1) ~= depth .. "." then is_in, depth = false, nil end
			if wanted[number] then is_in, depth = true, number end
		end
		if is_in then kept[#kept + 1] = line end
	end
	lines = kept
end

local function indentation(line) return #line:match("^%s*") end

if kind == "abnf" then
	io.write("; From ", path:match("[^/]*$"):gsub("%.txt$", ""):upper(), " by tools/net/extract.lua.\n")
	local seen, i = {}, 1
	while i <= #lines do
		local line = lines[i]
		local name, more = line:match("^%s+([%a][%w-]*)%s+=(/?)%s*[^%s=]")
		if not name then name, more = line:match("^%s+([%a][%w-]*)%s+=(/?)%s*$") end
		if not name then i = i + 1 else
			local depth, own, stop = indentation(line), { (line:gsub("^%s+", "")) }, i
			for j = i + 1, #lines do
				local next_line = lines[j]
				if next_line:find("%S") then
					if indentation(next_line) <= depth then break end
					for _ = stop + 1, j - 1 do own[#own + 1] = "" end
					own[#own + 1] = next_line:sub(depth + 1)
					stop = j
				end
			end
			local rule = table.concat(own, "\n"):gsub("\n\n+", "\n")
			local _, problems = abnf.read(rule)
			-- What follows a rule with a deeper indentation can be prose.
			while #problems > 0 and #own > 1 do
				table.remove(own)
				rule = table.concat(own, "\n"):gsub("\n\n+", "\n"):gsub("\n$", "")
				_, problems = abnf.read(rule)
			end
			local key = name:lower()
			if #problems > 0 then io.stderr:write(problems[1], "\n")
			elseif seen[key] ~= rule then
				if seen[key] and more == "" then io.stderr:write(name, ": defined twice\n") end
				seen[key] = rule
				io.write(rule, "\n")
			end
			i = math.max(i + 1, i + #own)
		end
	end
elseif kind == "dtd" then
	io.write("<!-- From ", path:match("[^/]*$"):gsub("%.txt$", ""):upper(), " by tools/net/extract.lua. -->\n")
	-- An entry goes from its name to the next one. Only properties say who may change them, or what COPY does with them.
	local is_property, whole = {}, table.concat(lines, "\n")
	for name, entry in (whole .. "\n   Name: "):gmatch("\n%s+Name:%s*([%w:-]+)(.-)%f[^\n]%s+%f[%w]%f[N]") do
		if entry:find("\n%s+Protected:") or entry:find("\n%s+Conformance:") or entry:find("COPY/MOVE") then is_property[name:gsub("^.*:", "")] = true end
	end
	for name in whole:gmatch("\n%s+Name:%s*([%w:-]+)") do
		local entry = whole:match("\n%s+Name:%s*" .. name:gsub("%p", "%%%0") .. "%s*\n(.*)$") or ""
		local stop = entry:find("\n%s+Name:") or entry:find("\n%d+%.") or #entry
		entry = entry:sub(1, stop)
		if entry:find("\n%s+Protected:") or entry:find("\n%s+Conformance:") or entry:find("COPY/MOVE") then is_property[name:gsub("^.*:", "")] = true end
	end
	local seen = {}
	for declaration in whole:gmatch("<!%u+%s+[%w:-]+%s[^<>]*>") do
		local what, name = declaration:match("^<!(%u+)%s+([%w:-]+)")
		if what == "ELEMENT" or what == "ATTLIST" then
			local own = declaration:gsub("%s+", " ")
			if not seen[own] then
				seen[own] = true
				io.write(own, what == "ELEMENT" and is_property[name:gsub("^.*:", "")] and " <!-- property -->" or "", "\n")
			end
		end
	end
elseif kind == "rnc" then
	io.write("# From ", path:match("[^/]*$"):gsub("%.txt$", ""):upper(), " by tools/net/extract.lua.\n")
	local is_in = false
	for _, line in ipairs(lines) do
		if line:find("^%s+namespace ") then is_in = true end
		if is_in and line:find("^%S") then break end
		if is_in and line:find("%S") then io.write((line:gsub("^   ", "")), "\n") end
	end
elseif kind == "methods" then
	for record in text:gmatch("<record.->(.-)</record>") do
		io.write(record:match("<value>(.-)</value>"), " ", record:match("<safe>(.-)</safe>"), " ", record:match("<idempotent>(.-)</idempotent>"), "\n")
	end
else error("unknown kind") end

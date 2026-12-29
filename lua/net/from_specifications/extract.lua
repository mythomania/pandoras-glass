-- Takes out of the text of an RFC what is written for programs, for data/net:
--
--   bin/luajit lua/net/from_specifications/extract.lua <kind> <rfc.txt> [section...] > data/net/<name>
--
-- kind: abnf: all rules, or those of the sections, such as 9 or 3.8
--       dtd: all declarations of elements and attributes. After each, "<!-- property -->" if the text describes it as one of WebDAV's
--       methods: IANA's registry of HTTP's methods, as XML: each with whether it's safe and whether it's idempotent
--       packets: numbers and binary packets, as the documents about SSH write them. After "->" those that the text after it names
--       ipp: IANA's registry of what printers understand, as XML
--       irc: the commands and replies of RFC 2812
--       rnc: a schema in RELAX NG's compact form, from the first "namespace" on
-- What looks like it and can't be read is told on stderr.
local root = arg[0]:match("^(.*)lua/net/from_specifications/[^/]*$")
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
	io.write("; From ", path:match("[^/]*$"):gsub("%.txt$", ""):upper(), " by lua/net/from_specifications/extract.lua.\n")
	-- vCard has how often a property comes beside its grammar.
	local heading
	for _, line in ipairs(lines) do
		heading = line:match("^%d[%d.]*%s+([%u-]+)$") or heading
		local often = line:match("^%s+Cardinality:%s+(%S+)")
		if often and heading then io.write("; cardinality ", heading, " ", often, "\n") end
	end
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
	io.write("<!-- From ", path:match("[^/]*$"):gsub("%.txt$", ""):upper(), " by lua/net/from_specifications/extract.lua. -->\n")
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
elseif kind == "irc" then
	io.write("# From ", path:match("[^/]*$"):gsub("%.txt$", ""):upper(), " by lua/net/from_specifications/extract.lua: command, name, parameters, about; reply, number, name, what it says\n")
	local seen = {}
	for i, line in ipairs(lines) do
		local name = line:match("^%s+Command: (%u+)%s*$")
		local number, reply = line:match("^%s+(%d%d%d)%s+([RE][PR][LR]_[%w_]+)%s*$")
		local function until_blank(from)
			local parts = {}
			while lines[from] and lines[from]:find("%S") do
				parts[#parts + 1] = lines[from]:match("^%s*(.-)%s*$")
				from = from + 1
			end
			return table.concat(parts, " "), from
		end
		if name then
			local takes, after = until_blank(i + 1)
			while lines[after] and not lines[after]:find("%S") do after = after + 1 end
			local about = until_blank(after)
			io.write(table.concat({ "command", name, (takes:gsub("^Parameters:%s*", ""):gsub("^None$", "")), about:match("^(.-%.)%s") or about }, "\t"), "\n")
		elseif number and not seen[number] then
			seen[number] = true
			local from = i + 1
			while lines[from] and not lines[from]:find("%S") do from = from + 1 end
			local parts, text = {}, ""
			while lines[from] and lines[from]:find("%S") and not lines[from]:find("^%s+%d%d%d%s") and not lines[from]:find("^%s+%- ") do
				parts[#parts + 1] = lines[from]:match("^%s*(.-)%s*$")
				from = from + 1
			end
			-- Some have no quotes at all.
			text = table.concat(parts, " ")
			io.write(table.concat({ "reply", number, reply, text:match('^"(.-)"$') or text:match('^"(.-)"%s') or text:sub(1, 1) == "<" and text or "" }, "\t"), "\n")
		end
	end
elseif kind == "rnc" then
	io.write("# From ", path:match("[^/]*$"):gsub("%.txt$", ""):upper(), " by lua/net/from_specifications/extract.lua.\n")
	local is_in = false
	-- Where the whole is marked as such, what comes before are pieces of it in the text.
	local is_marked = text:find("%-%*%- rnc %-%*%-") ~= nil
	for _, line in ipairs(lines) do
		if line:find("%-%*%- rnc %-%*%-") or not is_marked and line:find("^%s+namespace ") then is_in = true end
		if is_in and line:find("^%S") then break end
		if is_in and line:find("%S") then io.write((line:gsub("^   ", "")), "\n") end
	end
elseif kind == "packets" then
	io.write("# From ", path:match("[^/]*$"):gsub("%.txt$", ""):upper(), " by lua/net/from_specifications/extract.lua.\n")
	for name, value in text:gmatch("#define%s+([%w_]+)%s+(%w+)") do io.write(name, " = ", value, "\n") end
	local WORDS = { byte = true, boolean = true, uint32 = true, uint64 = true, string = true, mpint = true, ["name-list"] = true, ATTRS = true }
	local done, before, i, last = {}, {}, 1, nil
	-- What a packet is answered with is in the text after it.
	local function answers()
		if not last then return end
		local found, seen = {}, {}
		for name in table.concat(before, " "):gmatch("SSH_FXP_%u[%u_]*") do
			if not seen[name] then
				seen[name] = true
				found[#found + 1] = name
			end
		end
		last.after = found
	end
	local packets = {}
	while i <= #lines do
		local word, name = lines[i]:match("^%s+([%w-]+)%s+(%w[%w%s_/]*)")
		if word and WORDS[word] and lines[i]:find("^%s*\t") then
			answers()
			local called = {}
			-- The last paragraph that names one which wasn't there yet.
			local paragraphs = {}
			for one in (table.concat(before, "\n") .. "\n\n"):gmatch("(.-)\n%s*\n") do paragraphs[#paragraphs + 1] = one end
			for j = #paragraphs, 1, -1 do
				for one in paragraphs[j]:gmatch("SSH_FXP_%u[%u_]*") do
					if not done[one] then
						done[one] = true
						called[#called + 1] = one
					end
				end
				if #called > 0 then break end
			end
			last = { names = called, fields = {} }
			packets[#packets + 1] = last
			while lines[i]:find("%S") do
				word, name = lines[i]:match("^%s+([%w-]+)%s+([%w%s_/]*%w)")
				if word == "repeats" then last.fields[#last.fields + 1] = "repeated:"
				elseif word and WORDS[word] then
					local flag = name:match("present only if flag%s+([%w_]+)")
					last.fields[#last.fields + 1] = word .. " " .. name:gsub("%s+present only.*", ""):gsub("[%s/]+", "-") .. (flag and " if " .. flag or "")
				end
				i = i + 1
			end
			before = {}
		else
			before[#before + 1] = lines[i]
			i = i + 1
		end
	end
	answers()
	for _, one in ipairs(packets) do
		if #one.names > 0 or #one.fields > 1 then
			io.write("\n", #one.names > 0 and table.concat(one.names, " ") or "?", one.after and #one.after > 0 and " -> " .. table.concat(one.after, " ") or "", "\n")
			for _, field in ipairs(one.fields) do io.write("  ", field, "\n") end
		end
	end
elseif kind == "ipp" then
	io.write("# From IANA's registry ipp-registrations by lua/net/from_specifications/extract.lua. attribute: collection, name, member (or -), syntax. =: with the members of another\n")
	local function plain(value) return value and (value:gsub("<[^>]*>", ""):gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&amp;", "&"):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")) end
	local seen = {}
	for registry in text:gmatch('<registry id="ipp%-registrations%-%d+">(.-)</registry>') do
		local title = registry:match("<title>(.-)</title>")
		for record in registry:gmatch("<record.->(.-)</record>") do
			local function get(name) return plain(record:match("<" .. name .. ">(.-)</" .. name .. ">")) end
			local value, name, line = get("value"), get("name"), nil
			if title == "Attributes" then
				local syntax, member = get("syntax"), get("member_attribute")
				local sub = get("sub%-member_attribute")
				-- <Any "media-col" member attribute>
				local same = member and member:match('^<Any "([%w-]+)" member')
				if same then line = table.concat({ "attribute", get("collection"), name, "=", same }, "\t")
				elseif syntax and syntax ~= "" and not name:find("%(") and not (member and member:find("[<(]")) and not (sub and sub:find("[<(]")) then
					if sub then member = member .. "/" .. sub end
					line = table.concat({ "attribute", get("collection"), name, member or "-", syntax }, "\t")
				end
			elseif title == "Enum Attribute Values" then
				if value and value:find("^[%dx]") and name and get("attribute") then line = table.concat({ "enum", get("attribute"), value, name }, "\t") end
			elseif title == "Attribute Group Tags" or title == "Out-of-Band Attribute Value Tags" or title == "Attribute Syntaxes" then
				if name and not name:find("nassigned") and not name:find("eserved") then line = table.concat({ title == "Attribute Group Tags" and "group" or "syntax", value, name }, "\t") end
			elseif title == "Status Codes" then
				if name and value and not name:find("nassigned") then line = table.concat({ "status", value, name }, "\t") end
			end
			if line and not seen[line] then
				seen[line] = true
				io.write(line, "\n")
			end
		end
	end
elseif kind == "methods" then
	for record in text:gmatch("<record.->(.-)</record>") do
		io.write(record:match("<value>(.-)</value>"), " ", record:match("<safe>(.-)</safe>"), " ", record:match("<idempotent>(.-)</idempotent>"), "\n")
	end
else error("unknown kind") end

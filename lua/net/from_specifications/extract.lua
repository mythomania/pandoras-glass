-- Extracts the machine-readable parts of an RFC or an IANA registry for data/net:
--
--   bin/luajit lua/net/from_specifications/extract.lua KIND INPUT_FILE [SECTION ...] > data/net/NAME
--
-- KIND:
--   abnf: The rules of the grammar.
--   dtd: The declarations of elements and attributes. An element that the text describes as a WebDAV property is followed by "<!-- property
--   -->".
--   methods: IANA's registry of HTTP methods, as XML: each method with whether it's safe and whether it's idempotent.
--   packets: Constants and binary packets as in the documents about SSH. The names after "->" are the packets that the text mentions after
--   the packet.
--   ipp: IANA's registry of the Internet Printing Protocol, as XML.
--   irc: The commands and replies of RFC 2812.
--   rnc: A schema in the compact syntax of RELAX NG, from the first "namespace" on.
-- SECTION: Only read these sections, such as 9 or 3.8. Without any, the whole file is read.
--
-- Rules of a grammar that can't be parsed are reported on stderr.
local root = arg[0]:match("^(.*)lua/net/from_specifications/[^/]*$")
local modules = dofile(root .. "lua/sandbox.lua").modules(root .. "lua/")
local abnf = modules.require("net.abnf")

local kind, input_path = arg[1], arg[2]
local input_file = assert(io.open(input_path, "rb"))
local text = input_file:read("*a"):gsub("\r", "")
input_file:close()

-- Removes the page breaks: Each page of an RFC has a footer and a header, with blank lines around them.
text = text:gsub("\n+[^\n]*%[Page %d+%]\n+\f?\n?RFC[^\n]*\n+", "\n\n"):gsub("\n+[^\n]*%[Page %d+%][ \t\n\f]*$", "\n"):gsub("\f", "\n")

local lines = {}
for line in text:gmatch("([^\n]*)\n") do lines[#lines + 1] = line end

if #arg > 2 then
	local is_selected, selected_lines, is_in_selection, selected_section = {}, {}, false, nil
	for i = 3, #arg do is_selected[arg[i]] = true end
	for _, line in ipairs(lines) do
		local section_number = line:match("^([%dA-Z][%d.]*)%.?%s+%S")
		if section_number and line:find("^[%dA-Z][%d]*[.][%d.]*%s") then
			section_number = section_number:gsub("%.$", "")
			if selected_section and section_number ~= selected_section and section_number:sub(1, #selected_section + 1) ~= selected_section .. "." then is_in_selection, selected_section = false, nil end
			if is_selected[section_number] then is_in_selection, selected_section = true, section_number end
		end
		if is_in_selection then selected_lines[#selected_lines + 1] = line end
	end
	lines = selected_lines
end

local function indentation(line) return #line:match("^%s*") end

if kind == "abnf" then
	io.write("; From ", input_path:match("[^/]*$"):gsub("%.txt$", ""):upper(), " by lua/net/from_specifications/extract.lua.\n")
	-- The RFC of vCard states the cardinality of each property next to the grammar.
	local heading
	for _, line in ipairs(lines) do
		heading = line:match("^%d[%d.]*%s+([%u-]+)$") or heading
		local cardinality = line:match("^%s+Cardinality:%s+(%S+)")
		if cardinality and heading then io.write("; cardinality ", heading, " ", cardinality, "\n") end
	end
	local definition_by_name, line_number = {}, 1
	while line_number <= #lines do
		local line = lines[line_number]
		local name, is_extension = line:match("^%s+([%a][%w-]*)%s+=(/?)%s*[^%s=]")
		if not name then name, is_extension = line:match("^%s+([%a][%w-]*)%s+=(/?)%s*$") end
		if not name then line_number = line_number + 1 else
			local rule_indentation, rule_lines, last_line_number = indentation(line), { (line:gsub("^%s+", "")) }, line_number
			for j = line_number + 1, #lines do
				local next_line = lines[j]
				if next_line:find("%S") then
					if indentation(next_line) <= rule_indentation then break end
					for _ = last_line_number + 1, j - 1 do rule_lines[#rule_lines + 1] = "" end
					rule_lines[#rule_lines + 1] = next_line:sub(rule_indentation + 1)
					last_line_number = j
				end
			end
			local definition = table.concat(rule_lines, "\n"):gsub("\n\n+", "\n")
			local _, problems = abnf.parse_grammar(definition)
			-- Deeper indented text after a rule can be prose. Lines are removed from the end until the rule can be parsed.
			while #problems > 0 and #rule_lines > 1 do
				table.remove(rule_lines)
				definition = table.concat(rule_lines, "\n"):gsub("\n\n+", "\n"):gsub("\n$", "")
				_, problems = abnf.parse_grammar(definition)
			end
			local lowercase_name = name:lower()
			if #problems > 0 then io.stderr:write(problems[1], "\n")
			elseif definition_by_name[lowercase_name] ~= definition then
				if definition_by_name[lowercase_name] and is_extension == "" then io.stderr:write(name, ": defined twice\n") end
				definition_by_name[lowercase_name] = definition
				io.write(definition, "\n")
			end
			line_number = math.max(line_number + 1, line_number + #rule_lines)
		end
	end
elseif kind == "dtd" then
	io.write("<!-- From ", input_path:match("[^/]*$"):gsub("%.txt$", ""):upper(), " by lua/net/from_specifications/extract.lua. -->\n")
	-- The description of a property reaches from its name to the next one. Only properties have the entries "Protected", "Conformance" or
	-- "COPY/MOVE".
	local is_property, full_text = {}, table.concat(lines, "\n")
	for name, entry in (full_text .. "\n   Name: "):gmatch("\n%s+Name:%s*([%w:-]+)(.-)%f[^\n]%s+%f[%w]%f[N]") do
		if entry:find("\n%s+Protected:") or entry:find("\n%s+Conformance:") or entry:find("COPY/MOVE") then is_property[name:gsub("^.*:", "")] = true end
	end
	for name in full_text:gmatch("\n%s+Name:%s*([%w:-]+)") do
		local entry = full_text:match("\n%s+Name:%s*" .. name:gsub("%p", "%%%0") .. "%s*\n(.*)$") or ""
		local end_position = entry:find("\n%s+Name:") or entry:find("\n%d+%.") or #entry
		entry = entry:sub(1, end_position)
		if entry:find("\n%s+Protected:") or entry:find("\n%s+Conformance:") or entry:find("COPY/MOVE") then is_property[name:gsub("^.*:", "")] = true end
	end
	local written_declarations = {}
	for declaration in full_text:gmatch("<!%u+%s+[%w:-]+%s[^<>]*>") do
		local declaration_type, name = declaration:match("^<!(%u+)%s+([%w:-]+)")
		if declaration_type == "ELEMENT" or declaration_type == "ATTLIST" then
			local single_line_declaration = declaration:gsub("%s+", " ")
			if not written_declarations[single_line_declaration] then
				written_declarations[single_line_declaration] = true
				io.write(single_line_declaration, declaration_type == "ELEMENT" and is_property[name:gsub("^.*:", "")] and " <!-- property -->" or "", "\n")
			end
		end
	end
elseif kind == "irc" then
	io.write("# From ", input_path:match("[^/]*$"):gsub("%.txt$", ""):upper(), " by lua/net/from_specifications/extract.lua: command, name, parameters, about; reply, number, name, what it says\n")
	local written_numbers = {}
	for i, line in ipairs(lines) do
		local name = line:match("^%s+Command: (%u+)%s*$")
		local number, reply = line:match("^%s+(%d%d%d)%s+([RE][PR][LR]_[%w_]+)%s*$")
		local function read_paragraph(line_number)
			local paragraph_lines = {}
			while lines[line_number] and lines[line_number]:find("%S") do
				paragraph_lines[#paragraph_lines + 1] = lines[line_number]:match("^%s*(.-)%s*$")
				line_number = line_number + 1
			end
			return table.concat(paragraph_lines, " "), line_number
		end
		if name then
			local parameters, next_line_number = read_paragraph(i + 1)
			while lines[next_line_number] and not lines[next_line_number]:find("%S") do next_line_number = next_line_number + 1 end
			local documentation = read_paragraph(next_line_number)
			io.write(table.concat({ "command", name, (parameters:gsub("^Parameters:%s*", ""):gsub("^None$", "")), documentation:match("^(.-%.)%s") or documentation }, "\t"), "\n")
		elseif number and not written_numbers[number] then
			written_numbers[number] = true
			local text_line_number = i + 1
			while lines[text_line_number] and not lines[text_line_number]:find("%S") do text_line_number = text_line_number + 1 end
			local text_lines, reply_text = {}, ""
			while lines[text_line_number] and lines[text_line_number]:find("%S") and not lines[text_line_number]:find("^%s+%d%d%d%s") and not lines[text_line_number]:find("^%s+%- ") do
				text_lines[#text_lines + 1] = lines[text_line_number]:match("^%s*(.-)%s*$")
				text_line_number = text_line_number + 1
			end
			-- Some replies aren't in quotes.
			reply_text = table.concat(text_lines, " ")
			io.write(table.concat({ "reply", number, reply, reply_text:match('^"(.-)"$') or reply_text:match('^"(.-)"%s') or reply_text:sub(1, 1) == "<" and reply_text or "" }, "\t"), "\n")
		end
	end
elseif kind == "rnc" then
	io.write("# From ", input_path:match("[^/]*$"):gsub("%.txt$", ""):upper(), " by lua/net/from_specifications/extract.lua.\n")
	local is_in_schema = false
	-- If the complete schema is marked, the schemas before it are only excerpts in the text.
	local is_marked = text:find("%-%*%- rnc %-%*%-") ~= nil
	for _, line in ipairs(lines) do
		if line:find("%-%*%- rnc %-%*%-") or not is_marked and line:find("^%s+namespace ") then is_in_schema = true end
		if is_in_schema and line:find("^%S") then break end
		if is_in_schema and line:find("%S") then io.write((line:gsub("^   ", "")), "\n") end
	end
elseif kind == "packets" then
	io.write("# From ", input_path:match("[^/]*$"):gsub("%.txt$", ""):upper(), " by lua/net/from_specifications/extract.lua.\n")
	for name, value in text:gmatch("#define%s+([%w_]+)%s+(%w+)") do io.write(name, " = ", value, "\n") end
	local DATA_TYPES = { byte = true, boolean = true, uint32 = true, uint64 = true, string = true, mpint = true, ["name-list"] = true, ATTRS = true }
	local named_packets, preceding_lines, line_number, last_packet = {}, {}, 1, nil
	-- The text after a packet names the packets that respond to it.
	local function add_response_names()
		if not last_packet then return end
		local response_names, seen_names = {}, {}
		for name in table.concat(preceding_lines, " "):gmatch("SSH_FXP_%u[%u_]*") do
			if not seen_names[name] then
				seen_names[name] = true
				response_names[#response_names + 1] = name
			end
		end
		last_packet.after = response_names
	end
	local packets = {}
	while line_number <= #lines do
		local data_type, name = lines[line_number]:match("^%s+([%w-]+)%s+(%w[%w%s_/]*)")
		if data_type and DATA_TYPES[data_type] and lines[line_number]:find("^%s*\t") then
			add_response_names()
			local packet_names = {}
			-- The name of a packet is in the last paragraph before it that mentions a new one.
			local paragraphs = {}
			for paragraph in (table.concat(preceding_lines, "\n") .. "\n\n"):gmatch("(.-)\n%s*\n") do paragraphs[#paragraphs + 1] = paragraph end
			for j = #paragraphs, 1, -1 do
				for packet_name in paragraphs[j]:gmatch("SSH_FXP_%u[%u_]*") do
					if not named_packets[packet_name] then
						named_packets[packet_name] = true
						packet_names[#packet_names + 1] = packet_name
					end
				end
				if #packet_names > 0 then break end
			end
			last_packet = { names = packet_names, fields = {} }
			packets[#packets + 1] = last_packet
			while lines[line_number]:find("%S") do
				data_type, name = lines[line_number]:match("^%s+([%w-]+)%s+([%w%s_/]*%w)")
				if data_type == "repeats" then last_packet.fields[#last_packet.fields + 1] = "repeated:"
				elseif data_type and DATA_TYPES[data_type] then
					local flag = name:match("present only if flag%s+([%w_]+)")
					last_packet.fields[#last_packet.fields + 1] = data_type .. " " .. name:gsub("%s+present only.*", ""):gsub("[%s/]+", "-") .. (flag and " if " .. flag or "")
				end
				line_number = line_number + 1
			end
			preceding_lines = {}
		else
			preceding_lines[#preceding_lines + 1] = lines[line_number]
			line_number = line_number + 1
		end
	end
	add_response_names()
	for _, packet in ipairs(packets) do
		if #packet.names > 0 or #packet.fields > 1 then
			io.write("\n", #packet.names > 0 and table.concat(packet.names, " ") or "?", packet.after and #packet.after > 0 and " -> " .. table.concat(packet.after, " ") or "", "\n")
			for _, field in ipairs(packet.fields) do io.write("  ", field, "\n") end
		end
	end
elseif kind == "ipp" then
	io.write("# From IANA's registry ipp-registrations by lua/net/from_specifications/extract.lua. attribute: collection, name, member (or -), syntax. =: with the members of another\n")
	local function text_from_xml(value) return value and (value:gsub("<[^>]*>", ""):gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&amp;", "&"):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")) end
	local written_lines = {}
	for registry in text:gmatch('<registry id="ipp%-registrations%-%d+">(.-)</registry>') do
		local title = registry:match("<title>(.-)</title>")
		for record in registry:gmatch("<record.->(.-)</record>") do
			local function get_element_text(name) return text_from_xml(record:match("<" .. name .. ">(.-)</" .. name .. ">")) end
			local value, name, line = get_element_text("value"), get_element_text("name"), nil
			if title == "Attributes" then
				local syntax, member = get_element_text("syntax"), get_element_text("member_attribute")
				local sub_member = get_element_text("sub%-member_attribute")
				-- Such as <Any "media-col" member attribute>.
				local source_attribute = member and member:match('^<Any "([%w-]+)" member')
				if source_attribute then line = table.concat({ "attribute", get_element_text("collection"), name, "=", source_attribute }, "\t")
				elseif syntax and syntax ~= "" and not name:find("%(") and not (member and member:find("[<(]")) and not (sub_member and sub_member:find("[<(]")) then
					if sub_member then member = member .. "/" .. sub_member end
					line = table.concat({ "attribute", get_element_text("collection"), name, member or "-", syntax }, "\t")
				end
			elseif title == "Enum Attribute Values" then
				if value and value:find("^[%dx]") and name and get_element_text("attribute") then line = table.concat({ "enum", get_element_text("attribute"), value, name }, "\t") end
			elseif title == "Attribute Group Tags" or title == "Out-of-Band Attribute Value Tags" or title == "Attribute Syntaxes" then
				if name and not name:find("nassigned") and not name:find("eserved") then line = table.concat({ title == "Attribute Group Tags" and "group" or "syntax", value, name }, "\t") end
			elseif title == "Status Codes" then
				if name and value and not name:find("nassigned") then line = table.concat({ "status", value, name }, "\t") end
			end
			if line and not written_lines[line] then
				written_lines[line] = true
				io.write(line, "\n")
			end
		end
	end
elseif kind == "methods" then
	for record in text:gmatch("<record.->(.-)</record>") do
		io.write(record:match("<value>(.-)</value>"), " ", record:match("<safe>(.-)</safe>"), " ", record:match("<idempotent>(.-)</idempotent>"), "\n")
	end
else error("unknown kind") end

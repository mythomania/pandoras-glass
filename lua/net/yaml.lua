-- YAML (1.2.2) as the values of web.json: what descriptions are written in. The first document of a text, with the types of the
-- core schema (section 10.3), so `no` is a text. Tags are passed over. Refused: keys that aren't texts or numbers (`? `).
--
--   yaml.read(text) -> value, or nil and why not, with the line
local json = require("web.json")
local schema = require("net.schema")
local utf8 = require("unicode.utf8")

local M = {}

--: local Json = json.Json
--: Line = { indent = Number, text = String }

local MOST_DEPTH = 200

local ESCAPES = { ["0"] = "\0", a = "\7", b = "\b", t = "\t", ["\t"] = "\t", n = "\n", v = "\11", f = "\f", r = "\r", e = "\27", [" "] = " ",
	['"'] = '"', ["/"] = "/", ["\\"] = "\\", N = "\194\133", _ = "\194\160", L = "\226\128\168", P = "\226\128\169" }
--: is(ESCAPES, Map(String, String))
local HEX = { x = 2, u = 4, U = 8 }
--: is(HEX, Map(String, Number))

local function null() return { is = "null" } end
--: is_function(null, {}, { Json })

local function plain(text)
	--: is(text, String)
	if text == "" or text == "~" or text == "null" or text == "Null" or text == "NULL" then return null() end
	if text == "true" or text == "True" or text == "TRUE" then return true end
	if text == "false" or text == "False" or text == "FALSE" then return false end
	if text:find("^[-+]?%.?%d") then
		if text:find("^[-+]?%d+$") or text:find("^[-+]?%d*%.?%d*[eE]?[-+]?%d*$") and text:find("%d$") or text:find("^[-+]?%d+%.$") then
			local n = tonumber((text:gsub("^%+", "")))
			if n and n < math.huge and n > -math.huge then return n end
		end
		local octal = text:match("^0o([0-7]+)$")
		if octal then return tonumber(octal, 8) or text end
		if text:find("^0x%x+$") then return tonumber(text) or text end
	end
	return text
end
--: is_function(plain, { String }, { Json })

-- The text in double quotes that begins at `at`, and where it ends. Lines are joined already, each break as "\n".
local function quoted(text, at)
	--: is(text, String)
	--: is(at, Number)
	local parts, from = {}, at + 1
	--: is(parts, List(String))
	local is_double = text:sub(at, at) == '"'
	local function fold(part)
		--: is(part, String)
		return (part:gsub("[ \t]*\n[ \t\n]*", function(breaks)
			--: is(breaks, String)
			local _, count = breaks:gsub("\n", "")
			return count == 1 and " " or ("\n"):rep(count - 1)
		end))
	end
	while true do
		local stop = text:find(is_double and '["\\]' or "'", from)
		if not stop then error("a text without an end", 0) end
		parts[#parts + 1] = fold(text:sub(from, stop - 1))
		local mark, letter = text:sub(stop, stop), text:sub(stop + 1, stop + 1)
		if mark == "'" then
			if letter ~= "'" then return table.concat(parts), stop + 1 end
			parts[#parts + 1], from = "'", stop + 2
		elseif mark == '"' then return table.concat(parts), stop + 1
		elseif letter == "\n" then from = (text:find("[^ \t]", stop + 2) or #text + 1)
		elseif HEX[letter] then
			local digits = text:sub(stop + 2, stop + 1 + (HEX[letter] or 0))
			local code = tonumber(digits, 16) or error("an escape without its digits", 0)
			from = stop + 2 + #digits
			if code >= 0xD800 and code < 0xDC00 and text:find("^\\u[dD][c-fC-F]%x%x", from) then
				code, from = 0x10000 + (code - 0xD800) * 0x400 + ((tonumber(text:sub(from + 2, from + 5), 16) or 0xDC00) - 0xDC00), from + 6
			end
			parts[#parts + 1] = utf8.char(code)
		else
			parts[#parts + 1], from = ESCAPES[letter] or error("an unknown escape", 0), stop + 2
		end
	end
end
--: is_function(quoted, { String, Number }, { String, Number })

-- Whether what begins with a quote or bracket ends within the text.
local function is_closed(text)
	--: is(text, String)
	local at, depth = 1, 0
	while at <= #text do
		local one = text:sub(at, at)
		if one == '"' or one == "'" and (at == 1 or text:find("^[%s,%[{:]", at - 1)) then
			local stop = at + 1
			while true do
				local next_stop = text:find(one == '"' and '["\\]' or "'", stop)
				if not next_stop then return false end
				if text:sub(next_stop, next_stop) == "\\" or one == "'" and text:sub(next_stop + 1, next_stop + 1) == "'" then stop = next_stop + 2
				else at = next_stop break end
			end
		elseif one == "[" or one == "{" then depth = depth + 1
		elseif one == "]" or one == "}" then depth = depth - 1
		elseif one == "#" and text:find("^[%s]", at - 1) then at = (text:find("\n", at, true) or #text + 1) - 1 end
		if depth <= 0 then return true end
		at = at + 1
	end
	return false
end

function M.read(source)
	--: is(source, String)
	local lines = {}
	--: is(lines, List(Line))
	source = source:gsub("^\239\187\191", ""):gsub("\r\n?", "\n")
	if source:sub(-1) ~= "\n" then source = source .. "\n" end
	for line in source:gmatch("([^\n]*)\n") do
		--: is(line, String)
		local spaces, rest = line:match("^( *)(.*)$")
		lines[#lines + 1] = { indent = #(spaces or ""), text = rest or "" }
	end
	local anchors, depth, place = {}, 0, 1
	--: is(anchors, Map(String, Json))
	local block

	-- The next line that says something, from `at` on.
	local function next_line(at)
		--: is(at, Number)
		while true do
			local line = lines[at]
			if not line then return at, nil end
			if line.text ~= "" and line.text:sub(1, 1) ~= "#" and line.text:find("[^\t]") then
				if line.indent == 0 and (line.text:find("^%.%.%.%s*$") or line.text:find("^%-%-%-%s")  or line.text == "---") then return at, nil end
				return at, line
			end
			at = at + 1
		end
	end
	--: is_function(next_line, { Number }, { Number, Optional(Line) })

	local function flow(text, at)
		--: is(text, String)
		--: is(at, Number)
		local function skip(from)
			--: is(from, Number)
			while true do
				from = text:find("[^%s]", from) or #text + 1
				if text:sub(from, from) ~= "#" then return from end
				from = text:find("\n", from, true) or #text + 1
			end
		end
		at = skip(at)
		local first = text:sub(at, at)
		if first == '"' or first == "'" then return quoted(text, at) end
		if first == "[" then
			local items = {}
			--: is(items, List(Json))
			at = skip(at + 1)
			while text:sub(at, at) ~= "]" do
				local item, after = flow(text, at)
				after = skip(after)
				if text:find("^:%s", after) then
					-- A list with a pair in it, [a: b].
					local value, stop = flow(text, after + 1)
					local pair = { is = "object", fields = { [type(item) == "string" and item or "?"] = value } }
					--: is(pair, Json)
					item, after = pair, skip(stop)
				end
				items[#items + 1] = item
				if text:sub(after, after) == "," then after = skip(after + 1) elseif text:sub(after, after) ~= "]" then error("a list without an end", 0) end
				at = after
			end
			return { is = "list", items = items }, at + 1
		elseif first == "{" then
			local fields = {}
			--: is(fields, Map(String, Json))
			at = skip(at + 1)
			while text:sub(at, at) ~= "}" do
				local key, after = flow(text, at)
				after = skip(after)
				local value = null()
				if text:sub(after, after) == ":" then
					after = skip(after + 1)
					if not text:find("^[,}]", after) then value, after = flow(text, after) end
				end
				if type(key) == "table" then error("a key that is a list or a record", 0) end
				fields[type(key) == "string" and key or tostring(key)] = value
				after = skip(after)
				if text:sub(after, after) == "," then after = skip(after + 1) elseif text:sub(after, after) ~= "}" then error("a record without an end", 0) end
				at = after
			end
			return { is = "object", fields = fields }, at + 1
		end
		if first == "*" then
			local name, after = text:match("^%*([^%s,%]}]+)()", at)
			local value = name and anchors[name]
			if not name or not after or value == nil then error("an unknown alias", 0) end
			return value, after
		end
		-- Up to what ends it. ": " and " #" do, ":" and "#" alone don't.
		local stop = at
		while true do
			stop = text:find("[,%[%]{}:#\n]", stop) or #text + 1
			local mark = text:sub(stop, stop)
			if mark == ":" and not text:find("^:[%s,%[%]{}]", stop) and stop < #text or mark == "#" and not text:find("^%s", stop - 1) then stop = stop + 1
			elseif mark == "\n" and text:find("^\n%s*[^%s,%]}:#]", stop) then stop = stop + 1
			else break end
		end
		local found = text:sub(at, stop - 1):gsub("%s+$", ""):gsub("%s*\n%s*", " ")
		if stop == at then error("not a value: " .. text:sub(at, at + 20), 0) end
		return plain(found), stop
	end
	--: is_function(flow, { String, Number }, { Json, Number })

	-- A text after | or >: section 8.1.
	local function literal(head, at, parent)
		--: is(head, String)
		--: is(at, Number)
		--: is(parent, Number)
		local style, marks = head:match("^([|>])([%d+-]*)")
		local said = tonumber((marks or ""):match("%d") or "")
		local keep = (marks or ""):match("[+-]")
		local own, indent = {}, said and parent + said
		--: is(own, List(String)); is(indent, Optional(Number))
		while true do
			local line = lines[at]
			if not line then break end
			if line.text == "" then own[#own + 1] = (" "):rep(math.max(0, line.indent - (indent or line.indent)))
			else
				if not indent then
					if line.indent <= parent then break end
					indent = line.indent
				end
				if line.indent < indent then break end
				own[#own + 1] = (" "):rep(line.indent - indent) .. line.text
			end
			at = at + 1
		end
		local last = #own
		while last > 0 and own[last] == "" do last = last - 1 end
		local text
		if style == "|" then text = table.concat(own, "\n", 1, last)
		else
			local parts = {}
			--: is(parts, List(String))
			local breaks, was_more = 0, true
			for i = 1, last do
				local line = own[i] or ""
				if line == "" then breaks = breaks + 1
				else
					local is_more = line:find("^[ \t]") ~= nil
					if i > 1 then
						if is_more or was_more then parts[#parts + 1] = ("\n"):rep(#parts == 0 and breaks or breaks + 1)
						else parts[#parts + 1] = breaks == 0 and " " or ("\n"):rep(breaks) end
					end
					parts[#parts + 1] = line
					breaks, was_more = 0, is_more
				end
			end
			text = table.concat(parts)
		end
		if keep == "+" then text = text .. ("\n"):rep(#own - last + (last > 0 and 1 or 0)) elseif keep ~= "-" and last > 0 then text = text .. "\n" end
		return text, at
	end
	--: is_function(literal, { String, Number, Number }, { String, Number })

	-- The key that a line begins with, and what comes after it; or nil.
	local function key_of(text)
		--: is(text, String)
		local first = text:sub(1, 1)
		if first == '"' or first == "'" then
			if not is_closed(text) then return nil, "" end
			local key, after = quoted(text, 1)
			local rest = text:match("^%s*:%s+(.*)$", after) or text:match("^%s*:()$", after)
			if not rest then return nil, "" end
			return key, type(rest) == "string" and rest or ""
		end
		if first == "[" or first == "{" or first == "|" or first == ">" or first == "#" then return nil, "" end
		if text:find("^%? ") then error("a key that isn't a text", 0) end
		local from = 1
		while true do
			local at = text:find(":", from, true)
			if not at then return nil, "" end
			local comment = text:find("%s#")
			if comment and comment < at then return nil, "" end
			if at == #text or text:find("^%s", at + 1) then return (text:sub(1, at - 1):gsub("%s+$", "")), (text:sub(at + 1):gsub("^%s+", "")) end
			from = at + 1
		end
	end
	--: is_function(key_of, { String }, { Optional(String), String })

	-- What stands after a key or a dash, on that line and the ones below it that are further in than parent.
	local function value_of(text, at, parent, is_after_key)
		--: is(text, String)
		--: is(at, Number)
		--: is(parent, Number)
		--: is(is_after_key, Boolean)
		place = at
		local anchor = nil
		--: is(anchor, Optional(String))
		while true do
			local mark, rest = text:match("^([&!]%S*)%s*(.*)$")
			if not mark or not rest then break end
			if mark:sub(1, 1) == "&" then anchor = mark:sub(2) end
			text = rest
		end
		local value, after = null(), at + 1
		--: is(value, Json)
		local first = text:sub(1, 1)
		if text == "" or first == "#" then
			local below, line = next_line(at + 1)
			if line and (line.indent > parent or is_after_key and line.indent == parent and line.text:find("^%-%f[%s%z]")) then value, after = block(below, line.indent) end
		elseif first == "|" or first == ">" then value, after = literal(text, at + 1, parent)
		elseif first == "*" then
			local name = text:match("^%*(%S+)") or ""
			local known = anchors[name]
			if known == nil then error("an unknown alias: " .. name, 0) end
			value = known
		elseif first == '"' or first == "'" or first == "[" or first == "{" then
			local whole = { text }
			--: is(whole, List(String))
			local all = text
			while not is_closed(all) do
				local line = lines[after]
				if not line then error("no end", 0) end
				whole[#whole + 1] = line.text
				all = table.concat(whole, "\n")
				after = after + 1
			end
			local stop
			value, stop = flow(all, 1)
			if all:find("^%s*[^%s#]", stop) then error("more after the value", 0) end
		else
			local parts = {}
			--: is(parts, List(String))
			local breaks = 0
			local function add(part)
				--: is(part, String)
				local comment = part:find("%s+#")
				if comment then part = part:sub(1, comment - 1) end
				if #parts > 0 then parts[#parts + 1] = breaks == 0 and " " or ("\n"):rep(breaks) end
				parts[#parts + 1] = part:gsub("%s+$", "")
				breaks = 0
				return comment ~= nil
			end
			local is_done = add(text)
			while not is_done do
				local line = lines[after]
				if not line then break end
				if line.text == "" then breaks = breaks + 1
				elseif line.indent <= parent or line.text:sub(1, 1) == "#" then break
				else is_done = add(line.text) end
				after = after + 1
			end
			if #parts == 1 then value = plain(parts[1] or "") else value = table.concat(parts) end
		end
		if anchor then anchors[anchor] = value end
		return value, after
	end
	--: is_function(value_of, { String, Number, Number, Boolean }, { Json, Number })

	function block(at, indent)
		--: is(at, Number)
		--: is(indent, Number)
		depth = depth + 1
		if depth > MOST_DEPTH then error("too deep", 0) end
		local _, line = next_line(at)
		if not line then error("nothing there", 0) end
		local result = null()
		--: is(result, Json)
		if line.text:find("^%-%f[%s%z]") then
			local items = {}
			--: is(items, List(Json))
			while true do
				local here, item = next_line(at)
				at = here
				if not item or item.indent ~= indent or not item.text:find("^%-%f[%s%z]") then
					if item and item.indent > indent then place = at error("further in than expected", 0) end
					break
				end
				place = at
				local spaces, rest = item.text:match("^%-(%s*)(.*)$")
				local own = indent + 1 + #(spaces or "")
				local bare = (rest or ""):gsub("^&%S+%s+", "")
				local value
				if rest and (bare:find("^%-%f[%s%z]") or key_of(bare)) then
					-- What stands on the line of the dash is a block of its own that begins there.
					local anchor = rest:match("^&(%S+)%s")
					lines[at] = { indent = own, text = bare }
					value, at = block(at, own)
					if anchor then anchors[anchor] = value end
				else value, at = value_of(rest or "", at, indent, false) end
				items[#items + 1] = value
			end
			result = { is = "list", items = items }
		else
			local key = key_of(line.text)
			if not key then
				result, at = value_of(line.text, (next_line(at)), indent - 1, false)
			else
				local fields, merged = {}, {}
				--: is(fields, Map(String, Json)); is(merged, List(Json))
				while true do
					local here, item = next_line(at)
					at = here
					if not item or item.indent < indent then break end
					place = at
					if item.indent > indent then error("further in than expected", 0) end
					local name, rest = key_of(item.text)
					if not name then error("no key", 0) end
					local value
					value, at = value_of(rest, at, indent, true)
					if name == "<<" then merged[#merged + 1] = value
					elseif fields[name] ~= nil then place = here error("a key twice: " .. name, 0)
					else fields[name] = value end
				end
				for _, each in ipairs(merged) do
					local list = type(each) == "table" and each.is == "list" and each.items or { each }
					for _, one in ipairs(list) do
						local own = schema.fields(one)
						for name, value in pairs(own or fields) do if fields[name] == nil then fields[name] = value end end
					end
				end
				result = { is = "object", fields = fields }
			end
		end
		depth = depth - 1
		return result, at
	end
	--: is_function(block, { Number, Number }, { Json, Number })

	local value, why = attempt(function()
		local at = 1
		while lines[at] and ((lines[at] or { text = "" }).text:find("^[%%#]") or (lines[at] or { text = "" }).text == "") do at = at + 1 end
		local start = lines[at]
		if start and start.text:find("^%-%-%-") then lines[at] = { indent = 0, text = (start.text:gsub("^%-%-%-%s*", "")) } end
		local here, line = next_line(at)
		if not line then return null() end
		local whole, after = block(here, line.indent)
		local last, more = next_line(after)
		if more then place = last error("more after the value", 0) end
		return whole
	end)
	if value == nil then return nil, "line " .. place .. ": " .. (why or "") end
	return value
end
--: is_function(M.read, { String }, { Optional(Json), Optional(String) })

return M

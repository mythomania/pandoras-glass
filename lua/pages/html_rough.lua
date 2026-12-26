-- HTML as a tree of net.xml, for who looks for facts, links and forms in it: reached through pages.html, which also has the reader that follows the standard. This isn't all of what the standard says of errors (https://html.spec.whatwg.org/#parsing): what is closed in
-- the wrong order or put where it can't be, such as text between the rows of a table, stays where it was written.
--
--   html_rough.reader(names) -> read(text) -> an Element (net.xml), "html" or whatever is outermost, below an element without a name. names: data/net/html-entities.txt
--     Names of elements and attributes are in small letters, the namespace is always "". What is in script and style is text
--   html_rough.text(element) -> what somebody reads of it: blocks on lines of their own, without scripts, styles and what is hidden
--   html_rough.each(element, hear): hear(element) for each below it, in the order of the text; true: not what is in it
local xml = require("net.xml")

local M = {}

--: local Element = xml.Element

local function set(words)
	--: is(words, String)
	local own = {}
	--: is(own, Set(String))
	for word in words:gmatch("%S+") do own[word] = true end
	return own
end
--: is_function(set, { String }, { Set(String) })
local EMPTY = set("area base br col embed hr img input link meta param source track wbr")
local RAW = set("script style")
local PLAIN = set("textarea title")
local BLOCKS = set("address article aside blockquote body br caption center dd details dialog dir div dl dt fieldset figcaption figure footer form h1 h2 h3 h4 h5 h6 head header hr html legend li main menu nav ol option optgroup p pre search section select summary table tbody tfoot thead title tr ul")
local UNSEEN = set("script style template noscript head title datalist")
-- What a new element ends that wasn't closed, and up to where it's looked for.
local P_ENDERS = set("address article aside blockquote center details dialog dir div dl fieldset figcaption figure footer form h1 h2 h3 h4 h5 h6 header hr main menu nav ol p pre search section table ul")
local ENDS = { li = set("li"), dt = set("dt dd"), dd = set("dt dd"), option = set("option"), optgroup = set("option optgroup"), tr = set("tr td th"), td = set("td th"), th = set("td th"), tbody = set("tr td th thead tbody tfoot"), tfoot = set("tr td th thead tbody"),
	body = set("head"), rt = set("rt rp"), rp = set("rt rp") }
--: is(ENDS, Map(String, Set(String)))
local WALLS = { li = set("ul ol menu"), dt = set("dl"), dd = set("dl"), option = set("select datalist"), optgroup = set("select"), tr = set("table"), td = set("table"), th = set("table"), tbody = set("table"), tfoot = set("table"), body = set("body"), rt = set("ruby"), rp = set("ruby") }
--: is(WALLS, Map(String, Set(String)))
local P_WALLS = set("button table td th caption li object marquee template div section article body")
-- How deep something may be; what is deeper is put beside it.
local DEEPEST = 512
-- These numbers mean what they are in Windows-1252 (section 13.2.5.80).
local WINDOWS = { [128] = 8364, [130] = 8218, [131] = 402, [132] = 8222, [133] = 8230, [134] = 8224, [135] = 8225, [136] = 710, [137] = 8240, [138] = 352, [139] = 8249, [140] = 338, [142] = 381, [145] = 8216, [146] = 8217, [147] = 8220, [148] = 8221, [149] = 8226, [150] = 8211, [151] = 8212, [152] = 732, [153] = 8482, [154] = 353, [155] = 8250, [156] = 339, [158] = 382, [159] = 376 }
--: is(WINDOWS, Map(Number, Number))

local function utf8(number)
	--: is(number, Number)
	local code = WINDOWS[number] or number
	if code == 0 or code > 0x10FFFF or code >= 0xD800 and code < 0xE000 then code = 0xFFFD end
	if code < 128 then return string.char(code) end
	if code < 2048 then return string.char(192 + math.floor(code / 64), 128 + code % 64) end
	if code < 65536 then return string.char(224 + math.floor(code / 4096), 128 + math.floor(code / 64) % 64, 128 + code % 64) end
	return string.char(240 + math.floor(code / 262144), 128 + math.floor(code / 4096) % 64, 128 + math.floor(code / 64) % 64, 128 + code % 64)
end
--: is_function(utf8, { Number }, { String })

function M.reader(names)
	--: is(names, String)
	local characters, short = {}, {}
	--: is(characters, Map(String, String)); is(short, Set(String))
	for name, mark, numbers in names:gmatch("\n(%w+)(%*?) ([%d ]+)") do
		local text = ""
		for number in numbers:gmatch("%d+") do text = text .. utf8(tonumber(number) or 0) end
		characters[name] = text
		if mark == "*" then short[name] = true end
	end
	local function plain(text, is_attribute)
		--: is(text, String)
		--: is(is_attribute, Boolean)
		if not text:find("&", 1, true) then return text end
		return (text:gsub("&(#?%w+)(;?)(=?)", function(name, ending, after)
			--: is(name, String); is(ending, String); is(after, String)
			local digits = name:match("^#(%d+)")
			local hex = name:match("^#[xX](%x+)")
			if hex or digits then return utf8(hex and tonumber(hex:sub(1, 8), 16) or tonumber((digits or "0"):sub(1, 9)) or 0) .. after end
			local own = characters[name]
			if own and (ending == ";" or short[name] and not (is_attribute and after == "=")) then return own .. after end
			-- "&copy2026": the longest that can be without a semicolon.
			if not is_attribute then
				for count = math.min(#name, 6), 2, -1 do
					local front = name:sub(1, count)
					local known = short[front] and characters[front]
					if known then return known .. name:sub(count + 1) .. ending .. after end
				end
			end
			return "&" .. name .. ending .. after
		end))
	end
	--: is_function(plain, { String, Boolean }, { String })

	return function(text)
		--: is(text, String)
		local root = xml.element("", "")
		local open, at = { root }, 1
		--: is(open, List(Element))
		local function last() return open[#open] or root end
		--: is_function(last, {}, { Element })
		local function add_text(content)
			--: is(content, String)
			if content == "" then return end
			local nodes = last().nodes
			nodes[#nodes + 1] = { is = "text", text = content }
		end
		local function close_until(count) for i = #open, count, -1 do open[i] = nil end end
		local function end_one(names_of, walls)
			--: is(names_of, Set(String))
			--: is(walls, Set(String))
			for i = #open, 2, -1 do
				local own = open[i]
				if not own or walls[own.name] then return end
				if names_of[own.name] then return close_until(i) end
			end
		end
		--: is_function(end_one, { Set(String), Set(String) }, {})
		local P = set("p")
		local folded = nil
		--: is(folded, Optional(String))
		while true do
			local from = text:find("<", at, true)
			if not from then break end
			add_text(plain(text:sub(at, from - 1), false))
			if text:find("^<!%-%-", from) then
				local _, stop = text:find("%-%-!?>", from + 4)
				if text:find("^<!%-%-%-?>", from) then _, stop = text:find(">", from, true) end
				at = (stop or #text) + 1
			elseif text:find("^<[!?]", from) or text:find("^</[^%a]", from) then at = (text:find(">", from, true) or #text) + 1
			elseif text:find("^</%a", from) then
				local name, stop = text:match("^</([^%s/>]+)[^>]*>?()", from)
				at = stop or #text + 1
				local small = (name or ""):lower()
				if small == "br" then
					local nodes = last().nodes
					nodes[#nodes + 1] = { is = "element", element = xml.element("br", "") }
				end
				for i = #open, 2, -1 do
					local own = open[i]
					if own and own.name == small then
						close_until(i)
						break
					end
					-- A cell isn't closed by what is outside of its table.
					if own and own.name == "table" and small ~= "body" and small ~= "html" then break end
				end
			elseif text:find("^<%a", from) then
				local name, after = text:match("^<([^%s/>]+)()", from)
				local own, is_whole = xml.element((name or ""):lower(), ""), false
				at = after or #text + 1
				while true do
					at = text:match("^[%s/]*()", at) or at
					if at > #text then break end
					if text:sub(at, at) == ">" then
						at, is_whole = at + 1, true
						break
					end
					local key, next_at = text:match("^(=?[^%s/>=]*)()", at)
					if not key or not next_at or next_at == at then
						at = at + 1
						continue
					end
					at = next_at
					local value = ""
					local begins = text:match("^%s*=%s*()", at)
					if begins then
						local mark = text:sub(begins, begins)
						if mark == '"' or mark == "'" then
							local stop = text:find(mark, begins + 1, true) or #text + 1
							value, at = text:sub(begins + 1, stop - 1), stop + 1
						else
							local word, stop = text:match("^([^%s>]*)()", begins)
							value, at = word or "", stop or #text + 1
						end
					end
					local small = key:lower()
					if own.attributes[small] == nil then own.attributes[small] = plain(value, true) end
				end
				-- One that never ends isn't one.
				if not is_whole then break end
				local kind = own.name
				if P_ENDERS[kind] then end_one(P, P_WALLS) end
				local ends = ENDS[kind]
				if ends then end_one(ends, WALLS[kind] or P_WALLS) end
				-- There is one of each, whatever is said again.
				if (kind == "html" or kind == "body") and #open > 1 then
					local is_there = false
					for _, one in ipairs(open) do is_there = is_there or one.name == kind end
					if is_there then continue end
				end
				local nodes = last().nodes
				nodes[#nodes + 1] = { is = "element", element = own }
				if RAW[kind] or PLAIN[kind] then
					-- Small letters are as long as large ones, as only these of ASCII change.
					local small = folded or text:lower()
					folded = small
					local stop, tag_end = small:find("</" .. kind .. "[%s/>]", at)
					local content = text:sub(at, (stop or #text + 1) - 1)
					if content ~= "" then own.nodes[1] = { is = "text", text = RAW[kind] and content or plain((content:gsub("^\r?\n", "")), false) } end
					at = tag_end and (text:find(">", tag_end, true) or #text) + 1 or #text + 1
				elseif not EMPTY[kind] and #open < DEEPEST then open[#open + 1] = own end
			else
				add_text("<")
				at = from + 1
			end
		end
		if at <= #text then add_text(plain(text:sub(at), false)) end
		return root
	end
end
--: is_function(M.reader, { String }, { Function({ String }, { Element }) })

function M.each(element, hear)
	--: is(element, Element)
	--: is(hear, Function({ Element }, { Optional(Boolean) }))
	for _, node in ipairs(element.nodes) do
		if node.is == "text" then continue end
		if not hear(node.element) then M.each(node.element, hear) end
	end
end
--: is_function(M.each, { Element, Function({ Element }, { Optional(Boolean) }) }, {})

function M.text(element)
	--: is(element, Element)
	local parts = {}
	--: is(parts, List(String))
	local function go(own, is_pre)
		--: is(own, Element)
		--: is(is_pre, Boolean)
		for _, node in ipairs(own.nodes) do
			if node.is == "text" then
				-- Breaks that count are \1 and blanks \2, until all is there.
				parts[#parts + 1] = is_pre and node.text:gsub("\r?\n", "\1"):gsub("[ \t]", { [" "] = "\2", ["\t"] = "\2\2\2\2" }) or node.text:gsub("[ \t\r\n\f]+", " ")
			else
				local inner = node.element
				local style = (inner.attributes.style or ""):gsub("%s", ""):lower()
				if UNSEEN[inner.name] or inner.attributes.hidden or style:find("display:none", 1, true) then continue end
				local is_block = BLOCKS[inner.name]
				if is_block then parts[#parts + 1] = "\1" elseif inner.name == "td" or inner.name == "th" then parts[#parts + 1] = "\t" end
				if inner.name == "img" then parts[#parts + 1] = inner.attributes.alt or "" end
				go(inner, is_pre or inner.name == "pre" or inner.name == "textarea")
				if is_block then parts[#parts + 1] = "\1" end
			end
		end
	end
	--: is_function(go, { Element, Boolean }, {})
	go(element, element.name == "pre")
	return (table.concat(parts):gsub("[ \t]*\1[ \t]*", "\1"):gsub("\1+", "\n"):gsub(" *\t *", "\t"):gsub("  +", " "):gsub("^%s+", ""):gsub("%s+$", ""):gsub("\2", " "))
end
--: is_function(M.text, { Element }, { String })

return M

-- The tokens of HTML, as its standard has them (13.2.5): tags, texts and what else there is, one after the other.
--
--   tokens.new(source) -> a Tokens. all:next(): goes to the next one and says its kind, which is in all.kind, too:
--     "start", "end": a tag. name: small. attributes: those of the first with a name; an "end" has none that matter. is_closed: written "<a/>"
--     "text": text, with what "&amp;" and the like stand for; "" for "</>", which is nothing. A "\0" is still in it if `within` is "data"
--     "comment": what isn't shown: a comment, a processing instruction, and what is taken for one
--     "doctype": name, public and system: "" if there is none; is_broken; has_system
--     "over": there is nothing more, and there won't be
--   all.from_byte: where the token begins; the first byte is 0
--   all.within: how the text after a tag is read; whoever reads sets it: "data", "words" (only "&amp;" means something), "raw", "script" or "plain".
--     In all but the first and the last, everything up to the end tag called all.until_name is text
--   all.has_cdata: whether "<![CDATA[" is one here
--   tokens.decoded(text, is_attribute) -> what "&amp;" and the like in it stand for
local entities = require("pages.entities")
local utf8 = require("unicode.utf8")

local M = {}

--: Within = OneOf("data", "words", "raw", "script", "plain")
--: Kind = OneOf("start", "end", "text", "comment", "doctype", "over")

-- 13.2.5.85: what the numbers of Windows-1252 stand for.
local WINDOWS = { [0x80] = 0x20AC, [0x82] = 0x201A, [0x83] = 0x0192, [0x84] = 0x201E, [0x85] = 0x2026, [0x86] = 0x2020, [0x87] = 0x2021, [0x88] = 0x02C6, [0x89] = 0x2030,
	[0x8A] = 0x0160, [0x8B] = 0x2039, [0x8C] = 0x0152, [0x8E] = 0x017D, [0x91] = 0x2018, [0x92] = 0x2019, [0x93] = 0x201C, [0x94] = 0x201D, [0x95] = 0x2022, [0x96] = 0x2013,
	[0x97] = 0x2014, [0x98] = 0x02DC, [0x99] = 0x2122, [0x9A] = 0x0161, [0x9B] = 0x203A, [0x9C] = 0x0153, [0x9E] = 0x017E, [0x9F] = 0x0178 }
--: is(WINDOWS, Map(Number, Number))
local REPLACEMENT = "\239\191\189"

-- The longest name that can stand without a ";".
local LONGEST = 0
for name in pairs(entities) do
	if name:sub(-1) ~= ";" and #name > LONGEST then LONGEST = #name end
end

local function number_of(digits, base)
	--: is(digits, String)
	-- More digits than any letter has.
	digits = digits:gsub("^0+", "")
	local code = #digits > 8 and 0x110000 or tonumber("0" .. digits, base) or 0
	code = WINDOWS[code] or code
	if code == 0 or code > 0x10FFFF or code >= 0xD800 and code < 0xE000 then return REPLACEMENT end
	return utf8.char(code)
end

-- What stands at a "&", and the byte after it; nil if it's only a "&".
local function reference(text, at, is_attribute)
	--: is(text, String); is(at, Number); is(is_attribute, Boolean)
	local digits = text:match("^&#(%d+)", at)
	if digits then
		local after = at + 2 + #digits
		return number_of(digits, 10), text:sub(after, after) == ";" and after + 1 or after
	end
	local hex = text:match("^&#[xX](%x+)", at)
	if hex then
		local after = at + 3 + #hex
		return number_of(hex, 16), text:sub(after, after) == ";" and after + 1 or after
	end
	local name = text:match("^%w+", at + 1)
	if not name then return nil, at end
	if text:sub(at + 1 + #name, at + 1 + #name) == ";" then
		local whole = entities[name .. ";"]
		if whole then return whole, at + 2 + #name end
	end
	for length = math.min(#name, LONGEST), 2, -1 do
		local known = entities[name:sub(1, length)]
		if known then
			local after = at + 1 + length
			-- As in "?a=1&copy=2".
			if is_attribute and text:find("^[%w=]", after) then return nil, at end
			return known, after
		end
	end
	return nil, at
end
--: is_function(reference, { String, Number, Boolean }, { Optional(String), Number })

local function decoded(text, is_attribute)
	--: is(text, String); is(is_attribute, Boolean)
	local at = text:find("&", 1, true)
	if not at then return text end
	local out, from = {}, 1
	--: is(out, List(String))
	while at do
		local what, after = reference(text, at, is_attribute)
		if what then
			out[#out + 1] = text:sub(from, at - 1)
			out[#out + 1] = what
			from = after
		else after = at + 1 end
		at = text:find("&", after, true)
	end
	out[#out + 1] = text:sub(from)
	return table.concat(out)
end
--: is_function(decoded, { String, Boolean }, { String })
M.decoded = decoded

local Tokens = {}
Tokens.__index = Tokens

local function no_attributes()
	local none = {}
	--: is(none, Map(String, String))
	return none
end

function M.new(source)
	--: is(source, String)
	local self = setmetatable({ source = source, at = 1, kind = "comment", name = "", text = "", attributes = no_attributes(), is_closed = false, from_byte = 0,
		within = "data", until_name = "", has_cdata = false, public = "", system = "", has_public = false, has_system = false, is_broken = false,
		has_returns = source:find("\r", 1, true) ~= nil }, Tokens)
	--: is(self.within, Within)
	--: is(self.kind, Kind)
	--: is(self.name, String); is(self.until_name, String); is(self.text, String); is(self.public, String); is(self.system, String)
	return self
end

-- Lines end with "\n", however they are written.
local function lines(self, text)
	--: is(self, Tokens); is(text, String)
	if not self.has_returns or not text:find("\r", 1, true) then return text end
	return (text:gsub("\r\n?", "\n"))
end
--: is_function(lines, { Tokens, String }, { String })

local function name_of(text)
	--: is(text, String)
	if text:find("%z") then text = text:gsub("%z", REPLACEMENT) end
	return text:lower()
end
--: is_function(name_of, { String }, { String })

-- What a tag has after its name -> whether the tag has an end.
local function read_attributes(self, at)
	--: is(self, Tokens); is(at, Number)
	local source, all = self.source, no_attributes()
	self.attributes, self.is_closed = all, false
	while true do
		local before = at
		at = source:find("[^\t\n\f\r /]", at) or #source + 1
		local sign = source:sub(at, at)
		if sign == "" then
			self.at = at
			return false
		end
		if sign == ">" then
			self.is_closed, self.at = at > before and source:sub(at - 1, at - 1) == "/", at + 1
			return true
		end
		local name = source:match("^=?[^\t\n\f\r />=]*", at) or ""
		at = at + #name
		local value = ""
		local begin = source:match("^[\t\n\f\r ]*=[\t\n\f\r ]*()", at)
		if type(begin) == "number" then
			sign = source:sub(begin, begin)
			if sign == '"' or sign == "'" then
				local finish = source:find(sign, begin + 1, true)
				if not finish then
					self.at = #source + 1
					return false
				end
				value, at = source:sub(begin + 1, finish - 1), finish + 1
			else
				value = source:match("^[^\t\n\f\r >]*", begin) or ""
				at = begin + #value
			end
		end
		name = name_of(name)
		if not all[name] then
			if value:find("[&\r%z]") then value = decoded(lines(self, value):gsub("%z", REPLACEMENT), true) end
			all[name] = value
		end
	end
end
--: is_function(read_attributes, { Tokens, Number }, { Boolean })

local function read_comment(self, at)
	--: is(self, Tokens); is(at, Number)
	local source = self.source
	local short = source:match("^%-?>()", at)
	if type(short) == "number" then self.at = short else
		local _, last = source:find("%-%-!?>", at)
		self.at = (last or #source) + 1
	end
end

-- Up to the next ">".
local function skip(self, at)
	--: is(self, Tokens); is(at, Number)
	self.at = (self.source:find(">", at, true) or #self.source) + 1
end

local function read_doctype(self, at)
	--: is(self, Tokens); is(at, Number)
	local source = self.source
	self.kind, self.name, self.public, self.system, self.has_public, self.has_system, self.is_broken = "doctype", "", "", "", false, false, true
	at = source:find("[^\t\n\f\r ]", at) or #source + 1
	local name = source:match("^[^\t\n\f\r >]+", at) or ""
	self.name, at = name_of(name), at + #name
	at = source:find("[^\t\n\f\r ]", at) or #source + 1
	-- One of the two identifiers -> it, and the byte after it; nil: there is none, or it has no end. A ">" ends it as well as all else.
	local function quoted(from)
		--: is(from, Number)
		local quote = source:match("^[\t\n\f\r ]*([\"'])", from)
		if not quote then return nil, from, true end
		local begin = (source:find(quote, from, true) or from) + 1
		local finish = source:find("[>" .. quote .. "]", begin)
		local text = lines(self, source:sub(begin, (finish or #source + 1) - 1)):gsub("%z", REPLACEMENT)
		if not finish then return text, #source + 1, false end
		if source:sub(finish, finish) == ">" then return text, finish, false end
		return text, finish + 1, true
	end
	--: is_function(quoted, { Number }, { Optional(String), Number, Boolean })
	if source:sub(at, at) == ">" then
		self.is_broken, self.at = name == "", at + 1
		return
	end
	local word, is_whole = source:sub(at, at + 5):lower(), true
	if word == "public" then
		local public = nil
		public, at, is_whole = quoted(at + 6)
		if not public then return skip(self, at) end
		self.public, self.has_public = public, true
		if not is_whole then return skip(self, at) end
		local system = nil
		system, at, is_whole = quoted(at)
		if system then self.system, self.has_system = system, true elseif not source:find("^[\t\n\f\r ]*>", at) then return skip(self, at) end
	elseif word == "system" then
		local system = nil
		system, at, is_whole = quoted(at + 6)
		if not system then return skip(self, at) end
		self.system, self.has_system = system, true
	else return skip(self, at) end
	-- What else comes after both doesn't matter, but something has to.
	self.is_broken = not is_whole or not source:find("[^\t\n\f\r ]", at)
	skip(self, at)
end

-- What a "<" at a place begins, or false if it's only text.
local function read_markup(self, at)
	--: is(self, Tokens); is(at, Number)
	local source = self.source
	self.from_byte = at - 1
	local sign = source:sub(at + 1, at + 1)
	if sign:find("%a") then
		local name = source:match("^[^\t\n\f\r />]+", at + 1) or ""
		self.kind, self.name = "start", name_of(name)
		if not read_attributes(self, at + 1 + #name) then self.kind = "over" end
	elseif sign == "/" then
		local name = source:match("^%a[^\t\n\f\r />]*", at + 2)
		if name then
			self.kind, self.name = "end", name_of(name)
			if not read_attributes(self, at + 2 + #name) then self.kind = "over" end
		elseif at + 1 == #source or source:sub(at + 2, at + 2) == ">" then return false
		else
			self.kind = "comment"
			skip(self, at + 2)
		end
	elseif sign == "!" then
		self.kind = "comment"
		if source:sub(at + 2, at + 3) == "--" then read_comment(self, at + 4)
		elseif source:sub(at + 2, at + 8):lower() == "doctype" then read_doctype(self, at + 9)
		elseif self.has_cdata and source:sub(at + 2, at + 8) == "[CDATA[" then
			local finish = source:find("]]>", at + 9, true)
			self.kind, self.text, self.at = "text", lines(self, source:sub(at + 9, (finish or #source + 1) - 1)), finish and finish + 3 or #source + 1
		else skip(self, at + 2) end
	elseif sign == "?" then
		self.kind = "comment"
		skip(self, at + 2)
	else return false end
	return true
end
--: is_function(read_markup, { Tokens, Number }, { Boolean })

-- Where the end tag of what is read begins, from a place on, or the end of all.
local function end_tag(self, at)
	--: is(self, Tokens); is(at, Number)
	local source, name = self.source, self.until_name
	local found = source:find("</", at, true)
	while found do
		if source:sub(found + 2, found + 1 + #name):lower() == name and source:find("^[\t\n\f\r />]", found + 2 + #name) then return found end
		found = source:find("</", found + 2, true)
	end
	return #source + 1
end
--: is_function(end_tag, { Tokens, Number }, { Number })

-- The same for a script: in what looks like a comment, a script can be in a script (13.2.5.15 and those after it).
local function end_of_script(self, at)
	--: is(self, Tokens); is(at, Number)
	local source, depth = self.source, 0
	local finish = "</" .. self.until_name
	while true do
		local found = source:find(depth == 0 and "<" or "[<%-]", at)
		if not found then return #source + 1 end
		at = found + 1
		if depth > 0 and source:sub(found, found + 2) == "-->" then depth, at = 0, found + 3
		elseif depth == 0 and source:sub(found, found + 3) == "<!--" then depth, at = 1, found + 2
		elseif source:sub(found, found + #finish - 1):lower() == finish and source:find("^[\t\n\f\r />]", found + #finish) then
			if depth < 2 then return found end
			depth = 1
		elseif depth == 1 and source:sub(found, found + 6):lower() == "<script" and source:find("^[\t\n\f\r />]", found + 7) then depth = 2 end
	end
end
--: is_function(end_of_script, { Tokens, Number }, { Number })

function Tokens:next()
	local source, from, within = self.source, self.at, self.within
	if from > #source then
		self.kind, self.from_byte = "over", #source
		return self.kind
	end
	if within == "data" then
		local at = source:find("<", from, true)
		while at do
			if at == from then
				if read_markup(self, at) then return self.kind end
			elseif source:find("^<[%a!?]", at) or source:find("^</[^>]", at) then break end
			at = source:find("<", at + 1, true)
		end
		self.at = at or #source + 1
	elseif within == "plain" then self.at = #source + 1
	else
		self.at = within == "script" and end_of_script(self, from) or end_tag(self, from)
		if self.at == from then
			-- The end tag itself.
			read_markup(self, from)
			return self.kind
		end
	end
	local text = lines(self, source:sub(from, self.at - 1))
	if within ~= "data" and text:find("%z") then text = text:gsub("%z", REPLACEMENT) end
	if within == "data" and text:find("</>", 1, true) then
		-- That is nothing at all.
		local parts = {}
		--: is(parts, List(String))
		for part in (text .. "</>"):gmatch("(.-)</>") do parts[#parts + 1] = decoded(part, false) end
		text = table.concat(parts)
	elseif within == "data" or within == "words" then text = decoded(text, false) end
	self.kind, self.from_byte, self.text = "text", from - 1, text
	return self.kind
end
--: is_function(Tokens.next, { Tokens }, { Kind })

M.Tokens = Tokens

return M

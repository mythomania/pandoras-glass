-- What a program and a process with a library say to each other, as bytes. The other side may be in the hands of whoever made the file
-- that the library reads, so reading believes nothing.
--
--   write(message) -> its bytes, with their length before them. reader() -> read(bytes) -> all messages that are whole now, or nil and
--     why the other side can't be understood; nothing can follow then
--   packed(values) -> a String; unpacked(it) -> the values, or it fails
--
--: None = { discriminator = "none" }
--: Int64 = { discriminator = "whole", high_32_bits = Number, low_32_bits = Number }
--   An integer that a Number can't hold: high * 2^32 + low; high is below 0 for a negative one
--: Items = { discriminator = "items", items = List(Value) }
--: Fields = { discriminator = "fields", fields = Map(String, Value) }
--   A struct, or a map whose keys are texts
--: Thing = { discriminator = "thing", id = Number, type = String }
--   Something that stays in the other process, as a number that only means something there, and never the same one twice
--: CallbackReference = { discriminator = "hearer", id = Number }
--   A function of the program, which the library calls
--: File = { discriminator = "file", index = Number }
--   Only on its way in: one of the open files that came with the message
--: Value = OneOf(String, Number, Boolean, None, Int64, Items, Fields, Thing, CallbackReference, File)
--   A String has any bytes: a text in UTF-8, or data
--: Message = { word = String, id = Number, name = String, values = List(Value) }
local values = {}

values.NONE = { discriminator = "none" }
--: is(values.NONE, None)

-- Longer ones have to go in pieces. Without a limit, four bytes would make the program ask for any amount of memory.
local MOST = 2 ^ 28
local DEEPEST = 32
-- As much as one message can make: each value needs room in the program that is many times its bytes.
local MOST_VALUES = 2 ^ 21

local function length(n)
	--: is(n, Number)
	--: returns(String)
	return string.char(math.floor(n / 2 ^ 24) % 256, math.floor(n / 2 ^ 16) % 256, math.floor(n / 2 ^ 8) % 256, n % 256)
end

local function put_text(out, text)
	--: is(out, List(String)); is(text, String)
	--: returns()
	out[#out + 1] = length(#text)
	out[#out + 1] = text
end

local function put(out, value)
	--: is(out, List(String)); is(value, Value)
	--: returns()
	if type(value) == "string" then
		out[#out + 1] = "s"
		put_text(out, value)
	elseif type(value) == "number" then
		out[#out + 1] = "n"
		put_text(out, ("%.17g"):format(value))
	elseif type(value) == "boolean" then
		out[#out + 1] = value and "y" or "f"
	elseif value.discriminator == "none" then
		out[#out + 1] = "0"
	elseif value.discriminator == "whole" then
		out[#out + 1] = "w"
		put_text(out, ("%d:%d"):format(value.high_32_bits, value.low_32_bits))
	elseif value.discriminator == "items" then
		out[#out + 1] = "l" .. length(#value.items)
		for _, one in ipairs(value.items) do put(out, one) end
	elseif value.discriminator == "fields" then
		local names = {}
		for name in pairs(value.fields) do names[#names + 1] = name end
		table.sort(names)
		out[#out + 1] = "m" .. length(#names)
		for _, name in ipairs(names) do
			put_text(out, name)
			put(out, value.fields[name] ?? values.NONE)
		end
	elseif value.discriminator == "thing" then
		out[#out + 1] = "o" .. length(value.id)
		put_text(out, value.type)
	elseif value.discriminator == "hearer" then
		out[#out + 1] = "h" .. length(value.id)
	else
		out[#out + 1] = "d" .. length(value.index)
	end
end

function values.write(message)
	--: is(message, Message)
	--: returns(String)
	local out = {}
	--: is(out, List(String))
	put_text(out, message.word)
	out[#out + 1] = length(message.id)
	put_text(out, message.name)
	out[#out + 1] = length(#message.values)
	for _, value in ipairs(message.values) do put(out, value) end
	local text = table.concat(out)
	if #text > MOST then error("a message can have " .. MOST .. " bytes, and this has " .. #text, 0) end
	return length(#text) .. text
end

local Reader = {}
Reader.__index = Reader

local function nonsense()
	--: returns(Number)
	error("it sent nonsense", 0)
end

function Reader:number()
	--: returns(Number)
	local a, b, c, d = self.bytes:byte(self.at, self.at + 3)
	if not a or not b or not c or not d then return nonsense() end
	self.at = self.at + 4
	return ((a * 256 + b) * 256 + c) * 256 + d
end

function Reader:text()
	local count = self:number()
	local text = self.bytes:sub(self.at, self.at + count - 1)
	if #text ~= count then nonsense() end
	self.at = self.at + count
	return text
end

function Reader:value(depth)
	--: is(depth, Number)
	--: returns(Value)
	self.count = self.count + 1
	if depth > DEEPEST or self.count > MOST_VALUES then nonsense() end
	local tag = self.bytes:sub(self.at, self.at)
	self.at = self.at + 1
	if tag == "s" then
		return self:text()
	elseif tag == "n" then
		return tonumber(self:text()) or nonsense()
	elseif tag == "y" then
		return true
	elseif tag == "f" then
		return false
	elseif tag == "0" then
		return values.NONE
	elseif tag == "w" then
		local high, low = self:text():match("^(%-?%d+):(%d+)$")
		return { discriminator = "whole", high_32_bits = tonumber(high or "") or nonsense(), low_32_bits = tonumber(low or "") or nonsense() }
	elseif tag == "l" then
		local items = {}
		--: is(items, List(Value))
		for index = 1, self:number() do items[index] = self:value(depth + 1) end
		return { discriminator = "items", items = items }
	elseif tag == "m" then
		local fields = {}
		--: is(fields, Map(String, Value))
		for _ = 1, self:number() do
			local name = self:text()
			fields[name] = self:value(depth + 1)
		end
		return { discriminator = "fields", fields = fields }
	elseif tag == "o" then
		local id = self:number()
		return { discriminator = "thing", id = id, type = self:text() }
	elseif tag == "h" then
		return { discriminator = "hearer", id = self:number() }
	elseif tag == "d" then
		return { discriminator = "file", index = self:number() }
	end
	return nonsense()
end

local function read_message(text)
	--: is(text, String)
	--: returns(Message)
	local reader = setmetatable({ bytes = text, at = 1, count = 0 }, Reader)
	local message = { word = reader:text(), id = reader:number(), name = reader:text(), values = {} }
	--: is(message, Message)
	for index = 1, reader:number() do message.values[index] = reader:value(0) end
	if reader.at ~= #text + 1 then nonsense() end
	return message
end

-- For values that wait inside another message, unread, where they need a tenth of the memory.
function values.packed(all)
	--: is(all, List(Value))
	--: returns(String)
	return values.write({ word = "", id = 0, name = "", values = all })
end
function values.unpacked(text)
	--: is(text, String)
	--: returns(List(Value))
	return read_message(text:sub(5)).values
end

function values.reader()
	--: returns(Function({ String }, { Optional(List(Message)), Optional(String) }))
	local parts, have, need = {}, 0, 4
	--: is(parts, List(String))
	return function(bytes)
		--: is(bytes, String)
		parts[#parts + 1] = bytes
		have = have + #bytes
		local messages = {}
		--: is(messages, List(Message))
		-- Joined only when there is enough, as a long message comes in thousands of pieces.
		while have >= need do
			local all = table.concat(parts)
			local at = 1
			while true do
				local a, b, c, d = all:byte(at, at + 3)
				need = 4
				if not a or not b or not c or not d then break end
				local size = ((a * 256 + b) * 256 + c) * 256 + d
				if size > MOST then return nil, "it sent nonsense" end
				need = 4 + size
				if #all - at + 1 < need then break end
				local worked, message_or_why = pcall(function() return read_message(all:sub(at + 4, at + 3 + size)) end)
				if not worked then return nil, message_or_why end
				local message = message_or_why
				messages[#messages + 1] = message
				at = at + need
				need = 4
			end
			parts = { all:sub(at) }
			have = #all - at + 1
		end
		return messages
	end
end

return values

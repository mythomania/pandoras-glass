-- Whole messages of D-Bus ("D-Bus Specification", "Message Protocol").
--
--   messages(memory) -> { size, read, write }
--   size(data) -> how long the message at the start of data is, or nil if too little of it is there; an error if it isn't one
--   read(data, fds) -> a Message, of which `data` is no more than itself
--   write(message, body, serial) -> its bytes. An error if anything in it isn't allowed, as the bus would end the connection
--   flag(message, flag) -> whether it has the flag
local bit = require("bit")
local libc = require("c.libc")
local memories = require("bind.memory")
local types = require("dbus.signature_types")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local M = {}
--: local Descriptor = libc.Descriptor

M.CALL, M.RETURN, M.ERROR, M.SIGNAL = 1, 2, 3, 4
-- The flags: no answer is wanted; a program that could be started for it isn't; the person may be asked for a password.
M.SILENT, M.NO_START, M.MAY_ASK = 1, 2, 4

local PATH, INTERFACE, MEMBER, ERROR_NAME, REPLY_SERIAL, DESTINATION, SENDER, SIGNATURE, FDS = 1, 2, 3, 4, 5, 6, 7, 8, 9

-- answers: the serial of the call that this is the answer to. fds: how many file descriptors come with it.
--: Message = { kind = Number, flags = Number, path = Optional(String), interface = Optional(String), member = Optional(String),
--:     error = Optional(String), answers = Optional(Number), to = Optional(String), sender = Optional(String), signature = String }
--: ReceivedMessage = { message = Message, serial = Number, body = wire.Reader }

function M.is_interface(text)
	--: is(text, String)
	--: returns(Boolean)
	return #text <= 255 and ("." .. text):gsub("%.[%a_][%w_]*", "") == "" and text:find(".", 1, true) ~= nil
end
function M.is_member(text)
	--: is(text, String)
	--: returns(Boolean)
	return #text <= 255 and text:find("^[%a_][%w_]*$") ~= nil
end
function M.is_name(text)
	--: is(text, String)
	--: returns(Boolean)
	if #text > 255 or not text:find(".", 1, true) then return false end
	if text:sub(1, 1) == ":" then return ("." .. text:sub(2)):gsub("%.[%w_%-]+", "") == "" end
	return ("." .. text):gsub("%.[%a_%-][%w_%-]*", "") == ""
end

-- The fixed part of the header, before its fields: 12 bytes, then the length of the fields.
local function start(memory, data)
	--: is(memory, memories.Memory)
	--: is(data, String)
	--: returns(wire.Reader)
	local order = data:sub(1, 1)
	if order ~= "l" and order ~= "B" then error("not a message of D-Bus", 0) end
	return wire.reader(memory, data, order == "l", { list = {}, taken = {} })
end

local function size(memory, data)
	--: is(memory, memories.Memory)
	--: is(data, String)
	--: returns(Optional(Number))
	if #data < 16 then return nil end
	local from = start(memory, data)
	from.at = 4
	local body = from:u()
	from.at = 12
	local fields = from:u()
	local all = 16 + fields + (8 - fields % 8) % 8 + body
	if all > wire.LONGEST then error("a message is longer than 128 MiB", 0) end
	return all
end

local function read_fields(memory, data)
	--: is(memory, memories.Memory)
	--: is(data, String)
	local from = start(memory, data)
	from.at = 1
	local kind, flags, version = from:y(), from:y(), from:y()
	if version ~= 1 then error("a message of another version of D-Bus", 0) end
	from:u()
	local serial = from:u()
	local fields = {}
	--: is(fields, Map(Number, values.Value))
	local stop = from:array(8)
	while from.at < stop do
		from:struct()
		local code = from:y()
		fields[code] = values.read_variant(from).value
	end
	from:align(8)
	local texts = {}
	--: is(texts, Map(Number, String))
	for code, value in pairs(fields) do texts[code] = values.as_text(value) end
	local message = { kind = kind, flags = flags, path = texts[PATH], interface = texts[INTERFACE], member = texts[MEMBER],
		error = texts[ERROR_NAME], answers = values.as_number(fields[REPLY_SERIAL]), to = texts[DESTINATION], sender = texts[SENDER],
		signature = texts[SIGNATURE] or "" }
	--: is(message, Message)
	return { message = message, serial = serial, at = from.at, is_little = from.is_little, fds = values.as_number(fields[FDS]) or 0 }
end

local function check(what, text, is_allowed)
	--: is(what, String)
	--: is(text, Optional(String))
	--: is(is_allowed, Function({ String }, { Boolean }))
	--: returns()
	if text and not is_allowed(text) then error(("%q isn't the name of %s"):format(text, what), 0) end
end

local function write(memory, message, body, serial)
	--: is(memory, memories.Memory)
	--: is(message, Message)
	--: is(body, wire.Writer)
	--: is(serial, Number)
	--: returns(String)
	check("a program on the bus", message.to, M.is_name)
	check("an interface", message.interface, M.is_interface)
	check("a member", message.member, M.is_member)
	check("an error", message.error, M.is_interface)
	local to = wire.writer(memory)
	to:raw("l")
	to:y(message.kind)
	to:y(message.flags)
	to:y(1)
	to:u(body.size)
	to:u(serial)
	to:array(8, function()
		local function field(code, signature, value)
			--: is(code, Number)
			--: is(signature, String)
			--: is(value, Optional(values.Value))
			--: returns()
			if not value then return end
			to:struct()
			to:y(code)
			values.write_variant(to, values.variant(signature, value))
		end
		local function text(code, signature, value)
			--: is(value, Optional(String))
			--: returns()
			if value then field(code, signature, values.text(value)) end
		end
		text(PATH, "o", message.path)
		text(INTERFACE, "s", message.interface)
		text(MEMBER, "s", message.member)
		text(ERROR_NAME, "s", message.error)
		text(DESTINATION, "s", message.to)
		local answers = message.answers
		if answers then field(REPLY_SERIAL, "u", values.number(answers)) end
		if message.signature ~= "" then text(SIGNATURE, "g", message.signature) end
		if #body.fds > 0 then field(FDS, "u", values.number(#body.fds)) end
	end)
	to:align(8)
	if to.size + body.size > wire.LONGEST then error("a message is longer than 128 MiB", 0) end
	return to:bytes() .. body:bytes()
end

return function(memory)
	--: is(memory, memories.Memory)
	return {
		size = function(data) return size(memory, data) end,
		-- take(count) -> the next descriptors that came, for which it is called at most once.
		read = function(data, take)
			--: is(data, String)
			--: is(take, Function({ Number }, { List(Descriptor) }))
			local head = read_fields(memory, data)
			local body = wire.reader(memory, data:sub(head.at + 1), head.is_little, { list = take(head.fds), taken = {} })
			local got = { message = head.message, serial = head.serial, body = body }
			--: is(got, ReceivedMessage)
			return got
		end,
		write = function(message, body, serial) return write(memory, message, body, serial) end,
		flag = function(message, flag)
			--: is(message, Message)
			return bit.band(message.flags, flag) ~= 0
		end,
	}
end

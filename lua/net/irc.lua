-- Talking in channels, and with single people (IRC, RFC 2812). Commands with their parameters and all replies come from the text of the RFC, as
-- data/net/irc.txt has them; data/net/irc.added.txt has what isn't readable there.
--
--   irc.read(text) -> a Speech, from both files one after the other: its service_description is a Service with an operation for each command
--   irc.connect(tools, reach, speech, { nick, user, name, password }) -> a Connection (net.service). password: nil if the server wants none
--     An answer is a list of the replies: { reply, parameters, and what the RFC names of them }. follow tells what others do as "changed", with
--     the command as `what`: { from, parameters }, "PRIVMSG" being what somebody says
-- The RFC doesn't say when the answer to a command is complete. So each is followed by a PING, whose PONG can only come after it. That is also how
-- a server that has gone without a word is noticed.
-- Not there: what came after the RFC (CAP, SASL, message tags).
local json = require("web.json")
local keeping = require("net.reconnecting_session")
local schema = require("net.schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: Parameter = { name = String, is_required = Boolean, mark = String }
--: Reply = { name = String, names = List(String) }
--: Speech = { service_description = services.Service, takes = Map(String, List(Parameter)), replies = Map(String, Reply) }
--: Who = { nick = String, user = String, name = String, password = Optional(String) }
--: Tools = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}) }
--: extends(Tools, keeping.EventLoop)
--: Message = { from = String, command = String, parameters = List(String) }
--: Command = { text = String, ended = Function({ services.CallOutcome }, {}) }
-- drop: false if it's too late, as it was sent.
--: Session = { send = Function({ Command }, {}), drop = Function({ Command }, { Boolean }), close = Function({}, {}) }

-- Without an answer for so long, the server is gone; and after so long without a word it's asked (ms).
local SILENT_MS, ASK_MS = 60000, 120000
-- With "\r\n" (RFC 2812, section 2.3).
local LONGEST = 512

local EFFECTS = { MODE = "once", TOPIC = "once", NICK = "once", JOIN = "once", PART = "once", AWAY = "once", INVITE = "once", OPER = "once", PRIVMSG = "each", NOTICE = "each", SQUERY = "each", WALLOPS = "each", KICK = "once", KILL = "once" }
--: is(EFFECTS, Map(String, OneOf("none", "once", "each", "unknown")))
local ONLY_LOOKS = { NAMES = true, LIST = true, MOTD = true, LUSERS = true, VERSION = true, STATS = true, LINKS = true, TIME = true, TRACE = true, ADMIN = true, INFO = true, SERVLIST = true, WHO = true, WHOIS = true, WHOWAS = true, USERS = true, USERHOST = true, ISON = true, PING = true }
--: is(ONLY_LOOKS, Set(String))
-- What the connection does by itself, or only servers and services do.
local OWN = { PASS = true, USER = true, QUIT = true, SERVICE = true, PONG = true, ERROR = true, PING = true }
--: is(OWN, Set(String))

local function parameters_of(text)
	--: is(text, String)
	--: returns(List(Parameter))
	local list, depth, at, seen = {}, 0, 1, {}
	--: is(list, List(Parameter)); is(seen, Map(String, Number))
	while at <= #text do
		local mark, again, stop = text:match("^%*%(%s*(%S+)%s*<([^>]+)>%s*%)()", at)
		if mark and again and stop then
			-- "<a> *( "," <a> )": the one before, several times.
			local last = list[#list]
			mark = mark == "SPACE" and " " or mark:gsub('"', "")
			if last and last.name == again then last.mark = mark else list[#list + 1] = { name = again, is_required = false, mark = mark } end
			at = stop
			continue
		end
		local name, after = text:match("^<([^>]+)>()", at)
		if name and after then
			local count = (seen[name] or 0) + 1
			seen[name] = count
			list[#list + 1] = { name = count > 1 and name .. " " .. count or name, is_required = depth == 0, mark = "" }
			at = after
			continue
		end
		local c = text:sub(at, at)
		if c == "[" then depth = depth + 1 elseif c == "]" then depth = depth - 1 end
		at = at + 1
	end
	return list
end

function M.read(text)
	--: is(text, String)
	--: returns(Speech)
	local takes, replies, abouts = {}, {}, {}
	--: is(takes, Map(String, List(Parameter))); is(replies, Map(String, Reply)); is(abouts, Map(String, String))
	for line in text:gmatch("[^\n]+") do
		local kind, a, b, c = line:match("^(%l+)\t([^\t]*)\t([^\t]*)\t?(.*)$")
		if kind == "command" and a and b then takes[a], abouts[a] = parameters_of(b), c or ""
		elseif kind == "reply" and a and b then
			local names = {}
			--: is(names, List(String))
			-- "<nick> <user> <host> * :<real name>": one word each, and after ":" the rest.
			local before, last = (c or ""):match("^(.-) ?:(.*)$")
			local pattern = (before or c or ""):gsub("<([^>]*)>", function(own)
				--: is(own, String)
				return "<" .. own:gsub(" ", "\1") .. ">"
			end)
			for word in pattern:gmatch("%S+") do names[#names + 1] = (word:match("^<([^>]*)>$") or ""):gsub("\1", " ") end
			if last then names[#names + 1] = last:match("^%-? ?<([^>]*)>$") or "text" end
			replies[a] = { name = b, names = names }
		end
	end
	local operations = {}
	--: is(operations, List(services.Operation))
	local reply = { discriminator = "record", fields = { { name = "reply", data_type = { discriminator = "text" }, is_required = true }, { name = "parameters", data_type = { discriminator = "list", element_type = { discriminator = "text" } }, is_required = true } }, additional_fields_type = { discriminator = "text" } }
	--: is(reply, types.Type)
	for name, parameters in pairs(takes) do
		if not OWN[name] then
			local fields = {}
			--: is(fields, List(types.Field))
			for _, one in ipairs(parameters) do
				local own = { discriminator = "text" }
				--: is(own, types.Type)
				if one.mark ~= "" then own = { discriminator = "list", element_type = { discriminator = "text" } } end
				fields[#fields + 1] = { name = one.name, data_type = own, is_required = one.is_required }
			end
			operations[#operations + 1] = { name = name, about = abouts[name] or "", takes = { discriminator = "record", fields = fields, additional_fields_type = nil }, gives = { discriminator = "list", element_type = reply }, effect = ONLY_LOOKS[name] and "none" or EFFECTS[name] or "unknown", is_in_parts = false, is_old = false }
		end
	end
	table.sort(operations, function(a, b) return a.name < b.name end)
	return { service_description = { name = "IRC", description = "", operations = operations, names = {}, gaps = {} }, takes = takes, replies = replies }
end

function M.command(speech, name, arguments)
	--: is(speech, Speech)
	--: is(name, String)
	--: is(arguments, services.Arguments)
	--: returns(String)
	local parts, parameters = { name }, speech.takes[name] or {}
	--: is(parts, List(String))
	local last = 0
	for i, one in ipairs(parameters) do if arguments[one.name] ~= nil then last = i end end
	for i, one in ipairs(parameters) do
		local value = arguments[one.name]
		if value ~= nil then
			local words = {}
			--: is(words, List(String))
			for _, each in ipairs(schema.items(value) or { value }) do words[#words + 1] = type(each) == "string" and each or "" end
			for _, word in ipairs(words) do
				if word:find("[%z\r\n]") then error(one.name .. ": a line can't go on", 0) end
				-- Only the last one can have spaces, or be nothing (section 2.3.1).
				if (word:find(" ", 1, true) or word == "" or word:sub(1, 1) == ":" or one.mark == "," and word:find(",", 1, true)) and (i < last or one.mark ~= "") then error(one.name .. ": can't be " .. json.serialize(word), 0) end
			end
			local text = table.concat(words, one.mark)
			parts[#parts + 1] = (text == "" or text:find(" ", 1, true) and one.mark ~= " " or text:sub(1, 1) == ":") and ":" .. text or text
		end
	end
	local text = table.concat(parts, " ")
	if #text + 2 > LONGEST then error("longer than " .. LONGEST - 2 .. " bytes", 0) end
	return text
end

function M.parse(line)
	--: is(line, String)
	--: returns(Message)
	-- "@tags" is newer than the RFC.
	local from, rest = line:gsub("^@%S+ +", ""):match("^:(%S+) +(.*)$")
	local own = rest or line:gsub("^@%S+ +", "")
	local before, last = own:match("^(.-) +:(.*)$")
	local parameters, command = {}, nil
	--: is(parameters, List(String)); is(command, Optional(String))
	for word in (before or own):gmatch("%S+") do if command then parameters[#parameters + 1] = word else command = word end end
	if last then parameters[#parameters + 1] = last end
	return { from = from or "", command = command or "", parameters = parameters }
end

local function listed(texts)
	--: is(texts, List(String))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	-- Some still write in Latin-1.
	for i, one in ipairs(texts) do items[i] = json.is_utf8(one) and one or one:gsub("[\128-\255]", function(c)
		--: is(c, String)
		local code = c:byte() or 0
		return string.char(0xC0 + math.floor(code / 64), 0x80 + code % 64)
	end) end
	return { discriminator = "list", items = items }
end

local function open(tools, reach, speech, who, happened)
	--: is(tools, Tools)
	--: is(reach, streams.Connector)
	--: is(speech, Speech)
	--: is(who, Who)
	--: is(happened, Function({ services.ServiceEvent }, {}))
	--: Done = Function({ Optional(Session), Optional(String), Optional(services.CallOutcome) }, {})
	--: returns(Function({ Done, Function({ String }, {}) }, { Function({}, {}) }))
	return function(done, lost)
		--: is(done, Done)
		--: is(lost, Function({ String }, {}))
		local link = nil
		--: is(link, Optional(streams.Link))
		local buffer, count, nick, is_open, is_over = "", 0, who.nick, false, false
		local queue, now, answers, trouble, farewell = {}, nil, {}, nil, nil
		--: is(queue, List(Command)); is(now, Optional(Command)); is(answers, List(Json)); is(trouble, Optional(Reply)); is(farewell, Optional(String))
		local trouble_why = ""
		local due
		local function finish(why, outcome)
			--: is(why, String)
			--: is(outcome, Optional(services.CallOutcome))
			--: returns()
			if is_over then return end
			is_over = true
			tools.schedule(due, nil)
			local own = link
			if own then own:close() end
			local reason, current = farewell or why, now
			now = nil
			if current then current.ended({ discriminator = "unclear", error_message = reason }) end
			for _, one in ipairs(queue) do one.ended({ discriminator = "not now", error_message = reason, after_ms = nil }) end
			queue = {}
			if is_open then lost(reason) else done(nil, reason, outcome) end
		end
		local is_asked = false
		local function send(text)
			--: is(text, String)
			--: returns()
			local own = link
			if own then own:send(text .. "\r\n") end
		end
		function due()
			if is_asked or now or not is_open then return finish("no answer for " .. SILENT_MS / 1000 .. " s") end
			is_asked = true
			send("PING :still")
			tools.schedule(due, tools.now_ms() + SILENT_MS)
		end
		local function begin()
			if now or is_over or not is_open then return end
			local following = table.remove(queue, 1)
			if not following then return end
			count = count + 1
			now, answers, trouble = following, {}, nil
			send(following.text .. "\r\nPING :" .. count)
			tools.schedule(due, tools.now_ms() + SILENT_MS)
		end

		local function heard(line)
			--: is(line, String)
			--: returns()
			local message = M.parse(line)
			local command, parameters = message.command, message.parameters
			if command == "PING" then return send("PONG :" .. (parameters[1] or "")) end
			local last = parameters[#parameters] or ""
			if command == "ERROR" then
				farewell = last
				return
			end
			if command == "PONG" and not is_open then
				if last ~= "open" then return end
				is_open = true
				done({ send = function(own)
					--: is(own, Command)
					queue[#queue + 1] = own
					begin()
				end, drop = function(own)
					--: is(own, Command)
					for i, one in ipairs(queue) do if one == own then table.remove(queue, i) return true end end
					return false
				end, close = function() finish("closed") end }, nil)
				return begin()
			end
			if command == "PONG" then
				local current = now
				if current and last == tostring(count) then
					now = nil
					local own, value = trouble, { discriminator = "list", items = answers }
					--: is(value, Json)
					if own then
						-- RFC 2812, section 5: "Please wait a while and try again."
						if own.name == "RPL_TRYAGAIN" or own.name == "ERR_UNAVAILRESOURCE" then current.ended({ discriminator = "not now", error_message = trouble_why, after_ms = nil })
						else current.ended({ discriminator = "refused", code = own.name, error_message = trouble_why, value = value }) end
					else current.ended({ discriminator = "answer", value = value, notes = {} }) end
					begin()
				end
				return
			end
			if command:find("^%d%d%d$") then
				local unknown = { name = command, names = {} }
				--: is(unknown, Reply)
				local known = speech.replies[command] or unknown
				-- The first is who it's for.
				local rest, fields = {}, {}
				--: is(rest, List(String)); is(fields, Fields)
				for i = 2, #parameters do rest[i - 1] = parameters[i] end
				local texts = listed(rest)
				for i, name in ipairs(known.names) do
					local one = (schema.items(texts) or {})[i]
					if name ~= "" and one ~= nil and #known.names == #rest then fields[name] = one end
				end
				fields.reply, fields.parameters = known.name, texts
				local value = { discriminator = "object", fields = fields }
				--: is(value, Json)
				local is_error = command >= "400" and command < "600" or known.name == "RPL_TRYAGAIN"
				if not is_open then
					if command == "001" then
						nick = parameters[1] or nick
						-- All that it greets with comes before the answer to this.
						return send("PING :open")
					end
					if is_error and command ~= "422" then
						local why = last
						-- A name that is taken now may be free later.
						if command == "433" or command == "436" or command == "437" then return finish(why, { discriminator = "not now", error_message = why, after_ms = nil }) end
						return finish(why, { discriminator = "refused", code = known.name, error_message = why, value = value })
					end
					return
				end
				if not now then return happened({ discriminator = "changed", event_name = known.name, value = value }) end
				answers[#answers + 1] = value
				if is_error and not trouble then trouble, trouble_why = known, last end
				return
			end
			local from = message.from:match("^[^!]*") or ""
			if command == "NICK" and from == nick then nick = parameters[1] or nick end
			happened({ discriminator = "changed", event_name = command, value = { discriminator = "object", fields = { from = message.from, parameters = listed(parameters) } } })
		end
		local function got(piece)
			--: is(piece, String)
			--: returns()
			buffer, is_asked = buffer .. piece, false
			tools.schedule(due, tools.now_ms() + (now and SILENT_MS or is_open and ASK_MS or SILENT_MS))
			while not is_over do
				local line, stop = buffer:match("^([^\n]*)\n()")
				if not line or not stop then
					if #buffer > 65536 then finish("a line without an end") end
					return
				end
				buffer = buffer:sub(stop)
				line = line:gsub("\r$", "")
				if line ~= "" then heard(line) end
			end
		end
		local cancel = reach.open(function(stream, why)
			if not stream then return finish(why or "it can't be reached") end
			link = streams.link(stream, { on_data = got, on_ended = function(reason) finish(reason == "closed" and "the server ended the connection" or reason) end })
			if who.password then send(M.command(speech, "PASS", { password = who.password })) end
			send(M.command(speech, "NICK", { nickname = who.nick }))
			send(M.command(speech, "USER", { user = who.user, mode = "0", unused = "*", realname = who.name }))
			tools.schedule(due, tools.now_ms() + SILENT_MS)
		end)
		return function()
			is_over = true
			tools.schedule(due, nil)
			cancel()
			local own = link
			if own then own:close() end
		end
	end
end

function M.connect(tools, reach, speech, who)
	--: is(tools, Tools)
	--: is(reach, streams.Connector)
	--: is(speech, Speech)
	--: is(who, Who)
	--: returns(services.Connection)
	local tell = function() end
	--: is(tell, Function({ services.ServiceEvent }, {}))
	local function happened(happening)
		--: is(happening, services.ServiceEvent)
		--: returns()
		tell(happening)
	end
	local kept = keeping.create_reconnecting_session(tools, open(tools, reach, speech, who, happened))
	tell = kept.happened
	return { service_description = speech.service_description, call = function(name, arguments, hearing)
		--: is(name, String)
		--: is(arguments, services.Arguments)
		--: is(hearing, services.Hearing)
		local is_over = false
		local drop = function() return true end
		--: is(drop, Function({}, { Boolean }))
		local function ended(outcome)
			--: is(outcome, services.CallOutcome)
			--: returns()
			if not is_over then is_over = true hearing.on_ended(outcome) end
		end
		local problems = services.check_arguments(speech.service_description, name, arguments)
		local text, why = nil, nil
		--: is(text, Optional(String)); is(why, Optional(String))
		if not problems then
			local worked, text_or_why = pcall(function() return M.command(speech, name, arguments) end)
			if worked then text = text_or_why else why = text_or_why end
		end
		local own_text = text
		if problems or not own_text then
			tools.schedule(function() ended({ discriminator = "wrong", problems = problems or { why or "" } }) end, tools.now_ms())
		else
			kept.with(function(session)
				if is_over then return end
				local command = { text = own_text, ended = ended }
				--: is(command, Command)
				drop = function() return session.drop(command) end
				session.send(command)
			end, function(reason, again_ms, outcome)
				--: is(reason, String)
				--: is(again_ms, Number)
				--: is(outcome, Optional(services.CallOutcome))
				ended(outcome or { discriminator = "not now", error_message = reason, after_ms = again_ms })
			end)
		end
		return { cancel = function() ended({ discriminator = "stopped", was_sent = not drop() }) end }
	end, follow = kept.follow, close = function() kept.close(function(session) session.close() end) end }
end

return M

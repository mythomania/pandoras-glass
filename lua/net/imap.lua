-- Mail that stays on the server: IMAP4rev2 (RFC 9051), and rev1 (RFC 3501) as far as they are alike. Its operations, their arguments, and all that
-- the server says come from the grammar in the RFC, which data/net/imap.abnf has as it is.
--
--   imap.speaker(text) -> a Speech, from the grammar: data/net/imap.abnf and then data/net/imap.added.abnf
--   imap.connect(tools, reach, speech, keys) -> a Connection (net.service), which opens and reopens its session by itself. keys:
--     { user, password }, or nil to do it by an operation. After a new session no mailbox is selected, which "there" tells
--
-- An operation gives { said, data }: said: the server's last word; data: all that it told before that, in the grammar's words. follow
-- tells those that nobody asked for, and waits for them (IDLE) while a mailbox is selected and nothing else is to be done. progress: of the
-- long text that is on its way now, such as a mail, in bytes.
local abnf = require("net.abnf")
local json = require("web.json")
local keeping = require("net.reconnecting_session")
local schema = require("net.schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: Keys = { user = String, password = String }
--: Speech = { speaker = abnf.Speaker, service_description = services.Service, rules = Map(String, String), words = Map(String, String), only = Map(String, String) }
--: local Tools = keeping.EventLoop

local fields_of, items_of, text_of = schema.fields, schema.items, schema.text
local NONE, NO_ARGUMENTS = {}, {}
--: is(NONE, schema.Fields); is(NO_ARGUMENTS, services.Arguments)

-- A server has to wait 30 minutes at least, but what is in between often doesn't (section 5.4); and how long it may take to answer.
local IDLE_MS, SILENT_MS = 25 * 60 * 1000, 120000

-- RFC 9051 says it in prose. What isn't here isn't known.
local EFFECTS = { capability = "none", noop = "none", logout = "none", enable = "once", login = "once", select = "once", examine = "once", create = "each", delete = "each", rename = "each", subscribe = "once",
	unsubscribe = "once", list = "none", status = "none", append = "each", close = "once", unselect = "once", expunge = "once", search = "none", store = "once", copy = "each", move = "each", check = "once",
	["namespace-command"] = "none", fetch = "none", ["uid fetch"] = "none", ["uid search"] = "none", ["uid store"] = "once", ["uid copy"] = "each", ["uid move"] = "each", ["uid expunge"] = "once" }
--: is(EFFECTS, Map(String, OneOf("none", "once", "each", "unknown")))
-- They are more than a question and an answer: imap.connect does these itself, or not at all.
local LEFT_OUT = { idle = true, starttls = true, authenticate = true, uid = true }
--: is(LEFT_OUT, Set(String))

local function literal_end(text, at)
	--: is(text, String)
	--: is(at, Number)
	--: returns(Optional(Number))
	local count, stop = text:match("^{(%d+)%+?}\r\n()", at)
	if not count or not stop then return nil end
	local to = stop + (tonumber(count) or 0)
	return to <= #text + 1 and to or nil
end
local function literal(value)
	--: is(value, Json)
	--: returns(Optional(String))
	return type(value) == "string" and "{" .. #value .. "}\r\n" .. value or nil
end
local function after_count(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("^{%d+%+?}\r\n", "", 1))
end

-- What the grammar has as characters is a value here.
local VALUES = {
	string = { type = { discriminator = "text" }, read = function(text)
		if text:sub(1, 1) == "{" then return after_count(text) end
		return (text:sub(2, -2):gsub("\\(.)", "%1"))
	end, write = function(value)
		if type(value) ~= "string" then return nil end
		if #value > 1000 or value:find("[%z\r\n\128-\255]") then return literal(value) end
		return '"' .. value:gsub('[\\"]', "\\%0") .. '"'
	end, find = function(text, at)
		if text:sub(at, at) ~= '"' then return literal_end(text, at) end
		local i = at + 1
		while true do
			local stop = text:find('[\\"]', i)
			if not stop then return nil end
			if text:sub(stop, stop) == '"' then return stop + 1 end
			i = stop + 2
		end
	end },
	literal = { type = { discriminator = "bytes" }, read = after_count, write = literal, find = literal_end },
	["nil"] = { type = { discriminator = "null" }, read = function() return { discriminator = "null" } end, write = function(value) return type(value) == "table" and value.discriminator == "null" and "NIL" or nil end,
		find = function(text, at) return text:sub(at, at + 2):upper() == "NIL" and at + 3 or nil end },
}
--: is(VALUES, Map(String, abnf.Kind))
local WHOLE = { ["date-time"] = true, ["sequence-set"] = true, ["uid-set"] = true, date = true, text = true, partial = true, base64 = true }
--: is(WHOLE, Set(String))

function M.speaker(text)
	--: is(text, String)
	--: returns(Speech)
	local grammar, problems = abnf.read(text)
	local gaps = {}
	--: is(gaps, List(schema.Gap))
	for _, one in ipairs(problems) do gaps[#gaps + 1] = { place = "grammar", what = one } end
	for _, one in ipairs(abnf.missing(grammar)) do gaps[#gaps + 1] = { place = one, what = "a rule that isn't there" } end
	local speaker = abnf.speaker(grammar, { values = VALUES, whole = WHOLE })
	local operations, rules, words, only = {}, {}, {}, {}
	--: is(operations, List(services.Operation)); is(rules, Map(String, String)); is(words, Map(String, String)); is(only, Map(String, String))
	local told = { discriminator = "list", element_type = { discriminator = "either", types = { speaker.type("mailbox-data"), speaker.type("message-data"), speaker.type("capability-data"), speaker.type("enable-data"), speaker.type("resp-cond-state") } } }
	--: is(told, types.Type)
	local gives = { discriminator = "record", fields = { { name = "said", data_type = speaker.type("resp-text"), is_required = true }, { name = "data", data_type = told, is_required = true } }, additional_fields_type = nil }
	--: is(gives, types.Type)
	local function add(name, rule, fields)
		--: is(name, String)
		--: is(rule, String)
		--: is(fields, List(types.Field))
		--: returns()
		if LEFT_OUT[name] then return end
		rules[name] = rule
		operations[#operations + 1] = { name = name, about = "", takes = { discriminator = "record", fields = fields, additional_fields_type = nil }, gives = gives, effect = EFFECTS[name] or "unknown", is_in_parts = true, is_old = false }
	end
	local function add_words(nodes)
		--: is(nodes, List(abnf.Node))
		--: returns()
		for _, one in ipairs(nodes) do
			if one.discriminator == "text" then add(one.text:lower(), "", {})
			elseif one.discriminator == "one of" then add_words(one.nodes)
			elseif one.discriminator == "rule" then
				local arguments = speaker.arguments(one.name)
				if arguments then
					words[one.name], only[one.name] = arguments.word, arguments.only
					add(one.name, one.name, arguments.fields)
				end
			else gaps[#gaps + 1] = { place = "command", what = "one that isn't a word or a rule" } end
		end
	end
	for _, group in ipairs({ "command-any", "command-nonauth", "command-auth", "command-select" }) do
		local node = grammar.rules[group]
		if node then add_words({ node }) end
	end
	-- "UID" SP (copy / move / fetch / ...): each its own operation, as "uid fetch".
	for _, each in ipairs(abnf.list_referenced_rules(grammar, "uid")) do
		local arguments = speaker.arguments(each)
		if arguments then
			local name = "uid " .. arguments.word:lower()
			words[name], only[name] = arguments.word, arguments.only
			add(name, each, arguments.fields)
		end
	end
	return { speaker = speaker, service_description = { name = "IMAP", description = "", operations = operations, names = speaker.names, gaps = gaps }, rules = rules, words = words, only = only }
end

-- The command without its tag.
function M.command(speech, name, arguments)
	--: is(speech, Speech)
	--: is(name, String)
	--: is(arguments, services.Arguments)
	--: returns(Optional(String), Optional(String))
	local rule = speech.rules[name] or error("there is no " .. name, 0)
	if rule == "" then return name:upper(), nil end
	local only, word = speech.only[name], speech.words[name] or ""
	local inner = { discriminator = "object", fields = arguments }
	--: is(inner, Json)
	if only then inner = arguments[only] or inner end
	local text, why = speech.speaker.write(rule, { discriminator = "object", fields = { [word] = inner } })
	return text and (name:find("^uid ") and "UID " or "") .. text, why
end

--: Command = { text = String, ended = Function({ services.CallOutcome }, {}), hear = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})), is_idle = Boolean }
--: Session = { send = Function({ Command }, {}), rest = Function({}, {}), close = Function({}, {}) }

-- One session. It has one command at a time under way, as the answers of several could be mixed up.
local function open(tools, reach, speech, keys, wants_news, happened)
	--: is(tools, Tools)
	--: is(reach, streams.Connector)
	--: is(speech, Speech)
	--: is(keys, Optional(Keys))
	--: is(wants_news, Function({}, { Boolean }))
	--: is(happened, Function({ services.ServiceEvent }, {}))
	--: Done = Function({ Optional(Session), Optional(String), Optional(services.CallOutcome) }, {})
	--: returns(Function({ Done, Function({ String }, {}) }, { Function({}, {}) }))
	return function(done, lost)
		--: is(done, Done)
		--: is(lost, Function({ String }, {}))
		local speaker = speech.speaker
		local link = nil
		--: is(link, Optional(streams.Link))
		local buffer, count, is_greeted, is_open, is_over = "", 0, false, false, false
		local queue, now, data, rest = {}, nil, {}, {}
		--: is(queue, List(Command)); is(now, Optional(Command)); is(data, List(Json)); is(rest, List(String))
		local tag, has_selected, can_idle, farewell = "", false, false, nil
		--: is(farewell, Optional(String))
		local give_up
		local function finish(why, outcome)
			--: is(why, String)
			--: is(outcome, Optional(services.CallOutcome))
			--: returns()
			if is_over then return end
			is_over = true
			tools.schedule(give_up, nil)
			local own = link
			if own then own:close() end
			local reason = farewell or why
			local current = now
			now = nil
			if current and not current.is_idle then current.ended({ discriminator = "unclear", error_message = reason }) end
			for _, one in ipairs(queue) do if not one.is_idle then one.ended({ discriminator = "not now", error_message = reason, after_ms = nil }) end end
			queue = {}
			if is_open then lost(reason) else done(nil, reason, outcome) end
		end
		function give_up() finish("no answer for " .. SILENT_MS / 1000 .. " s") end

		-- A literal is only sent when the server has said that it wants it (section 4.3).
		local function send(text)
			--: is(text, String)
			--: returns()
			local pieces, at = {}, 1
			--: is(pieces, List(String))
			-- from: where to look for the next, which is after what is in the one before.
			local from = 1
			while true do
				local _, to, length = text:find("{(%d+)}\r\n", from)
				if not to or not length then break end
				pieces[#pieces + 1] = text:sub(at, to)
				at, from = to + 1, to + 1 + (tonumber(length) or 0)
			end
			pieces[#pieces + 1] = text:sub(at)
			local own = link
			if own then own:send(table.remove(pieces, 1) or "") end
			rest = pieces
		end

		-- Of an IDLE: "asked", "wanted no more", "idle", "ending".
		local idling = "asked"
		local begin
		local function first(command)
			--: is(command, Command)
			--: returns()
			table.insert(queue, 1, command)
		end
		local function idle()
			if is_open and not is_over and not now and #queue == 0 and can_idle and has_selected and wants_news() then
				first({ text = "IDLE", ended = function() end, is_idle = true })
				begin()
			end
		end
		function begin()
			if now or is_over then return end
			local following = table.remove(queue, 1)
			if not following then return idle() end
			count = count + 1
			now, data, tag, idling = following, {}, "a" .. count, "asked"
			send(tag .. " " .. following.text .. "\r\n")
			tools.schedule(give_up, tools.now_ms() + (following.is_idle and IDLE_MS + SILENT_MS or SILENT_MS))
		end
		local function stop_idling()
			local current, own = now, link
			if not current or not current.is_idle or not own or idling == "ending" then return end
			-- DONE is the answer to the server's "+": one that gets it before can miss it, and waits forever.
			if idling == "idle" then
				own:send("DONE\r\n")
				idling = "ending"
			else idling = "wanted no more" end
			tools.schedule(give_up, tools.now_ms() + SILENT_MS)
		end

		-- What was told, one line of it with its literals.
		local function heard(line)
			--: is(line, String)
			if line:sub(1, 1) == "+" and now and now.is_idle then
				local is_wanted = idling == "asked"
				idling = "idle"
				if not is_wanted then stop_idling() end
				return
			end
			if line:sub(1, 1) == "+" then
				local piece, own = table.remove(rest, 1), link
				if piece and piece ~= "" and own then own:send(piece) end
				return
			end
			if line:sub(1, 2) == "* " then
				local value = { discriminator = "object", fields = { unknown = line } }
				--: is(value, Json)
				local understood = speaker.read(is_greeted and "response-data" or "greeting", line)
				if understood ~= nil then
					value = understood
					-- { "mailbox-data": what it says }
					local one = is_greeted and fields_of(understood)
					for _, key in ipairs(one and schema.sorted(one) or {}) do value = one and one[key] or value end
				end
				local own = fields_of(value) or NONE
				if not is_greeted then
					is_greeted = true
					if own["resp-cond-bye"] ~= nil then return finish("the server doesn't want to talk") end
					local kind = text_of((fields_of(own["resp-cond-auth"]) or NONE).word)
					local function ready()
						is_open = true
						done({ send = function(command)
							--: is(command, Command)
							queue[#queue + 1] = command
							stop_idling()
							begin()
						end, rest = function() if not now then begin() end end, close = function() finish("closed") end }, nil)
						begin()
					end
					local function ask()
						first({ text = "CAPABILITY", is_idle = false, hear = function(one)
							for _, each in ipairs(items_of((fields_of(one) or NONE).CAPABILITY) or {}) do if type(each) == "string" and each:upper() == "IDLE" then can_idle = true end end
						end, ended = ready })
						begin()
					end
					if not keys or kind == "PREAUTH" then return ask() end
					local text = M.command(speech, "login", { userid = keys.user, password = keys.password })
					first({ text = text or "", is_idle = false, ended = function(outcome)
						--: is(outcome, services.CallOutcome)
						if outcome.discriminator == "answer" then return ask() end
						if outcome.discriminator == "refused" then finish("not allowed in: " .. outcome.error_message, outcome) else finish("the server went away") end
					end })
					return begin()
				end
				if own.BYE ~= nil then farewell = text_of((fields_of(own.BYE) or NONE).text) or "the server ends it" end
				local current = now
				if current and not current.is_idle then
					data[#data + 1] = value
					local hear = current.hear
					if hear then hear(value) end
				else
					local name = "other"
					for _, key in ipairs(schema.sorted(own)) do if key:find("^%u+$") then name = key end end
					happened({ discriminator = "changed", event_name = name, value = value })
				end
				return
			end
			local own_tag, said = line:match("^(%S+) (.*)$")
			local current = now
			if own_tag ~= tag or not current then return finish("the server says what nobody asked for: " .. line:sub(1, 80)) end
			tools.schedule(give_up, nil)
			now, rest = nil, {}
			local value = fields_of(speaker.read("resp-cond-state", (said or ""):gsub("\r\n$", ""))) or NONE
			local word, text = text_of(value.word) or (said or ""):match("^%a+") or "", value["resp-text"] or said or ""
			local own_fields = fields_of(text) or NONE
			local why = text_of(own_fields.text) or ""
			if word:upper() == "OK" then
				local verb = current.text:match("^%a+") or ""
				if verb == "SELECT" or verb == "EXAMINE" then has_selected = true elseif verb == "CLOSE" or verb == "UNSELECT" then has_selected = false end
				current.ended({ discriminator = "answer", value = { discriminator = "object", fields = { said = text, data = { discriminator = "list", items = data } } }, notes = {} })
			else
				local code, details = "", own_fields["resp-text-code"]
				if type(details) == "string" then code = details else for _, key in ipairs(schema.sorted(fields_of(details) or NONE)) do code = key end end
				-- RFC 5530: it's the server that can't right now.
				if code == "UNAVAILABLE" or code == "INUSE" or code == "LIMIT" then current.ended({ discriminator = "not now", error_message = why, after_ms = nil })
				else current.ended({ discriminator = "refused", code = code ~= "" and code or word, error_message = why, value = text }) end
			end
			begin()
		end

		local function got(piece)
			--: is(piece, String)
			--: returns()
			buffer = buffer .. piece
			local current = now
			if current and not current.is_idle then tools.schedule(give_up, tools.now_ms() + SILENT_MS) end
			while not is_over do
				-- A line that ends with "{n}" goes on after n bytes.
				local at, stop = 1, nil
				--: is(stop, Optional(Number))
				while true do
					local _, to = buffer:find("\r\n", at, true)
					if not to then return end
					local length = buffer:sub(at, to):match("{(%d+)}\r\n$")
					if not length then stop = to break end
					at = to + 1 + (tonumber(length) or 0)
					if at > #buffer then
						local progress = current and current.progress
						if progress then progress(#buffer, at - 1) end
						return
					end
				end
				if not stop then return end
				local line = buffer:sub(1, stop)
				buffer = buffer:sub(stop + 1)
				heard(line)
			end
		end
		local cancel = reach.open(function(stream, why)
			if not stream then return finish(why or "it can't be reached") end
			link = streams.link(stream, { on_data = got, on_ended = function(reason) finish(reason == "closed" and "the server ended the connection" or reason) end })
			tools.schedule(give_up, tools.now_ms() + SILENT_MS)
		end)
		return function()
			is_over = true
			tools.schedule(give_up, nil)
			cancel()
			local own = link
			if own then own:close() end
		end
	end
end

function M.connect(tools, reach, speech, keys)
	--: is(tools, Tools)
	--: is(reach, streams.Connector)
	--: is(speech, Speech)
	--: is(keys, Optional(Keys))
	--: returns(services.Connection)
	local followers = 0
	local tell = function() end
	--: is(tell, Function({ services.ServiceEvent }, {}))
	local function happened(happening)
		--: is(happening, services.ServiceEvent)
		--: returns()
		tell(happening)
	end
	local kept = keeping.create_reconnecting_session(tools, open(tools, reach, speech, keys, function() return followers > 0 end, happened))
	tell = kept.happened
	return {
		service_description = speech.service_description,
		call = function(name, arguments, hearing)
			--: is(name, String)
			--: is(arguments, services.Arguments)
			--: is(hearing, services.Hearing)
			local is_over, was_sent = false, false
			local function ended(outcome)
				--: is(outcome, services.CallOutcome)
				--: returns()
				if not is_over then is_over = true hearing.on_ended(outcome) end
			end
			local problems = services.check_arguments(speech.service_description, name, arguments)
			local text, why = nil, nil
			--: is(text, Optional(String)); is(why, Optional(String))
			if not problems then text, why = M.command(speech, name, arguments) end
			local own_text = text
			if problems or not own_text then
				tools.schedule(function() ended({ discriminator = "wrong", problems = problems or { why or "" } }) end, tools.now_ms())
			else
				kept.with(function(session)
					if is_over then return end
					was_sent = true
					local command = { text = own_text, ended = ended, is_idle = false, progress = function(done, all)
						local progress = hearing.progress
						if progress and not is_over then progress(done, all) end
					end, hear = function(value)
						local part = hearing.on_partial_result
						if part and not is_over then part(value) end
					end }
					--: is(command, Command)
					session.send(command)
				end, function(reason, again_ms, outcome)
					--: is(reason, String)
					--: is(again_ms, Number)
					--: is(outcome, Optional(services.CallOutcome))
					ended(outcome or { discriminator = "not now", error_message = reason, after_ms = again_ms })
				end)
			end
			return { cancel = function() ended({ discriminator = "stopped", was_sent = was_sent }) end }
		end,
		follow = function(hear)
			followers = followers + 1
			local stop = kept.follow(hear)
			kept.with(function(session) session.rest() end, function() end)
			return function()
				followers = followers - 1
				stop()
			end
		end,
		close = function() kept.close(function(session) session.close() end) end,
	}
end

return M

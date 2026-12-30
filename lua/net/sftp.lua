-- Files on another machine, over SSH: version 3 of the protocol, which is what OpenSSH and nearly all others have
-- (draft-ietf-secsh-filexfer-02). Its requests, their fields, and the errors come from the draft, as data/net/sftp.packets has them.
--
--   sftp.service(text) -> a Read: what data/net/sftp.packets says
--   sftp.connect(tools, reach, read) -> a Connection (net.service), which opens its session by itself, and again after it has ended. reach: something
--     that speaks it, such as linux.stdio_stream's of `ssh -s <host> sftp`, whose keys and settings are then the user's own
--
-- Its requests are operations under their own names. By hand there are "get", "put" and "list" besides, as a server gives and takes only a
-- piece at a time, and "rename-over", which only servers with posix-rename@openssh.com have. Handles belong to a session, so they are gone with it. Names and contents are bytes.
local json = require("web.json")
local keeping = require("net.reconnecting_session")
local packets = require("net.packets")
local schema = require("net.schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: local Tools = keeping.EventLoop
--: ProtocolDescription = { service_description = services.Service, description = packets.Description, others = packets.Others, answers = Map(String, String) }

local MARK = "SSH_FXP_"
-- What a server has to take at least (section 3, "at least 34000 bytes"), without the header; and how many requests are under way at once.
local PIECE, AT_ONCE = 32768, 16
-- Longer than any packet should be: then it isn't SFTP that is spoken, but somebody greets, as a shell does.
local LONGEST = 1024 * 1024
local SILENT_MS = 60000

local BYTES, NOTHING, NUMBER = { discriminator = "bytes" }, { discriminator = "null" }, { discriminator = "number", is_integer = true, min_value = 0 }
--: is(BYTES, types.Type); is(NOTHING, types.Type); is(NUMBER, types.Type)
local NONE, NULL = {}, { discriminator = "null" }
--: is(NONE, packets.Values); is(NULL, Json)
-- "each": a second time it fails, or does something else. A handle is used up when it's closed.
local EFFECTS = { open = "each", close = "once", read = "none", write = "once", lstat = "none", fstat = "none", stat = "none", setstat = "once", fsetstat = "once", opendir = "none", readdir = "each",
	remove = "once", mkdir = "once", rmdir = "once", realpath = "none", rename = "each", readlink = "none", symlink = "once" }
--: is(EFFECTS, Map(String, OneOf("none", "once", "each", "unknown")))

function M.service(text)
	--: is(text, String)
	--: returns(ProtocolDescription)
	local description = packets.read(text)
	local numbers = description.numbers
	-- The fields of a file, for which the draft has no name but where it uses them: the ones with "flags" first.
	local attributes = {}
	--: is(attributes, List(packets.Field))
	local own_attributes = description.packets["?"]
	for _, field in ipairs(own_attributes and own_attributes.all or {}) do if field.flag and field.name ~= "extended_count" then attributes[#attributes + 1] = field end end
	local function bit_of(field)
		--: is(field, packets.Field)
		--: returns(Number)
		-- The draft calls one of them by two names: SSH_FILEXFER_ACMODTIME and SSH_FILEXFER_ATTR_ACMODTIME.
		local name = field.flag or ""
		return numbers[name] or numbers[(name:gsub("^SSH_FILEXFER_", "SSH_FILEXFER_ATTR_"))] or 0
	end
	local function has(flags, one)
		--: is(flags, Number)
		--: is(one, Number)
		--: returns(Boolean)
		return one > 0 and math.floor(flags / one) % 2 == 1
	end
	local EXTENDED = numbers.SSH_FILEXFER_ATTR_EXTENDED or 0
	local fields = packets.record_type_from_fields(attributes, {}).fields
	local others = { ATTRS = { type = { discriminator = "named", name = "ATTRS" }, write = function(value)
		local own, flags = schema.fields(value) or NONE, 0
		local there = {}
		--: is(there, List(packets.Field))
		for _, field in ipairs(attributes) do if own[field.name] ~= nil and not has(flags, bit_of(field)) then flags = flags + bit_of(field) end end
		for _, field in ipairs(attributes) do if has(flags, bit_of(field)) then there[#there + 1] = field end end
		return packets.number(flags, 4) .. packets.write(there, own, {})
	end, take = function(bytes, at)
		local flags = packets.decode_integer(bytes, at, 4)
		if not flags then return nil, at end
		at = at + 4
		local own = {}
		--: is(own, packets.Values)
		for _, field in ipairs(attributes) do
			if has(flags, bit_of(field)) then
				local value, stop = packets.take_one(field.type, bytes, at, {})
				if value == nil then return nil, at end
				own[field.name], at = value, stop
			end
		end
		if has(flags, EXTENDED) then
			local count = packets.decode_integer(bytes, at, 4) or 0
			at = at + 4
			for _ = 1, count * 2 do
				local value, stop = packets.take_one("string", bytes, at, {})
				if value == nil then return nil, at end
				at = stop
			end
		end
		return { discriminator = "object", fields = own }, at
	end } }
	--: is(others, packets.Others)

	local flags = {}
	--: is(flags, List(String))
	for name in pairs(numbers) do if name:find("^SSH_FXF_") then flags[#flags + 1] = name:sub(9):lower() end end
	table.sort(flags)
	local names = { ATTRS = { discriminator = "record", fields = fields, additional_fields_type = nil }, Flags = { discriminator = "list", element_type = { discriminator = "text", choices = flags } } }
	--: is(names, types.Names)
	local entry_fields = description.packets[MARK .. "NAME"]
	local entries = { discriminator = "list", element_type = packets.record_type_from_fields(entry_fields and entry_fields.each or {}, others) }
	--: is(entries, types.Type)
	local gives = { HANDLE = BYTES, DATA = BYTES, NAME = entries, ATTRS = { discriminator = "named", name = "ATTRS" }, STATUS = NOTHING }
	--: is(gives, Map(String, types.Type))
	local operations, answers = {}, {}
	--: is(operations, List(services.Operation)); is(answers, Map(String, String))
	for full in pairs(description.packets) do
		local name = full:sub(#MARK + 1)
		local answer = nil
		--: is(answer, Optional(String))
		local is_answered = false
		for _, one in ipairs(description.after[full] or {}) do
			local short = one:sub(#MARK + 1)
			if short == "STATUS" then is_answered = true elseif gives[short] and not answer then answer = short end
		end
		local own = description.packets[full]
		-- "extended" has whatever its extension says in it. The answers themselves aren't asked.
		if full:sub(1, #MARK) == MARK and own and is_answered and not gives[name] and name ~= "EXTENDED" and name ~= "EXTENDED_REPLY" then
			local called = name:lower()
			local takes = {}
			--: is(takes, List(types.Field))
			for _, field in ipairs(packets.record_type_from_fields(own.all, others).fields) do
				if field.name == "pflags" then takes[#takes + 1] = { name = field.name, data_type = { discriminator = "named", name = "Flags" }, is_required = field.is_required }
				elseif field.name ~= "id" then takes[#takes + 1] = field end
			end
			answers[called] = answer or "STATUS"
			operations[#operations + 1] = { name = called, about = "", takes = { discriminator = "record", fields = takes, additional_fields_type = nil }, gives = gives[answer or "STATUS"] or NOTHING, effect = EFFECTS[called] or "unknown", is_in_parts = false, is_old = false }
		end
	end
	table.sort(operations, function(a, b) return a.name < b.name end)
	local path = { name = "path", data_type = BYTES, is_required = true }
	--: is(path, types.Field)
	local function add(name, about, takes, own_gives, effect, is_in_parts)
		--: is(name, String)
		--: is(about, String)
		--: is(takes, List(types.Field))
		--: is(own_gives, types.Type)
		--: is(effect, OneOf("none", "once", "each", "unknown"))
		--: is(is_in_parts, Boolean)
		--: returns()
		operations[#operations + 1] = { name = name, about = about, takes = { discriminator = "record", fields = takes, additional_fields_type = nil }, gives = own_gives, effect = effect, is_in_parts = is_in_parts, is_old = false }
	end
	add("get", "A whole file, or from `offset` on, and at most `count` bytes.", { path, { name = "offset", data_type = NUMBER, is_required = false }, { name = "count", data_type = NUMBER, is_required = false } }, BYTES, "none", true)
	add("put", "Replaces a file, or makes it. With an `offset` it writes into one that is there. If it's stopped or fails on the way, a part of it is there.", { path, { name = "content", data_type = BYTES, is_required = true }, { name = "offset", data_type = NUMBER, is_required = false }, { name = "attrs", data_type = { discriminator = "named", name = "ATTRS" }, is_required = false } }, NOTHING, "once", false)
	add("rename-over", "Renames, and in the same step replaces what has the new name. Refused as OP_UNSUPPORTED where the server doesn't have it.", { { name = "oldpath", data_type = BYTES, is_required = true }, { name = "newpath", data_type = BYTES, is_required = true } }, NOTHING, "each", false)
	add("list", "All that is in a directory.", { path }, entries, "none", true)
	return { service_description = { name = "SFTP", description = "", operations = operations, names = names, gaps = {} }, description = description, others = others, answers = answers }
end

--: Reply = { discriminator = String, values = packets.Values }
--: Then = Function({ Optional(services.CallOutcome), Json }, {})
--: Question = { name = String, next = Then }
--: Session = { ask = Function({ String, packets.Values, Then }, {}), can = Function({ String }, { Boolean }), close = Function({}, {}) }
--: Opened = Function({ Optional(Session), Optional(String), Optional(services.CallOutcome) }, {})

local function open(tools, reach, read)
	--: is(tools, Tools)
	--: is(reach, streams.Connector)
	--: is(read, ProtocolDescription)
	--: returns(Function({ Opened, Function({ String }, {}) }, { Function({}, {}) }))
	local description, others = read.description, read.others
	local numbers, kinds, codes = description.numbers, {}, {}
	--: is(kinds, Map(Number, String)); is(codes, Map(Number, String))
	for name, number in pairs(numbers) do
		if name:sub(1, #MARK) == MARK then kinds[number] = name:sub(#MARK + 1) end
		if name:find("^SSH_FX_") then codes[number] = name:sub(8) end
	end
	return function(done, lost)
		--: is(done, Opened)
		--: is(lost, Function({ String }, {}))
		local link, buffer, waiting, last = nil, "", {}, 0
		--: is(link, Optional(streams.Link)); is(waiting, Map(Number, Question))
		local is_open, is_over, is_theirs, extensions = false, false, false, ""
		local give_up
		local function finish(why)
			--: is(why, String)
			--: returns()
			if is_over then return end
			is_over = true
			tools.schedule(give_up, nil)
			local own = link
			if own then own:close() end
			local all = waiting
			waiting = {}
			for _, one in pairs(all) do one.next({ discriminator = "unclear", error_message = why }, NULL) end
			if is_open then lost(why) else done(nil, why, nil) end
		end
		function give_up() finish("no answer for " .. SILENT_MS / 1000 .. " s") end
		local function send(name, body)
			--: is(name, String)
			--: is(body, String)
			--: returns()
			local own = link
			if own then own:send(packets.number(#body + 1, 4) .. string.char(numbers[MARK .. name] or 0) .. body) end
		end
		local function ask(name, values, next_)
			--: is(name, String)
			--: is(values, packets.Values)
			--: is(next_, Then)
			--: returns()
			local fields = description.packets[MARK .. name:upper()]
			if is_over or not fields then return next_({ discriminator = "not now", error_message = "the session has ended", after_ms = nil }, NULL) end
			last = last % 2 ^ 31 + 1
			local own = { id = last }
			--: is(own, packets.Values)
			for key, value in pairs(values) do own[key] = value end
			local flags = schema.items(values.pflags)
			if flags then
				local sum = 0
				for _, one in ipairs(flags) do sum = sum + (type(one) == "string" and numbers["SSH_FXF_" .. one:upper()] or 0) end
				own.pflags = sum
			end
			-- What an extension takes comes after its name (section 8).
			local more = values["request-specific data"]
			own["request-specific data"] = nil
			-- OpenSSH has these two the other way round, and says so in its own description (PROTOCOL, section 4.1).
			if name == "symlink" and is_theirs then own.linkpath, own.targetpath = own.targetpath, own.linkpath end
			local question = { name = name, next = next_ }
			--: is(question, Question)
			waiting[last] = question
			send(name:upper(), packets.write(fields.all, own, others) .. (type(more) == "string" and more or ""))
			tools.schedule(give_up, tools.now_ms() + SILENT_MS)
		end
		local function heard(kind, body)
			--: is(kind, String)
			--: is(body, String)
			if kind == "VERSION" then
				is_theirs, extensions = body:find("@openssh.com", 1, true) ~= nil, body
				is_open = true
				tools.schedule(give_up, nil)
				return done({ ask = ask, can = function(extension) return extensions:find(packets.number(#extension, 4) .. extension, 1, true) ~= nil end, close = function() finish("closed") end }, nil, nil)
			end
			local fields = description.packets[MARK .. kind]
			local values = fields and packets.decode_fields(fields, body, others)
			local id = values and values.id
			local one = type(id) == "number" and waiting[id]
			if not values or type(id) ~= "number" or not one then return finish("an answer that isn't one: " .. kind) end
			waiting[id] = nil
			tools.schedule(give_up, next(waiting) ~= nil and tools.now_ms() + SILENT_MS or nil)
			if kind == "STATUS" then
				local number, why = values["error-status-code"], values["error-message"]
				local code, text = codes[type(number) == "number" and number or 4] or "FAILURE", type(why) == "string" and why or ""
				if code == "OK" then return one.next(nil, NULL) end
				if code == "NO_CONNECTION" or code == "CONNECTION_LOST" then return one.next({ discriminator = "not now", error_message = text, after_ms = nil }, NULL) end
				return one.next({ discriminator = "refused", code = code, error_message = text, value = NULL }, NULL)
			end
			if kind ~= read.answers[one.name] then return finish(one.name .. " was answered with " .. kind) end
			one.next(nil, values.each or values.handle or values.data or values.attrs or NULL)
		end
		local cancel = reach.open(function(stream, why)
			if not stream then return finish(why or "it can't be reached") end
			link = streams.link(stream, { on_data = function(piece)
				--: is(piece, String)
				buffer = buffer .. piece
				while not is_over do
					local length = packets.decode_integer(buffer, 1, 4)
					if not length then return end
					if length == 0 or length > LONGEST then return finish("it isn't SFTP that is spoken there") end
					if #buffer < 4 + length then return end
					local kind, body = kinds[buffer:byte(5) or 0], buffer:sub(6, 4 + length)
					buffer = buffer:sub(5 + length)
					heard(kind or "?", body)
				end
			end, on_ended = function(reason) finish(reason == "closed" and "the other side has ended it" or reason) end, on_bytes_sent = function()
				if next(waiting) ~= nil then tools.schedule(give_up, tools.now_ms() + SILENT_MS) end
			end })
			send("INIT", packets.number(3, 4))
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

--: Job = { session = Session, arguments = services.Arguments, hearing = services.Hearing, ended = Function({ services.CallOutcome }, {}), is_over = Function({}, { Boolean }) }
-- Whether it's only the end of what is read.
local function is_end(trouble)
	--: is(trouble, Optional(services.CallOutcome))
	--: returns(Boolean)
	return trouble ~= nil and trouble.discriminator == "refused" and trouble.code == "EOF"
end

local function get(job)
	--: is(job, Job)
	--: returns()
	local session, part, progress = job.session, job.hearing.on_partial_result, job.hearing.progress
	session.ask("open", { filename = job.arguments.path, pflags = { discriminator = "list", items = { "read" } } }, function(trouble, handle)
		if trouble then return job.ended(trouble) end
		local from, most = job.arguments.offset, job.arguments.count
		local asked, told, stop_at, size = type(from) == "number" and from or 0, 1, nil, nil
		local limit = type(most) == "number" and asked + most or nil
		--: is(stop_at, Optional(Number)); is(size, Optional(Number))
		local pieces, whole, count, is_done, done_bytes = {}, {}, 0, false, 0
		--: is(pieces, Map(Number, String)); is(whole, List(String))
		local function finish(outcome)
			--: is(outcome, services.CallOutcome)
			--: returns()
			if is_done then return end
			is_done = true
			session.ask("close", { handle = handle }, function() end)
			job.ended(outcome)
		end
		local function more() end
		-- wanted: how many bytes from there on this piece has unless the file ends
		local function fill(index, offset, before, wanted)
			--: is(index, Number)
			--: is(offset, Number)
			--: is(before, String)
			--: is(wanted, Number)
			--: returns()
			session.ask("read", { handle = handle, offset = offset, len = wanted - #before }, function(failure, data)
				if is_done then return end
				if job.is_over() then return finish({ discriminator = "stopped", was_sent = true }) end
				local own = type(data) == "string" and data or ""
				if failure and not is_end(failure) then return finish(failure) end
				before = before .. own
				-- Less than was asked for doesn't have to be the end (section 6.4).
				if not failure and #before < wanted and #own > 0 then return fill(index, offset + #own, before, wanted) end
				pieces[index] = before
				if #before < wanted then stop_at = math.min(stop_at or index, index) end
				while pieces[told] do
					local piece = pieces[told] or ""
					pieces[told] = nil
					done_bytes = done_bytes + #piece
					if piece ~= "" then if part then part(piece) else whole[#whole + 1] = piece end end
					if progress then progress(done_bytes, size) end
					if stop_at and told >= stop_at then return finish({ discriminator = "answer", value = table.concat(whole), notes = {} }) end
					told = told + 1
				end
				more()
			end)
		end
		function more()
			while not stop_at and count - told + 1 < AT_ONCE do
				count = count + 1
				local offset, wanted = asked, PIECE
				if limit and limit - asked <= PIECE then wanted, stop_at = limit - asked, count end
				asked = asked + wanted
				fill(count, offset, "", wanted)
			end
		end
		if limit == asked then return finish({ discriminator = "answer", value = "", notes = {} }) end
		session.ask("fstat", { handle = handle }, function(_, attributes)
			local own = (schema.fields(attributes) or NONE).size
			size = type(own) == "number" and math.max(0, math.min(own, limit or own) - asked) or nil
			more()
		end)
	end)
end

local function put(job)
	--: is(job, Job)
	--: returns()
	local session, progress = job.session, job.hearing.progress
	local content = job.arguments.content
	local text = type(content) == "string" and content or ""
	local from = job.arguments.offset
	local base, flags = 0, { "write", "creat", "trunc" }
	--: is(flags, List(Json))
	if type(from) == "number" then base, flags = from, { "write" } end
	session.ask("open", { filename = job.arguments.path, pflags = { discriminator = "list", items = flags }, attrs = job.arguments.attrs or { discriminator = "object", fields = {} } }, function(trouble, handle)
		if trouble then return job.ended(trouble) end
		local at, left, is_done, written = 1, 0, false, 0
		local function finish(outcome)
			--: is(outcome, services.CallOutcome)
			--: returns()
			if is_done then return end
			is_done = true
			-- Some errors come only now.
			session.ask("close", { handle = handle }, function(failure) job.ended(outcome.discriminator == "answer" and failure or outcome) end)
		end
		local function more()
			while not is_done and left < AT_ONCE and at <= #text do
				local piece = text:sub(at, at + PIECE - 1)
				local offset = base + at - 1
				at, left = at + #piece, left + 1
				session.ask("write", { handle = handle, offset = offset, data = piece }, function(failure)
					left, written = left - 1, written + #piece
					if failure then return finish(failure) end
					if job.is_over() then return finish({ discriminator = "stopped", was_sent = true }) end
					if progress then progress(written, #text) end
					more()
				end)
			end
			if left == 0 and at > #text then finish({ discriminator = "answer", value = NULL, notes = {} }) end
		end
		more()
	end)
end

local function list(job)
	--: is(job, Job)
	--: returns()
	local session, part = job.session, job.hearing.on_partial_result
	session.ask("opendir", { path = job.arguments.path }, function(trouble, handle)
		if trouble then return job.ended(trouble) end
		local all = {}
		--: is(all, List(Json))
		local function finish(outcome)
			--: is(outcome, services.CallOutcome)
			--: returns()
			session.ask("close", { handle = handle }, function() end)
			job.ended(outcome)
		end
		local function step()
			--: returns()
			session.ask("readdir", { handle = handle }, function(failure, entries)
				if job.is_over() then return finish({ discriminator = "stopped", was_sent = true }) end
				if is_end(failure) then return finish({ discriminator = "answer", value = { discriminator = "list", items = all }, notes = {} }) end
				if failure then return finish(failure) end
				local own = {}
				--: is(own, List(Json))
				for _, one in ipairs(schema.items(entries) or {}) do
					local name = (schema.fields(one) or NONE).filename
					if name ~= "." and name ~= ".." then own[#own + 1] = one end
				end
				if part then part({ discriminator = "list", items = own }) else for _, one in ipairs(own) do all[#all + 1] = one end end
				step()
			end)
		end
		step()
	end)
end
-- OpenSSH's PROTOCOL, section 4.3.
local RENAME_OVER = "posix-rename@openssh.com"
local function rename_over(job)
	--: is(job, Job)
	--: returns()
	local session, from, to = job.session, job.arguments.oldpath, job.arguments.newpath
	if type(from) ~= "string" or type(to) ~= "string" then return end
	if not session.can(RENAME_OVER) then return job.ended({ discriminator = "refused", code = "OP_UNSUPPORTED", error_message = "the server can't replace a file in one step", value = NULL }) end
	session.ask("extended", { extended = RENAME_OVER, ["request-specific data"] = packets.number(#from, 4) .. from .. packets.number(#to, 4) .. to }, function(trouble)
		job.ended(trouble or { discriminator = "answer", value = NULL, notes = {} })
	end)
end
local BY_HAND = { get = get, put = put, list = list, ["rename-over"] = rename_over }
--: is(BY_HAND, Map(String, Function({ Job }, {})))

function M.connect(tools, reach, read)
	--: is(tools, Tools)
	--: is(reach, streams.Connector)
	--: is(read, ProtocolDescription)
	--: returns(services.Connection)
	local kept = keeping.create_reconnecting_session(tools, open(tools, reach, read))
	return { service_description = read.service_description, call = function(name, arguments, hearing)
		local is_over, was_sent = false, false
		local function ended(outcome)
			--: is(outcome, services.CallOutcome)
			--: returns()
			if not is_over then is_over = true hearing.on_ended(outcome) end
		end
		local problems = services.check_arguments(read.service_description, name, arguments)
		if problems then tools.schedule(function() ended({ discriminator = "wrong", problems = problems }) end, tools.now_ms())
		else
			kept.with(function(session)
				if is_over then return end
				was_sent = true
				local own = BY_HAND[name]
				if own then return own({ session = session, arguments = arguments, hearing = hearing, ended = ended, is_over = function() return is_over end }) end
				session.ask(name, arguments, function(trouble, value) ended(trouble or { discriminator = "answer", value = value, notes = {} }) end)
			end, function(why, again_ms, outcome)
				--: is(why, String)
				--: is(again_ms, Number)
				--: is(outcome, Optional(services.CallOutcome))
				ended(outcome or { discriminator = "not now", error_message = why, after_ms = again_ms })
			end)
		end
		return { cancel = function() ended({ discriminator = "stopped", was_sent = was_sent }) end }
	end, close = function() kept.close(function(session) session.close() end) end }
end

return M

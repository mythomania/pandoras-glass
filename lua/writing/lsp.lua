-- Help while writing from a language server (Language Server Protocol 3.17), which is a program that is spoken with.
--
--   lsp.helper({ tools, program, call, folder, place, work, languages, patience_ms }) -> a helper.Helper
--     program: the server, which has to be shut in (linux.commands), as it reads texts of strangers and can do whatever it wants: else each open fails. It gets no network, and of the files only these:
--     folder: with the files that belong together; place: the same, for the server, which reads them itself. "read" is enough. work: where it runs, with its settings and what it notes: its HOME.
--     call: how it's started, with whatever else it's to be given. It's started with the first text, and again after it ended
--     languages: what the server calls the language of a file, by its extension without the dot. patience_ms: how long it may take to say what is wrong. A server that is asked says so when
--       nothing is; one that only says so by itself needn't (lua-language-server doesn't), so then nobody knows whether it still looks
--
-- Nothing is told that is about another version of the text. A server that names the version of what it says is taken at its word. One that can be asked is asked (textDocument/diagnostic). Of one that does neither
-- (harper-ls) nobody knows which version it means, unless it has only ever seen one: so for each changed text whose problems are asked for, another one is started that sees nothing but that.
-- What the server can't do is nil in its OpenTexts. What it wants to change by itself, or to have shown, is refused. Why it refuses something isn't told in its words, as they can have the text in them.
local folders = require("folders.folder")
local helpers = require("writing.helper")
local commands = require("commands.running")
local json = require("web.json")
local places_of = require("commands.places")
local results = require("results")
local rpc = require("net.rpc")
local schema = require("net.schema")
local words = require("commands.words")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: Options = { tools = results.Tools, program = commands.Program, call = words.Call, folder = folders.Folder, place = places_of.Place, work = places_of.Place, languages = Map(String, String), patience_ms = Number }
-- A server that runs. can: nil until it has said so
--: Server = { peer = rpc.Peer, stop = Function({}, {}) }
-- versions: the last one of each text that was ever open, as a text that is opened again must not have one that was there before. count_changes: how often any text was opened, changed or closed. is_versionless: whether it
-- has said something without a version
--: Session = { peer = rpc.Peer, stop = Function({}, {}), can = Fields, is_utf8 = Boolean, texts = Map(String, Text), versions = Map(String, Number), count_changes = Number, is_versionless = Boolean, stops = Set(Function({}, {})) }
-- A text that the server has open. problems: what it said about this version; nil until it did. waiting: for that. look: ends the server that looks at this version alone
--: Text = { uri = String, language = String, version = Number, content = String, problems = Optional(List(Json)), waiting = List(Function({ List(Json) }, {})), look = Optional(Function({}, {})) }
--: Opened = Function({ Optional(Session), String }, {})
--: Spot = { uri = String, version = Optional(Number), range = Json, text = String }

local fields_of, items_of, text_of, number_of = schema.fields, schema.items, schema.text, schema.number
local NOTHING = {} --: is(NOTHING, Fields)
local NULL = { is = "null" } --: is(NULL, Json)
local function object(fields)
	--: is(fields, Fields)
	return { is = "object", fields = fields }
end
--: is_function(object, { Fields }, { Json })
local function list(items)
	--: is(items, List(Json))
	return { is = "list", items = items }
end
--: is_function(list, { List(Json) }, { Json })

local function escaped(path) return (path:gsub("[^%w/._~-]", function(sign) return ("%%%02X"):format(sign:byte() or 0) end)) end
--: is_function(escaped, { String }, { String })

-- Lines are counted from 0, and in them halves of UTF-16, or bytes if the server agreed to that.
local function position_of(text, byte, is_utf8)
	--: is(text, String); is(byte, Number); is(is_utf8, Boolean)
	local line, start = 0, 1
	while true do
		local at = text:find("\n", start, true)
		if not at or at > byte then break end
		line, start = line + 1, at + 1
	end
	local before = text:sub(start, byte)
	local character = #before
	if not is_utf8 then
		character = 0
		for first in before:gmatch("[%z\1-\127\194-\244][\128-\191]*") do if type(first) == "string" then character = character + (#first == 4 and 2 or 1) end end
	end
	return object({ line = line, character = character })
end
--: is_function(position_of, { String, Number, Boolean }, { Json })
local function byte_of(text, position, is_utf8)
	--: is(text, String); is(position, Optional(Json)); is(is_utf8, Boolean)
	local own = fields_of(position) or NOTHING
	local start = 1
	for _ = 1, number_of(own.line) or 0 do
		local at = text:find("\n", start, true)
		if not at then return #text end
		start = at + 1
	end
	local ends, left = (text:find("\n", start, true) or #text + 1) - 1, number_of(own.character) or 0
	if is_utf8 then return math.min(start - 1 + left, ends) end
	local at = start
	while left > 0 and at <= ends do
		local first = text:byte(at) or 0
		local size = first < 0x80 and 1 or first < 0xE0 and 2 or first < 0xF0 and 3 or 4
		at, left = at + size, left - (size == 4 and 2 or 1)
	end
	return math.min(at - 1, ends)
end
--: is_function(byte_of, { String, Optional(Json), Boolean }, { Number })

-- Messages have their length before them (the base protocol).
local function framed(emit, fail)
	--: is(emit, Function({ String }, {})); is(fail, Function({}, {}))
	local kept = ""
	return function(data)
		--: is(data, String)
		kept = kept .. data
		while true do
			local head, at = kept:match("^(.-)\r\n\r\n()")
			if not head or not at then return end
			local length = tonumber(("\r\n" .. head:lower()):match("\r\ncontent%-length:%s*(%d+)") or "")
			if not length then return fail() end
			if #kept < at + length - 1 then return end
			local message = kept:sub(at, at + length - 1)
			kept = kept:sub(at + length)
			emit(message)
		end
	end
end
--: is_function(framed, { Function({ String }, {}), Function({}, {}) }, { Function({ String }, {}) })

function M.helper(options)
	--: is(options, Options)
	local tools = options.tools
	local before = "file://" .. escaped((options.place.path:gsub("/$", ""))) .. "/"
	local function uri_of(name) return before .. escaped(name) end
	--: is_function(uri_of, { String }, { String })
	local function plain_uri(uri) return (uri:gsub("%%(%x%x)", function(digits) return string.char(tonumber(digits, 16) or 0) end)) end
	--: is_function(plain_uri, { String }, { String })
	-- nil for what isn't in the folder, such as the libraries of a language.
	local function name_of(uri)
		--: is(uri, String)
		local whole, start = plain_uri(uri), plain_uri(before)
		return whole:sub(1, #start) == start and whole:sub(#start + 1) or nil
	end
	--: is_function(name_of, { String }, { Optional(String) })

	local session, opening, stop_opening, is_closed = nil, nil, nil, false
	--: is(session, Optional(Session)); is(opening, Optional(List(Opened))); is(stop_opening, Optional(Function({}, {})))
	local function forget(own)
		--: is(own, Session)
		for stop in pairs(own.stops) do stop() end
		for _, text in pairs(own.texts) do
			local look = text.look
			if look then look() end
		end
	end
	--: is_function(forget, { Session }, {})
	local function lost(why)
		--: is(why, String)
		local own, waiting = session, opening
		session, opening = nil, nil
		if own then forget(own) end
		for _, one in ipairs(waiting or {}) do one(nil, why) end
	end
	--: is_function(lost, { String }, {})

	-- Starts a server. heard(method, params): it said something by itself. ended(why): once, unless it was stopped. ready(server, what it can do)
	local function launch(heard, ended, ready)
		--: is(heard, Function({ String, Fields }, {})); is(ended, Function({ String }, {})); is(ready, Function({ Server, Fields }, {}))
		local program, given, is_over = options.program, {}, false
		--: is(given, List(places_of.Place))
		for _, one in ipairs(options.call.places) do given[#given + 1] = one end
		given[#given + 1] = options.place
		local peer, stop = nil, nil
		--: is(peer, Optional(rpc.Peer)); is(stop, Optional(Function({}, {})))
		local function finish(why)
			--: is(why, Optional(String))
			if is_over then return end
			is_over = true
			local own_peer, own_stop = peer, stop
			if own_stop then own_stop() end
			if own_peer then own_peer.fail() end
			if why then ended(why) end
		end
		--: is_function(finish, { Optional(String) }, {})
		local push = framed(function(message) if peer and not is_over then peer.got(message) end end, function() finish("the server said something that isn't in the protocol") end)
		local run, why = program:run({ program = options.call.program, words = options.call.words, places = given }, { directory = options.work, environment = { "HOME=" .. options.work.path }, input = true, network = false, notes_files = nil }, {
			output = function(bytes) if not is_over then push(bytes) end end, said = nil, ended = function() finish("the server ended") end })
		if not run then
			tools.wake(function() finish(why or "the server can't be started") end, tools.now_ms())
			return function() finish(nil) end
		end
		local own_run = run
		stop = function()
			own_run:finish_input()
			own_run:stop()
		end
		local root = before:gsub("/$", "")
		local new = rpc.peer(function(text) own_run:write("Content-Length: " .. #text .. "\r\n\r\n" .. text) end, heard, function(method, params)
			--: is(method, String); is(params, Fields)
			-- What it asks: nothing is set, and what it wants to be told of is taken note of.
			if method == "workspace/configuration" then
				local answers = {}
				--: is(answers, List(Json))
				for i in ipairs(items_of(params.items) or {}) do answers[i] = NULL end
				return list(answers)
			elseif method == "client/registerCapability" or method == "client/unregisterCapability" or method == "window/workDoneProgress/create" or method == "window/showMessageRequest" then return NULL
			elseif method == "workspace/applyEdit" then return object({ applied = false })
			elseif method == "workspace/workspaceFolders" then return list({ object({ uri = root, name = "folder" }) }) end
			return nil
		end)
		peer = new
		local yes, markdown = true, list({ "markdown", "plaintext" })
		new.ask("initialize", { processId = NULL, clientInfo = object({ name = "everything" }), rootUri = root, workspaceFolders = list({ object({ uri = root, name = "folder" }) }), capabilities = object({
			general = object({ positionEncodings = list({ "utf-8", "utf-16" }) }), workspace = object({ configuration = yes, workspaceFolders = yes }),
			textDocument = object({ publishDiagnostics = object({ versionSupport = yes }), diagnostic = object({}), hover = object({ contentFormat = markdown }), definition = object({}), references = object({}), rename = object({ prepareSupport = false }),
				completion = object({ completionItem = object({ snippetSupport = false, documentationFormat = markdown }) }), codeAction = object({ codeActionLiteralSupport = object({ codeActionKind = object({ valueSet = list({ "quickfix" }) }) }) }) }),
		}) }, function(result, failure)
			if is_over then return end
			local about = fields_of(result)
			if failure or not about then return finish("the server didn't begin") end
			new.note("initialized", {})
			ready({ peer = new, stop = function() finish(nil) end }, fields_of(about.capabilities) or NOTHING)
		end)
		return function() finish(nil) end
	end
	--: is_function(launch, { Function({ String, Fields }, {}), Function({ String }, {}), Function({ Server, Fields }, {}) }, { Function({}, {}) })

	local function opened_in(peer, text, version)
		--: is(peer, rpc.Peer); is(text, Text); is(version, Number)
		peer.note("textDocument/didOpen", { textDocument = object({ uri = text.uri, languageId = text.language, version = version, text = text.content }) })
	end
	--: is_function(opened_in, { rpc.Peer, Text, Number }, {})
	local function accept(text, version, problems)
		--: is(text, Text); is(version, Number); is(problems, List(Json))
		if text.version ~= version then return end
		text.problems = problems
		local all = text.waiting
		text.waiting = {}
		for _, one in ipairs(all) do one(problems) end
	end
	--: is_function(accept, { Text, Number, List(Json) }, {})
	-- Asks a server that has never seen another version of this text.
	local function look_at(own, text)
		--: is(own, Session); is(text, Text)
		if text.look then return end
		local version, stop = text.version, nil
		--: is(stop, Optional(Function({}, {})))
		local function finish()
			local own_stop = stop
			stop, text.look = nil, nil
			if own_stop then own_stop() end
		end
		--: is_function(finish, {}, {})
		stop = launch(function(method, params)
			--: is(method, String); is(params, Fields)
			if not stop or method ~= "textDocument/publishDiagnostics" or plain_uri(text_of(params.uri) or "") ~= plain_uri(text.uri) then return end
			finish()
			accept(text, version, items_of(params.diagnostics) or {})
		end, finish, function(server)
			for _, one in pairs(own.texts) do if one ~= text then opened_in(server.peer, one, 1) end end
			opened_in(server.peer, text, 1)
		end)
		text.look = finish
		tools.wake(function() if text.look == finish then finish() end end, tools.now_ms() + options.patience_ms)
	end
	--: is_function(look_at, { Session, Text }, {})

	local function connect(done)
		--: is(done, Opened)
		if session then return done(session, "") end
		local waiting = opening
		if waiting then
			waiting[#waiting + 1] = done
			return
		end
		opening = { done }
		local own = nil
		--: is(own, Optional(Session))
		stop_opening = launch(function(method, params)
			--: is(method, String); is(params, Fields)
			local known = own
			if method ~= "textDocument/publishDiagnostics" or not known then return end
			local version, text = number_of(params.version), known.texts[plain_uri(text_of(params.uri) or "")]
			if not version then known.is_versionless = true end
			if not text then return end
			if version then accept(text, version, items_of(params.diagnostics) or {})
			-- It has seen no other one yet.
			elseif text.version == 1 then accept(text, 1, items_of(params.diagnostics) or {})
			elseif #text.waiting > 0 then look_at(known, text) end
		end, lost, function(server, can)
			local made = { peer = server.peer, stop = server.stop, can = can, is_utf8 = can.positionEncoding == "utf-8", texts = {}, versions = {}, count_changes = 0, is_versionless = false, stops = {} }
			--: is(made, Session)
			own, session = made, made
			local all = opening
			opening = nil
			for _, one in ipairs(all or {}) do one(made, "") end
		end)
	end
	--: is_function(connect, { Opened }, {})

	-- What is asked, as a Running. A server that ended is asked nothing any more, and nobody else is.
	local function ask(own, method, params, told, next_)
		--: is(own, Session); is(method, String); is(params, Fields); is(told, results.Told(T)); is(next_, Function({ Json }, {}))
		local is_over, id = false, nil
		--: is(id, Optional(Number))
		if session ~= own then return results.later(tools, told, { is = "not now", why = "the server ended: open the text again", again_in_ms = nil }) end
		id = own.peer.ask(method, params, function(result, failure)
			if is_over then return end
			is_over = true
			if failure then
				-- -32801: the text changed; -32802: it has better things to do; -32002: it isn't ready yet (3.17, "Response Message").
				if failure.code == -32801 or failure.code == -32802 or failure.code == -32002 then return told({ is = "not now", why = "the server isn't ready for this yet", again_in_ms = 500 }) end
				return told(results.failed(("the server refused this (%d)"):format(failure.code)))
			end
			if result == nil then return told({ is = "not now", why = "the server ended", again_in_ms = nil }) end
			next_(result)
		end)
		return { stop = function()
			local number = id
			if is_over or not number then return end
			is_over = true
			own.peer.forget(number)
			own.peer.note("$/cancelRequest", { id = number })
			tools.wake(function() told({ is = "stopped" }) end, tools.now_ms())
		end }
	end
	--: is_function(ask, { Session, String, Fields, results.Told(T), Function({ Json }, {}) }, { results.Running })

	-- The content of files that places are in: what is open, or what is in the folder.
	local function read_files(own, uris, steps, fail, next_)
		--: is(own, Session); is(uris, List(String)); is(steps, results.Steps); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Map(String, String) }, {}))
		local contents, left, seen = {}, {}, {}
		--: is(contents, Map(String, String)); is(left, List(String)); is(seen, Set(String))
		for _, uri in ipairs(uris) do
			local open = own.texts[plain_uri(uri)]
			if open then contents[uri] = open.content elseif not seen[uri] and name_of(uri) then left[#left + 1] = uri end
			seen[uri] = true
		end
		local function go()
			local uri = table.remove(left)
			if not uri then return next_(contents) end
			local names = {}
			--: is(names, List(String))
			for name in (name_of(uri) or ""):gmatch("[^/]+") do names[#names + 1] = name end
			local function find(at, i)
				--: is(at, folders.Folder); is(i, Number)
				steps.now(folders.find(at, names[i] or "", function(found)
					if found.is ~= "done" then return fail(found) end
					local entry = found.value
					if entry.is == "folder" then return find(entry, i + 1) end
					if entry.is ~= "file" then return fail(results.failed((names[i] or "") .. " isn't a file")) end
					steps.now(entry.file.read(function(content)
						if content.is ~= "done" then return fail(content) end
						contents[uri] = content.value
						go()
					end))
				end))
			end
			--: is_function(find, { folders.Folder, Number }, {})
			find(options.folder, 1)
		end
		--: is_function(go, {}, {})
		go()
	end
	--: is_function(read_files, { Session, List(String), results.Steps, Function({ results.Trouble }, {}), Function({ Map(String, String) }, {}) }, {})

	-- count: own.count_changes when it was asked. The places are only right for the texts as they were then.
	local function changes_of(own, spots, count, steps, fail, next_)
		--: is(own, Session); is(spots, List(Spot)); is(count, Number); is(steps, results.Steps); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ List(helpers.TextChange) }, {}))
		local uris, is_other = {}, own.count_changes ~= count
		--: is(uris, List(String))
		for i, one in ipairs(spots) do
			uris[i] = one.uri
			local open = own.texts[plain_uri(one.uri)]
			is_other = is_other or one.version ~= nil and open ~= nil and one.version ~= open.version
		end
		local function changed() fail({ is = "not now", why = "a text was changed while the server answered", again_in_ms = 0 }) end
		if is_other then return changed() end
		read_files(own, uris, steps, fail, function(contents)
			if own.count_changes ~= count then return changed() end
			local changes = {}
			--: is(changes, List(helpers.TextChange))
			for _, one in ipairs(spots) do
				local content, name, range = contents[one.uri], name_of(one.uri), fields_of(one.range) or NOTHING
				if content and name then changes[#changes + 1] = { name = name, from_byte = byte_of(content, range.start, own.is_utf8), to_byte = byte_of(content, range["end"], own.is_utf8), text = one.text } end
			end
			next_(changes)
		end)
	end
	--: is_function(changes_of, { Session, List(Spot), Number, results.Steps, Function({ results.Trouble }, {}), Function({ List(helpers.TextChange) }, {}) }, {})

	-- All texts of a WorkspaceEdit; nil if it also makes, renames or removes files.
	local function spots_of(value)
		--: is(value, Optional(Json))
		local edit, spots = fields_of(value) or NOTHING, {}
		--: is(spots, List(Spot))
		local function add(uri, version, edits)
			--: is(uri, String); is(version, Optional(Number)); is(edits, Optional(Json))
			for _, one in ipairs(items_of(edits) or {}) do
				local own = fields_of(one) or NOTHING
				spots[#spots + 1] = { uri = uri, version = version, range = own.range or NULL, text = text_of(own.newText) or "" }
			end
		end
		--: is_function(add, { String, Optional(Number), Optional(Json) }, {})
		local changes, listed = fields_of(edit.changes) or NOTHING, items_of(edit.documentChanges)
		if listed then
			for _, one in ipairs(listed) do
				local own = fields_of(one) or NOTHING
				if own.kind ~= nil then return nil end
				local about = fields_of(own.textDocument) or NOTHING
				add(text_of(about.uri) or "", number_of(about.version), own.edits)
			end
		else for _, uri in ipairs(schema.sorted(changes)) do add(uri, nil, changes[uri]) end end
		return spots
	end
	--: is_function(spots_of, { Optional(Json) }, { Optional(List(Spot)) })

	-- What is said about something, in all the ways in which it's written.
	local function said_in(value)
		--: is(value, Optional(Json))
		local text, own, many = text_of(value), fields_of(value), items_of(value)
		if text then return text end
		if own then
			local language = text_of(own.language)
			return (language and "```" .. language .. "\n" or "") .. (text_of(own.value) or "") .. (language and "\n```" or "")
		end
		local all = {}
		--: is(all, List(String))
		for i, one in ipairs(many or {}) do
			local inner = fields_of(one)
			all[i] = text_of(one) or inner and text_of(inner.value) or ""
		end
		return table.concat(all, "\n\n")
	end
	--: is_function(said_in, { Optional(Json) }, { String })

	local function text_of_session(own, name, text)
		--: is(own, Session); is(name, String); is(text, Text)
		local uri, content, version = text.uri, text.content, text.version
		local document = object({ uri = uri })
		local function is_current() return session == own and own.texts[plain_uri(uri)] == text and text.version == version end
		--: is_function(is_current, {}, { Boolean })
		local function trouble()
			if session ~= own then return { is = "not now", why = "the server ended: open the text again", again_in_ms = nil } end
			return results.failed("this text was changed or closed since")
		end
		--: is_function(trouble, {}, { results.Trouble })
		-- As ask, but an answer that comes after this text has changed is one about another. next(the answer, own.count_changes when it was asked)
		local function ask_now(method, params, told, next_)
			--: is(method, String); is(params, Fields); is(told, results.Told(T)); is(next_, Function({ Json, Number }, {}))
			if not is_current() then return results.later(tools, told, trouble()) end
			local count = own.count_changes
			return ask(own, method, params, told, function(answer)
				if not is_current() then return told(trouble()) end
				next_(answer, count)
			end)
		end
		--: is_function(ask_now, { String, Fields, results.Told(T), Function({ Json, Number }, {}) }, { results.Running })
		local function where(at_byte) return object({ uri = uri }), position_of(content, at_byte, own.is_utf8) end
		--: is_function(where, { Number }, { Json, Json })
		local function has(what) return own.can[what] ~= nil and own.can[what] ~= false and not (type(own.can[what]) == "table" and fields_of(own.can[what]) == nil) end
		--: is_function(has, { String }, { Boolean })

		local function places(method, more)
			--: is(method, String); is(more, Fields)
			return function(at_byte, told)
				--: is(at_byte, Number); is(told, results.Told(List(helpers.TextPlace)))
				local steps = results.steps()
				local params = { textDocument = document, position = position_of(content, at_byte, own.is_utf8) }
				--: is(params, Fields)
				for key, value in pairs(more) do params[key] = value end
				steps.now(ask_now(method, params, told, function(result, count)
					local spots, found = {}, items_of(result) or { result }
					--: is(spots, List(Spot))
					for _, one in ipairs(found) do
						local at = fields_of(one) or NOTHING
						-- A LocationLink has other names.
						local target = text_of(at.uri) or text_of(at.targetUri)
						if target then spots[#spots + 1] = { uri = target, version = nil, range = at.range or at.targetSelectionRange or NULL, text = "" } end
					end
					changes_of(own, spots, count, steps, told, function(changes)
						local all, seen = {}, {}
						--: is(all, List(helpers.TextPlace)); is(seen, Set(String))
						for _, one in ipairs(changes) do
							local key = one.name .. "\0" .. one.from_byte
							if not seen[key] then
								seen[key] = true
								all[#all + 1] = { name = one.name, from_byte = one.from_byte, to_byte = one.to_byte }
							end
						end
						table.sort(all, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.from_byte < b.from_byte end)
						told(results.done(all))
					end)
				end))
				return steps.running
			end
		end
		--: is_function(places, { String, Fields }, { Function({ Number, results.Told(List(helpers.TextPlace)) }, { results.Running }) })

		local function problem_of(value)
			--: is(value, Json)
			local said = fields_of(value) or NOTHING
			local range = fields_of(said.range) or NOTHING
			local severity = number_of(said.severity) or 1
			local problem = { from_byte = byte_of(content, range.start, own.is_utf8), to_byte = byte_of(content, range["end"], own.is_utf8), kind = severity == 1 and "mistake" or severity == 2 and "doubt" or "hint", message = text_of(said.message) or "", list_fixes = function(told)
				--: is(told, results.Told(List(helpers.Fix)))
				if not is_current() then return results.later(tools, told, trouble()) end
				local none = {}
				--: is(none, List(helpers.Fix))
				if not has("codeActionProvider") then return results.later(tools, told, results.done(none)) end
				local steps = results.steps()
				steps.now(ask_now("textDocument/codeAction", { textDocument = document, range = said.range or NULL, context = object({ diagnostics = list({ value }), only = list({ "quickfix" }) }) }, told, function(result, count)
					local all, left = {}, items_of(result) or {}
					--: is(all, List(helpers.Fix))
					local function go(i)
						--: is(i, Number)
						local one = left[i]
						if one == nil then return told(results.done(all)) end
						local action = fields_of(one) or NOTHING
						local spots = action.edit ~= nil and spots_of(action.edit)
						-- What the server would do by itself, such as adding a word to its own dictionary, isn't a change of the text.
						if not spots or #spots == 0 then return go(i + 1) end
						changes_of(own, spots, count, steps, told, function(changes)
							all[#all + 1] = { title = text_of(action.title) or "", changes = changes }
							go(i + 1)
						end)
					end
					--: is_function(go, { Number }, {})
					go(1)
				end))
				return steps.running
			end }
			--: is(problem, helpers.Problem)
			return problem
		end
		--: is_function(problem_of, { Json }, { helpers.Problem })

		local function list_problems(told)
			--: is(told, results.Told(List(helpers.Problem)))
			if not is_current() then return results.later(tools, told, trouble()) end
			local function tell(problems)
				--: is(problems, List(Json))
				local all = {}
				--: is(all, List(helpers.Problem))
				for i, one in ipairs(problems) do all[i] = problem_of(one) end
				table.sort(all, function(a, b) if a.from_byte ~= b.from_byte then return a.from_byte < b.from_byte end return a.to_byte < b.to_byte end)
				told(results.done(all))
			end
			--: is_function(tell, { List(Json) }, {})
			if has("diagnosticProvider") then return ask_now("textDocument/diagnostic", { textDocument = document }, told, function(result) tell(items_of((fields_of(result) or NOTHING).items) or {}) end) end
			local is_over = false
			local function finish(result)
				--: is(result, results.Trouble)
				if is_over then return end
				is_over = true
				told(result)
			end
			local known = text.problems
			local function stop() finish({ is = "not now", why = "the server ended", again_in_ms = nil }) end
			local function hear(problems)
				--: is(problems, List(Json))
				if is_over then return end
				own.stops[stop] = nil
				if not is_current() then return finish(trouble()) end
				is_over = true
				tell(problems)
			end
			if known then tools.wake(function() hear(known) end, tools.now_ms())
			else
				own.stops[stop] = true
				text.waiting[#text.waiting + 1] = hear
				if own.is_versionless and version ~= 1 then look_at(own, text) end
				-- It says so by itself when it has looked, and never that it won't.
				tools.wake(function()
					own.stops[stop] = nil
					finish({ is = "not now", why = "the server hasn't said yet what is wrong", again_in_ms = 500 })
				end, tools.now_ms() + options.patience_ms)
			end
			return { stop = function() tools.wake(function() finish({ is = "stopped" }) end, tools.now_ms()) end }
		end
		--: is_function(list_problems, { results.Told(List(helpers.Problem)) }, { results.Running })

		local result = { name = name, content = content, list_problems = list_problems, change = function(new, told)
			--: is(new, String); is(told, results.Told(helpers.OpenText))
			if not is_current() then return results.later(tools, told, trouble()) end
			text.content, text.version, text.problems = new, text.version + 1, nil
			local waiting, look = text.waiting, text.look
			text.waiting, own.versions[plain_uri(uri)], own.count_changes = {}, text.version, own.count_changes + 1
			if look then look() end
			own.peer.note("textDocument/didChange", { textDocument = object({ uri = uri, version = text.version }), contentChanges = list({ object({ text = new }) }) })
			for _, one in ipairs(waiting) do one({}) end
			return results.later(tools, told, results.done(text_of_session(own, name, text)))
		end, close = function(told)
			if is_current() then
				local waiting, look = text.waiting, text.look
				own.texts[plain_uri(uri)], text.waiting, own.count_changes = nil, {}, own.count_changes + 1
				if look then look() end
				for _, one in ipairs(waiting) do one({}) end
				own.peer.note("textDocument/didClose", { textDocument = document })
			end
			return results.later(tools, told, results.nothing)
		end, complete = has("completionProvider") and function(at_byte, told)
			--: is(at_byte, Number); is(told, results.Told(List(helpers.Completion)))
			local own_document, position = where(at_byte)
			return ask_now("textDocument/completion", { textDocument = own_document, position = position }, told, function(answer)
				local all, found = {}, items_of(answer) or items_of((fields_of(answer) or NOTHING).items) or {}
				--: is(all, List(helpers.Completion))
				-- What stands there already of the word: a server that doesn't say what is to be replaced means that.
				local from_byte = at_byte
				while from_byte > 0 and content:find("^[%w_\128-\255]", from_byte) do from_byte = from_byte - 1 end
				table.sort(found, function(a, b)
					local first, second = fields_of(a) or NOTHING, fields_of(b) or NOTHING
					return (text_of(first.sortText) or text_of(first.label) or "") < (text_of(second.sortText) or text_of(second.label) or "")
				end)
				for _, one in ipairs(found) do
					local item = fields_of(one) or NOTHING
					local edit, label = fields_of(item.textEdit), text_of(item.label) or ""
					local change = { name = name, from_byte = from_byte, to_byte = at_byte, text = text_of(item.insertText) or label }
					--: is(change, helpers.TextChange)
					if edit then
						local range = fields_of(edit.range) or fields_of(edit.replace) or NOTHING
						change = { name = name, from_byte = byte_of(content, range.start, own.is_utf8), to_byte = byte_of(content, range["end"], own.is_utf8), text = text_of(edit.newText) or label }
					end
					local explanation = item.documentation ~= nil and said_in(item.documentation) or text_of(item.detail)
					all[#all + 1] = { label = label, explanation = explanation ~= "" and explanation or nil, changes = { change } }
				end
				told(results.done(all))
			end)
		end or nil, find_definitions = has("definitionProvider") and places("textDocument/definition", {}) or nil, find_uses = has("referencesProvider") and places("textDocument/references", { context = object({ includeDeclaration = true }) }) or nil,
		explain = has("hoverProvider") and function(at_byte, told)
			--: is(at_byte, Number); is(told, results.Told(String))
			local own_document, position = where(at_byte)
			return ask_now("textDocument/hover", { textDocument = own_document, position = position }, told, function(answer) told(results.done(said_in((fields_of(answer) or NOTHING).contents))) end)
		end or nil, rename = has("renameProvider") and function(renaming, told)
			--: is(renaming, helpers.Renaming); is(told, results.Told(List(helpers.TextChange)))
			local steps = results.steps()
			local own_document, position = where(renaming.at_byte)
			steps.now(ask_now("textDocument/rename", { textDocument = own_document, position = position, newName = renaming.new_name }, told, function(answer, count)
				local spots = spots_of(answer)
				if not spots then return told(results.failed("files would have to be renamed for this, too")) end
				if #spots == 0 then return told(results.failed("there is nothing here that could be renamed")) end
				changes_of(own, spots, count, steps, told, function(changes)
					if #changes < #spots then return told(results.failed("something would have to change outside of the folder")) end
					told(results.done(changes))
				end)
			end))
			return steps.running
		end or nil }
		--: is(result, helpers.OpenText)
		return result
	end
	--: is_function(text_of_session, { Session, String, Text }, { helpers.OpenText })

	return { open = function(new, told)
		--: is(new, helpers.NewText); is(told, results.Told(helpers.OpenText))
		if is_closed then return results.later(tools, told, results.failed("it's closed")) end
		if not options.program.is_shut_in then return results.later(tools, told, results.failed("a language server has to be shut in")) end
		local is_over = false
		local function finish(result)
			--: is(result, results.Result(helpers.OpenText))
			if is_over then return end
			is_over = true
			told(result)
		end
		--: is_function(finish, { results.Result(helpers.OpenText) }, {})
		tools.wake(function()
			connect(function(own, why)
				if is_over then return end
				if not own then return finish({ is = "not now", why = why, again_in_ms = nil }) end
				local uri = uri_of(new.name)
				local key = plain_uri(uri)
				if own.texts[key] then return finish(results.failed(new.name .. " is open already")) end
				local version = (own.versions[key] or 0) + 1
				local text = { uri = uri, language = options.languages[new.name:match("%.([^./]+)$") or ""] or "plaintext", version = version, content = new.content, problems = nil, waiting = {}, look = nil }
				--: is(text, Text)
				own.texts[key], own.versions[key], own.count_changes = text, version, own.count_changes + 1
				opened_in(own.peer, text, version)
				finish(results.done(text_of_session(own, new.name, text)))
			end)
		end, tools.now_ms())
		return { stop = function() tools.wake(function() finish({ is = "stopped" }) end, tools.now_ms()) end }
	end, close = function(told)
		is_closed = true
		-- Without "shutdown": some servers take that only without the empty parameters that net.rpc sends. Its input ends, and that ends it, too.
		local stop = stop_opening
		if stop then stop() end
		lost("it's closed")
		return results.later(tools, told, results.nothing)
	end }
end
--: is_function(M.helper, { Options }, { helpers.Helper })

return M

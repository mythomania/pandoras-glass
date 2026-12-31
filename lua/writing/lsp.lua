-- Help while writing from a language server (Language Server Protocol 3.17), which is a program that is spoken with.
--
--   lsp.helper({ tools, server_name, program, call, folder, place, work, languages, patience_ms, most_memory_bytes, follow_files, found_more }) -> a helper.Helper
--     server_name: for people, in the reasons why something fails; nil: "The language server"
--     program: the server, which has to be shut in (linux.commands), as it reads texts of strangers and can do whatever it wants: else each open fails. It gets no network, and of the files only these:
--     folder: with the files that belong together; place: the same, for the server, which reads them itself. "read" is enough. work: where it runs, with its settings and what it notes: its HOME.
--       nil: it runs in `place`, and its HOME is the /tmp that it has for itself, so nothing of it stays
--     call: how it's started, with whatever else it's to be given. It's started with the first text, ends with the last one, and is started again for the next. One that ended by itself MOST_ENDS times within
--       ENDS_MS isn't started until that time is over
--     most_memory_bytes: commands.process_runner's limit; nil: none
--     follow_files(hear) -> stop: while it runs, hear(changes) is called with the files of the folder that others changed, by their names in it; hear(nil): nobody knows which. nil: it isn't told of any
--     found_more(): what is wrong may be something else now, though no text has changed; or the server ended, and the texts have to be opened again
--     languages: what the server calls the language of a file, by its extension without the dot. patience_ms: how long it may take to say what is wrong. A server that is asked says so when
--       nothing is; one that only says so by itself needn't (lua-language-server doesn't), so then nobody knows whether it still looks. Any other answer, and its start, may take that long, too
--
-- A text can be opened several times, as by several windows: it's one text then, with the content that it was last given. The OpenTexts from before that fail, and have to be opened again.
-- Nothing is told that is about another version of the text. A server that names the version of what it says is taken at its word. One that can be asked is asked (textDocument/diagnostic). Of one that does neither
-- (harper-ls) nobody knows which version it means, unless it has only ever seen one: so for each changed text whose problems are asked for, another one is started that sees nothing but that.
-- What the server can't do is nil in its OpenTexts. What it wants to change by itself, or to have shown, is refused. Why it refuses something isn't told in its words, as they can have the text in them.
local folders = require("folders.folder")
local followed_files = require("folders.file_watcher")
local helpers = require("writing.language_assistant")
local commands = require("commands.process_runner")
local json = require("web.json")
local lsp_texts = require("writing.lsp_texts")
local places_of = require("commands.path_capabilities")
local results = require("results")
local rpc = require("net.json_rpc_peer")
local schema = require("net.json_schema")
local words = require("commands.argument_list")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local FollowFiles = followed_files.WatchFiles
--: Options = { event_loop = results.EventLoop, server_name = Optional(String), program = commands.Program, call = words.Call, folder = folders.Folder, folder_capability = places_of.PathCapability, work = Optional(places_of.PathCapability), languages = Map(String, String), patience_ms = Number, most_memory_bytes = Optional(Number), follow_files = Optional(FollowFiles), on_refresh_needed = Optional(Function({}, {})) }
-- A server that runs. can: nil until it has said so
--: Server = { peer = rpc.JsonRpcPeer, stop = Function({}, {}) }
-- versions: the last one of each text that was ever open, as a text that is opened again must not have one that was there before. count_changes: how often any text was opened, changed or closed. is_versionless: whether it
-- has said something without a version. unfollow: ends follow_files
--: Session = { peer = rpc.JsonRpcPeer, stop = Function({}, {}), can = Fields, is_utf8 = Boolean, texts = Map(String, Text), versions = Map(String, Number), count_changes = Number, is_versionless = Boolean, stops = Set(Function({}, {})), unfollow = Optional(Function({}, {})) }
-- A text that the server has open. problems: what it said about this version; nil until it did. waiting: for that. look: ends the server that looks at this version alone. count_holds: how often it's open
--: Text = { uri = String, language = String, version = Number, content = String, problems = Optional(List(Json)), waiting = List(Function({ List(Json) }, {})), look = Optional(Function({}, {})), count_holds = Number }
-- One opening of a text. at_version: that of its newest OpenText; nil: it's closed
--: TextHold = { at_version = Optional(Number) }
--: Opened = Function({ Optional(Session), String }, {})
--: Spot = { uri = String, version = Optional(Number), range = Json, text = String }

local MOST_ENDS, ENDS_MS = 3, 60000
-- One that doesn't read what it's sent is given up once so many bytes wait.
local MOST_WAITING = 64 * 2 ^ 20
-- How much of a place is told with it (bytes).
local LONGEST_SEEN = 300
-- FileChangeType (3.17).
local CHANGE_TYPES = { new = 1, changed = 2, gone = 3 } --: is(CHANGE_TYPES, Map(String, Number))
local WATCHED = "workspace/didChangeWatchedFiles"

local fields_of, items_of, text_of, number_of = schema.fields_from_json, schema.items_from_json, schema.text_from_json, schema.number_from_json
local NOTHING = {} --: is(NOTHING, Fields)
local NULL = { discriminator = "null" } --: is(NULL, Json)
local function object(fields)
	--: is(fields, Fields)
	--: returns(Json)
	return { discriminator = "object", fields = fields }
end
local function list(items)
	--: is(items, List(Json))
	--: returns(Json)
	return { discriminator = "list", items = items }
end

local escaped, plain_uri = lsp_texts.escaped, lsp_texts.plain

-- The lines of the last text, as one text is often asked for many places.
local lined, lines_known = nil, {} --: is(lined, Optional(String)); is(lines_known, List(Number))
local function lines_of(text)
	--: is(text, String)
	--: returns(List(Number))
	if text ~= lined then lined, lines_known = text, lsp_texts.lines(text) end
	return lines_known
end
local function cut(text)
	--: is(text, String)
	--: returns(String)
	return #text > LONGEST_SEEN and text:sub(1, LONGEST_SEEN):gsub("[\192-\255][\128-\191]*$", "") or text
end
local function seen_at(content, from_byte, to_byte)
	--: is(content, String); is(from_byte, Number); is(to_byte, Number)
	--: returns(helpers.SeenPlace)
	local lines = lines_of(content)
	local line = lsp_texts.position_of(content, lines, from_byte, true)
	local starts = lines[line + 1] or 1
	return { line_number = line + 1, line_text = cut(content:match("^[^\r\n]*", starts) or ""), name_text = cut(content:sub(from_byte + 1, to_byte)) }
end

local function position_of(text, byte, is_utf8)
	--: is(text, String); is(byte, Number); is(is_utf8, Boolean)
	--: returns(Json)
	local line, character = lsp_texts.position_of(text, lines_of(text), byte, is_utf8)
	return object({ line = line, character = character })
end
local function byte_of(text, position, is_utf8)
	--: is(text, String); is(position, Optional(Json)); is(is_utf8, Boolean)
	--: returns(Number)
	local own = fields_of(position) or NOTHING
	return lsp_texts.byte_of(text, lines_of(text), number_of(own.line) or 0, number_of(own.character) or 0, is_utf8)
end

function M.helper(options)
	--: is(options, Options)
	--: returns(helpers.LanguageAssistant)
	local tools, server_name = options.event_loop, options.server_name or "The language server"
	local before = "file://" .. escaped((options.folder_capability.path:gsub("/$", ""))) .. "/"
	local function uri_of(name)
		--: is(name, String)
		--: returns(String)
		return before .. escaped(name)
	end
	-- nil for what isn't in the folder, such as the libraries of a language.
	local function name_of(uri)
		--: is(uri, String)
		--: returns(Optional(String))
		local whole, start = plain_uri(uri), plain_uri(before)
		return whole:sub(1, #start) == start and whole:sub(#start + 1) or nil
	end

	local session, opening, stop_opening, is_closed = nil, nil, nil, false
	--: is(session, Optional(Session)); is(opening, Optional(List(Opened))); is(stop_opening, Optional(Function({}, {})))
	-- When it ended by itself. wants_files: it asked to be told of changed files
	local ends, wants_files = {}, false
	--: is(ends, List(Number)); is(wants_files, Boolean)
	local function find_more()
		local found_more = options.on_refresh_needed
		if found_more and not is_closed then found_more() end
	end
	local function forget(own)
		--: is(own, Session)
		--: returns()
		local unfollow = own.unfollow
		own.unfollow = nil
		if unfollow then unfollow() end
		for stop in pairs(own.stops) do stop() end
		for _, text in pairs(own.texts) do
			local look = text.look
			if look then look() end
		end
	end
	local function lost(why)
		--: is(why, String)
		--: returns()
		local own, waiting = session, opening
		session, opening = nil, nil
		if own then forget(own) end
		for _, one in ipairs(waiting or {}) do one(nil, why) end
	end
	local function ended_itself(why)
		--: is(why, String)
		--: returns()
		local had_texts = session ~= nil
		ends[#ends + 1] = tools.now_ms()
		if #ends > MOST_ENDS then table.remove(ends, 1) end
		lost(why)
		if had_texts then find_more() end
	end
	-- Nobody has a text open, so it isn't needed.
	local function end_unused(own)
		--: is(own, Session)
		--: returns()
		if session ~= own or next(own.texts) ~= nil then return end
		session = nil
		forget(own)
		own.stop()
	end

	-- Starts a server. heard(method, params): it said something by itself. ended(why): once, unless it was stopped. ready(server, what it can do)
	local function launch(heard, ended, ready)
		--: is(heard, Function({ String, Fields }, {})); is(ended, Function({ String }, {})); is(ready, Function({ Server, Fields }, {}))
		--: returns(Function({}, {}))
		local program, given, is_over = options.program, {}, false
		--: is(given, List(places_of.PathCapability))
		for _, one in ipairs(options.call.path_capabilities) do given[#given + 1] = one end
		given[#given + 1] = options.folder_capability
		local work, memory_bytes = options.work, options.most_memory_bytes
		local peer, stop = nil, nil
		--: is(peer, Optional(rpc.JsonRpcPeer)); is(stop, Optional(Function({}, {})))
		local function finish(why)
			--: is(why, Optional(String))
			--: returns()
			if is_over then return end
			is_over = true
			local own_peer, own_stop = peer, stop
			if own_stop then own_stop() end
			if own_peer then own_peer.fail_pending_calls() end
			if why then ended(why) end
		end
		local function broken() finish(server_name .. " sent something invalid") end
		local push = lsp_texts.framed(function(message)
			local own_peer = peer
			if not own_peer or is_over then return end
			if not pcall(function() own_peer.handle_message(message) end) then broken() end
		end, broken)
		local run, why = program:run({ program = options.call.program, arguments = options.call.arguments, path_capabilities = given }, { process_working_directory = work or options.folder_capability, environment = { "HOME=" .. (work and work.path or "/tmp") }, accepts_input = true, allows_network = false, records_file_changes = nil,
			resource_limits = memory_bytes and { max_memory_bytes = memory_bytes, max_duration_seconds = nil } or nil }, {
			on_output = function(bytes) if not is_over then push(bytes) end end, on_stderr = nil, on_exit = function() finish(server_name .. " ended unexpectedly") end })
		if not run then
			tools.schedule(function() finish(server_name .. " can't be started" .. (why and ": " .. why or "")) end, tools.now_ms())
			return function() finish(nil) end
		end
		local own_run = run
		stop = function()
			own_run:finish_input()
			own_run:stop()
		end
		local root = before:gsub("/$", "")
		local new = rpc.create_peer(function(text)
			own_run:write(lsp_texts.frame(text))
			if own_run:get_buffered_byte_count() > MOST_WAITING then tools.schedule(function() finish(server_name .. " doesn't respond") end, tools.now_ms()) end
		end, heard, function(method, params)
			--: is(method, String); is(params, Fields)
			-- What it asks: nothing is set, and what it wants to be told of is taken note of.
			if method == "workspace/configuration" then
				local answers = {}
				--: is(answers, List(Json))
				for i in ipairs(items_of(params.items) or {}) do answers[i] = NULL end
				return list(answers)
			elseif method == "client/registerCapability" then
				for _, one in ipairs(items_of(params.registrations) or {}) do wants_files = wants_files or (fields_of(one) or NOTHING).method == WATCHED end
				return NULL
			elseif method == "client/unregisterCapability" or method == "window/workDoneProgress/create" or method == "window/showMessageRequest" then return NULL
			elseif method == "workspace/applyEdit" then return object({ applied = false })
			elseif method == "workspace/workspaceFolders" then return list({ object({ uri = root, name = "folder" }) }) end
			return nil
		end)
		peer = new
		local yes, markdown, has_begun = true, list({ "markdown", "plaintext" }), false
		new.call("initialize", { processId = NULL, clientInfo = object({ name = "pdog" }), rootUri = root, workspaceFolders = list({ object({ uri = root, name = "folder" }) }), capabilities = object({
			general = object({ positionEncodings = list({ "utf-8", "utf-16" }) }), workspace = object({ configuration = yes, workspaceFolders = yes, didChangeWatchedFiles = object({ dynamicRegistration = options.follow_files ~= nil }) }),
			textDocument = object({ publishDiagnostics = object({ versionSupport = yes }), diagnostic = object({}), hover = object({ contentFormat = markdown }), definition = object({}), references = object({}), rename = object({ prepareSupport = false }),
				completion = object({ completionItem = object({ snippetSupport = false, documentationFormat = markdown }) }), codeAction = object({ codeActionLiteralSupport = object({ codeActionKind = object({ valueSet = list({ "quickfix" }) }) }) }) }),
		}) }, function(result, failure)
			if is_over then return end
			local about = fields_of(result)
			if failure or not about then return finish(server_name .. " can't be started") end
			has_begun = true
			new.send_notification("initialized", {})
			ready({ peer = new, stop = function() finish(nil) end }, fields_of(about.capabilities) or NOTHING)
		end)
		tools.schedule(function() if not has_begun then finish(server_name .. " doesn't respond") end end, tools.now_ms() + options.patience_ms)
		return function() finish(nil) end
	end

	local function opened_in(peer, text, version)
		--: is(peer, rpc.JsonRpcPeer); is(text, Text); is(version, Number)
		--: returns()
		peer.send_notification("textDocument/didOpen", { textDocument = object({ uri = text.uri, languageId = text.language, version = version, text = text.content }) })
	end
	local function accept(text, version, problems)
		--: is(text, Text); is(version, Number); is(problems, List(Json))
		--: returns()
		if text.version ~= version then return end
		local was_known = text.problems ~= nil
		text.problems = problems
		local all = text.waiting
		text.waiting = {}
		for _, one in ipairs(all) do one(problems) end
		if was_known then find_more() end
	end
	-- Asks a server that has never seen another version of this text.
	local function look_at(own, text)
		--: is(own, Session); is(text, Text)
		--: returns()
		if text.look then return end
		local version, stop = text.version, nil
		--: is(stop, Optional(Function({}, {})))
		local function finish()
			--: returns()
			local own_stop = stop
			stop, text.look = nil, nil
			if own_stop then own_stop() end
		end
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
		tools.schedule(function() if text.look == finish then finish() end end, tools.now_ms() + options.patience_ms)
	end

	-- Others changed files of the folder.
	local function files_changed(own, changed)
		--: is(own, Session); is(changed, Optional(List(commands.ProcessFileChange)))
		--: returns()
		if session ~= own then return end
		if not changed then
			-- Nothing in the protocol says that, but one that starts anew reads everything.
			session = nil
			forget(own)
			own.stop()
			return find_more()
		end
		if wants_files then
			local all = {}
			--: is(all, List(Json))
			for i, one in ipairs(changed) do all[i] = object({ uri = uri_of(one.path), type = CHANGE_TYPES[one.change_type] or 2 }) end
			own.peer.send_notification(WATCHED, { changes = list(all) })
		-- clangd doesn't ask for files, but looks at them again when any text was saved (ClangdLSPServer::onDocumentDidSave).
		else for _, text in pairs(own.texts) do own.peer.send_notification("textDocument/didSave", { textDocument = object({ uri = text.uri }) }) end end
		find_more()
	end

	-- Gives how to wait no longer.
	local function connect(done)
		--: is(done, Opened)
		--: returns(Function({}, {}))
		if session then
			done(session, "")
			return function() end
		end
		local function leave()
			local all = opening
			for i, one in ipairs(all or {}) do if all and one == done then table.remove(all, i) break end end
			if not all or #all > 0 then return end
			opening = nil
			local stop = stop_opening
			if stop then stop() end
		end
		local waiting = opening
		if waiting then
			waiting[#waiting + 1] = done
			return leave
		end
		if #ends == MOST_ENDS and tools.now_ms() - (ends[1] or 0) < ENDS_MS then
			done(nil, server_name .. " keeps ending unexpectedly")
			return function() end
		end
		opening, wants_files = { done }, false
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
		end, ended_itself, function(server, can)
			local made = { peer = server.peer, stop = server.stop, can = can, is_utf8 = can.positionEncoding == "utf-8", texts = {}, versions = {}, count_changes = 0, is_versionless = false, stops = {}, unfollow = nil }
			--: is(made, Session)
			own, session = made, made
			local all, follow_files = opening, options.follow_files
			opening = nil
			if follow_files then made.unfollow = follow_files(function(changed) files_changed(made, changed) end) end
			for _, one in ipairs(all or {}) do one(made, "") end
			end_unused(made)
		end)
		return leave
	end

	-- As language_assistant.lua has it: the text has to be opened again.
	local function no_server()
		--: returns(results.Unavailable)
		return { discriminator = "not now", error_message = server_name .. " ended", retry_after_ms = nil }
	end
	-- What is asked, as a Running. A server that ended is asked nothing any more, and nobody else is.
	local function ask(own, method, params, told, next_)
		--: is(own, Session); is(method, String); is(params, Fields); is(told, results.ResultCallback(T)); is(next_, Function({ Json }, {}))
		--: returns(results.Operation)
		local is_over, id = false, nil
		--: is(id, Optional(Number))
		if session ~= own then return results.deliver_later(tools, told, no_server()) end
		id = own.peer.call(method, params, function(result, failure)
			if is_over then return end
			is_over = true
			if failure then
				-- -32801: the text changed; -32802: it has better things to do; -32002: it isn't ready yet (3.17, "Response Message").
				if failure.code == -32801 or failure.code == -32802 or failure.code == -32002 then return told({ discriminator = "not now", error_message = server_name .. " isn't ready yet", retry_after_ms = 500 }) end
				-- RequestFailed: nothing is wrong with the question, but there is no answer, such as while another file has a syntax error.
				if failure.code == -32803 then return told(results.failed(server_name .. " can't answer this now")) end
				return told(results.failed(("%s reported error %d"):format(server_name, failure.code)))
			end
			if result == nil then return told(no_server()) end
			next_(result)
		end)
		tools.schedule(function()
			local number = id
			if is_over or not number then return end
			is_over = true
			own.peer.forget_call(number)
			own.peer.send_notification("$/cancelRequest", { id = number })
			told({ discriminator = "not now", error_message = server_name .. " doesn't respond", retry_after_ms = options.patience_ms })
		end, tools.now_ms() + options.patience_ms)
		return { cancel = function()
			local number = id
			if is_over or not number then return end
			is_over = true
			own.peer.forget_call(number)
			own.peer.send_notification("$/cancelRequest", { id = number })
			tools.schedule(function() told({ discriminator = "stopped" }) end, tools.now_ms())
		end }
	end

	-- The content of files that places are in: what is open, or what is in the folder.
	local function read_files(own, uris, steps, fail, next_)
		--: is(own, Session); is(uris, List(String)); is(steps, results.OperationSequence); is(fail, Function({ results.ErrorResult }, {})); is(next_, Function({ Map(String, String) }, {}))
		--: returns()
		local contents, left, seen = {}, {}, {}
		--: is(contents, Map(String, String)); is(left, List(String)); is(seen, Set(String))
		for _, uri in ipairs(uris) do
			local open = own.texts[plain_uri(uri)]
			if open then contents[uri] = open.content elseif not seen[uri] and name_of(uri) then left[#left + 1] = uri end
			seen[uri] = true
		end
		local function go()
			--: returns()
			local uri = table.remove(left)
			if not uri then return next_(contents) end
			local names = {}
			--: is(names, List(String))
			for name in (name_of(uri) or ""):gmatch("[^/]+") do names[#names + 1] = name end
			local function find(at, i)
				--: is(at, folders.Folder); is(i, Number)
				--: returns()
				steps.set_current_operation(folders.get_entry_by_name(at, names[i] or "", function(found)
					if found.discriminator ~= "done" then return fail(found) end
					local entry = found.value
					if entry.discriminator == "folder" then return find(entry, i + 1) end
					if entry.discriminator ~= "file" then return fail(results.failed((names[i] or "") .. " isn't a file")) end
					steps.set_current_operation(entry.file.read(function(content)
						if content.discriminator ~= "done" then return fail(content) end
						contents[uri] = content.value
						go()
					end))
				end))
			end
			find(options.folder, 1)
		end
		go()
	end

	-- count: own.count_changes when it was asked. The places are only right for the texts as they were then.
	local function changes_of(own, spots, count, steps, fail, next_)
		--: is(own, Session); is(spots, List(Spot)); is(count, Number); is(steps, results.OperationSequence); is(fail, Function({ results.ErrorResult }, {})); is(next_, Function({ List(helpers.TextChange), Map(String, String) }, {}))
		--: returns()
		local uris, is_other = {}, own.count_changes ~= count
		--: is(uris, List(String))
		for i, one in ipairs(spots) do
			uris[i] = one.uri
			local open = own.texts[plain_uri(one.uri)]
			is_other = is_other or one.version ~= nil and open ~= nil and one.version ~= open.version
		end
		local function changed() fail({ discriminator = "not now", error_message = "a text was changed while the server answered", retry_after_ms = 0 }) end
		if is_other then return changed() end
		read_files(own, uris, steps, fail, function(contents)
			if own.count_changes ~= count then return changed() end
			local changes = {}
			--: is(changes, List(helpers.TextChange))
			for _, one in ipairs(spots) do
				local content, name, range = contents[one.uri], name_of(one.uri), fields_of(one.range) or NOTHING
				if content and name then
					local from_byte = byte_of(content, range.start, own.is_utf8)
					changes[#changes + 1] = { name = name, from_byte = from_byte, to_byte = math.max(from_byte, byte_of(content, range["end"], own.is_utf8)), text = one.text }
				end
			end
			local by_name = {}
			--: is(by_name, Map(String, String))
			for uri, content in pairs(contents) do by_name[name_of(uri) or ""] = content end
			next_(changes, by_name)
		end)
	end

	-- All texts of a WorkspaceEdit; nil if it also makes, renames or removes files.
	local function spots_of(value)
		--: is(value, Optional(Json))
		--: returns(Optional(List(Spot)))
		local edit, spots = fields_of(value) or NOTHING, {}
		--: is(spots, List(Spot))
		local function add(uri, version, edits)
			--: is(uri, String); is(version, Optional(Number)); is(edits, Optional(Json))
			--: returns()
			for _, one in ipairs(items_of(edits) or {}) do
				local own = fields_of(one) or NOTHING
				spots[#spots + 1] = { uri = uri, version = version, range = own.range or NULL, text = text_of(own.newText) or "" }
			end
		end
		local changes, listed = fields_of(edit.changes) or NOTHING, items_of(edit.documentChanges)
		if listed then
			for _, one in ipairs(listed) do
				local own = fields_of(one) or NOTHING
				if own.kind ~= nil then return nil end
				local about = fields_of(own.textDocument) or NOTHING
				add(text_of(about.uri) or "", number_of(about.version), own.edits)
			end
		else for _, uri in ipairs(schema.list_sorted_names(changes)) do add(uri, nil, changes[uri]) end end
		return spots
	end

	-- What is said about something, in all the ways in which it's written.
	local function said_in(value)
		--: is(value, Optional(Json))
		--: returns(String)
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

	-- From now on, the text has this content.
	local function put(own, text, new)
		--: is(own, Session); is(text, Text); is(new, String)
		--: returns()
		text.content, text.version, text.problems = new, text.version + 1, nil
		local waiting, look = text.waiting, text.look
		text.waiting, own.versions[plain_uri(text.uri)], own.count_changes = {}, text.version, own.count_changes + 1
		if look then look() end
		own.peer.send_notification("textDocument/didChange", { textDocument = object({ uri = text.uri, version = text.version }), contentChanges = list({ object({ text = new }) }) })
		for _, one in ipairs(waiting) do one({}) end
	end
	local function release(own, text, hold)
		--: is(own, Session); is(text, Text); is(hold, TextHold)
		--: returns()
		local key = plain_uri(text.uri)
		if not hold.at_version or session ~= own or own.texts[key] ~= text then return end
		hold.at_version, text.count_holds = nil, text.count_holds - 1
		if text.count_holds > 0 then return end
		local waiting, look = text.waiting, text.look
		own.texts[key], text.waiting, own.count_changes = nil, {}, own.count_changes + 1
		if look then look() end
		for _, one in ipairs(waiting) do one({}) end
		own.peer.send_notification("textDocument/didClose", { textDocument = object({ uri = text.uri }) })
		end_unused(own)
	end

	local function text_of_session(own, name, text, hold)
		--: is(own, Session); is(name, String); is(text, Text); is(hold, TextHold)
		--: returns(helpers.OpenText)
		local uri, content, version = text.uri, text.content, text.version
		hold.at_version = version
		local document = object({ uri = uri })
		local function is_current()
			--: returns(Boolean)
			return session == own and own.texts[plain_uri(uri)] == text and text.version == version
		end
		local function trouble()
			--: returns(results.ErrorResult)
			if session ~= own then return no_server() end
			return results.failed("this text was changed or closed since")
		end
		-- As ask, but an answer that comes after this text has changed is one about another. next(the answer, own.count_changes when it was asked)
		local function ask_now(method, params, told, next_)
			--: is(method, String); is(params, Fields); is(told, results.ResultCallback(T)); is(next_, Function({ Json, Number }, {}))
			--: returns(results.Operation)
			if not is_current() then return results.deliver_later(tools, told, trouble()) end
			local count = own.count_changes
			return ask(own, method, params, told, function(answer)
				if not is_current() then return told(trouble()) end
				next_(answer, count)
			end)
		end
		local function where(at_byte)
			--: is(at_byte, Number)
			--: returns(Json, Json)
			return object({ uri = uri }), position_of(content, at_byte, own.is_utf8)
		end
		local function has(what)
			--: is(what, String)
			--: returns(Boolean)
			return own.can[what] ~= nil and own.can[what] ~= false and not (type(own.can[what]) == "table" and fields_of(own.can[what]) == nil)
		end

		local function places(method, more)
			--: is(method, String); is(more, Fields)
			--: returns(Function({ Number, results.ResultCallback(List(helpers.TextPlace)) }, { results.Operation }))
			return function(at_byte, told)
				--: is(at_byte, Number); is(told, results.ResultCallback(List(helpers.TextPlace)))
				local steps = results.create_operation_sequence()
				local params = { textDocument = document, position = position_of(content, at_byte, own.is_utf8) }
				--: is(params, Fields)
				for key, value in pairs(more) do params[key] = value end
				steps.set_current_operation(ask_now(method, params, told, function(result, count)
					local spots, found, is_outside = {}, items_of(result) or { result }, false
					--: is(spots, List(Spot))
					for _, one in ipairs(found) do
						local at = fields_of(one) or NOTHING
						-- A LocationLink has other names.
						local target = text_of(at.uri) or text_of(at.targetUri)
						if target and name_of(target) then spots[#spots + 1] = { uri = target, version = nil, range = at.range or at.targetSelectionRange or NULL, text = "" }
						elseif target then is_outside = true end
					end
					if is_outside and #spots == 0 then return told(results.failed("Only found outside this folder")) end
					changes_of(own, spots, count, steps, told, function(changes, by_name)
						local all, seen = {}, {}
						--: is(all, List(helpers.TextPlace)); is(seen, Set(String))
						for _, one in ipairs(changes) do
							local key = one.name .. "\0" .. one.from_byte
							if not seen[key] then
								seen[key] = true
								local text_there = by_name[one.name]
								all[#all + 1] = { name = one.name, from_byte = one.from_byte, to_byte = one.to_byte, source_excerpt = text_there and seen_at(text_there, one.from_byte, one.to_byte) }
							end
						end
						table.sort(all, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.from_byte < b.from_byte end)
						told(results.success(all))
					end)
				end))
				return steps.operation
			end
		end

		local function problem_of(value)
			--: is(value, Json)
			--: returns(helpers.Problem)
			local said = fields_of(value) or NOTHING
			local range = fields_of(said.range) or NOTHING
			local severity = number_of(said.severity) or 1
			local problem = { from_byte = byte_of(content, range.start, own.is_utf8), to_byte = byte_of(content, range["end"], own.is_utf8), diagnostic_severity = severity == 1 and "mistake" or severity == 2 and "doubt" or "hint", message = text_of(said.message) or "", list_fixes = function(told)
				--: is(told, results.ResultCallback(List(helpers.Fix)))
				if not is_current() then return results.deliver_later(tools, told, trouble()) end
				local none = {}
				--: is(none, List(helpers.Fix))
				if not has("codeActionProvider") then return results.deliver_later(tools, told, results.success(none)) end
				local steps = results.create_operation_sequence()
				steps.set_current_operation(ask_now("textDocument/codeAction", { textDocument = document, range = said.range or NULL, context = object({ diagnostics = list({ value }), only = list({ "quickfix" }) }) }, told, function(result, count)
					local all, left = {}, items_of(result) or {}
					--: is(all, List(helpers.Fix))
					local function go(i)
						--: is(i, Number)
						--: returns()
						local one = left[i]
						if one == nil then return told(results.success(all)) end
						local action = fields_of(one) or NOTHING
						local spots = action.edit ~= nil and spots_of(action.edit)
						-- What the server would do by itself, such as adding a word to its own dictionary, isn't a change of the text.
						if not spots or #spots == 0 then return go(i + 1) end
						changes_of(own, spots, count, steps, told, function(changes)
							all[#all + 1] = { title = text_of(action.title) or "", changes = changes }
							go(i + 1)
						end)
					end
					go(1)
				end))
				return steps.operation
			end }
			--: is(problem, helpers.Problem)
			return problem
		end

		local function list_problems(told)
			--: is(told, results.ResultCallback(List(helpers.Problem)))
			--: returns(results.Operation)
			if not is_current() then return results.deliver_later(tools, told, trouble()) end
			local function tell(problems)
				--: is(problems, List(Json))
				--: returns()
				local all = {}
				--: is(all, List(helpers.Problem))
				for i, one in ipairs(problems) do all[i] = problem_of(one) end
				table.sort(all, function(a, b) if a.from_byte ~= b.from_byte then return a.from_byte < b.from_byte end return a.to_byte < b.to_byte end)
				told(results.success(all))
			end
			if has("diagnosticProvider") then return ask_now("textDocument/diagnostic", { textDocument = document }, told, function(result) tell(items_of((fields_of(result) or NOTHING).items) or {}) end) end
			local is_over = false
			local function finish(result)
				--: is(result, results.ErrorResult)
				--: returns()
				if is_over then return end
				is_over = true
				told(result)
			end
			local known = text.problems
			local function stop() finish(no_server()) end
			local function hear(problems)
				--: is(problems, List(Json))
				--: returns()
				if is_over then return end
				own.stops[stop] = nil
				if not is_current() then return finish(trouble()) end
				is_over = true
				tell(problems)
			end
			if known then tools.schedule(function() hear(known) end, tools.now_ms())
			else
				own.stops[stop] = true
				text.waiting[#text.waiting + 1] = hear
				if own.is_versionless and version ~= 1 then look_at(own, text) end
				-- It says so by itself when it has looked, and never that it won't.
				tools.schedule(function()
					own.stops[stop] = nil
					finish({ discriminator = "not now", error_message = server_name .. " is still checking", retry_after_ms = 500 })
				end, tools.now_ms() + options.patience_ms)
			end
			return { cancel = function() tools.schedule(function() finish({ discriminator = "stopped" }) end, tools.now_ms()) end }
		end

		local result = { name = name, content = content, list_problems = list_problems, change = function(new, told)
			--: is(new, String); is(told, results.ResultCallback(helpers.OpenText))
			if not is_current() then
				-- Another opening changed it, so whoever has this one opens it again.
				if hold.at_version == version then release(own, text, hold) end
				return results.deliver_later(tools, told, trouble())
			end
			put(own, text, new)
			return results.deliver_later(tools, told, results.success(text_of_session(own, name, text, hold)))
		end, close = function(told)
			if hold.at_version == version then release(own, text, hold) end
			return results.deliver_later(tools, told, results.success_without_value)
		end, complete = has("completionProvider") and function(at_byte, told)
			--: is(at_byte, Number); is(told, results.ResultCallback(List(helpers.Completion)))
			local own_document, position = where(at_byte)
			return ask_now("textDocument/completion", { textDocument = own_document, position = position }, told, function(answer)
				local all, found = {}, {}
				--: is(all, List(helpers.Completion)); is(found, List(Json))
				for i, one in ipairs(items_of(answer) or items_of((fields_of(answer) or NOTHING).items) or {}) do found[i] = one end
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
				told(results.success(all))
			end)
		end or nil, find_definitions = has("definitionProvider") and places("textDocument/definition", {}) or nil, find_uses = has("referencesProvider") and places("textDocument/references", { context = object({ includeDeclaration = true }) }) or nil,
		explain = has("hoverProvider") and function(at_byte, told)
			--: is(at_byte, Number); is(told, results.ResultCallback(String))
			local own_document, position = where(at_byte)
			return ask_now("textDocument/hover", { textDocument = own_document, position = position }, told, function(answer) told(results.success(said_in((fields_of(answer) or NOTHING).contents))) end)
		end or nil, rename = has("renameProvider") and function(renaming, told)
			--: is(renaming, helpers.Renaming); is(told, results.ResultCallback(List(helpers.TextChange)))
			local steps = results.create_operation_sequence()
			local own_document, position = where(renaming.at_byte)
			steps.set_current_operation(ask_now("textDocument/rename", { textDocument = own_document, position = position, newName = renaming.new_name }, told, function(answer, count)
				local spots = spots_of(answer)
				if not spots then return told(results.failed("files would have to be renamed for this, too")) end
				if #spots == 0 then return told(results.failed("there is nothing to rename here")) end
				changes_of(own, spots, count, steps, told, function(changes)
					if #changes < #spots then return told(results.failed("something would have to change outside of the folder")) end
					told(results.success(changes))
				end)
			end))
			return steps.operation
		end or nil }
		--: is(result, helpers.OpenText)
		return result
	end

	return { open = function(new, told)
		--: is(new, helpers.NewText); is(told, results.ResultCallback(helpers.OpenText))
		if is_closed then return results.deliver_later(tools, told, results.failed("it's closed")) end
		if not options.program.is_sandboxed then return results.deliver_later(tools, told, results.failed("a language server has to be shut in")) end
		local is_over, leave = false, nil
		--: is(leave, Optional(Function({}, {})))
		local function finish(result)
			--: is(result, results.Result(helpers.OpenText))
			--: returns()
			if is_over then return end
			is_over = true
			told(result)
		end
		tools.schedule(function()
			if is_over then return end
			leave = connect(function(own, why)
				if is_over then return end
				if not own then return finish({ discriminator = "not now", error_message = why, retry_after_ms = nil }) end
				local uri = uri_of(new.name)
				local key, hold = plain_uri(uri), { at_version = nil }
				--: is(hold, TextHold)
				local known = own.texts[key]
				if known then
					known.count_holds = known.count_holds + 1
					if known.content ~= new.content then put(own, known, new.content) end
					return finish(results.success(text_of_session(own, new.name, known, hold)))
				end
				local version = (own.versions[key] or 0) + 1
				local text = { uri = uri, language = options.languages[new.name:match("%.([^./]+)$") or ""] or "plaintext", version = version, content = new.content, problems = nil, waiting = {}, look = nil, count_holds = 1 }
				--: is(text, Text)
				own.texts[key], own.versions[key], own.count_changes = text, version, own.count_changes + 1
				opened_in(own.peer, text, version)
				finish(results.success(text_of_session(own, new.name, text, hold)))
			end)
		end, tools.now_ms())
		return { cancel = function()
			tools.schedule(function()
				if is_over then return end
				finish({ discriminator = "stopped" })
				if leave then leave() end
			end, tools.now_ms())
		end }
	end, close = function(told)
		is_closed = true
		-- Without "shutdown": some servers take that only without the empty parameters that net.json_rpc_peer sends. Its input ends, and that ends it, too.
		local own, stop = session, stop_opening
		if stop then stop() end
		lost("it's closed")
		if own then own.stop() end
		return results.deliver_later(tools, told, results.success_without_value)
	end }
end

return M

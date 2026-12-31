-- A language server (Language Server Protocol 3.17) for any Helper: what an editor of others speaks with. lsp.lua is the other side.
--
--   language_server.serve(tools, helper, folder, options) -> hear(bytes): what the editor sends
--     helper: a helper.Helper of a folder. folder: its path, for an editor that doesn't say which one it has open. options:
--       send_bytes(bytes): to the editor
--       files_changed(names): the editor says that files of the folder were changed, added or removed; also a folder with all that was in it
--       read_unopened(name, told): what the Helper takes for the content of a file that isn't open, as places in it are lines for an editor
--       editor_left(is_good, why): once, when the editor is done with the server. is_good: it said so before ("shutdown"). why: what went wrong, if something did
--
-- What counts of a file that is open is what the editor sends. After every change, and after every file that changed in the folder, the problems of all open texts are asked for anew, those of the
-- changed one first, and told with the version that they are about. A Helper tells nothing of files that aren't open, so neither does this.
-- A question about a text that changes before it's answered is refused (ContentModified), as its places would be others.
-- Files outside of the folder have no answers.
local helpers = require("writing.language_assistant")
local json = require("web.json")
local lsp_texts = require("writing.lsp_texts")
local results = require("results")
local rpc = require("net.json_rpc_peer")
local schema = require("net.json_schema")
local utf8 = require("unicode.utf8")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Running = results.Operation
--: LanguageServing = { files_changed = Function({ List(String) }, {}), read_unopened = Function({ String, results.ResultCallback(results.Content(String)) }, { Running }), send_bytes = Function({ String }, {}), editor_left = Function({ Boolean, Optional(String) }, {}) }
-- A text as lines. line_starts: of lsp_texts.lines. is_unreadable: it can't be read
--: Lined = { whole_text = String, line_starts = List(Number), is_unreadable = Optional(Boolean) }
-- A file that is open, or was until now. wanted_text: what the editor has; nil once it's closed. editor_uri, told_version: as the editor says them. helper_text: what the Helper has;
-- is_changing: it's about to have another one. is_refused: the Helper doesn't take it. once_followed: called when the Helper has what is wanted, or never will
--: EditorText = { edited_name = String, editor_uri = String, told_version = Optional(Number), wanted_text = Optional(Lined), helper_text = Optional(helpers.OpenText), is_changing = Boolean, is_refused = Boolean, once_followed = List(Function({}, {})), problem_search = Optional(Running) }

-- "Response Message" and "Error Codes"
local INVALID_REQUEST, NOT_READY, FAILED, CHANGED, CANCELLED = -32600, -32002, -32803, -32801, -32800
-- What to wait before the Helper is asked again if it doesn't say so itself.
local AGAIN_MS = 1000

local fields_of, items_of, text_of, number_of = schema.fields_from_json, schema.items_from_json, schema.text_from_json, schema.number_from_json
local NOTHING = {} --: is(NOTHING, Fields)
local NULL = { discriminator = "null" } --: is(NULL, Json)
local SEVERITIES = { mistake = 1, doubt = 2, hint = 4 }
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

-- JSON only has valid UTF-8, and a file can have anything.
local function valid(text)
	--: is(text, String)
	--: returns(String)
	if json.is_utf8(text) then return text end
	local parts = {} --: is(parts, List(String))
	for i, code in ipairs((utf8.decode_lossy(text))) do parts[i] = utf8.encode_code_point(code) end
	return table.concat(parts)
end
local function lined(content)
	--: is(content, String)
	--: returns(Lined)
	return { whole_text = content, line_starts = lsp_texts.lines(content), is_unreadable = nil }
end

function M.serve(tools, helper, folder, options)
	--: is(tools, results.EventLoop); is(helper, helpers.LanguageAssistant); is(folder, String); is(options, LanguageServing)
	--: returns(Function({ String }, {}))
	local root = "file://" .. lsp_texts.escaped((folder:gsub("/$", ""))) .. "/"
	-- "new": before "initialize"; "ready"; "done": after "shutdown"; "over": after "exit"
	local state, is_utf8, has_markdown, can_watch = "new", false, true, false
	--: is(state, OneOf("new", "ready", "done", "over"))
	local all = {} --: is(all, Map(String, EditorText))
	local asked = {} --: is(asked, Map(Json, Running))
	local latest = nil --: is(latest, Optional(String))
	local peer = nil --: is(peer, Optional(rpc.JsonRpcPeer))
	local function note(method, params)
		--: is(method, String); is(params, Fields)
		--: returns()
		local own = peer
		if own and state ~= "over" then own.send_notification(method, params) end
	end

	local function name_of(uri)
		--: is(uri, String)
		--: returns(Optional(String))
		local whole, start = lsp_texts.plain(uri), lsp_texts.plain(root)
		return whole:sub(1, #start) == start and #whole > #start and whole:sub(#start + 1) or nil
	end
	local function uri_of(name)
		--: is(name, String)
		--: returns(String)
		local own = all[name]
		return own and own.wanted_text and own.editor_uri or root .. lsp_texts.escaped(name)
	end
	local function range_of(text, from_byte, to_byte)
		--: is(text, Lined); is(from_byte, Number); is(to_byte, Number)
		--: returns(Json)
		local function position(byte)
			--: is(byte, Number)
			--: returns(Json)
			local line, character = lsp_texts.position_of(text.whole_text, text.line_starts, byte, is_utf8)
			return object({ line = line, character = character })
		end
		return object({ start = position(from_byte), ["end"] = position(to_byte) })
	end
	local function byte_at(text, position)
		--: is(text, Lined); is(position, Optional(Json))
		--: returns(Number)
		local own = fields_of(position) or NOTHING
		return lsp_texts.byte_of(text.whole_text, text.line_starts, number_of(own.line) or 0, number_of(own.character) or 0, is_utf8)
	end

	-- Places as Locations. steps: what this belongs to. next_(locations): in the same order; nil for a file that can't be read
	local function locate(places, steps, next_)
		--: is(places, List(helpers.TextPlace)); is(steps, results.OperationSequence); is(next_, Function({ List(Json) }, {}))
		--: returns()
		local texts, out = {}, {}
		--: is(texts, Map(String, Lined)); is(out, List(Json))
		local function go(i)
			--: is(i, Number)
			--: returns()
			local one = places[i]
			if one == nil then return next_(out) end
			local open = all[one.name]
			local text = open and open.wanted_text or texts[one.name]
			if text == nil then
				return steps.set_current_operation(options.read_unopened(one.name, function(result)
					texts[one.name] = result.discriminator == "done" and lined(result.value) or { whole_text = "", line_starts = {}, is_unreadable = true }
					if steps.is_canceled() then return next_(out) end
					go(i)
				end))
			end
			if text.is_unreadable ~= true then out[#out + 1] = object({ uri = uri_of(one.name), range = range_of(text, one.from_byte, one.to_byte) }) end
			go(i + 1)
		end
		go(1)
	end

	-- Problems --------------------------------------------------------------------------------
	local look
	local function publish(own, problems, locations)
		--: is(own, EditorText); is(problems, List(helpers.Problem)); is(locations, List(Json))
		--: returns()
		local text = own.wanted_text
		if not text then return end
		local out, at = {}, 0
		--: is(out, List(Json))
		for i, one in ipairs(problems) do
			local related = {} --: is(related, List(Json))
			for _, place in ipairs(one.related_places or {}) do
				at = at + 1
				related[#related + 1] = object({ location = locations[at] or NULL, message = valid(place.how_related) })
			end
			local fields = { range = range_of(text, one.from_byte, one.to_byte), severity = SEVERITIES[one.diagnostic_severity], message = valid(one.message) } --: is(fields, Fields)
			if #related > 0 then fields.relatedInformation = list(related) end
			out[i] = object(fields)
		end
		note("textDocument/publishDiagnostics", { uri = own.editor_uri, version = own.told_version, diagnostics = list(out) })
	end
	function look(own)
		--: is(own, EditorText)
		--: returns()
		local before, text, wanted = own.problem_search, own.helper_text, own.wanted_text
		own.problem_search = nil
		if before then before.cancel() end
		if not text or not wanted or text.content ~= wanted.whole_text or own.is_changing then return end
		local steps = results.create_operation_sequence()
		own.problem_search = steps.operation
		local function is_current() return own.problem_search == steps.operation and own.wanted_text == wanted end
		steps.set_current_operation(text.list_problems(function(result)
			if not is_current() then return end
			if result.discriminator == "not now" then
				tools.schedule(function() if is_current() then look(own) end end, tools.now_ms() + (result.retry_after_ms or AGAIN_MS))
				return
			end
			if result.discriminator ~= "done" then return end
			local places = {} --: is(places, List(helpers.TextPlace))
			for _, one in ipairs(result.value) do for _, place in ipairs(one.related_places or {}) do places[#places + 1] = place.related_place end end
			local problems = result.value
			locate(places, steps, function(locations) if is_current() and #locations == #places then publish(own, problems, locations) end end)
		end))
	end
	local function look_at_all()
		local names = {} --: is(names, List(String))
		for name in pairs(all) do names[#names + 1] = name end
		table.sort(names, function(a, b)
			if (a == latest) ~= (b == latest) then return a == latest end
			return a < b
		end)
		for _, name in ipairs(names) do
			local own = all[name]
			if own then look(own) end
		end
	end

	-- What the Helper has ---------------------------------------------------------------------
	-- Brings the Helper to what the editor has: one step at a time, as each needs the OpenText of the one before. Versions that are out of date by then are left out.
	-- has_changed: whether it has another text than before, on which those of others can depend.
	local function follow(own, has_changed)
		--: is(own, EditorText); is(has_changed, Boolean)
		--: returns()
		if own.is_changing then return end
		local text, wanted = own.helper_text, own.wanted_text
		local took = function(result)
			own.is_changing = false
			if result.discriminator == "done" then
				own.helper_text = result.value
				return follow(own, true)
			end
			-- It's gone, or never was.
			own.helper_text = nil
			if result.discriminator == "failed" and not text then
				own.is_refused = true
				return follow(own, false)
			end
			tools.schedule(function() follow(own, true) end, tools.now_ms() + (result.discriminator == "not now" and result.retry_after_ms or AGAIN_MS))
		end --: is(took, results.ResultCallback(helpers.OpenText))
		if wanted and not own.is_refused and (not text or text.content ~= wanted.whole_text) then
			own.is_changing = true
			if text then text.change(wanted.whole_text, took) else helper.open({ name = own.edited_name, content = wanted.whole_text }, took) end
			return
		elseif not wanted and text then
			own.is_changing, own.helper_text = true, nil
			text.close(function()
				own.is_changing = false
				follow(own, true)
			end)
			return
		end
		if not wanted then all[own.edited_name] = nil end
		local waiting = own.once_followed
		own.once_followed = {}
		for _, one in ipairs(waiting) do one() end
		if has_changed then look_at_all() end
	end

	local function opened(params)
		--: is(params, Fields)
		--: returns()
		local about = fields_of(params.textDocument) or NOTHING
		local uri = text_of(about.uri) or ""
		local name = name_of(uri)
		if not name then return end
		local own = all[name] or { edited_name = name, editor_uri = uri, told_version = nil, wanted_text = nil, helper_text = nil, is_changing = false, is_refused = false, once_followed = {}, problem_search = nil }
		--: is(own, EditorText)
		own.editor_uri, own.told_version, own.wanted_text, own.is_refused = uri, number_of(about.version), lined(text_of(about.text) or ""), false
		all[name], latest = own, name
		follow(own, true)
	end
	local function open_one(params)
		--: is(params, Fields)
		--: returns(Optional(EditorText))
		local own = all[name_of(text_of((fields_of(params.textDocument) or NOTHING).uri) or "") or ""]
		return own and own.wanted_text and own or nil
	end
	local function changed(params)
		--: is(params, Fields)
		--: returns()
		local own = open_one(params)
		if not own then return end
		for _, one in ipairs(items_of(params.contentChanges) or {}) do
			local change, text = fields_of(one) or NOTHING, own.wanted_text
			local new, range = text_of(change.text) or "", fields_of(change.range)
			if text and range then
				-- Each is about the text after the one before it.
				local from, to = byte_at(text, range.start), byte_at(text, range["end"])
				own.wanted_text = lined(text.whole_text:sub(1, from) .. new .. text.whole_text:sub(math.max(from, to) + 1))
			else own.wanted_text = lined(new) end
		end
		own.told_version, latest = number_of((fields_of(params.textDocument) or NOTHING).version), own.edited_name
		-- Also if it's what it was before, as the version is another one.
		follow(own, true)
	end
	local function closed(params)
		--: is(params, Fields)
		--: returns()
		local own = open_one(params)
		if not own then return end
		own.wanted_text, own.told_version = nil, nil
		local looking = own.problem_search
		own.problem_search = nil
		if looking then looking.cancel() end
		note("textDocument/publishDiagnostics", { uri = own.editor_uri, diagnostics = list({}) })
		follow(own, false)
	end
	-- An editor can send one message for each of hundreds of files, so they are told together: once all is read that came, or before the next question.
	local changed_names = {} --: is(changed_names, List(String))
	local function tell_changes()
		local names = changed_names
		if #names == 0 or state == "over" then return end
		changed_names = {}
		options.files_changed(names)
		look_at_all()
	end
	local function files_changed(params)
		--: is(params, Fields)
		--: returns()
		local is_first = #changed_names == 0
		for _, one in ipairs(items_of(params.changes) or {}) do changed_names[#changed_names + 1] = name_of(text_of((fields_of(one) or NOTHING).uri) or "") end
		if is_first and #changed_names > 0 then tools.schedule(tell_changes, tools.now_ms()) end
	end

	-- Questions -------------------------------------------------------------------------------
	-- Asks the Helper about a place once it has the text as the editor has it now. next_(text, at_byte, steps): asks. give(answer), fail(trouble): what came of it, of which only the first counts
	local function ask(question, next_)
		--: is(question, rpc.DeferredRequest); is(next_, Function({ helpers.OpenText, Number, results.OperationSequence, Function({ Json }, {}), Function({ results.ErrorResult }, {}) }, {}))
		--: returns()
		local own = open_one(question.params)
		local wanted = own and own.wanted_text
		if not own or not wanted then return question.send_result(NULL) end
		tell_changes()
		local at_byte, steps, is_over = byte_at(wanted, question.params.position), results.create_operation_sequence(), false
		local id = question.id
		local function finish(reply)
			--: is(reply, Function({}, {}))
			--: returns()
			if is_over then return end
			is_over, asked[id] = true, nil
			if own.wanted_text ~= wanted then return question.send_error(CHANGED, "the text was changed") end
			reply()
		end
		asked[id] = { cancel = function()
			if is_over then return end
			is_over, asked[id] = true, nil
			steps.operation.cancel()
			question.send_error(CANCELLED, "it was cancelled")
		end }
		own.once_followed[#own.once_followed + 1] = function()
			local text = own.helper_text
			if is_over then return end
			if own.wanted_text ~= wanted or not text then return finish(function() question.send_result(NULL) end) end
			next_(text, at_byte, steps, function(answer) finish(function() question.send_result(answer) end) end, function(trouble)
				finish(function() question.send_error(FAILED, valid(results.error_message_from_result(trouble))) end)
			end)
		end
		follow(own, false)
	end

	local QUESTIONS = { ["textDocument/hover"] = function(question)
		ask(question, function(text, at_byte, steps, give, fail)
			if not text.explain then return give(NULL) end
			steps.set_current_operation(text.explain(at_byte, function(result)
				if result.discriminator ~= "done" then return fail(result) end
				if result.value == "" then return give(NULL) end
				give(object({ contents = object({ kind = has_markdown and "markdown" or "plaintext", value = valid(result.value) }) }))
			end))
		end)
	end, ["textDocument/definition"] = function(question)
		ask(question, function(text, at_byte, steps, give, fail)
			if not text.find_definitions then return give(NULL) end
			steps.set_current_operation(text.find_definitions(at_byte, function(result)
				if result.discriminator ~= "done" then return fail(result) end
				locate(result.value, steps, function(locations) give(#locations > 0 and list(locations) or NULL) end)
			end))
		end)
	end, ["textDocument/references"] = function(question)
		local wants_definition = (fields_of(question.params.context) or NOTHING).includeDeclaration ~= false
		ask(question, function(text, at_byte, steps, give, fail)
			local find_uses, find_definitions = text.find_uses, text.find_definitions
			if not find_uses then return give(NULL) end
			local function tell(places)
				--: is(places, List(helpers.TextPlace))
				--: returns()
				locate(places, steps, function(locations) give(#locations > 0 and list(locations) or NULL) end)
			end
			steps.set_current_operation(find_uses(at_byte, function(result)
				if result.discriminator ~= "done" then return fail(result) end
				if wants_definition or not find_definitions then return tell(result.value) end
				local uses = result.value
				steps.set_current_operation(find_definitions(at_byte, function(found)
					if found.discriminator ~= "done" then return fail(found) end
					local is_there, others = {}, {}
					--: is(is_there, Set(String)); is(others, List(helpers.TextPlace))
					for _, one in ipairs(found.value) do is_there[one.name .. "\0" .. one.from_byte] = true end
					for _, one in ipairs(uses) do if not is_there[one.name .. "\0" .. one.from_byte] then others[#others + 1] = one end end
					tell(others)
				end))
			end))
		end)
	end }
	--: is(QUESTIONS, Map(String, Function({ rpc.DeferredRequest }, {})))

	local function begin(params)
		--: is(params, Fields)
		--: returns(Json)
		local can = fields_of(params.capabilities) or NOTHING
		local first = fields_of((items_of(params.workspaceFolders) or {})[1])
		local uri = first and text_of(first.uri) or text_of(params.rootUri)
		if uri then root = uri:gsub("/$", "") .. "/" end
		for _, one in ipairs(items_of((fields_of(can.general) or NOTHING).positionEncodings) or {}) do is_utf8 = is_utf8 or one == "utf-8" end
		local formats = items_of((fields_of((fields_of(can.textDocument) or NOTHING).hover) or NOTHING).contentFormat)
		has_markdown = formats == nil
		for _, one in ipairs(formats or {}) do has_markdown = has_markdown or one == "markdown" end
		can_watch = (fields_of((fields_of(can.workspace) or NOTHING).didChangeWatchedFiles) or NOTHING).dynamicRegistration == true
		state = "ready"
		return object({ serverInfo = object({ name = "pdog" }), capabilities = object({ positionEncoding = is_utf8 and "utf-8" or "utf-16", hoverProvider = true, definitionProvider = true, referencesProvider = true,
			-- 2: only what changed is sent.
			textDocumentSync = object({ openClose = true, change = 2 }) }) })
	end

	local function finish(is_good, why)
		--: is(is_good, Boolean); is(why, Optional(String))
		--: returns()
		if state == "over" then return end
		state = "over"
		helper.close(function() options.editor_left(is_good, why) end)
	end
	local NOTES = { ["textDocument/didOpen"] = opened, ["textDocument/didChange"] = changed, ["textDocument/didClose"] = closed, ["workspace/didChangeWatchedFiles"] = files_changed,
		["$/cancelRequest"] = function(params)
			local id = params.id
			local running = id ~= nil and asked[id]
			if running then running.cancel() end
		end, initialized = function()
			local own = peer
			if not can_watch or not own then return end
			-- Folders, too: one that is removed or renamed takes its files with it.
			local watchers = list({ object({ globPattern = "**/*" }) })
			own.call("client/registerCapability", { registrations = list({ object({ id = "files", method = "workspace/didChangeWatchedFiles", registerOptions = object({ watchers = watchers }) }) }) }, function() end)
		end }
	--: is(NOTES, Map(String, Function({ Fields }, {})))

	local own_peer = rpc.create_peer(function(message) options.send_bytes(lsp_texts.frame(message)) end, function(method, params)
		if method == "exit" then return finish(state == "done", nil) end
		local heard = NOTES[method]
		if state == "ready" and heard then heard(params) end
	end, function() return nil end, function(question)
		if state == "new" and question.method == "initialize" then
			question.send_result(begin(question.params))
			return true
		elseif state == "new" then
			question.send_error(NOT_READY, "initialize comes first")
			return true
		elseif state ~= "ready" or question.method == "initialize" then
			question.send_error(INVALID_REQUEST, state == "ready" and "it was initialized before" or "it was shut down")
			return true
		elseif question.method == "shutdown" then
			state = "done"
			question.send_result(NULL)
			return true
		end
		local answer = QUESTIONS[question.method]
		if answer then answer(question) end
		return answer ~= nil
	end)
	peer = own_peer
	return lsp_texts.framed(function(message)
		if state == "over" then return end
		local worked, why = pcall(function()
			own_peer.handle_message(message)
		end)
		if not worked then finish(false, why) end
	end, function() finish(false, "a message without its length") end)
end

return M

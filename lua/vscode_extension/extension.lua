-- The extension for VS Code: shows what the language server of an opened folder says (docs/types.md, "In an editor"). lua/annotated_lua/extension.lua makes it.
-- A folder that has no such server is left alone. It only knows what this server does: problems, types, definitions and uses.
local child_processes = require("vscode_extension.child_process")
local json = require("web.json")
local nodes = require("vscode_extension.node")

local texts = require("unicode.text_operations")
local vscodes = require("vscode_extension.vscode")

local M = {}

--: local Json = json.Json
--: JsonFields = Map(String, Json)
--: local Uri = vscodes.Uri
--: local Locations = vscodes.FoundLocations
--: ExtensionParts = { vscode = vscodes.Vscode, child_process = child_processes.ChildProcess, node_global = nodes.Global, hovering = nodes.Promising(Optional(vscodes.Hover)), locating = nodes.Promising(Optional(Locations)) }
--: ServerAnswered = Function({ Optional(Json), Optional(Json) }, {})

local PROGRAM, START, NAME = "bin/luajit", "lua/pdog/start.lua", "Pandora's Glass Lua"
local SERVER = "lua/annotated_lua/serving_editor.lua"
-- "Error Codes" of the protocol: these say that the editor itself took the question back, or has another text by now.
local CANCELLED, CHANGED = -32800, -32801
-- How deep the JSON of a message may be.
local DEEPEST = 32
local NOTHING = {} --: is(NOTHING, JsonFields)

local function fields_of(value)
	--: is(value, Optional(Json))
	--: returns(JsonFields)
	return type(value) == "table" and value.discriminator == "object" and value.fields or NOTHING
end
local function items_of(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Json)))
	return type(value) == "table" and value.discriminator == "list" and value.items or nil
end
local function text_of(value)
	--: is(value, Optional(Json))
	--: returns(Optional(String))
	return type(value) == "string" and value or nil
end
local function number_of(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Number))
	return type(value) == "number" and value or nil
end
local function object(fields)
	--: is(fields, JsonFields)
	--: returns(Json)
	return { discriminator = "object", fields = fields }
end

-- hear(message) for each whole message of the base protocol, from pieces of any size.
local function new_reader(node, hear)
	--: is(node, nodes.Global); is(hear, Function({ String }, {}))
	--: returns(Function({ nodes.Bytes }, {}))
	local decoder = node.TextDecoder.new()
	local kept, wanted = node.Uint8Array.new(0), nil
	--: is(kept, nodes.Bytes); is(wanted, Optional(Number))
	-- Where the empty line after the header ends
	local function end_of_header()
		--: returns(Optional(Number))
		for i = 0, kept.length - 4 do
			if kept.at(i) == 13 and kept.at(i + 1) == 10 and kept.at(i + 2) == 13 and kept.at(i + 3) == 10 then return i + 4 end
		end
		return nil
	end
	return function(piece)
		--: is(piece, nodes.Bytes)
		local joined = node.Uint8Array.new(kept.length + piece.length)
		joined.set(kept, 0)
		joined.set(piece, kept.length)
		kept = joined
		while true do
			if wanted == nil then
				local at = end_of_header()
				if at == nil then return end
				wanted = number_of((json.parse(decoder.decode(kept.subarray(0, at)):match("Content%-Length: (%d+)") or ""))) or 0
				kept = kept.subarray(at, kept.length)
			end
			local length = wanted or 0
			if kept.length < length then return end
			local message = decoder.decode(kept.subarray(0, length))
			kept, wanted = kept.subarray(length, kept.length), nil
			hear(message)
		end
	end
end

-- Starts the server of a folder. Returns what ends it.
local function start(given, folder, output)
	--: is(given, ExtensionParts); is(folder, Uri); is(output, vscodes.OutputChannel)
	--: returns(Function({}, {}))
	local vscode, node = given.vscode, given.node_global
	local root = folder.fsPath
	local child = given.child_process.spawn(root .. "/" .. PROGRAM, { root .. "/" .. START, "start=annotated_lua.serving_editor" }, { cwd = root })
	local encoder = node.TextEncoder.new()
	local diagnostics = vscode.languages.createDiagnosticCollection(NAME)
	local disposables = { diagnostics } --: is(disposables, List(vscodes.Disposable))
	local is_over, is_ready = false, false
	-- The version of each open text that the server has, by its address.
	local versions = {} --: is(versions, Map(String, Number))

	local function range_of(value)
		--: is(value, Optional(Json))
		--: returns(vscodes.Range)
		local range = fields_of(value)
		local from, to = fields_of(range.start), fields_of(range["end"])
		return vscode.Range.new(number_of(from.line) or 0, number_of(from.character) or 0, number_of(to.line) or 0, number_of(to.character) or 0)
	end
	local function location_of(value)
		--: is(value, Optional(Json))
		--: returns(vscodes.Location)
		local fields = fields_of(value)
		return vscode.Location.new(vscode.Uri.parse(text_of(fields.uri) or ""), range_of(fields.range))
	end
	local function show_problems(params)
		--: is(params, JsonFields)
		--: returns()
		local uri, version = text_of(params.uri) or "", number_of(params.version)
		-- About a text that was changed meanwhile: its places would be others. Those of the text as it is now are on their way.
		if version ~= nil and versions[uri] ~= version then return end
		local all = {} --: is(all, List(vscodes.Diagnostic))
		for _, one in ipairs(items_of(params.diagnostics) or {}) do
			local fields = fields_of(one)
			local shown = vscode.Diagnostic.new(range_of(fields.range), text_of(fields.message) or "", (number_of(fields.severity) or 1) - 1)
			local related = {} --: is(related, List(vscodes.RelatedInformation))
			for _, other in ipairs(items_of(fields.relatedInformation) or {}) do
				local place = fields_of(other)
				related[#related + 1] = vscode.DiagnosticRelatedInformation.new(location_of(place.location), text_of(place.message) or "")
			end
			shown.relatedInformation = related
			all[#all + 1] = shown
		end
		diagnostics.set(vscode.Uri.parse(uri), all)
	end

	local waiting, last = {}, 0 --: is(waiting, Map(Number, ServerAnswered))
	local function send(message)
		--: is(message, JsonFields)
		--: returns()
		message.jsonrpc = "2.0"
		local bytes = encoder.encode(json.serialize(object(message)))
		child.stdin.write(encoder.encode("Content-Length: " .. bytes.length .. "\r\n\r\n"))
		child.stdin.write(bytes)
	end
	local function note(method, params)
		--: is(method, String); is(params, JsonFields)
		--: returns()
		send({ method = method, params = object(params) })
	end
	-- told(result, failure): the "error" of the answer; both nil: the server has ended
	local function question(method, params, told)
		--: is(method, String); is(params, JsonFields); is(told, ServerAnswered)
		--: returns(Number)
		last = last + 1
		waiting[last] = told
		send({ id = last, method = method, params = object(params) })
		return last
	end
	child.stdout.on.data(new_reader(node, function(text)
		if is_over then return end
		local message = fields_of((json.parse(text, DEEPEST)))
		if message.method == "textDocument/publishDiagnostics" then return show_problems(fields_of(message.params)) end
		local id = number_of(message.id) or 0
		local told = waiting[id]
		-- It asks nothing, as "initialize" doesn't say that anything of it would be answered.
		if told == nil or message.method ~= nil then return end
		waiting[id] = nil
		told(message.result, message.error)
	end))
	local decoder = node.TextDecoder.new()
	child.stderr.on.data(function(bytes) output.append(decoder.decode(bytes)) end)

	local function finish()
		--: returns()
		if is_over then return end
		is_over = true
		for _, one in ipairs(disposables) do one.dispose() end
		local all = waiting
		waiting = {}
		for _, told in pairs(all) do told(nil, nil) end
	end
	local function lose(why)
		--: is(why, String)
		--: returns()
		if is_over then return end
		finish()
		output.appendLine(why)
		vscode.window.showErrorMessage(NAME .. ": the language server of " .. root .. " has ended (" .. why .. "). \"Developer: Reload Window\" starts it again.")
	end
	child.on.error(function(problem) lose(problem.message) end)
	child.on.close(function()
		local code = child.exitCode
		lose(code ~= nil and "exit code " .. code or "by a signal")
	end)
	-- Its end is told by "close".
	child.stdin.on.error(function() end)

	local function is_ours(document)
		--: is(document, vscodes.TextDocument)
		--: returns(Boolean)
		-- With "/", so that a folder whose name only begins the same isn't taken for it.
		return document.languageId == "lua" and document.uri.scheme == "file" and texts.starts_with(document.uri.toString(), folder.toString() .. "/")
	end
	local function open(document)
		--: is(document, vscodes.TextDocument)
		--: returns()
		local uri = document.uri.toString()
		if not is_ready or versions[uri] ~= nil or not is_ours(document) then return end
		versions[uri] = document.version
		note("textDocument/didOpen", { textDocument = object({ uri = uri, languageId = "lua", version = document.version, text = document.getText() }) })
	end
	local function change(event)
		--: is(event, vscodes.TextDocumentChangeEvent)
		--: returns()
		local document = event.document
		local uri = document.uri.toString()
		-- It's also told when only something else changed, such as whether the text is saved.
		if versions[uri] == nil or versions[uri] == document.version then return end
		versions[uri] = document.version
		-- The whole text: what a list of changes means depends on their order, of which VS Code's documentation says nothing.
		note("textDocument/didChange", { textDocument = object({ uri = uri, version = document.version }), contentChanges = { discriminator = "list", items = { object({ text = document.getText() }) } } })
	end
	local function close(document)
		--: is(document, vscodes.TextDocument)
		--: returns()
		local uri = document.uri.toString()
		if versions[uri] == nil then return end
		versions[uri] = nil
		note("textDocument/didClose", { textDocument = object({ uri = uri }) })
	end
	local function note_file(kind)
		--: is(kind, Number)
		--: returns(Function({ Uri }, {}))
		return function(uri)
			--: is(uri, Uri)
			if is_ready then note("workspace/didChangeWatchedFiles", { changes = { discriminator = "list", items = { object({ uri = uri.toString(), type = kind }) } } }) end
		end
	end

	-- What can't be answered is said where somebody asked for it: an empty answer would say that there is nothing.
	local function ask(method, document, position, token, is_told, next_)
		--: is(method, String); is(document, vscodes.TextDocument); is(position, vscodes.Position); is(token, vscodes.CancellationToken); is(is_told, Boolean); is(next_, Function({ Optional(Json) }, {}))
		--: returns()
		local params = { textDocument = object({ uri = document.uri.toString() }), position = object({ line = position.line, character = position.character }) } --: is(params, JsonFields)
		if method == "textDocument/references" then params.context = object({ includeDeclaration = true }) end
		if is_over or versions[document.uri.toString()] == nil then return next_(nil) end
		local id = question(method, params, function(result, failure)
			local code, why = fields_of(failure).code, text_of(fields_of(failure).message)
			if why ~= nil and code ~= CANCELLED and code ~= CHANGED then
				output.appendLine(method .. ": " .. why)
				if is_told then vscode.window.showWarningMessage(why) end
			end
			next_(result)
		end)
		token.onCancellationRequested(function() if not is_over then note("$/cancelRequest", { id = id }) end end)
	end
	local function find(method, document, position, token, is_told)
		--: is(method, String); is(document, vscodes.TextDocument); is(position, vscodes.Position); is(token, vscodes.CancellationToken); is(is_told, Boolean)
		--: returns(vscodes.Thenable(Optional(Locations)))
		return given.locating.Promise.new(function(resolve)
			ask(method, document, position, token, is_told, function(result)
				local places = items_of(result)
				if places == nil then return resolve(nil) end
				local all = {} --: is(all, Locations)
				for _, one in ipairs(places) do all[#all + 1] = location_of(one) end
				resolve(all)
			end)
		end)
	end

	question("initialize", { processId = { discriminator = "null" }, rootUri = folder.toString(), capabilities = object({}) }, function(_, failure)
		if is_over then return end
		if failure ~= nil then return lose(text_of(fields_of(failure).message) or "it can't start") end
		is_ready = true
		note("initialized", {})
		for _, document in ipairs(vscode.workspace.textDocuments) do open(document) end
		local watcher = vscode.workspace.createFileSystemWatcher(vscode.RelativePattern.new(folder, "**/*"))
		local filter = { scheme = "file", language = "lua", pattern = vscode.RelativePattern.new(folder, "**/*") } --: is(filter, vscodes.DocumentFilter)
		local more = {
			watcher, watcher.onDidCreate(note_file(1)), watcher.onDidChange(note_file(2)), watcher.onDidDelete(note_file(3)),
			vscode.workspace.onDidOpenTextDocument(open), vscode.workspace.onDidChangeTextDocument(change), vscode.workspace.onDidCloseTextDocument(close),
			vscode.languages.registerHoverProvider(filter, { provideHover = function(document, position, token)
				return given.hovering.Promise.new(function(resolve)
					ask("textDocument/hover", document, position, token, false, function(result)
						local shown = text_of(fields_of(fields_of(result).contents).value)
						resolve(shown ~= nil and vscode.Hover.new(vscode.MarkdownString.new(shown)) or nil)
					end)
				end)
			end }),
			vscode.languages.registerDefinitionProvider(filter, { provideDefinition = function(document, position, token) return find("textDocument/definition", document, position, token, false) end }),
			vscode.languages.registerReferenceProvider(filter, { provideReferences = function(document, position, _, token) return find("textDocument/references", document, position, token, true) end }),
		} --: is(more, List(vscodes.Disposable))
		for _, one in ipairs(more) do disposables[#disposables + 1] = one end
	end)
	return function()
		if is_over then return end
		question("shutdown", {}, function() end)
		note("exit", {})
		child.stdin["end"]()
		finish()
	end
end

function M.activate(given, context)
	--: is(given, ExtensionParts); is(context, vscodes.ExtensionContext)
	--: returns()
	local vscode = given.vscode
	local output = vscode.window.createOutputChannel(NAME)
	-- What ends the server of each folder, by its address; for one that has no server, nothing.
	local running = {} --: is(running, Map(String, Function({}, {})))
	local is_open = {} --: is(is_open, Set(String))
	local function add(folder)
		--: is(folder, vscodes.WorkspaceFolder)
		--: returns()
		local uri = folder.uri.toString()
		if folder.uri.scheme ~= "file" then return end
		is_open[uri] = true
		vscode.workspace.fs.stat(vscode.Uri.joinPath(folder.uri, SERVER))["then"](function()
			if is_open[uri] and running[uri] == nil then running[uri] = start(given, folder.uri, output) end
		end, function() end)
	end
	local function remove(uri)
		--: is(uri, String)
		--: returns()
		local stop = running[uri]
		is_open[uri], running[uri] = nil, nil
		if stop then stop() end
	end
	for _, folder in ipairs(vscode.workspace.workspaceFolders or {}) do add(folder) end
	local all = context.subscriptions
	all[#all + 1] = output
	all[#all + 1] = vscode.workspace.onDidChangeWorkspaceFolders(function(event)
		for _, folder in ipairs(event.removed) do remove(folder.uri.toString()) end
		for _, folder in ipairs(event.added) do add(folder) end
	end)
	local own = { dispose = function()
		local uris = {} --: is(uris, List(String))
		for uri in pairs(running) do uris[#uris + 1] = uri end
		for _, uri in ipairs(uris) do remove(uri) end
	end } --: is(own, vscodes.Disposable)
	all[#all + 1] = own
end

return M

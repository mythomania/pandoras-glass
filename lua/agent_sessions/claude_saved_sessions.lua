-- The sessions that Claude Code has saved. Only reads.
--
--   claude_saved(options) -> a session.SavedSessions. options:
--     tools. known: agent_sessions.known's, the same that agent_sessions.claude_code gets if it's to go on with these
--     folder: a folder.Folder: "projects" of its configuration, or the folder of one project in it
--
-- A file is a tree: each line names the one before it, and going back to an earlier point adds a branch. What is told is the branch that was written to last, from its end on.
-- What goes on in one that somebody else runs can be followed: the program writes each entry as soon as it's whole.
local claude_lines = require("agent_sessions.claude_jsonl")
local folders = require("folders.folder")
local json = require("web.json")
local known_ones = require("agent_sessions.known")
local lines = require("agent_sessions.jsonl_files")
local listing = require("agent_sessions.saved_session_list")
local results = require("results")
local schema = require("net.json_schema")
local sessions = require("agent_sessions.session")

--: local Running = results.Operation
--: local Fields = schema.Fields
--: Options = { tools = results.EventLoop, known = known_ones.Known, folder = folders.Folder }
-- ends: what became of an action, by its tool_id. recent: of which it was read since the last line of the agent
--: State = { wanted = Optional(String), has_begun = Boolean, is_after_result = Boolean, is_over = Boolean, ends = Map(String, claude_lines.Ends), recent = Map(String, Boolean) }
--: Delegated = Map(String, sessions.Session)
--: Use = { input = Number, cached = Number, output = Number }

local fields_of, text_of, number_of = schema.fields_from_json, schema.text_from_json, schema.number_from_json
local NONE = {} --: is(NONE, Fields)
local AT_ONCE = 20
local BEGINNING = 262144
-- Lines that are for the program itself. "attachment" and "progress" are in the tree like messages.
local QUIET = {}
--: is(QUIET, Set(String))
for name in ("summary ai-title custom-title agent-name agent-color agent-setting tag last-prompt mode permission-mode file-history-snapshot bridge-session api-request api-request-blob api-request-route "
	.. "api-request-shape call-started queue-operation atis-latch tools-used cost-state attachment progress pr-link content-replacement worktree-state"):gmatch("%S+") do QUIET[name] = true end

local function read_json(text)
	--: is(text, String)
	--: returns(Optional(Fields))
	return fields_of((json.parse(text, 200)))
end

return function(options)
	--: is(options, Options)
	local tools, known, folder = options.tools, options.known, options.folder
	local open

	-- The sessions that this one delegated to, by the id of the action. They lie flat in one folder, also those that they delegated to in turn.
	local function find_delegated(source, id, told)
		--: is(source, lines.Source)
		--: is(id, String)
		--: is(told, results.ResultCallback(Delegated))
		--: returns(Running)
		local steps, all = results.create_operation_sequence(), {}
		--: is(all, Delegated)
		local function inside(at, name, next_)
			--: is(at, folders.Folder)
			--: is(name, String)
			--: is(next_, Function({ folders.Folder }, {}))
			--: returns()
			steps.set_current_operation(folders.get_entry_by_name(at, name, function(found)
				if found.discriminator == "done" and found.value.discriminator == "folder" then return next_(found.value) end
				-- Most have none.
				if found.discriminator == "done" or found.discriminator == "failed" then return told(results.success(all)) end
				told(found)
			end))
		end
		local function read_all(at)
			--: is(at, folders.Folder)
			--: returns()
			steps.set_current_operation(results.list_all_ignoring_data_losses(at.list, function(result)
				--: is(result, results.Result(List(folders.Entry)))
				if result.discriminator ~= "done" then return told(result) end
				local left = {}
				--: is(left, List(folders.FileEntry))
				for _, one in ipairs(result.value) do
					local file = one.discriminator == "file" and one
					if file and file.name:find("^agent%-.*%.meta%.json$") then left[#left + 1] = file end
				end
				local function next_one()
					--: returns()
					local one = table.remove(left)
					if not one then return told(results.success(all)) end
					steps.set_current_operation(one.file.read(function(content)
						if content.discriminator == "stopped" then return told(content) end
						local about, name = content.discriminator == "done" and read_json(content.value) or NONE, one.name:gsub("%.meta%.json$", "")
						local tool_id = text_of(about.toolUseId)
						if tool_id then
							local side = { folder = at, name = name .. ".jsonl" } --: is(side, lines.Source)
							all[tool_id] = open(side, id .. "/" .. name, { program_name = "Claude Code", title = text_of(about.description) }, all)
						end
						next_one()
					end))
				end
				next_one()
			end))
		end
		inside(source.folder, id, function(own) inside(own, "subagents", read_all) end)
		return steps.operation
	end

	-- delegated: for one that was delegated itself: those of the whole session. nil: they're looked up
	function open(source, id, about, delegated)
		--: is(source, lines.Source)
		--: is(id, String)
		--: is(about, sessions.About)
		--: is(delegated, Optional(Delegated))
		--: returns(sessions.Session)
		local read, is_side = claude_lines.new(known, id), delegated ~= nil
		local function with_delegated(steps, told, next_)
			--: is(steps, results.OperationSequence)
			--: is(told, results.ResultCallback(T))
			--: is(next_, Function({ Delegated }, {}))
			--: returns()
			if delegated then return next_(delegated) end
			steps.set_current_operation(find_delegated(source, id, function(result) if result.discriminator == "done" then next_(result.value) else told(result) end end))
		end

		-- Adds what a line says to `all`, the last first.
		local function look(state, line, theirs, all)
			--: is(state, State)
			--: is(line, lines.Line)
			--: is(theirs, Delegated)
			--: is(all, List(sessions.Entry))
			--: returns()
			if state.is_over then return end
			local own = read_json(line.text)
			local place = { session = id, id = "byte " .. ("%d"):format(line.from_byte) } --: is(place, known_ones.Id)
			if not own then
				all[#all + 1] = known.unknown(place, "a broken line", line.text)
				return
			end
			local kind, uuid = text_of(own.type) or "", text_of(own.uuid)
			local is_message = kind == "user" or kind == "assistant" or kind == "system"
			if not is_message and not QUIET[kind] then
				all[#all + 1] = known.unknown(place, kind ~= "" and kind or "a line without a type", line.text)
				return
			end
			-- Older versions wrote what was delegated into the same file.
			if not uuid or own.isSidechain == true and not is_side then return end
			local pieces = is_message and read(own, function(tool_id) return theirs[tool_id] end) or {}
			local is_result, is_recent = false, false
			for _, piece in ipairs(pieces) do
				local ends, begins = piece.discriminator == "ends" and piece, piece.discriminator == "begins" and piece
				if ends then
					is_result = true
					state.ends[ends.tool_id], state.recent[ends.tool_id] = ends, true
				end
				if begins and state.recent[begins.tool_id] then is_recent = true end
			end
			local is_next = not state.has_begun or uuid == state.wanted
			-- Of several actions at once, the next line names only one.
			if not is_next and not (state.is_after_result and is_recent) then return end
			if is_next then
				state.wanted = text_of(own.parentUuid) or text_of(own.logicalParentUuid)
				state.has_begun, state.is_over = true, state.wanted == nil
			end
			if kind == "assistant" and not is_recent then state.recent = {} end
			state.is_after_result = is_result or is_recent
			for i = #pieces, 1, -1 do
				local piece = pieces[i]
				local told, begins = piece and piece.discriminator == "entry" and piece, piece and piece.discriminator == "begins" and piece
				if told then all[#all + 1] = told.entry end
				if begins then
					local nothing = { discriminator = "ends", tool_id = begins.tool_id, how = "unknown", result = "" } --: is(nothing, claude_lines.Ends)
					all[#all + 1] = claude_lines.finished(known, begins.entry, state.ends[begins.tool_id] or nothing)
				end
			end
		end
		local function list(before, end_byte, theirs, told)
			--: is(before, State)
			--: is(end_byte, Optional(Number))
			--: is(theirs, Delegated)
			--: is(told, results.ResultCallback(results.ListPage(sessions.Entry)))
			--: returns(Running)
			local steps, all = results.create_operation_sequence(), {}
			--: is(all, List(sessions.Entry))
			-- Whoever asks for the same part twice gets the same.
			local state = { wanted = before.wanted, has_begun = before.has_begun, is_after_result = before.is_after_result, is_over = before.is_over, ends = {}, recent = {} } --: is(state, State)
			for key, one in pairs(before.ends) do state.ends[key] = one end
			for key in pairs(before.recent) do state.recent[key] = true end
			local function go(stop)
				--: is(stop, Optional(Number))
				--: returns()
				steps.set_current_operation(lines.read_lines_before(source, stop, function(result)
					if result.discriminator ~= "done" then return told(result) end
					for _, line in ipairs(result.value.lines) do look(state, line, theirs, all) end
					local more = result.value.more
					if more and not state.is_over then
						if #all == 0 then return go(more) end
						return told(results.success_with_list_page(all, function(hear) return list(state, more, theirs, hear) end))
					end
					if state.wanted then all[#all + 1] = known.unknown({ session = id, id = "beginning" }, "missing", "What came before isn't in the file.") end
					told(results.success_with_list_page(all, nil))
				end))
			end
			go(end_byte)
			return steps.operation
		end
		local function list_entries(told)
			--: is(told, results.ResultCallback(results.ListPage(sessions.Entry)))
			--: returns(Running)
			local steps = results.create_operation_sequence()
			with_delegated(steps, told, function(theirs) steps.set_current_operation(list({ has_begun = false, is_after_result = false, is_over = false, ends = {}, recent = {} }, nil, theirs, told)) end)
			return steps.operation
		end

		local function find_usage(told)
			--: is(told, results.ResultCallback(sessions.Usage))
			--: returns(Running)
			local steps, uses, cost, counted = results.create_operation_sequence(), {}, nil, { input = 0, cached = 0, output = 0 }
			--: is(uses, Map(String, Use)); is(cost, Optional(Number)); is(counted, Use)
			local function take(text)
				--: is(text, String)
				--: returns()
				local own = read_json(text)
				if not own then return end
				-- From the end on, so the first one is the last.
				-- It's written when the program ends, and has what was delegated, too.
				if own.type == "cost-state" and not cost then
					cost = number_of(own.totalCostUSD)
					for _, one in pairs(fields_of(own.modelUsage) or NONE) do
						local use = fields_of(one) or NONE
						local cached = number_of(use.cacheReadInputTokens) or 0
						counted.input = counted.input + (number_of(use.inputTokens) or 0) + (number_of(use.cacheCreationInputTokens) or 0) + cached
						counted.cached, counted.output = counted.cached + cached, counted.output + (number_of(use.outputTokens) or 0)
					end
				end
				local message = own.type == "assistant" and fields_of(own.message)
				local usage = message and fields_of(message.usage)
				if not message or not usage then return end
				-- Each block of an answer has a line, with what the answer took until then.
				local of = text_of(message.id) or text_of(own.uuid) or ""
				local none = { input = 0, cached = 0, output = 0 } --: is(none, Use)
				local use = uses[of] or none
				local cached = number_of(usage.cache_read_input_tokens) or 0
				use.input = math.max(use.input, (number_of(usage.input_tokens) or 0) + (number_of(usage.cache_creation_input_tokens) or 0) + cached)
				use.cached, use.output = math.max(use.cached, cached), math.max(use.output, number_of(usage.output_tokens) or 0)
				uses[of] = use
			end
			local left = { source } --: is(left, List(lines.Source))
			local function next_one()
				--: returns()
				local one = table.remove(left)
				if one then
					steps.set_current_operation(lines.for_each_line_reversed(one, take, function(result) if result.discriminator == "done" then next_one() else told(result) end end))
					return
				end
				local usage = { input_tokens = 0, cached_input_tokens = 0, output_tokens = 0, estimated_us_dollars = cost } --: is(usage, sessions.Usage)
				for _, use in pairs(uses) do
					usage.input_tokens, usage.cached_input_tokens, usage.output_tokens = usage.input_tokens + use.input, usage.cached_input_tokens + use.cached, usage.output_tokens + use.output
				end
				usage.input_tokens, usage.cached_input_tokens, usage.output_tokens = math.max(usage.input_tokens, counted.input), math.max(usage.cached_input_tokens, counted.cached), math.max(usage.output_tokens, counted.output)
				told(results.success(usage))
			end
			if is_side then next_one() else
				steps.set_current_operation(folders.get_entry_by_name(source.folder, id, function(own)
					local inner = own.discriminator == "done" and own.value.discriminator == "folder" and own.value
					if not inner then return next_one() end
					steps.set_current_operation(listing.newest_first(inner, "^agent%-.*%.jsonl$", 1, function(result)
						if result.discriminator ~= "done" then return told(result) end
						for _, found in ipairs(result.value.value) do left[#left + 1] = found.source end
						next_one()
					end))
				end))
			end
			return steps.operation
		end

		local folder_changes = source.folder.subscribe_to_changes
		local function follow(changes, follower)
			--: is(changes, Function({ results.EventListener(String) }, { Running }))
			--: is(follower, results.EventListener(sessions.Happening))
			--: returns(Running)
			local steps, running, is_over = results.create_operation_sequence(), {}, false
			--: is(running, Map(String, sessions.Entry))
			local theirs = delegated or {}
			local function hear(line)
				--: is(line, lines.Line)
				--: returns()
				local all, own = {}, read_json(line.text)
				--: is(all, List(sessions.Entry))
				local kind = own and text_of(own.type)
				if not own or kind ~= "user" and kind ~= "assistant" and kind ~= "system" then
					look({ has_begun = false, is_after_result = false, is_over = false, ends = {}, recent = {} }, line, theirs, all)
					for _, entry in ipairs(all) do follower.on_event({ discriminator = "added", entry = entry }) end
					return
				end
				if own.isSidechain == true and not is_side then return end
				for _, piece in ipairs(read(own, function(tool_id) return theirs[tool_id] end)) do
					if piece.discriminator == "entry" then follower.on_event({ discriminator = "added", entry = piece.entry })
					elseif piece.discriminator == "begins" then
						running[piece.tool_id] = piece.entry
						follower.on_event({ discriminator = "added", entry = piece.entry })
					else
						local entry = running[piece.tool_id]
						running[piece.tool_id] = nil
						if entry then follower.on_event({ discriminator = "changed", entry = claude_lines.finished(known, entry, piece) }) end
					end
				end
			end
			-- What is running already is needed for what becomes of it.
			steps.set_current_operation(lines.read_lines_before(source, nil, function(result)
				if is_over then return end
				local done = {}
				--: is(done, Set(String))
				for _, line in ipairs(result.discriminator == "done" and result.value.lines or {}) do
					local own = read_json(line.text)
					local kind = own and text_of(own.type)
					for _, piece in ipairs(own and (kind == "user" or kind == "assistant") and read(own, function(tool_id) return theirs[tool_id] end) or {}) do
						local ends, begins = piece.discriminator == "ends" and piece, piece.discriminator == "begins" and piece
						if ends then done[ends.tool_id] = true end
						if begins and not done[begins.tool_id] then running[begins.tool_id] = begins.entry end
					end
				end
				steps.set_current_operation(lines.follow(changes, source, { on_started = follower.on_started, on_interrupted = follower.on_interrupted, on_event = hear }))
			end))
			return { cancel = function()
				is_over = true
				steps.operation.cancel()
			end }
		end

		local session = { key = id, about = about, list_entries = list_entries, find_usage = find_usage, follow = folder_changes and function(follower)
			return follow(folder_changes, follower)
		end } --: is(session, sessions.Session)
		known.session(id, session)
		return session
	end

	local function find_about(found, told)
		--: is(found, listing.Found)
		--: is(told, results.ResultCallback(listing.Made(sessions.Session)))
		--: returns(Running)
		local steps, source = results.create_operation_sequence(), found.source
		local about = { program_name = "Claude Code", changed_at_unix_seconds = found.changed_at_unix_seconds } --: is(about, sessions.About)
		local given, made = nil, nil
		--: is(given, Optional(String)); is(made, Optional(String))
		steps.set_current_operation(lines.read_lines_before(source, nil, function(ending)
			if ending.discriminator ~= "done" then return told(ending) end
			for _, line in ipairs(ending.value.lines) do
				local own = read_json(line.text) or NONE
				given = given or text_of(own.customTitle)
				made = made or text_of(own.aiTitle) or own.type == "summary" and text_of(own.summary) or nil
				local model = own.type == "assistant" and text_of((fields_of(own.message) or NONE).model) or nil
				if model ~= "<synthetic>" then about.model_name = about.model_name or model end
			end
			steps.set_current_operation(lines.beginning(source, BEGINNING, function(beginning)
				if beginning.discriminator ~= "done" then return told(beginning) end
				local first = nil --: is(first, Optional(String))
				local read = claude_lines.new(known_ones.new(), "")
				for _, line in ipairs(beginning.value) do
					local own = read_json(line.text) or NONE
					about.directory = about.directory or text_of(own.cwd)
					about.started_at_unix_seconds = about.started_at_unix_seconds or claude_lines.time(text_of(own.timestamp))
					for _, piece in ipairs(own.type == "user" and not first and read(own, function() return nil end) or {}) do
						local entry = piece.discriminator == "entry" and piece.entry
						local text = entry and entry.discriminator == "text" and entry
						if text and text.by == "person" then first = first or text.text end
					end
				end
				about.title = given or made or first and first:match("%S[^\n]*") or nil
				if #beginning.value == 0 then return told(results.failed("there is no whole line in it")) end
				local listed = { item = open(source, (source.name:gsub("%.jsonl$", "")), about, nil) } --: is(listed, listing.Made(sessions.Session))
				told(results.success(listed))
			end))
		end))
		return steps.operation
	end

	return { find_one = function(key, told)
		if not key:find("^%x+%-[%x%-]+$") then return results.deliver_later(tools, told, results.success(nil)) end
		local steps = results.create_operation_sequence()
		steps.set_current_operation(listing.find_one(folder, key .. ".jsonl", 1, function(found)
			if found.discriminator ~= "done" then return told(found) end
			local one = found.value
			if not one then return told(results.success(nil)) end
			steps.set_current_operation(find_about(one, function(made) if made.discriminator == "done" then told(results.success(made.value.item)) else told(made) end end))
		end))
		return steps.operation
	end, list_sessions = function(told)
		--: is(told, results.ResultCallback(results.ListPage(sessions.Session)))
		local steps = results.create_operation_sequence()
		steps.set_current_operation(listing.newest_first(folder, "^%x+%-[%x%-]+%.jsonl$", 1, function(result)
			if result.discriminator ~= "done" then return told(result) end
			steps.set_current_operation(listing.load_pages(result.value.value, AT_ONCE, result.value.data_losses, find_about, told))
		end))
		return steps.operation
	end }
end

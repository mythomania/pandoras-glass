-- The sessions that Codex has saved. Only reads.
--
--   codex_saved(options) -> a session.SavedSessions. options:
--     tools. known: agent_sessions.known's, the same that agent_sessions.codex gets if it's to go on with these
--     folder: a folder.Folder: "sessions" of its configuration, with a folder for each year, month and day
--
-- A file has each thing twice: as what the model was sent and wrote ("response_item"), and as what happened ("event_msg"). Newer versions tell what happened as "items", the same
-- that the app server tells (agent_sessions.codex_items). What is told here is what happened, and of the other what isn't in it: what the program added, and calls that no item is
-- about. What a session delegated isn't in the list, as it's found in the session. The titles that somebody gave are in a database of Codex, which isn't read.
local folders = require("folders.folder")
local items = require("agent_sessions.codex_items")
local json = require("web.json")
local known_ones = require("agent_sessions.known")
local lines = require("agent_sessions.jsonl_files")
local listing = require("agent_sessions.saved_session_list")
local results = require("results")
local schema = require("net.json_schema")
local sessions = require("agent_sessions.session")
local rfc3339 = require("services.rfc3339")

--: local Running = results.Operation
--: local Fields = schema.Fields
--: Options = { tools = results.EventLoop, known = known_ones.Known, folder = folders.Folder }
-- What became of a call: how, result and files: nil where it isn't said
--: Outcome = { how = Optional(sessions.How), result = Optional(String), files = Optional(List(sessions.FileChange)) }
-- What is said after a line and is about it. seen: ids of what was told already. said: texts of the person that were told, and how often. point: the turn that ended, until its last
--   entry is there. goes_back: how many turns were taken back
--: State = { outcomes = Map(String, Outcome), seen = Map(String, Boolean), said = Map(String, Number), point = Optional(String), goes_back = Number }

local fields_of, items_of, text_of, number_of = schema.fields_from_json, schema.items_from_json, schema.text_from_json, schema.number_from_json
local NONE = {} --: is(NONE, Fields)
local AT_ONCE, BEGINNING = 20, 262144

local function set(names)
	--: is(names, String)
	--: returns(Set(String))
	local all = {}
	--: is(all, Set(String))
	for name in names:gmatch("%S+") do all[name] = true end
	return all
end
local QUIET_LINES = set("session_meta turn_context world_state token_usage_record")
-- What is told by something else, too, or is only for the program.
local QUIET_EVENTS = set("task_started turn_started token_count agent_message agent_message_delta agent_reasoning agent_reasoning_section_break agent_reasoning_raw_content thread_settings_applied context_compacted "
	.. "thread_name_updated exec_command_begin patch_apply_begin mcp_tool_call_begin mcp_tool_call_end web_search_begin web_search_end view_image_tool_call turn_diff plan_update item_started")
local QUIET_ITEMS = set("ghost_snapshot compaction context_compaction")

local function output_of(value)
	--: is(value, Optional(json.Json))
	--: returns(String)
	local whole = text_of(value)
	if whole then return whole end
	local all = {}
	--: is(all, List(String))
	for _, one in ipairs(items_of(value) or {}) do all[#all + 1] = text_of((fields_of(one) or NONE).text) end
	return table.concat(all, "\n")
end

return function(options)
	--: is(options, Options)
	local tools, known, folder = options.tools, options.known, options.folder
	-- Where the file of each session is, as far as they were listed.
	local sources = {}
	--: is(sources, Map(String, listing.Found))

	local open
	local function find_session(id)
		--: is(id, String)
		--: returns(Optional(sessions.Session))
		local found = sources[id]
		return found and open(found.source, id, { program_name = "Codex", changed_at_unix_seconds = found.changed_at_unix_seconds }) or nil
	end

	-- What an event says of a call, for older files.
	local function outcome_of(kind, event)
		--: is(kind, String)
		--: is(event, Fields)
		--: returns(Optional(Outcome))
		if kind == "exec_command_end" then
			local code = number_of(event.exit_code)
			return { how = code == 0 and "done" or "failed", result = text_of(event.aggregated_output) or text_of(event.formatted_output) }
		end
		if kind == "patch_apply_end" then
			local does = items.parse_tool_item({ type = "FileChange", changes = event.changes or false }, find_session)
			return { how = event.success == true and "done" or "failed", result = text_of(event.stdout), files = does and does.discriminator == "changes" and #does.files > 0 and does.files or nil }
		end
		return nil
	end

	-- The Action of a call, with what is known of what became of it.
	local function call_entry(place, payload, directory, outcome)
		--: is(place, known_ones.Id)
		--: is(payload, Fields)
		--: is(directory, Optional(String))
		--: is(outcome, Optional(Outcome))
		--: returns(sessions.Entry)
		local name = text_of(payload.name) or text_of(payload.type) or ""
		local arguments = text_of(payload.arguments) or text_of(payload.input) or json.serialize(payload.action or "")
		local does = payload.type == "local_shell_call" and items.of_call("shell", arguments, directory) or items.of_call(name, arguments, directory)
		local files = outcome and outcome.files
		local changed = { discriminator = "changes", files = files or {} } --: is(changed, sessions.Doing)
		if files then does = does.discriminator == "changes" and changed or does end
		local how = outcome and outcome.how or outcome and outcome.result and "done" or "unknown" --: is(how, sessions.How)
		return known.action(place, does, how, outcome and outcome.result)
	end

	function open(source, id, about)
		--: is(source, lines.Source)
		--: is(id, String)
		--: is(about, sessions.About)
		--: returns(sessions.Session)

		local function message_entry(place, payload)
			--: is(place, known_ones.Id)
			--: is(payload, Fields)
			--: returns(Optional(sessions.Entry))
			local text = output_of(payload.content)
			if text == "" then return nil end
			return known.text(place, payload.role == "assistant" and "agent" or "program", text)
		end

		-- What a line says, read from the end of the file on.
		local function look(state, line)
			--: is(state, State)
			--: is(line, lines.Line)
			--: returns(Optional(sessions.Entry))
			local own = fields_of((json.parse(line.text, 200)))
			local place = { session = id, id = "byte " .. ("%d"):format(line.from_byte) } --: is(place, known_ones.Id)
			if not own then return known.unknown(place, "a broken line", line.text) end
			local kind, payload = text_of(own.type) or "", fields_of(own.payload) or NONE
			local what, call = text_of(payload.type) or "", text_of(payload.call_id)
			local stamp = text_of(own.timestamp)
			place.at_unix_seconds = stamp and rfc3339.unix_seconds_from_timestamp(stamp)
			if kind == "compacted" then return known.notice(place, "What was said before was summed up for the agent", false) end
			if QUIET_LINES[kind] then return nil end
			if kind == "event_msg" then
				if what == "item_completed" then
					local item = fields_of(payload.item) or NONE
					local of = text_of(item.id) or place.id
					if state.seen[of] then return nil end
					state.seen[of] = true
					local started = number_of(payload.started_at_ms)
					local entry = items.entry(known, { session = id, id = of, at_unix_seconds = started and started / 1000 or place.at_unix_seconds }, item, find_session)
					local text = entry and entry.discriminator == "text" and entry
					if text and text.by == "person" then state.said[text.text] = (state.said[text.text] or 0) + 1 end
					return entry
				end
				if what == "user_message" then
					local text = text_of(payload.message) or ""
					state.said[text] = (state.said[text] or 0) + 1
					return known.text(place, "person", text)
				end
				if what == "task_complete" or what == "turn_complete" then
					local failure = fields_of(payload.error)
					state.point = text_of(payload.turn_id)
					if not failure then return nil end
					state.point = nil
					return known.notice(place, text_of(failure.message) or "It failed", true)
				end
				if what == "turn_aborted" then return known.notice(place, "It was stopped", false) end
				if what == "error" then return known.notice(place, text_of(payload.message) or "It failed", true) end
				if what == "thread_rolled_back" then
					state.goes_back = state.goes_back + (number_of(payload.num_turns) or 0)
					return nil
				end
				local outcome = outcome_of(what, payload)
				if outcome and call then
					state.outcomes[call] = outcome
					return nil
				end
				if QUIET_EVENTS[what] then return nil end
				return known.unknown(place, what, line.text)
			end
			if kind ~= "response_item" then return known.unknown(place, kind ~= "" and kind or "a line without a type", line.text) end
			if QUIET_ITEMS[what] then return nil end
			if what == "message" then
				local of = text_of(payload.id)
				if of and state.seen[of] then return nil end
				if of then
					state.seen[of] = true
					place.id = of
				end
				local text = output_of(payload.content)
				local times_said = state.said[text] or 0
				if payload.role == "user" and times_said > 0 then
					state.said[text] = times_said - 1
					return nil
				end
				return message_entry(place, payload)
			end
			if what == "reasoning" then
				local of = text_of(payload.id)
				if of and state.seen[of] then return nil end
				if of then
					state.seen[of] = true
					place.id = of
				end
				return items.entry(known, place, payload, find_session)
			end
			if call and what:find("_output$") then
				local before = state.outcomes[call]
				state.outcomes[call] = { how = before and before.how or payload.success == false and "failed" or nil, result = output_of(payload.output), files = before and before.files }
				return nil
			end
			if call and (what == "function_call" or what == "custom_tool_call" or what == "local_shell_call") then
				if state.seen[call] then return nil end
				place.id = call
				return call_entry(place, payload, about.directory, state.outcomes[call])
			end
			return known.unknown(place, what, line.text)
		end

		local function list(before, end_byte, told)
			--: is(before, State)
			--: is(end_byte, Optional(Number))
			--: is(told, results.ResultCallback(results.ListPage(sessions.Entry)))
			--: returns(Running)
			local steps, all = results.create_operation_sequence(), {}
			--: is(all, List(sessions.Entry))
			-- Whoever asks for the same part twice gets the same.
			local state = { outcomes = {}, seen = {}, said = {}, point = before.point, goes_back = before.goes_back } --: is(state, State)
			for key, one in pairs(before.outcomes) do state.outcomes[key] = one end
			for key in pairs(before.seen) do state.seen[key] = true end
			for key, one in pairs(before.said) do state.said[key] = one end
			local function take(line)
				--: is(line, lines.Line)
				--: returns()
				local entry = look(state, line)
				if not entry then return end
				local text = entry.discriminator == "text" and entry
				if state.goes_back > 0 then
					if text and text.by == "person" then state.goes_back = state.goes_back - 1 end
					return
				end
				local point = state.point
				if point and text and text.by == "agent" then
					state.point = nil
					all[#all + 1] = known.with_point(entry, point)
				else all[#all + 1] = entry end
			end
			local function go(stop)
				--: is(stop, Optional(Number))
				--: returns()
				steps.set_current_operation(lines.read_lines_before(source, stop, function(result)
					if result.discriminator ~= "done" then return told(result) end
					for _, line in ipairs(result.value.lines) do take(line) end
					local more = result.value.more
					if not more then return told(results.success_with_list_page(all, nil)) end
					if #all == 0 then return go(more) end
					told(results.success_with_list_page(all, function(hear) return list(state, more, hear) end))
				end))
			end
			go(end_byte)
			return steps.operation
		end
		local function new_state()
			--: returns(State)
			return { outcomes = {}, seen = {}, said = {}, goes_back = 0 }
		end

		local function find_usage(told)
			--: is(told, results.ResultCallback(sessions.Usage))
			--: returns(Running)
			local steps, usage, left, was_there = results.create_operation_sequence(), { input_tokens = 0, cached_input_tokens = 0, output_tokens = 0 }, { source }, {}
			--: is(usage, sessions.Usage); is(left, List(lines.Source)); is(was_there, Set(String))
			local function next_one()
				--: returns()
				local one = table.remove(left)
				if not one then return told(results.success(usage)) end
				local is_found = false
				steps.set_current_operation(lines.for_each_line_reversed(one, function(text)
					local payload = fields_of((fields_of((json.parse(text, 200))) or NONE).payload) or NONE
					local total = payload.type == "token_count" and fields_of((fields_of(payload.info) or NONE).total_token_usage)
					-- Each has all until then, and the last comes first.
					if total and not is_found then
						is_found = true
						usage.input_tokens, usage.cached_input_tokens, usage.output_tokens = usage.input_tokens + (number_of(total.input_tokens) or 0), usage.cached_input_tokens + (number_of(total.cached_input_tokens) or 0), usage.output_tokens + (number_of(total.output_tokens) or 0)
					end
					for _, to in ipairs(items.delegated(fields_of(payload.item) or NONE)) do
						local found = sources[to]
						if found and not was_there[to] then
							was_there[to] = true
							left[#left + 1] = found.source
						end
					end
				end, function(result) if result.discriminator == "done" then next_one() else told(result) end end))
			end
			next_one()
			return steps.operation
		end

		local folder_changes = source.folder.subscribe_to_changes
		local function follow(changes, follower)
			--: is(changes, Function({ results.EventListener(String) }, { Running }))
			--: is(follower, results.EventListener(sessions.Happening))
			--: returns(Running)
			-- What becomes of a call comes after it here, so it's told as a change.
			local state, calls, last = new_state(), {}, nil
			--: is(calls, Map(String, { place = known_ones.Id, payload = Fields })); is(last, Optional(sessions.Entry))
			return lines.follow(changes, source, { on_started = follower.on_started, on_interrupted = follower.on_interrupted, on_event = function(line)
				--: is(line, lines.Line)
				local own = fields_of((json.parse(line.text, 200)))
				local payload = fields_of((own or NONE).payload) or NONE
				local what, call = text_of(payload.type) or "", text_of(payload.call_id)
				local item = what == "item_completed" and fields_of(payload.item)
				local of = item and text_of(item.id)
				-- What the person said comes as sent to the model first, and then as said.
				if own and own.type == "response_item" and what == "message" and payload.role == "user" then return end
				if of and calls[of] then
					calls[of], state.seen[of] = nil, nil
					local entry = look(state, line)
					if entry then
						last = entry
						follower.on_event({ discriminator = "changed", entry = entry })
					end
					return
				end
				local entry = look(state, line)
				if call and what:find("_call$") and entry then
					local id_of = known.entry_id(entry)
					if id_of then calls[call] = { place = id_of, payload = payload } end
					local begun = id_of and entry.discriminator == "action" and known.action(id_of, entry.does, "running", nil) or entry
					return follower.on_event({ discriminator = "added", entry = begun })
				end
				local open_call = call and calls[call]
				if call and open_call and what:find("_output$") then
					calls[call] = nil
					state.seen[call] = true
					return follower.on_event({ discriminator = "changed", entry = call_entry(open_call.place, open_call.payload, about.directory, state.outcomes[call]) })
				end
				local point, before = state.point, last and last.discriminator == "text" and last
				state.point = nil
				if point and before and before.by == "agent" then follower.on_event({ discriminator = "changed", entry = known.with_point(before, point) }) end
				if entry then
					last = entry
					follower.on_event({ discriminator = "added", entry = entry })
				end
			end })
		end

		local session = { key = id, about = about, list_entries = function(told) return list(new_state(), nil, told) end, find_usage = find_usage, follow = folder_changes and function(follower)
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
		local about = { program_name = "Codex", changed_at_unix_seconds = found.changed_at_unix_seconds } --: is(about, sessions.About)
		steps.set_current_operation(lines.beginning(source, BEGINNING, function(beginning)
			if beginning.discriminator ~= "done" then return told(beginning) end
			local id, is_delegated, first = nil, false, nil
			--: is(id, Optional(String)); is(first, Optional(String))
			for _, line in ipairs(beginning.value) do
				local own = fields_of((json.parse(line.text, 200))) or NONE
				local payload = fields_of(own.payload) or NONE
				local item = payload.type == "item_completed" and fields_of(payload.item)
				if own.type == "session_meta" and not id then
					id, is_delegated = text_of(payload.id) or text_of(payload.session_id), text_of(payload.parent_thread_id) ~= nil
					about.directory = items.directory(text_of(payload.cwd))
					local stamp = text_of(payload.timestamp) or text_of(own.timestamp)
					about.started_at_unix_seconds = stamp and rfc3339.unix_seconds_from_timestamp(stamp)
				elseif own.type == "turn_context" then about.model_name = about.model_name or text_of(payload.model)
				elseif payload.type == "user_message" then first = first or text_of(payload.message)
				elseif item and items.normalized_type_from_item(item) == "usermessage" then first = first or output_of(item.content) end
			end
			about.title = first and first:match("%S[^\n]*") or nil
			if #beginning.value == 0 then return told(results.failed("there is no whole line in it")) end
			local listed = {} --: is(listed, listing.Made(sessions.Session))
			if not is_delegated then listed.item = open(source, id or (source.name:gsub("%.jsonl$", "")), about) end
			told(results.success(listed))
		end))
		return steps.operation
	end

	return { find_one = function(key, told)
		--: is(key, String); is(told, results.ResultCallback(Optional(sessions.Session)))
		if not key:find("^%x+%-%x+%-%x+%-%x+%-%x+$") then return results.deliver_later(tools, told, results.success(nil)) end
		local steps = results.create_operation_sequence()
		-- The name begins with a time that the key doesn't say. So all are listed, but only this one is read.
		steps.set_current_operation(listing.newest_first(folder, "^rollout%-.*" .. key:gsub("%-", "%%-") .. "%.jsonl$", 3, function(result)
			if result.discriminator ~= "done" then return told(result) end
			local one, loss = result.value.value[1], result.value.data_losses[1]
			if not one then return told(loss and results.failed("it isn't in what could be read: " .. loss.reason) or results.success(nil)) end
			steps.set_current_operation(find_about(one, function(made) if made.discriminator == "done" then told(results.success(made.value.item)) else told(made) end end))
		end))
		return steps.operation
	end, list_sessions = function(told)
		--: is(told, results.ResultCallback(results.ListPage(sessions.Session)))
		local steps = results.create_operation_sequence()
		steps.set_current_operation(listing.newest_first(folder, "^rollout%-.*%.jsonl$", 3, function(result)
			if result.discriminator ~= "done" then return told(result) end
			for _, found in ipairs(result.value.value) do
				local id = found.source.name:match("(%x+%-%x+%-%x+%-%x+%-%x+)%.jsonl$")
				if id then sources[id] = found end
			end
			steps.set_current_operation(listing.load_pages(result.value.value, AT_ONCE, result.value.data_losses, find_about, told))
		end))
		return steps.operation
	end }
end

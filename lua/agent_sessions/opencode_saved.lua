-- The sessions that OpenCode has saved, all in one file with tables. Only reads.
--
--   opencode_saved(options) -> a session.SavedSessions. options:
--     tools. known: agent_sessions.known's
--     folder, name: the folder.Folder where the file is, and what it's called: "opencode.db"
--     open() -> a object_store.sqlite_database Database of this file that can only be read, or nil and why. Each reading has its own, for as long as it takes
--
-- The forms are what version 2.3.0 wrote, and those before it, whose table was called "session" and had fewer columns. A message can have several things in it: each is an entry.
-- What a session delegated isn't in the list, as it's found in the session.
local folders = require("folders.folder")
local json = require("web.json")
local known_ones = require("agent_sessions.known")
local results = require("results")
local rows = require("object_store.sqlite_database")
local schema = require("net.json_schema")
local sessions = require("agent_sessions.session")

--: local Running = results.Operation
--: local Fields = schema.Fields
--: Options = { tools = results.EventLoop, known = known_ones.Known, folder = folders.Folder, name = String, open = Function({}, { Optional(rows.Database), Optional(String) }) }
--: Message = { id = String, type = String, seq = Number, updated_ms = Number, data = String }
-- columns: those of the table of sessions
--: Tables = { sessions = String, columns = Map(String, Boolean) }

local fields_of, items_of, text_of, number_of = schema.fields_from_json, schema.items_from_json, schema.text_from_json, schema.number_from_json
local NONE = {} --: is(NONE, Fields)
local MESSAGES_AT_ONCE, SESSIONS_AT_ONCE = 50, 50
local QUIET = { idle = true, ["agent-switched"] = true } --: is(QUIET, Map(String, Boolean))
local HOW = { completed = "done", error = "failed" } --: is(HOW, Map(String, sessions.How))

-- What of an entry can change.
local function words_of(entry)
	--: is(entry, sessions.Entry)
	--: returns(String)
	if entry.discriminator == "action" then return entry.how .. " " .. sessions.describe(entry.does) .. "\n" .. (entry.result or "") end
	return entry.text
end

local function either(fields, one, other)
	--: is(fields, Fields)
	--: is(one, String); is(other, String)
	--: returns(Optional(String))
	return text_of(fields[one]) or text_of(fields[other])
end

return function(options)
	--: is(options, Options)
	local tools, known = options.tools, options.known
	local open_session

	-- Reads with a database of its own. What goes wrong in SQLite is why it failed.
	local function read(f)
		--: is(f, Function({ rows.Database, Tables }, { T }))
		--: returns(results.Result(T))
		local db, why = options.open()
		if not db then return results.failed(why or "it can't be opened") end
		local result = results.failed("nothing was read")
		--: is(result, results.Result(T))
		local ok, trouble = pcall(function()
			local all = { sessions = "session", columns = {} } --: is(all, Tables)
			if db:prepare("select 1 from sqlite_master where type = 'table' and name = 'session_v2'"):read_first_row({}) then all.sessions = "session_v2" end
			local columns = db:prepare("select name from pragma_table_info(?)")
			columns:for_each_row({ all.sessions }, function()
				all.columns[columns:get_text_or_blob(1) or ""] = true
				return false
			end)
			result = results.success(f(db, all))
		end)
		db:close()
		if not ok then return results.failed(trouble) end
		return result
	end

	local function find_session(id)
		--: is(id, Optional(String))
		--: returns(Optional(sessions.Session))
		if not id then return nil end
		return open_session(id, { program_name = "OpenCode" })
	end

	local function doing(tool, state)
		--: is(tool, Fields)
		--: is(state, Fields)
		--: returns(sessions.Doing)
		local name, input, metadata = text_of(tool.name) or "", fields_of(state.input) or NONE, fields_of(state.metadata) or NONE
		local path, command, prompt = either(input, "path", "filePath"), text_of(input.command), text_of(input.prompt)
		local content, old, new = text_of(input.content), text_of(input.oldString), text_of(input.newString)
		if (name == "shell" or name == "bash") and command then return { discriminator = "runs", command = command, directory = text_of(input.workdir) } end
		if name == "write" and path and content then return { discriminator = "changes", files = { { discriminator = "written", path = path, content = content } } } end
		if name == "edit" and path and old and new then return { discriminator = "changes", files = { { discriminator = "edited", path = path, parts = { { old_text = old, new_text = new } } } } } end
		if (name == "subagent" or name == "task") and prompt then return { discriminator = "delegates", task = prompt, session = find_session(either(metadata, "sessionID", "sessionId")) } end
		return { discriminator = "other", name = name, given = json.serialize(state.input or "") }
	end

	local function result_of(state)
		--: is(state, Fields)
		--: returns(Optional(String))
		local failure = fields_of(state.error)
		if failure then return text_of(failure.message) or json.serialize(state.error or "") end
		local all = {}
		--: is(all, List(String))
		for _, one in ipairs(items_of(state.content) or {}) do
			local own = fields_of(one) or NONE
			all[#all + 1] = text_of(own.text) or "[" .. (text_of(own.type) or "something") .. "]"
		end
		if #all == 0 then return text_of(state.error) or text_of(state.output) end
		return table.concat(all, "\n")
	end

	-- is_new: it was written just now, so what isn't done in it is still running.
	local function entries_of(session_id, message, is_new)
		--: is(session_id, String)
		--: is(message, Message)
		--: is(is_new, Boolean)
		--: returns(List(sessions.Entry))
		local all = {}
		--: is(all, List(sessions.Entry))
		local read_data = fields_of((json.parse(message.data, 200)))
		local data = read_data or NONE
		local created = number_of((fields_of(data.time) or NONE).created)
		local function place(part)
			--: is(part, String)
			--: returns(known_ones.Id)
			return { session = session_id, id = message.id .. " " .. part, at_unix_seconds = created and created / 1000 }
		end
		if not read_data then return { known.unknown(place("whole"), "a broken message", message.data) } end
		local text, parts = text_of(data.text), items_of(data.content)
		if message.type == "user" and text then
			local names = {}
			--: is(names, List(String))
			for _, one in ipairs(items_of(data.files) or {}) do names[#names + 1] = "\n[" .. (either(fields_of(one) or NONE, "name", "uri") or "a file") .. "]" end
			return { known.text(place("whole"), "person", text .. table.concat(names)) }
		end
		if (message.type == "synthetic" or message.type == "system") and text then return { known.text(place("whole"), "program", text) } end
		if message.type == "model-switched" then return { known.notice(place("whole"), "Another model answers: " .. (text_of((fields_of(data.model) or NONE).id) or "?"), false) } end
		if message.type == "compaction" then return { known.notice(place("whole"), "What was said before was summed up for the agent", false) } end
		if message.type == "idle" and data.outcome == "interrupted" then return { known.notice(place("whole"), "It was stopped", false) } end
		if QUIET[message.type] then return all end
		if message.type ~= "assistant" or not parts then return { known.unknown(place("whole"), message.type, message.data) } end
		for i, one in ipairs(parts) do
			local own, at = fields_of(one) or NONE, place(("%d"):format(i))
			local kind, words = text_of(own.type) or "", text_of(own.text)
			if kind == "text" and words then
				if words ~= "" then all[#all + 1] = known.text(at, "agent", words) end
			elseif kind == "reasoning" and words then
				if words ~= "" then all[#all + 1] = known.thought(at, words) end
			elseif kind == "tool" then
				local state = fields_of(own.state) or NONE
				local how = HOW[text_of(state.status) or ""] or (is_new and "running" or "unknown") --: is(how, sessions.How)
				local code = number_of((fields_of(state.metadata) or NONE).exit)
				if how == "done" and code and code ~= 0 then how = "failed" end
				all[#all + 1] = known.action(at, doing(own, state), how, result_of(state))
			else all[#all + 1] = known.unknown(at, kind ~= "" and kind or "a part without a type", json.serialize(one)) end
		end
		local failure = fields_of(data.error)
		if failure then all[#all + 1] = known.notice(place("error"), text_of(failure.message) or json.serialize(data.error or ""), true) end
		return all
	end

	local function messages(db, condition, values)
		--: is(db, rows.Database)
		--: is(condition, String)
		--: is(values, List(rows.SqliteValue))
		--: returns(List(Message))
		local all, query = {}, db:prepare("select id, type, seq, time_updated, data from session_message where session_id = ? and " .. condition)
		--: is(all, List(Message))
		query:for_each_row(values, function()
			local one = { id = query:get_text_or_blob(1) or "", type = query:get_text_or_blob(2) or "", seq = query:get_number(3) or 0, updated_ms = query:get_number(4) or 0, data = query:get_text_or_blob(5) or "" } --: is(one, Message)
			all[#all + 1] = one
			return false
		end)
		return all
	end

	function open_session(id, about)
		--: is(id, String)
		--: is(about, sessions.About)
		--: returns(sessions.Session)

		local function list(before, told)
			--: is(before, Number)
			--: is(told, results.ResultCallback(results.ListPage(sessions.Entry)))
			--: returns(Running)
			local found = read(function(db) return messages(db, "seq < ? order by seq desc limit " .. MESSAGES_AT_ONCE, { id, before }) end)
			if found.discriminator ~= "done" then return results.deliver_later(tools, told, found) end
			local all, last = {}, found.value[#found.value]
			--: is(all, List(sessions.Entry))
			for _, message in ipairs(found.value) do
				local own = entries_of(id, message, false)
				for i = #own, 1, -1 do all[#all + 1] = own[i] end
			end
			if not last or #found.value < MESSAGES_AT_ONCE then return results.deliver_later(tools, told, results.success_with_list_page(all, nil)) end
			return results.deliver_later(tools, told, results.success_with_list_page(all, function(hear) return list(last.seq, hear) end))
		end

		local function sums(tables)
			--: is(tables, Tables)
			--: returns(String)
			if tables.columns.tokens_input and tables.columns.tokens_cache_write then
				return "select sum(tokens_input), sum(tokens_cache_read), sum(tokens_cache_write), sum(tokens_output + tokens_reasoning), sum(cost) from " .. tables.sessions .. " where id in (select id from own)"
			end
			local all = {}
			--: is(all, List(String))
			for i, path in ipairs({ "tokens.input", "tokens.cache.read", "tokens.cache.write", "tokens.output", "cost" }) do all[i] = "sum(json_extract(data, '$." .. path .. "'))" end
			return "select " .. table.concat(all, ", ") .. " from session_message where json_valid(data) and session_id in (select id from own)"
		end
		local function find_usage(told)
			--: is(told, results.ResultCallback(sessions.Usage))
			--: returns(Running)
			return results.deliver_later(tools, told, read(function(db, tables)
				local query = db:prepare("with recursive own(id) as (select ? union select s.id from " .. tables.sessions .. " s join own on s.parent_id = own.id) " .. sums(tables))
				query:read_first_row({ id })
				local cached, cost = query:get_number(2) or 0, query:get_number(5) or 0
				-- A model whose price it doesn't know costs 0 there.
				local usage = { input_tokens = (query:get_number(1) or 0) + cached + (query:get_number(3) or 0), cached_input_tokens = cached, output_tokens = query:get_number(4) or 0, estimated_us_dollars = cost > 0 and cost or nil } --: is(usage, sessions.Usage)
				return usage
			end))
		end

		local folder_changes = options.folder.subscribe_to_changes
		local function follow(changes, follower)
			--: is(changes, Function({ results.EventListener(String) }, { Running }))
			--: is(follower, results.EventListener(sessions.Happening))
			--: returns(Running)
			local is_over, from_ms, last_seq, is_waiting = false, 0, -1, false
			-- The data of each message as it was told, and its entries as text.
			local told_before = {}
			--: is(told_before, Map(String, String))
			local steps = results.create_operation_sequence()
			-- is_first: what is there already isn't told.
			local function look(is_first)
				--: is(is_first, Boolean)
				--: returns()
				local found = read(function(db)
					if is_first then return messages(db, "seq >= (select coalesce(max(seq), 0) from session_message where session_id = ?) order by seq", { id, id }) end
					return messages(db, "(seq > ? or time_updated >= ?) order by seq", { id, last_seq, from_ms })
				end)
				if found.discriminator ~= "done" then
					is_over = true
					steps.operation.cancel()
					return follower.on_interrupted(found.discriminator == "failed" and found.error_message or "it can't be read now")
				end
				for _, message in ipairs(found.value) do
					last_seq, from_ms = math.max(last_seq, message.seq), math.max(from_ms, message.updated_ms)
					for _, entry in ipairs(entries_of(id, message, true)) do
						local own = known.entry_id(entry)
						local key, now = own and own.id or "", words_of(entry)
						local before = told_before[key]
						told_before[key] = now
						if not is_first and before ~= now and not is_over then
							if before then follower.on_event({ discriminator = "changed", entry = entry }) else follower.on_event({ discriminator = "added", entry = entry }) end
						end
					end
				end
			end
			steps.set_current_operation(changes({ on_started = function(gap)
				look(last_seq < 0)
				if not is_over then follower.on_started(gap) end
			end, on_event = function(name)
				if is_waiting or name:sub(1, #options.name) ~= options.name then return end
				is_waiting = true
				-- Many changes come at once.
				tools.schedule(function()
					is_waiting = false
					if not is_over then look(false) end
				end, tools.now_ms() + 50)
			end, on_interrupted = function(outcome)
				if is_over then return end
				is_over = true
				follower.on_interrupted(outcome)
			end }))
			return steps.operation
		end

		local session = { key = id, about = about, list_entries = function(told) return list(math.huge, told) end, find_usage = find_usage, follow = folder_changes and function(follower)
			return follow(folder_changes, follower)
		end } --: is(session, sessions.Session)
		known.session(id, session)
		return session
	end

	-- which: SQL that says which of all, with what it's given.
	local function read_sessions(which, given)
		--: is(which, String); is(given, List(rows.SqliteValue))
		--: returns(results.Result(List(sessions.Session)))
		return read(function(db, tables)
			local all = {}
			--: is(all, List(sessions.Session))
			local model = "(select json_extract(m.data, '$.model.id') from session_message m where m.session_id = s.id and m.type = 'assistant' and json_valid(m.data) order by m.seq desc limit 1)"
			local query = db:prepare("select id, title, directory, time_created, time_updated, " .. model .. " from " .. tables.sessions .. " s where (parent_id is null or parent_id = '') and " .. which)
			query:for_each_row(given, function()
				local created, updated, title = query:get_number(4), query:get_number(5), query:get_text_or_blob(2)
				local about = { program_name = "OpenCode", title = title ~= "" and title or nil, directory = query:get_text_or_blob(3), started_at_unix_seconds = created and created / 1000, changed_at_unix_seconds = updated and updated / 1000, model_name = query:get_text_or_blob(6) } --: is(about, sessions.About)
				all[#all + 1] = open_session(query:get_text_or_blob(1) or "", about)
				return false
			end)
			return all
		end)
	end
	local function list_sessions(from, told)
		--: is(from, Number)
		--: is(told, results.ResultCallback(results.ListPage(sessions.Session)))
		--: returns(Running)
		local found = read_sessions("1 order by time_updated desc, id desc limit " .. SESSIONS_AT_ONCE .. " offset ?", { from })
		if found.discriminator ~= "done" then return results.deliver_later(tools, told, found) end
		if #found.value < SESSIONS_AT_ONCE then return results.deliver_later(tools, told, results.success_with_list_page(found.value, nil)) end
		return results.deliver_later(tools, told, results.success_with_list_page(found.value, function(hear) return list_sessions(from + SESSIONS_AT_ONCE, hear) end))
	end

	return { find_one = function(key, told)
		local steps = results.create_operation_sequence()
		steps.set_current_operation(folders.get_entry_by_name(options.folder, options.name, function(there)
			if there.discriminator ~= "done" then return told(there) end
			local found = read_sessions("s.id = ?", { key })
			if found.discriminator == "done" then told(results.success(found.value[1])) else told(found) end
		end))
		return steps.operation
	end, list_sessions = function(told)
		--: is(told, results.ResultCallback(results.ListPage(sessions.Session)))
		local steps = results.create_operation_sequence()
		-- Opening a file that isn't there would make it.
		steps.set_current_operation(folders.get_entry_by_name(options.folder, options.name, function(found)
			if found.discriminator ~= "done" then return told(found) end
			steps.set_current_operation(list_sessions(0, told))
		end))
		return steps.operation
	end }
end

-- The process that maintains the indexes (search.index_file) and searches them, so that it doesn't block windows; and the interface to it.
--
--   There are two of these processes: one writes, with low priority, and one only searches, so that nobody waits for what is being indexed (SQLite's write-ahead log allows both at once).
--
--   filing.serve({ library, now_ms, wait, say, remove, is_only_read, wake, keeping }): returns when it's no longer needed
--     keeping(ask, say) -> a Keeping, or nil: what keeps indexes up to date in this process (search.index_maintenance). is_working(): one of them is being indexed right now. ask: a filing Ask that is answered here, after the call. Its questions are those whose
--       name begins with "kept ". say(list): to whoever listens to that file in the program (Filed's heard): the list begins with HEARD and the file's path. wake: for those answers
--     While it writes to a file, it holds a lock on it (LOCK), so that another copy of the program doesn't write to it as well: each would remove what only the other has seen. The lock ends with the process
--     wait(ms) -> the questions since the last call, each a packed list (search.index_protocol), or nil when the program is gone; ms: the longest time to wait, -1 for no limit. say(text): sends an answer: one per question, in the same order
--     remove(path): deletes a file that is corrupt
--   filing.file(ask, path, ask_to_search, listen) -> a Filed: the program's interface to the file with this path: the functions of search.index_file's File, each with a Told
--     listen(path, hear): nil if nothing keeps indexes in the process; then `kept` fails
--     kept(what, rest, told): a question to what keeps this index (search.index_maintenance), which comes before other waiting ones. heard(hear): hear(list) for what it says by itself; nil: no more
--     take_out: runs immediately, before other waiting questions, and overwrites the deleted data. delete(told): deletes the whole file
--     ask(question, is_urgent, told): is_urgent: someone is waiting for the answer. The process may have been restarted, which closes everything it had open; the result is then "not now"
--     list_left(count, told): as list_unread, for somebody who waits
--     look_up(keys, names, told): search.index_file's, asked of the process that searches
--     count(names, told): Counts: count: of all things; so: how many have the yes or no of that name with yes. count_unread, count_failed: of texts
--     search(conditions, below, told): below: only things whose keys begin with this. looked_at_unix_seconds: when the last complete pass was, nil if there was none. go_on: nil after the last part
local c_sqlite = require("c.sqlite")
local filed = require("search.index_file")
local property = require("search.property")
local results = require("results")
local rows = require("object_store.sqlite_database")
local telling = require("search.index_protocol")

local M = {}

--: local Running = results.Operation
--: Keeping = { is_working = Function({}, { Boolean }), ask = Function({ String, String, List(String) }, { List(String) }), stop = Function({ String }, {}), close = Function({}, {}) }
--: Listen = Function({ String, Optional(Function({ List(String) }, {})) }, {})
--: Options = { wake = Optional(Function({ Function({}, {}), Optional(Number) }, {})), keeping = Optional(Function({ Ask, Function({ List(String) }, {}) }, { Keeping })), library = c_sqlite.Library, now_ms = Function({}, { Number }), wait = Function({ Number }, { Optional(List(String)) }), say = Function({ String }, {}), remove = Function({ String }, {}), is_only_read = Boolean }
--: Counts = { count = Number, count_unread = Number, count_failed = Number, true_counts_by_name = Map(String, Number) }
--: Ask = Function({ List(String), Boolean, results.ResultCallback(List(String)) }, { Running })
--: Begun = { token = String, is_whole = Boolean }
--: Answer = { found = List(filed.Found), looked_at_unix_seconds = Optional(Number), unread = List(filed.Unread), go_on = Optional(Function({ results.ResultCallback(Answer) }, { Running })) }
-- count: how many things the next part has at most
--: Searching = { search = filed.Search, count = Number }
--: local Nothing = results.NoValue
--: IndexFileClient = { kept = Function({ String, List(String), results.ResultCallback(List(String)) }, { Running }), heard = Function({ Optional(Function({ List(String) }, {})) }, {}), begin_pass = Function({ results.ResultCallback(Begun) }, { Running }), stamps = Function({ List(String), results.ResultCallback(List(String)) }, { Running }), put = Function({ List(filed.Thing), results.ResultCallback(Nothing) }, { Running }),
--:     keep = Function({ List(String), results.ResultCallback(Nothing) }, { Running }), keep_below = Function({ List(String), results.ResultCallback(Nothing) }, { Running }), take_out = Function({ List(String), Boolean, results.ResultCallback(Nothing) }, { Running }),
--:     end_pass = Function({ String, Boolean, Number, results.ResultCallback(Nothing) }, { Running }), list_unread = Function({ Number, results.ResultCallback(List(String)) }, { Running }), list_left = Function({ Number, results.ResultCallback(List(String)) }, { Running }), give_up = Function({ String, results.ResultCallback(Nothing) }, { Running }),
--:     search = Function({ List(property.Condition), String, results.ResultCallback(Answer) }, { Running }), count = Function({ List(String), results.ResultCallback(Counts) }, { Running }), close = Function({}, {}), delete = Function({ results.ResultCallback(Nothing) }, { Running }),
--:     look_up = Function({ List(String), List(String), results.ResultCallback(List(filed.IndexedItem)) }, { Running }) }

-- An answer is sent once it has this many things, or after this time with whatever has been found.
local COUNT, MOST, MS = 16, 256, 30
-- After this long without questions, deleted data is removed from the log.
local REST_MS = 1000
-- The maximum number of open searches. Some are never finished, for example because the window was closed.
local SEARCHES = 200
local AGAIN = "the index is no longer open"
-- The first text of what the process says without having been asked.
M.HEARD = "heard"
-- Behind the path of an index: a database that is only there to be locked.
M.LOCK = ".lock"

local function is_damaged(why)
	--: is(why, String)
	--: returns(Boolean)
	return why:find("malformed", 1, true) ~= nil or why:find("not a database", 1, true) ~= nil
end

function M.serve(options)
	--: is(options, Options)
	--: returns()
	local files, dirty, searches, order, locks = {}, {}, {}, {}, {}
	--: is(files, Map(String, filed.File)); is(dirty, Map(String, Boolean)); is(searches, Map(String, Searching)); is(order, List(String)); is(locks, Map(String, rows.Database))
	local function unlock(path)
		--: is(path, String)
		--: returns()
		local own = locks[path]
		locks[path] = nil
		if own then own:close() end
	end
	local function lock(path)
		--: is(path, String)
		--: returns()
		if locks[path] then return end
		local own, why = rows.open(options.library, path .. M.LOCK)
		if not own then error(why or "", 0) end
		if not pcall(function()
			own:run("begin exclusive")
		end) then
			own:close()
			error("another copy of the program is updating this index", 0)
		end
		locks[path] = own
	end
	local function drop(path)
		--: is(path, String)
		--: returns()
		local own = files[path]
		files[path], dirty[path] = nil, nil
		if own then own:close() end
	end
	local function open(path)
		--: is(path, String)
		--: returns(filed.File)
		local known = files[path]
		if known then return known end
		if not options.is_only_read then lock(path) end
		local own = { library = options.library, path = path, now_ms = options.now_ms, is_only_read = options.is_only_read } --: is(own, filed.Options)
		local made, why = filed.open(own)
		if not made and not options.is_only_read and is_damaged(why or "") then
			options.remove(path)
			made, why = filed.open(own)
		end
		if not made then error(why or "", 0) end
		files[path] = made
		return made
	end
	local function go_on(id, file, out)
		--: is(id, String); is(file, filed.File); is(out, List(String))
		--: returns()
		local own = searches[id]
		if not own then error(AGAIN, 0) end
		-- The first ones come quickly, and later ones many at a time.
		local found, is_end = own.search.go_on(own.count, MS)
		own.count = math.min(2 * own.count, MOST)
		out[#out + 1], out[#out + 2] = is_end and "yes" or "no", file:said("looked at")
		if is_end then searches[id] = nil end
		local unread = is_end and file:unread() or {}
		out[#out + 1] = tostring(#unread)
		for _, one in ipairs(unread) do out[#out + 1], out[#out + 2], out[#out + 3] = one.name, tostring(one.count), tostring(one.count_failed) end
		for _, one in ipairs(found) do out[#out + 1], out[#out + 2] = one.key, one.stamp end
	end
	local keeping = nil --: is(keeping, Optional(Keeping))
	local function answer(question)
		--: is(question, List(String))
		--: returns(List(String))
		local out, rest, path, what = { "done" }, {}, question[1] or "", question[2] or ""
		--: is(rest, List(String))
		if what:sub(1, 5) == "kept " then
			local kept = keeping
			if not kept then error("nothing keeps indexes here", 0) end
			for i = 3, #question do rest[#rest + 1] = question[i] end
			for _, one in ipairs(kept.ask(path, what:sub(6), rest)) do out[#out + 1] = one end
			return out
		end
		if what == "close" or what == "delete" then
			if keeping then keeping.stop(path) end
			drop(path)
			if what == "delete" then
				lock(path)
				options.remove(path)
			end
			unlock(path)
			if what == "delete" then options.remove(path .. M.LOCK) end
			return out
		end
		local file = open(path)
		if what == "begin" then
			local token, is_whole = file:begin_pass()
			out[2], out[3] = token, is_whole and "yes" or "no"
			return out
		elseif what == "unread" then
			for _, one in ipairs(file:list_unread(tonumber(question[3]) or 1)) do out[#out + 1] = one end
			return out
		elseif what == "look up" then
			-- How many keys, the keys, then the names.
			local count, keys = tonumber(question[3]) or 0, {} --: is(keys, List(String))
			for i = 1, count do keys[i] = question[3 + i] or "" end
			for i = 4 + count, #question do rest[#rest + 1] = question[i] end
			for _, one in ipairs(file:look_up(keys, rest)) do
				out[#out + 1] = one.stamp
				telling.put_properties(out, one.properties)
			end
			return out
		elseif what == "count" then
			for i = 3, #question do rest[#rest + 1] = question[i] end
			local count, so = file:count(rest)
			local unread, failed = 0, 0
			for _, one in ipairs(file:unread()) do unread, failed = unread + one.count, failed + one.count_failed end
			out[2], out[3], out[4] = tostring(count), tostring(unread), tostring(failed)
			for i, one in ipairs(so) do out[i + 4] = tostring(one) end
			return out
		elseif what == "search" then
			local id = question[3] or ""
			searches[id] = { search = file:search(telling.taker(question, 5).conditions(), question[4] or ""), count = COUNT }
			order[#order + 1] = id
			if #order > SEARCHES then searches[table.remove(order, 1) or ""] = nil end
			go_on(id, file, out)
			return out
		elseif what == "go on" then
			go_on(question[3] or "", file, out)
			return out
		elseif what == "put" then
			dirty[path] = true
			local taker, list = telling.taker(question, 3), {}
			--: is(list, List(filed.Thing))
			for i = 1, taker.number() do
				local key, stamp, is_known, unread = taker.text(), taker.text(), taker.text() == "yes", {}
				--: is(unread, List(String))
				for k = 1, taker.number() do unread[k] = taker.text() end
				list[i] = { key = key, stamp = stamp, properties = is_known and taker.properties() or nil, unread = unread }
			end
			file:put(list)
			return out
		end
		for i = 3, #question do rest[#rest + 1] = question[i] end
		if what == "stamps" then
			for _, one in ipairs(file:stamps(rest)) do out[#out + 1] = one end
			return out
		elseif what == "keep" then file:keep(rest)
		elseif what == "keep below" then file:keep_below(rest)
		else
			dirty[path] = true
			local first = table.remove(rest, 1) or ""
			if what == "take out" then
				file:take_out(rest, first == "tree")
				-- The write-ahead log still contains the deleted data, which must not remain readable.
				file:tidy()
			elseif what == "end" then file:end_pass(first, rest[1] == "all", tonumber(rest[2]) or 0)
			elseif what == "give up" then file:give_up(first)
			else error("an unknown question", 0) end
		end
		return out
	end
	local function reply(question)
		--: is(question, List(String))
		--: returns(List(String))
		local worked, out_or_why = pcall(function() return answer(question) end)
		if worked then return out_or_why end
		if is_damaged(out_or_why) then
			-- It's made anew when the next pass begins.
			local path = question[1] or ""
			pcall(function()
				drop(path)
				if not options.is_only_read then options.remove(path) end
			end)
			return { "again", AGAIN }
		end
		return { out_or_why == AGAIN and "again" or "failed", out_or_why }
	end
	local make, wake = options.keeping, options.wake
	if make and wake then
		keeping = make(function(question, _, told)
			local is_over = false
			wake(function()
				if is_over then return end
				is_over = true
				told(results.success(reply(question)))
			end, options.now_ms())
			return { cancel = function()
				if is_over then return end
				is_over = true
				told({ discriminator = "stopped" })
			end }
		end, function(list) options.say(telling.packed(list)) end)
	end
	while true do
		local asked = options.wait(next(dirty) and REST_MS or -1)
		if not asked then break end
		-- What keeps an index up to date asks without being in `asked`: while it works, the log isn't emptied every second, which copies all that was written since.
		if #asked == 0 and not (keeping and keeping.is_working()) then
			for path in pairs(dirty) do
				local file = files[path]
				if file then pcall(function()
					file:tidy()
				end) end
			end
			dirty = {}
		end
		for _, one in ipairs(asked) do
			options.say(telling.packed(reply(telling.unpacked(one))))
		end
	end
	if keeping then keeping.close() end
	for _, file in pairs(files) do file:close() end
	for _, own in pairs(locks) do own:close() end
end

local count_searches = 0

function M.file(ask, path, ask_to_search, listen)
	--: is(ask, Ask); is(path, String); is(ask_to_search, Ask); is(listen, Optional(Listen))
	--: returns(IndexFileClient)
	local function send_to(whom, what, rest, is_urgent, told)
		--: is(whom, Ask); is(what, String); is(rest, List(String)); is(is_urgent, Boolean); is(told, results.ResultCallback(List(String)))
		--: returns(Running)
		local question = { path, what }
		for i, one in ipairs(rest) do question[i + 2] = one end
		return whom(question, is_urgent, function(answer)
			if answer.discriminator ~= "done" then return told(answer) end
			local own = answer.value
			if own[1] == "done" then return told(answer) end
			if own[1] == "again" then return told({ discriminator = "not now", error_message = own[2] or "", again_in_ms = 0 }) end
			told(results.failed(own[2] or ""))
		end)
	end
	local function send(what, rest, is_urgent, told)
		--: is(what, String); is(rest, List(String)); is(is_urgent, Boolean); is(told, results.ResultCallback(List(String)))
		--: returns(Running)
		return send_to(ask, what, rest, is_urgent, told)
	end
	local function nothing(what, rest, told)
		--: is(what, String); is(rest, List(String)); is(told, results.ResultCallback(Nothing))
		--: returns(Running)
		return send(what, rest, false, function(answer) if answer.discriminator == "done" then told(results.success_without_value) else told(answer) end end)
	end
	-- The keys in an answer, after its first text.
	local function list(told)
		--: is(told, results.ResultCallback(List(String)))
		--: returns(results.ResultCallback(List(String)))
		return function(answer)
			--: is(answer, results.Result(List(String)))
			if answer.discriminator ~= "done" then return told(answer) end
			local all = {}
			--: is(all, List(String))
			for i = 2, #answer.value do all[i - 1] = answer.value[i] end
			told(results.success(all))
		end
	end
	local function hear(id, told)
		--: is(id, String); is(told, results.ResultCallback(Answer))
		--: returns(results.ResultCallback(List(String)))
		return function(answer)
			--: is(answer, results.Result(List(String)))
			if answer.discriminator ~= "done" then return told(answer) end
			local taker = telling.taker(answer.value, 2)
			local is_end, looked_at, unread, found = taker.text() == "yes", tonumber(taker.text()), {}, {}
			--: is(unread, List(filed.Unread)); is(found, List(filed.Found))
			local count = taker.number()
			for i = 1, count do
				local name = taker.text()
				local still = taker.number()
				unread[i] = { name = name, count = still, count_failed = taker.number() }
			end
			for i = 2 + 3 + count * 3, #answer.value, 2 do found[#found + 1] = { key = answer.value[i] or "", stamp = answer.value[i + 1] or "" } end
			local own = { found = found, looked_at_unix_seconds = looked_at, unread = unread, go_on = nil } --: is(own, Answer)
			if not is_end then own.go_on = function(told_more) return send_to(ask_to_search, "go on", { id }, true, hear(id, told_more)) end end
			told(results.success(own))
		end
	end
	return { kept = function(what, rest, told) return send("kept " .. what, rest, true, list(told)) end, heard = function(hear) if listen then listen(path, hear) end end, begin_pass = function(told)
		return send("begin", {}, false, function(answer)
			if answer.discriminator ~= "done" then return told(answer) end
			local begun = { token = answer.value[2] or "", is_whole = answer.value[3] == "yes" } --: is(begun, Begun)
			told(results.success(begun))
		end)
	end, stamps = function(keys, told) return send("stamps", keys, false, list(told)) end, put = function(things, told)
		--: is(things, List(filed.Thing))
		local out = { tostring(#things) }
		--: is(out, List(String))
		for _, one in ipairs(things) do
			local own = one.properties
			out[#out + 1], out[#out + 2], out[#out + 3], out[#out + 4] = one.key, one.stamp, own and "yes" or "no", tostring(#one.unread)
			for _, name in ipairs(one.unread) do out[#out + 1] = name end
			if own then telling.put_properties(out, own) end
		end
		return nothing("put", out, told)
	end, keep = function(keys, told) return nothing("keep", keys, told) end, keep_below = function(starts, told) return nothing("keep below", starts, told) end,
		take_out = function(keys, is_tree, told)
			local rest = { is_tree and "tree" or "" }
			for i, key in ipairs(keys) do rest[i + 1] = key end
			return send("take out", rest, true, function(answer) if answer.discriminator == "done" then told(results.success_without_value) else told(answer) end end)
		end, end_pass = function(token, is_all, looked_at, told) return nothing("end", { token, is_all and "all" or "", ("%.0f"):format(looked_at) }, told) end,
		look_up = function(keys, names, told)
			local rest = { tostring(#keys) } --: is(rest, List(String))
			for _, key in ipairs(keys) do rest[#rest + 1] = key end
			for _, name in ipairs(names) do rest[#rest + 1] = name end
			return send_to(ask_to_search, "look up", rest, true, function(answer)
				if answer.discriminator ~= "done" then return told(answer) end
				local taker, all = telling.taker(answer.value, 2), {} --: is(all, List(filed.IndexedItem))
				for i = 1, #keys do
					local stamp = taker.text()
					all[i] = { stamp = stamp, properties = taker.properties() }
				end
				told(results.success(all))
			end)
		end,
		list_unread = function(count, told) return send("unread", { tostring(count) }, false, list(told)) end, list_left = function(count, told) return send_to(ask_to_search, "unread", { tostring(count) }, true, list(told)) end, give_up = function(key, told) return nothing("give up", { key }, told) end,
		count = function(names, told)
			return send_to(ask_to_search, "count", names, true, function(answer)
				if answer.discriminator ~= "done" then return told(answer) end
				local own = answer.value
				local counts = { count = tonumber(own[2]) or 0, count_unread = tonumber(own[3]) or 0, count_failed = tonumber(own[4]) or 0, true_counts_by_name = {} } --: is(counts, Counts)
				for i, name in ipairs(names) do counts.true_counts_by_name[name] = tonumber(own[i + 4]) or 0 end
				told(results.success(counts))
			end)
		end,
		search = function(conditions, below, told)
			count_searches = count_searches + 1
			local id = tostring(count_searches)
			local rest = { id, below }
			telling.put_conditions(rest, conditions)
			return send_to(ask_to_search, "search", rest, true, hear(id, told))
		end, close = function()
			send_to(ask_to_search, "close", {}, false, function() end)
			send("close", {}, false, function() end)
		end, delete = function(told)
			send_to(ask_to_search, "close", {}, true, function() end)
			return nothing("delete", {}, told)
		end }
end

return M

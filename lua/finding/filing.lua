-- The process that maintains the indexes (finding.filed) and searches them, so that it doesn't block windows; and the interface to it.
--
--   filing.serve({ library, memory, now_ms, wait, say, remove }): returns when it's no longer needed
--     wait(ms) -> the questions since the last call, each a packed list (finding.telling), or nil when the program is gone; ms: the longest time to wait, -1 for no limit. say(text): sends an answer: one per question, in the same order
--     remove(path): deletes a file that is corrupt
--   filing.file(ask, path) -> a Filed: the program's interface to the file with this path: the functions of finding.filed's File, each with a Told
--     take_out: runs immediately, before other waiting questions, and overwrites the deleted data. delete(told): deletes the whole file
--     ask(question, is_urgent, told): is_urgent: someone is waiting for the answer. The process may have been restarted, which closes everything it had open; the result is then "not now"
--     search(conditions, told): looked_at_unix_seconds: when the last complete pass was, nil if there was none. go_on: nil after the last part
local c_rows = require("c.rows")
local filed = require("finding.filed")
local memories = require("bind.memory")
local property = require("finding.property")
local results = require("results")
local telling = require("finding.telling")

local M = {}

--: local Running = results.Running
--: Options = { library = c_rows.Library, memory = memories.Memory, now_ms = Function({}, { Number }), wait = Function({ Number }, { Optional(List(String)) }), say = Function({ String }, {}), remove = Function({ String }, {}) }
--: Ask = Function({ List(String), Boolean, results.Told(List(String)) }, { Running })
--: Begun = { token = String, is_whole = Boolean }
--: Answer = { found = List(filed.Found), looked_at_unix_seconds = Optional(Number), unread = List(filed.Unread), go_on = Optional(Function({ results.Told(Answer) }, { Running })) }
--: local Nothing = results.Nothing
--: Filed = { begin_pass = Function({ results.Told(Begun) }, { Running }), stamps = Function({ List(String), results.Told(List(String)) }, { Running }), put = Function({ List(filed.Thing), results.Told(Nothing) }, { Running }),
--:     keep = Function({ List(String), results.Told(Nothing) }, { Running }), keep_below = Function({ List(String), results.Told(Nothing) }, { Running }), take_out = Function({ List(String), Boolean, results.Told(Nothing) }, { Running }),
--:     end_pass = Function({ String, Boolean, Number, results.Told(Nothing) }, { Running }), list_unread = Function({ Number, results.Told(List(String)) }, { Running }), give_up = Function({ String, results.Told(Nothing) }, { Running }),
--:     search = Function({ List(property.Condition), results.Told(Answer) }, { Running }), close = Function({}, {}), delete = Function({ results.Told(Nothing) }, { Running }) }

-- An answer is sent once it has this many things, or after this time with whatever has been found.
local COUNT, MS = 16, 30
-- After this long without questions, deleted data is removed from the log.
local REST_MS = 1000
-- The maximum number of open searches. Some are never finished, for example because the window was closed.
local SEARCHES = 200
local AGAIN = "the index is no longer open"

function M.serve(options)
	--: is(options, Options)
	local files, dirty, searches, order = {}, {}, {}, {}
	--: is(files, Map(String, filed.File)); is(dirty, Map(String, Boolean)); is(searches, Map(String, filed.Search)); is(order, List(String))
	local function open(path)
		--: is(path, String)
		local known = files[path]
		if known then return known end
		local made, why = filed.open({ library = options.library, memory = options.memory, path = path, now_ms = options.now_ms })
		if not made and (why or ""):find("malformed", 1, true) or not made and (why or ""):find("not a database", 1, true) then
			options.remove(path)
			made, why = filed.open({ library = options.library, memory = options.memory, path = path, now_ms = options.now_ms })
		end
		if not made then error(why or "", 0) end
		files[path] = made
		return made
	end
	--: is_function(open, { String }, { filed.File })
	local function go_on(id, file, out)
		--: is(id, String); is(file, filed.File); is(out, List(String))
		local own = searches[id]
		if not own then error(AGAIN, 0) end
		local found, is_end = own.go_on(COUNT, MS)
		out[#out + 1], out[#out + 2] = is_end and "yes" or "no", file:said("looked at")
		if is_end then searches[id] = nil end
		local unread = is_end and file:unread() or {}
		out[#out + 1] = tostring(#unread)
		for _, one in ipairs(unread) do out[#out + 1], out[#out + 2], out[#out + 3] = one.name, tostring(one.count), tostring(one.count_failed) end
		for _, one in ipairs(found) do out[#out + 1], out[#out + 2] = one.key, one.stamp end
	end
	--: is_function(go_on, { String, filed.File, List(String) }, {})
	local function answer(question)
		--: is(question, List(String))
		local out, rest, path, what = { "done" }, {}, question[1] or "", question[2]
		--: is(rest, List(String))
		if what == "close" or what == "delete" then
			local own = files[path]
			files[path], dirty[path] = nil, nil
			if own then own:close() end
			if what == "delete" then options.remove(path) end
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
		elseif what == "search" then
			local id = question[3] or ""
			searches[id] = file:search(telling.taker(question, 4).conditions())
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
	--: is_function(answer, { List(String) }, { List(String) })
	while true do
		local asked = options.wait(next(dirty) and REST_MS or -1)
		if not asked then break end
		if #asked == 0 then
			for path in pairs(dirty) do
				local file = files[path]
				if file then attempt(function()
					file:tidy()
					return true
				end) end
			end
			dirty = {}
		end
		for _, one in ipairs(asked) do
			local out, why = attempt(function() return answer(telling.unpacked(one)) end)
			options.say(telling.packed(out or { why == AGAIN and "again" or "failed", why or "" }))
		end
	end
	for _, file in pairs(files) do file:close() end
end
--: is_function(M.serve, { Options }, {})

local count_searches = 0

function M.file(ask, path)
	--: is(ask, Ask); is(path, String)
	local function send(what, rest, is_urgent, told)
		--: is(what, String); is(rest, List(String)); is(is_urgent, Boolean); is(told, results.Told(List(String)))
		local question = { path, what }
		for i, one in ipairs(rest) do question[i + 2] = one end
		return ask(question, is_urgent, function(answer)
			if answer.is ~= "done" then return told(answer) end
			local own = answer.value
			if own[1] == "done" then return told(answer) end
			if own[1] == "again" then return told({ is = "not now", why = own[2] or "", again_in_ms = 0 }) end
			told(results.failed(own[2] or ""))
		end)
	end
	--: is_function(send, { String, List(String), Boolean, results.Told(List(String)) }, { Running })
	local function nothing(what, rest, told)
		--: is(what, String); is(rest, List(String)); is(told, results.Told(Nothing))
		return send(what, rest, false, function(answer) if answer.is == "done" then told(results.nothing) else told(answer) end end)
	end
	--: is_function(nothing, { String, List(String), results.Told(Nothing) }, { Running })
	-- The keys in an answer, after its first text.
	local function list(told)
		--: is(told, results.Told(List(String)))
		return function(answer)
			--: is(answer, results.Result(List(String)))
			if answer.is ~= "done" then return told(answer) end
			local all = {}
			--: is(all, List(String))
			for i = 2, #answer.value do all[i - 1] = answer.value[i] end
			told(results.done(all))
		end
	end
	--: is_function(list, { results.Told(List(String)) }, { results.Told(List(String)) })
	local function hear(id, told)
		--: is(id, String); is(told, results.Told(Answer))
		return function(answer)
			--: is(answer, results.Result(List(String)))
			if answer.is ~= "done" then return told(answer) end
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
			if not is_end then own.go_on = function(told_more) return send("go on", { id }, true, hear(id, told_more)) end end
			told(results.done(own))
		end
	end
	--: is_function(hear, { String, results.Told(Answer) }, { results.Told(List(String)) })
	return { begin_pass = function(told)
		return send("begin", {}, false, function(answer)
			if answer.is ~= "done" then return told(answer) end
			local begun = { token = answer.value[2] or "", is_whole = answer.value[3] == "yes" } --: is(begun, Begun)
			told(results.done(begun))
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
			return send("take out", rest, true, function(answer) if answer.is == "done" then told(results.nothing) else told(answer) end end)
		end, end_pass = function(token, is_all, looked_at, told) return nothing("end", { token, is_all and "all" or "", ("%.0f"):format(looked_at) }, told) end,
		list_unread = function(count, told) return send("unread", { tostring(count) }, false, list(told)) end, give_up = function(key, told) return nothing("give up", { key }, told) end,
		search = function(conditions, told)
			count_searches = count_searches + 1
			local id = tostring(count_searches)
			local rest = { id }
			telling.put_conditions(rest, conditions)
			return send("search", rest, true, hear(id, told))
		end, close = function() send("close", {}, false, function() end) end, delete = function(told) return nothing("delete", {}, told) end }
end
--: is_function(M.file, { Ask, String }, { Filed })

return M

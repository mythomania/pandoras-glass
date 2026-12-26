-- What all impls of a session that runs here have in common: who follows it, what was heard of it so far, and what it waits for.
--
--   running.new(options) -> a Live. options:
--     tools, known, id: agent_sessions.known's. about
--     earlier: list_entries of what was before it ran here, or nil. find_usage. talk
--   Live: session, permissions: for whoever started it
--     add(entry), change(entry): the same one as it is now. writing(is_thought, piece)
--     set_working(whether)
--     ask_permission(key, does, why, who_asks, answer, alike), ask_question(key, questions, answer): key: what no other open one has. It's open until settle(key), or until it's
--       answered: answer(Decision) or answer(answers) -> why it can't be said to the program, or nil
--     end_it(why): the program is gone
--     is_ended()
--     wait_until_idle(told): done once it doesn't work any more
--   running.until_now(tools, session, told): what lists the entries that the session has now, also once there are more
--   running.up_to(list, entry) -> what lists this entry and those before it. list: a list_entries that has it
local known_ones = require("agent_sessions.known")
local results = require("results")
local sessions = require("agent_sessions.session")

local M = {}

--: local Running = results.Running
--: local Told = results.Told(results.Nothing)
--: Options = { tools = results.Tools, known = known_ones.Known, id = String, about = sessions.About, earlier = Optional(Function({ results.Told(results.Part(sessions.Entry)) }, { results.Running })), find_usage = Function({ results.Told(sessions.Usage) }, { Running }), talk = sessions.Talk }
--: Decision = { is = "allow" }
--: Alike = { is = "allow alike" }
--: Refuse = { is = "refuse", why = String }
--: Answer = OneOf(Decision, Alike, Refuse)
--: Decide = Function({ Answer }, { Optional(String) })
--: Reply = Function({ List(List(sessions.Chosen)) }, { Optional(String) })
--: Open = { key = String, wait = sessions.Wait, request = Optional(sessions.Request) }
--: Live = { session = sessions.Session, permissions = sessions.Permissions, add = Function({ sessions.Entry }, {}), change = Function({ sessions.Entry }, {}), writing = Function({ Boolean, String }, {}), set_working = Function({ Boolean }, {}), ask_permission = Function({ String, sessions.Doing, Optional(String), Optional(String), Decide, Optional(String) }, {}), ask_question = Function({ String, List(sessions.Question), Reply }, {}), settle = Function({ String }, {}), end_it = Function({ String }, {}), is_ended = Function({}, { Boolean }), wait_until_idle = Function({ Told }, { Running }) }

local AT_ONCE = 50
local NOT_OPEN = "it isn't open any more"

function M.until_now(tools, session, told)
	--: is(tools, results.Tools)
	--: is(session, sessions.Session)
	--: is(told, results.Told(Function({ results.Told(results.Part(sessions.Entry)) }, { results.Running })))
	return session.list_entries(function(result)
		if result.is ~= "done" then return told(result) end
		told(results.done(function(hear)
			--: is(hear, results.Told(results.Part(sessions.Entry)))
			return results.later(tools, hear, result)
		end))
	end)
end
--: is_function(M.until_now, { results.Tools, sessions.Session, results.Told(Function({ results.Told(results.Part(sessions.Entry)) }, { results.Running })) }, { Running })

function M.up_to(list, entry)
	--: is(list, Function({ results.Told(results.Part(sessions.Entry)) }, { results.Running }))
	--: is(entry, sessions.Entry)
	return function(told)
		--: is(told, results.Told(results.Part(sessions.Entry)))
		local steps = results.steps()
		local function look(result)
			--: is(result, results.Result(results.Part(sessions.Entry)))
			if result.is ~= "done" then return told(result) end
			local left, is_there = {}, false
			--: is(left, List(sessions.Entry))
			for _, one in ipairs(result.value.items) do
				if one.is_same_as(entry) then is_there = true end
				if is_there then left[#left + 1] = one end
			end
			local more = result.value.list_more
			if is_there or not more then return told(results.part(left, more)) end
			steps.now(more(look))
		end
		--: is(look, results.Told(results.Part(sessions.Entry)))
		steps.now(list(look))
		return steps.running
	end
end
--: is_function(M.up_to, { Function({ results.Told(results.Part(sessions.Entry)) }, { results.Running }), sessions.Entry }, { Function({ results.Told(results.Part(sessions.Entry)) }, { results.Running }) })

function M.new(options)
	--: is(options, Options)
	local tools, known = options.tools, options.known
	local entries, places, followers, watchers, open, idle = {}, {}, {}, {}, {}, {}
	--: is(entries, List(sessions.Entry)); is(places, Map(String, Number)); is(open, List(Open))
	--: is(followers, List(results.Follower(sessions.Happening))); is(watchers, List(results.Follower(sessions.Asking))); is(idle, List(Told))
	local is_working, ended = false, nil
	--: is(ended, Optional(String))

	local function tell(happening)
		--: is(happening, sessions.Happening)
		-- Whoever hears can stop to follow, or begin.
		local all = { unpack(followers) }
		for _, one in ipairs(all) do one.heard(happening) end
	end
	--: is_function(tell, { sessions.Happening }, {})
	local function tell_watchers(asking)
		--: is(asking, sessions.Asking)
		local all = { unpack(watchers) }
		for _, one in ipairs(all) do one.heard(asking) end
	end
	--: is_function(tell_watchers, { sessions.Asking }, {})
	local function state()
		local why = ended
		if why then return { is = "ended", why = why } end
		if #open > 0 then
			local all = {}
			--: is(all, List(sessions.Wait))
			for i, one in ipairs(open) do all[i] = one.wait end
			return { is = "waiting", waits_for = all }
		end
		if is_working then return { is = "working" } end
		return { is = "idle" }
	end
	--: is_function(state, {}, { sessions.State })
	local function tell_state()
		local now = state()
		tell({ is = "state", state = now })
		if now.is ~= "idle" and now.is ~= "ended" then return end
		local all = idle
		idle = {}
		for _, one in ipairs(all) do one(results.nothing) end
	end

	-- Added to the end of `list`, and told at first what `begin` says.
	local function follow(list, follower, begin)
		--: is(list, List(results.Follower(T)))
		--: is(follower, results.Follower(T))
		--: is(begin, Function({ results.Follower(T) }, {}))
		local is_over = false
		tools.wake(function()
			if is_over then return end
			list[#list + 1] = follower
			follower.started({ can_have_missed_some = false })
			begin(follower)
		end, tools.now_ms())
		return { stop = function()
			is_over = true
			for i, one in ipairs(list) do if one == follower then return table.remove(list, i) end end
		end }
	end
	--: is_function(follow, { List(results.Follower(T)), results.Follower(T), Function({ results.Follower(T) }, {}) }, { Running })

	-- from: how many of `all` are left, the newest first.
	local function list(all, from, told)
		--: is(all, List(sessions.Entry))
		--: is(from, Number)
		--: is(told, results.Told(results.Part(sessions.Entry)))
		local part, last = {}, math.max(0, from - AT_ONCE)
		--: is(part, List(sessions.Entry))
		for i = from, last + 1, -1 do part[#part + 1] = all[i] end
		local more = options.earlier
		if last > 0 then more = function(hear) return list(all, last, hear) end end
		return results.later(tools, told, results.part(part, more))
	end
	--: is_function(list, { List(sessions.Entry), Number, results.Told(results.Part(sessions.Entry)) }, { Running })

	local function settle(key)
		--: is(key, String)
		for i, one in ipairs(open) do
			if one.key == key then
				table.remove(open, i)
				local request = one.request
				if request then tell_watchers({ is = "settled", request = request }) end
				return tell_state()
			end
		end
	end
	--: is_function(settle, { String }, {})
	local function is_open(key)
		--: is(key, String)
		for _, one in ipairs(open) do if one.key == key then return true end end
		return false
	end
	--: is_function(is_open, { String }, { Boolean })
	local function answered(key, told, say)
		--: is(key, String)
		--: is(told, Told)
		--: is(say, Function({}, { Optional(String) }))
		if not is_open(key) then return results.later(tools, told, results.failed(NOT_OPEN)) end
		local why = say()
		if why then return results.later(tools, told, results.failed(why)) end
		local running = results.later(tools, told, results.nothing)
		settle(key)
		-- It's said already, so it can't be stopped.
		return { stop = function() return running end }
	end
	--: is_function(answered, { String, Told, Function({}, { Optional(String) }) }, { Running })

	local session = { about = options.about, is_same_as = known.is_session(options.id), list_entries = function(told)
		local all = {}
		--: is(all, List(sessions.Entry))
		for i, one in ipairs(entries) do all[i] = one end
		return list(all, #all, told)
	end, find_usage = options.find_usage, follow = function(follower) return follow(followers, follower, function(own) own.heard({ is = "state", state = state() }) end) end, talk = options.talk } --: is(session, sessions.Session)
	known.session(options.id, session)

	local requests = weak_map() --: is(requests, Map(sessions.Request, String))
	return { session = session, permissions = { follow_requests = function(follower)
		return follow(watchers, follower, function(own)
			for _, one in ipairs({ unpack(open) }) do
				local request = one.request
				if request then own.heard({ is = "asked", request = request }) end
			end
		end)
	end }, add = function(entry)
		--: is(entry, sessions.Entry)
		entries[#entries + 1] = entry
		local id = known.entry_id(entry)
		if id then places[id.id] = #entries end
		tell({ is = "added", entry = entry })
	end, change = function(entry)
		--: is(entry, sessions.Entry)
		local id = known.entry_id(entry)
		local place = id and places[id.id]
		if place then entries[place] = entry end
		tell({ is = "changed", entry = entry })
	end, writing = function(is_thought, piece) tell({ is = "writing", is_thought = is_thought, piece = piece }) end, set_working = function(whether)
		if whether == is_working then return end
		is_working = whether
		if #open == 0 and not ended then tell_state() end
	end, ask_permission = function(key, does, why, who_asks, answer, alike)
		local request = { does = does, why = why, who_asks = who_asks, is_same_as = function(other) return requests[other] == key end,
			allow = function(told) return answered(key, told, function() return answer({ is = "allow" }) end) end,
			refuse = function(reason, told) return answered(key, told, function() return answer({ is = "refuse", why = reason }) end) end,
			allow_alike = alike and { covers = alike, allow = function(told) return answered(key, told, function() return answer({ is = "allow alike" }) end) end } } --: is(request, sessions.Request)
		requests[request] = key
		open[#open + 1] = { key = key, wait = { is = "permission", does = does }, request = request }
		tell_watchers({ is = "asked", request = request })
		tell_state()
	end, ask_question = function(key, questions, answer)
		open[#open + 1] = { key = key, wait = { is = "question", questions = questions, answer = function(answers, told)
			if #answers ~= #questions then return results.later(tools, told, results.failed("there are " .. #questions .. " questions, and " .. #answers .. " answers")) end
			return answered(key, told, function() return answer(answers) end)
		end } }
		tell_state()
	end, settle = settle, end_it = function(why)
		if ended then return end
		ended, is_working = why, false
		local all = open
		open = {}
		for _, one in ipairs(all) do
			local request = one.request
			if request then tell_watchers({ is = "settled", request = request }) end
		end
		tell_state()
	end, is_ended = function() return ended ~= nil end, wait_until_idle = function(told)
		local now = state().is
		if now == "idle" or now == "ended" then return results.later(tools, told, results.nothing) end
		idle[#idle + 1] = told
		return { stop = function() end }
	end }
end
--: is_function(M.new, { Options }, { Live })

return M

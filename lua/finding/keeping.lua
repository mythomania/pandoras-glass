-- Indexes that are kept up to date in the process that writes them (finding.filing), so that the program only starts that, hears how far it is, and searches: listing a source, reading its texts
-- and putting them into the file take the processor for minutes, which the program's own process owes to whoever types. docs/finding.md, "Where an index is kept up to date".
--
--   keeping.here({ make, now_ms, wake }) -> what filing.serve takes as `keeping`
--     make(filed, given, changed) -> a Keeper, or nil and why: that of an Indexed (finding.indexed) which indexes this file; given: what the program gave to `there`. changed(): what it tells is another now
--     Keeper: kept, waiting, queue, look_again, hold, close: the Indexed's. mark(): a text that the program is told when it changes, for what the source's other half there has to know
--   keeping.there({ tools, filed, given, changed, log, marked }) -> finding.indexed's Apart, for the Indexed in the program that searches this file. filed: of finding.indexes, with `kept`
--     marked(): the Keeper's mark is another one than before. log(line): as indexed's
--
-- The program asks with Filed's `kept`, and is told with `heard`, at most every SAY_MS, whenever the state is another. If the process ends, it's started again, and the Keeper there begins with a look at
-- everything, so what was only known to the one that ended isn't lost.
local filing = require("finding.filing")
local indexed = require("finding.indexed")
local results = require("results")
local telling = require("finding.telling")

local M = {}

--: local Running = results.Running
--: local Nothing = results.Nothing
--: Keeper = { kept = Function({}, { indexed.Kept }), waiting = Function({}, { List(String) }), queue = Function({ List(String) }, {}), look_again = Function({ results.Told(Nothing) }, { Running }), hold = Function({ Boolean }, {}),
--:     close = Function({}, {}), mark = Function({}, { String }) }
--: Make = Function({ filing.Filed, List(String), Function({}, {}) }, { Optional(Keeper), Optional(String) })
--: Here = { make = Make, now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}) }
-- asked, done: how many looks at everything the program has asked for, and up to which they have ended. pass_why: why the last of them failed, or ""
--: One = { keeper = Keeper, given = String, asked = Number, done = Number, pass_why = String, is_due = Boolean, say = Function({}, {}) }
--: There = { tools = indexed.Tools, filed = filing.Filed, given = List(String), changed = Function({}, {}), log = Function({ String }, {}), marked = Function({}, {}) }
--: Asked = { told = results.Told(Nothing), n = Optional(Number), is_over = Boolean }

-- How often the program is told at most (ms). The delay before the process is asked again after it couldn't be.
local SAY_MS, AGAIN_MS = 250, 5000
local NOT_KEPT = "this index isn't kept up to date here"

local function yes(so) return so and "yes" or "no" end
--: is_function(yes, { Boolean }, { String })

function M.here(o)
	--: is(o, Here)
	return function(ask, say)
		--: is(ask, filing.Ask); is(say, Function({ List(String) }, {}))
		local kept = {} --: is(kept, Map(String, One))
		local function put_state(one, out)
			--: is(one, Optional(One)); is(out, List(String))
			if not one then
				out[#out + 1] = "none"
				return
			end
			local now = one.keeper.kept()
			local why = now.why
			for _, text in ipairs({ "kept", yes(now.is_whole), yes(now.is_known), yes(now.is_heard), yes(now.is_working), yes(why ~= nil), why or "", tostring(one.done), one.pass_why, one.keeper.mark(), tostring(#now.losses) }) do out[#out + 1] = text end
			for _, loss in ipairs(now.losses) do
				local since = loss.since_unix_seconds
				out[#out + 1], out[#out + 2], out[#out + 3] = loss.what, loss.why, since and ("%.0f"):format(since) or ""
			end
		end
		--: is_function(put_state, { Optional(One), List(String) }, {})
		local function changed(one)
			--: is(one, One)
			if one.is_due then return end
			one.is_due = true
			o.wake(one.say, o.now_ms() + SAY_MS)
		end
		--: is_function(changed, { One }, {})
		local function stop(path)
			--: is(path, String)
			local one = kept[path]
			if not one then return end
			kept[path] = nil
			o.wake(one.say, nil)
			one.keeper.close()
		end
		--: is_function(stop, { String }, {})
		local function start(path, given)
			--: is(path, String); is(given, List(String))
			local text, known = telling.packed(given), kept[path]
			if known and known.given == text then return known end
			stop(path)
			local made = nil --: is(made, Optional(One))
			local keeper, why = o.make(filing.file(ask, path, ask, nil), given, function() if made then changed(made) end end)
			if not keeper then error(why or "it can't be indexed", 0) end
			local one = { keeper = keeper, given = text, asked = 0, done = 0, pass_why = "", is_due = false, say = function() end } --: is(one, One)
			one.say = function()
				one.is_due = false
				if kept[path] ~= one then return end
				local out = { filing.HEARD, path } --: is(out, List(String))
				put_state(one, out)
				say(out)
			end
			made = one
			kept[path] = one
			return one
		end
		--: is_function(start, { String, List(String) }, { One })
		return { ask = function(path, what, rest)
			--: is(path, String); is(what, String); is(rest, List(String))
			local out = {} --: is(out, List(String))
			if what == "start" then
				put_state(start(path, rest), out)
				return out
			elseif what == "stop" then
				stop(path)
				return out
			end
			local one = kept[path]
			if what == "state" then
				put_state(one, out)
				return out
			end
			if not one then error(NOT_KEPT, 0) end
			if what == "again" then
				one.asked = one.asked + 1
				local n = one.asked
				one.keeper.look_again(function(result)
					if kept[path] ~= one then return end
					one.done, one.pass_why = math.max(one.done, n), result.is == "done" and "" or results.why(result)
					changed(one)
				end)
				out[1] = tostring(n)
			elseif what == "waiting" then
				local most = tonumber(rest[1]) or 0
				for _, key in ipairs(one.keeper.waiting()) do if #out < most then out[#out + 1] = key end end
			elseif what == "queue" then one.keeper.queue(rest)
			elseif what == "hold" then one.keeper.hold(rest[1] == "yes")
			else error("an unknown question", 0) end
			return out
		end, is_working = function()
			for _, one in pairs(kept) do if one.keeper.kept().is_working then return true end end
			return false
		end, stop = stop, close = function()
			local all = {} --: is(all, List(String))
			for path in pairs(kept) do all[#all + 1] = path end
			for _, path in ipairs(all) do stop(path) end
		end }
	end
end
--: is_function(M.here, { Here }, { Function({ filing.Ask, Function({ List(String) }, {}) }, { filing.Keeping }) })

function M.there(o)
	--: is(o, There)
	local tools, filed = o.tools, o.filed
	local now = { is_whole = false, is_known = false, is_heard = false, is_working = true, why = nil, losses = {} } --: is(now, indexed.Kept)
	local is_started, is_closed, is_held, early, mark, done, pass_why = false, false, nil, {}, nil, 0, ""
	--: is(is_started, Boolean); is(is_closed, Boolean); is(is_held, Optional(Boolean)); is(early, List(String)); is(mark, Optional(String)); is(done, Number); is(pass_why, String)
	local asked = {} --: is(asked, List(Asked))
	local function nothing(_) end
	--: is(nothing, results.Told(List(String)))

	local function tell(one, result)
		--: is(one, Asked); is(result, results.Result(Nothing))
		if one.is_over then return end
		one.is_over = true
		one.told(result)
	end
	--: is_function(tell, { Asked, results.Result(Nothing) }, {})
	-- Tells those whose look at everything has ended. with: what all of them are told instead, because nobody will know.
	local function tell_asked(with)
		--: is(with, Optional(results.Result(Nothing)))
		local left, ended = {}, {}
		--: is(left, List(Asked)); is(ended, List(Asked))
		for _, one in ipairs(asked) do
			local n = one.n
			if one.is_over then continue end
			if with and n or n and n <= done then ended[#ended + 1] = one else left[#left + 1] = one end
		end
		asked = left
		for _, one in ipairs(ended) do tell(one, with or pass_why == "" and results.nothing or results.failed(pass_why)) end
	end
	--: is_function(tell_asked, { Optional(results.Result(Nothing)) }, {})
	local function ask_again(one)
		--: is(one, Asked)
		filed.kept("again", {}, function(answer)
			if answer.is ~= "done" then return tell(one, answer) end
			one.n = tonumber(answer.value[1]) or 0
			tell_asked(nil)
		end)
	end
	--: is_function(ask_again, { Asked }, {})

	-- Takes the state from what the process said, from that place on. Whether there was one.
	local function take(list, from)
		--: is(list, List(String)); is(from, Number)
		local taker = telling.taker(list, from)
		if taker.text() ~= "kept" then return false end
		local new = { is_whole = taker.text() == "yes", is_known = taker.text() == "yes", is_heard = taker.text() == "yes", is_working = taker.text() == "yes", why = nil, losses = {} } --: is(new, indexed.Kept)
		local has_why, why = taker.text() == "yes", taker.text()
		if has_why then new.why = why end
		done, pass_why = taker.number(), taker.text()
		local marked = taker.text()
		for i = 1, taker.number() do
			local what, loss_why, since = taker.text(), taker.text(), tonumber(taker.text())
			new.losses[i] = { what = what, why = loss_why, since_unix_seconds = since }
		end
		if new.why and new.why ~= now.why then o.log("the index isn't complete for now: " .. (new.why or "")) end
		now = new
		if mark and mark ~= marked then o.marked() end
		mark = marked
		tell_asked(nil)
		return true
	end
	--: is_function(take, { List(String), Number }, { Boolean })

	local start
	local function fail(why, again_in_ms)
		--: is(why, String); is(again_in_ms, Number)
		if why ~= now.why then o.log("the index isn't complete for now: " .. why) end
		now = { is_whole = now.is_whole, is_known = false, is_heard = false, is_working = false, why = why, losses = now.losses }
		tools.wake(start, tools.now_ms() + again_in_ms)
		o.changed()
	end
	--: is_function(fail, { String, Number }, {})
	start = function()
		if is_closed or is_started then return end
		filed.kept("start", o.given, function(answer)
			if is_closed or is_started or answer.is == "stopped" then return end
			if answer.is ~= "done" then return fail(results.why(answer), answer.is == "not now" and answer.again_in_ms or AGAIN_MS) end
			if not take(answer.value, 1) then return fail(NOT_KEPT, AGAIN_MS) end
			is_started = true
			if is_held ~= nil then filed.kept("hold", { yes(is_held == true) }, nothing) end
			if #early > 0 then filed.kept("queue", early, nothing) end
			early = {}
			for _, one in ipairs(asked) do if not one.n and not one.is_over then ask_again(one) end end
			o.changed()
		end)
	end
	--: is_function(start, {}, {})
	filed.heard(function(list)
		if is_closed then return end
		if list[3] == "ended" then
			if not is_started then return end
			is_started = false
			tell_asked({ is = "not now", why = "the indexing process ended unexpectedly", again_in_ms = AGAIN_MS })
			return fail("the indexing process ended unexpectedly", 0)
		end
		if is_started and take(list, 3) then o.changed() end
	end)
	tools.wake(start, tools.now_ms())

	return { state = function() return now end, list_waiting = function(most, told)
		--: is(most, Number); is(told, results.Told(List(String)))
		if not is_started then return results.later(tools, told, results.done({})) end
		return filed.kept("waiting", { ("%d"):format(most) }, told)
	end, queue = function(keys)
		--: is(keys, List(String))
		if #keys == 0 then return end
		if is_started then filed.kept("queue", keys, nothing) else for _, key in ipairs(keys) do early[#early + 1] = key end end
	end, look_again = function(told)
		--: is(told, results.Told(Nothing))
		local one = { told = told, n = nil, is_over = false } --: is(one, Asked)
		asked[#asked + 1] = one
		if is_started then ask_again(one) end
		return { stop = function() tell(one, { is = "stopped" }) end }
	end, hold = function(so)
		--: is(so, Boolean)
		is_held = so
		if is_started then filed.kept("hold", { yes(so) }, nothing) end
	end, close = function()
		if is_closed then return end
		is_closed = true
		tools.wake(start, nil)
		filed.heard(nil)
		if is_started then filed.kept("stop", {}, nothing) end
		local all = asked
		asked = {}
		for _, one in ipairs(all) do tell(one, { is = "stopped" }) end
	end }
end
--: is_function(M.there, { There }, { indexed.Apart })

return M

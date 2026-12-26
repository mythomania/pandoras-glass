-- Terminals that another process has: the other side of terminals.serving, over any way that leads there.
--
--   reaching({ tools, reach, environment }) -> terminal.Terminals, close(). reach: opened when something is wanted, and again whenever it breaks while somebody follows.
--     environment: what each program that is started from here gets, before what NewTerminal says
-- If the way breaks, what was typed or done and isn't answered is "unclear", as it can have arrived, and who follows hears again once it's mended. If then other terminals are
-- there than before, as that process was started anew, the earlier ones have an end of which nobody knows more.
local messages = require("things.messages")
local results = require("results")
local streams = require("net.streams")
local terminal = require("terminals.terminal")
local wire = require("terminals.wire")

--: local Nothing = results.Nothing
--: local Running = results.Running
--: local Terminal = terminal.Terminal
--: Options = { tools = results.Tools, reach = streams.Reach, environment = List(terminal.Variable) }
-- take(nil, trouble) if the way broke or there was none
--: Take = Function({ Optional(wire.From), Optional(results.Trouble) }, {})
-- changes: whether it can have done something without an answer. goes_on: it's asked again after a break. is_sent: over the way that is there now
--: Question = { put = Function({ wire.Out }, {}), take = Take, changes = Boolean, is_sent = Boolean, follows = Boolean }
--: Own = { number = Number, terminal = Terminal, instance = String }
--: Listener = { follower = results.Follower(List(Terminal)), has_begun = Boolean }

-- Until the next try (ms), twice as long each time.
local FIRST_MS, LONGEST_MS = 50, 5000

return function(options)
	--: is(options, Options)
	local tools = options.tools
	local link, instance, list, is_opening, is_closed, pause, last, last_why = nil, nil, nil, false, false, FIRST_MS, 0, ""
	--: is(link, Optional(streams.Link)); is(instance, Optional(String)); is(list, Optional(List(Terminal))); is(is_opening, Boolean); is(is_closed, Boolean); is(last_why, String)
	local cancel = nil --: is(cancel, Optional(Function({}, {})))
	local questions, owns, listening, waiting = {}, {}, {}, {}
	--: is(questions, Map(Number, Question)); is(owns, List(Own)); is(listening, List(Listener)); is(waiting, List(Function({ results.Result(List(Terminal)) }, {})))
	local own_of = weak_map() --: is(own_of, Map(Terminal, Own))
	local open

	local function send(id, one)
		--: is(id, Number)
		--: is(one, Question)
		local way = link
		if not way or not instance then return end
		local out = wire.out()
		out:number(id)
		one.put(out)
		one.is_sent = true
		way:send(messages.framed(out:bytes()))
	end
	local function stop_there(id)
		--: is(id, Number)
		local way, out = link, wire.out()
		out:number(id)
		out:text("stop")
		if way then way:send(messages.framed(out:bytes())) end
	end
	local function is_wanted()
		for _, one in pairs(questions) do if one.follows or not one.is_sent then return true end end
		return #listening > 0 or #waiting > 0
	end
	local function in_order()
		local ids = {}
		--: is(ids, List(Number))
		for id in pairs(questions) do ids[#ids + 1] = id end
		table.sort(ids)
		return ids
	end
	--: is_function(in_order, {}, { List(Number) })

	local function broke(why)
		--: is(why, String)
		local was_open = instance ~= nil
		if link then link:close() end
		link, instance, list, is_opening, last_why = nil, nil, nil, false, why
		if is_closed then return end
		for _, id in ipairs(in_order()) do
			local one = questions[id]
			if one and one.follows then
				one.is_sent = false
				one.take(nil, results.failed(why))
			elseif one and (one.is_sent or not was_open) then
				questions[id] = nil
				if one.is_sent and one.changes then one.take(nil, { is = "unclear", why = why }) else one.take(nil, { is = "not now", why = why, again_in_ms = nil }) end
			end
		end
		local asked = waiting
		waiting = {}
		for _, told in ipairs(asked) do told({ is = "not now", why = why, again_in_ms = nil }) end
		for _, one in ipairs(listening) do one.follower.interrupted(why) end
		if is_wanted() then
			tools.wake(open, tools.now_ms() + pause)
			pause = math.min(LONGEST_MS, pause * 2)
		end
	end

	local function ask(question)
		--: is(question, Question)
		last = last + 1
		local id = last
		questions[id] = question
		if link then send(id, question) else open() end
		return { stop = function()
			if questions[id] ~= question then return end
			if question.is_sent and not question.follows then
				return stop_there(id)
			end
			questions[id] = nil
			if question.follows then
				if question.is_sent then stop_there(id) end
				return
			end
			tools.wake(function() question.take(nil, { is = "stopped" }) end, tools.now_ms())
		end }, id
	end
	--: is_function(ask, { Question }, { Running, Number })

	-- One without a value.
	local function change(own, what, put, told)
		--: is(own, Own)
		--: is(what, String)
		--: is(put, Function({ wire.Out }, {}))
		--: is(told, results.Told(Nothing))
		if instance and own.instance ~= instance then return results.later(tools, told, results.failed("what kept this terminal has ended, and with it the program")) end
		return (ask({ put = function(out)
			out:text(what)
			out:number(own.instance == instance and own.number or -1)
			put(out)
		end, changes = true, is_sent = false, follows = false, take = function(from, trouble)
			local why = trouble or from and wire.take_trouble(from)
			if why then told(why) else told(results.nothing) end
		end }))
	end
	--: is_function(change, { Own, String, Function({ wire.Out }, {}), results.Told(Nothing) }, { Running })

	local function take_lines(told)
		--: is(told, results.Told(results.Part(terminal.Line)))
		local from_instance, id = nil, 0
		--: is(from_instance, Optional(String)); is(id, Number)
		local function take(from, trouble)
			--: is(from, Optional(wire.From))
			--: is(trouble, Optional(results.Trouble))
			local why = trouble or from and wire.take_trouble(from)
			if why or not from then
				if why then told(why) end
				return
			end
			local items, has_more = wire.take_list(from, wire.take_line), from:flag()
			from_instance = instance
			local more = nil --: is(more, Optional(Function({ results.Told(results.Part(terminal.Line)) }, { Running })))
			if has_more then more = function(own_told)
				if from_instance ~= instance then return results.later(tools, own_told, { is = "not now", why = "the way there broke, so the list has to begin again", again_in_ms = nil }) end
				local next_take, set_next = take_lines(own_told)
				local running, own_id = ask({ put = function(out)
					out:text("more")
					out:number(id)
				end, changes = false, is_sent = false, follows = false, take = next_take })
				set_next(own_id)
				return running
			end end
			told(results.part(items, more))
		end
		--: is(take, Take)
		return take, function(own_id) id = own_id end
	end
	--: is_function(take_lines, { results.Told(results.Part(terminal.Line)) }, { Take, Function({ Number }, {}) })

	local function none() end
	--: is_function(none, { wire.Out }, {})

	local function made(from, now)
		--: is(from, wire.From)
		--: is(now, String)
		local number, name = from:number(), from:text()
		local can_point, can_focus, can_resize, can_rename, has_history, can_forget = from:flag(), from:flag(), from:flag(), from:flag(), from:flag(), from:flag()
		for _, one in ipairs(owns) do
			if one.number == number and one.instance == now then
				one.terminal.name = name
				return one.terminal
			end
		end
		local own = nil --: is(own, Optional(Own))
		local function with(what, put, told)
			--: is(what, String)
			--: is(put, Function({ wire.Out }, {}))
			--: is(told, results.Told(Nothing))
			local it = own
			if not it then error("this isn't made yet") end
			return change(it, what, put, told)
		end
		--: is_function(with, { String, Function({ wire.Out }, {}), results.Told(Nothing) }, { Running })
		local function put_number(what)
			--: is(what, String)
			return function(out)
				out:text(what)
				-- One of an earlier process isn't there.
				out:number(now == instance and number or -1)
			end
		end
		--: is_function(put_number, { String }, { Function({ wire.Out }, {}) })

		local new_one = {
			name = name,
			is_same_as = function(other)
				local it = own_of[other]
				return it ~= nil and it.number == number and it.instance == now
			end,
			follow = function(follower)
				local got, has_begun, is_over, last_screen = wire.got(), false, false, nil
				--: is(last_screen, Optional(terminal.Screen))
				local steady = results.steady(follower)
				return (ask({ put = put_number("follow"), changes = false, is_sent = false, follows = true, take = function(from_there, trouble)
					if is_over then return end
					if trouble then
						got = wire.got()
						return steady.interrupted(results.why(trouble))
					end
					if not from_there then return end
					local kind = from_there:text()
					if kind == "heard" then
						local one = wire.take_happening(from_there, got)
						if one.is == "seen" then last_screen = one.screen else has_begun = true end
						steady.heard(one)
					elseif kind == "started" then
						local gap = from_there:flag()
						steady.started({ can_have_missed_some = gap or has_begun })
						has_begun = true
					elseif kind == "interrupted" then steady.interrupted(from_there:text())
					else
						-- The terminal isn't there any more.
						is_over = true
						local before = last_screen
						if not before then return steady.interrupted("what kept this terminal has ended, and with it the program") end
						if before.ending then return end
						steady.started({ can_have_missed_some = true })
						steady.heard({ is = "seen", screen = { columns = before.columns, rows = before.rows, cursor = nil, title = before.title, directory = before.directory, is_whole_page = before.is_whole_page,
							takes_pointer = false, takes_wheel = false, knows_pasting = false, colors = before.colors, waits_for = nil, progress = nil,
							ending = { is = "unclear", why = "what kept this terminal has ended" } } })
					end
				end }))
			end,
			read_screen = function(told)
				return (ask({ put = put_number("read"), changes = false, is_sent = false, follows = false, take = function(from_there, trouble)
					local why = trouble or from_there and wire.take_trouble(from_there)
					if why then told(why) elseif from_there then told(results.done(wire.take_screen(from_there, wire.got()))) end
				end }))
			end,
			type_text = function(typed, told) return with("type", function(out) out:text(typed.text) end, told) end,
			press = function(press, told) return with("press", function(out) wire.put_press(out, press) end, told) end,
			paste = function(paste, told) return with("paste", function(out)
				out:text(paste.text)
				out:flag(paste.may_run_lines)
			end, told) end,
			point = can_point and function(point, told) return with("point", function(out) wire.put_point(out, point) end, told) end or nil,
			tell_focus = can_focus and function(focus, told) return with("focus", function(out) out:flag(focus.is_in_front) end, told) end or nil,
			resize = can_resize and function(size, told) return with("resize", function(out) wire.put_size(out, size) end, told) end or nil,
			rename = can_rename and function(new_name, told) return with("rename", function(out) out:text(new_name) end, told) end or nil,
			ask_to_end = function(told) return with("ask to end", none, told) end,
			end_now = function(told) return with("end now", none, told) end,
			remove = function(told) return with("remove", none, told) end,
			history = has_history and {
				list_lines = function(told)
					local take, set = take_lines(told)
					local running, id = ask({ put = put_number("lines"), changes = false, is_sent = false, follows = false, take = take })
					set(id)
					return running
				end,
				forget = can_forget and function(told) return with("forget", none, told) end or nil,
			} or nil,
		}
		--: is(new_one, Terminal)
		local entry = { number = number, terminal = new_one, instance = now } --: is(entry, Own)
		own = entry
		owns[#owns + 1], own_of[new_one] = entry, entry
		return new_one
	end
	--: is_function(made, { wire.From, String }, { Terminal })

	local function heard(message)
		--: is(message, String)
		local from = wire.from(message)
		if not instance then
			local version = from:text()
			if version ~= wire.VERSION then error("what keeps the terminals is another version of this program: " .. version:sub(1, 100), 0) end
			instance, pause = from:text(), FIRST_MS
			for _, id in ipairs(in_order()) do
				local one = questions[id]
				if one then send(id, one) end
			end
			return
		end
		local now, id = instance, from:number()
		if id == 0 then
			if from:text() == "interrupted" then
				local why = from:text()
				for _, one in ipairs(listening) do one.follower.interrupted(why) end
				return
			end
			local all = wire.take_list(from, function() return made(from, now) end)
			-- Those that are gone needn't be known any more.
			local still = {}
			--: is(still, List(Own))
			for _, one in ipairs(owns) do for _, own in ipairs(all) do if own == one.terminal then still[#still + 1] = one end end end
			owns, list = still, all
			local asked = waiting
			waiting = {}
			for _, told in ipairs(asked) do told(results.done(all)) end
			for _, one in ipairs(listening) do
				one.follower.started({ can_have_missed_some = one.has_begun })
				one.has_begun = true
				one.follower.heard(all)
			end
			return
		end
		local one = questions[id]
		if not one then return end
		if not one.follows then questions[id] = nil end
		one.take(from, nil)
	end

	function open()
		if link or is_opening or is_closed or not is_wanted() then return end
		is_opening = true
		cancel = options.reach.open(function(stream, why)
			cancel = nil
			if not stream then return broke(why or "nobody is there") end
			is_opening = false
			local read = messages.reader()
			local own = nil --: is(own, Optional(streams.Link))
			own = streams.link(stream, { got = function(data)
				for _, message in ipairs(read(data)) do
					if link ~= own then return end
					local ok, trouble = attempt(function()
						heard(message)
						return true
					end)
					if not ok then return broke(trouble or "what came isn't understood") end
				end
			end, ended = function(ended_why) if link == own then broke(ended_why == "closed" and "what keeps the terminals has gone" or ended_why) end end, sent = nil })
			link = own
		end)
	end
	--: is_function(open, {}, {})

	local terminals = {
		list = function(told)
			local is_over = false
			local function tell(result)
				--: is(result, results.Result(List(Terminal)))
				if is_over then return end
				is_over = true
				told(result)
			end
			local now = list
			if now then tools.wake(function() tell(results.done(now)) end, tools.now_ms()) else
				waiting[#waiting + 1] = tell
				open()
			end
			return { stop = function() tools.wake(function() tell({ is = "stopped" }) end, tools.now_ms()) end }
		end,
		start = function(new, told)
			return (ask({ put = function(out)
				out:text("start")
				local environment = {}
				--: is(environment, List(terminal.Variable))
				for _, one in ipairs(options.environment) do environment[#environment + 1] = one end
				for _, one in ipairs(new.environment) do environment[#environment + 1] = one end
				wire.put_new(out, { name = new.name, words = new.words, directory = new.directory, environment = environment, size = new.size, unclear_codes = new.unclear_codes })
			end, changes = true, is_sent = false, follows = false, take = function(from, trouble)
				local why = trouble or from and wire.take_trouble(from)
				if why then told(why) elseif from and instance then told(results.done(made(from, instance))) end
			end }))
		end,
		follow_list = function(follower)
			local entry = { follower = results.steady(follower), has_begun = false } --: is(entry, Listener)
			listening[#listening + 1] = entry
			local now = list
			if now then
				tools.wake(function()
					if entry.has_begun then return end
					for _, one in ipairs(listening) do
						if one == entry then
							entry.has_begun = true
							entry.follower.started({ can_have_missed_some = false })
							entry.follower.heard(list or now)
						end
					end
				end, tools.now_ms())
			else open() end
			return { stop = function() for i, one in ipairs(listening) do if one == entry then table.remove(listening, i) return end end end }
		end,
	}
	--: is(terminals, terminal.Terminals)
	return terminals, function()
		is_closed = true
		if cancel then cancel() end
		if link then link:close() end
		link, questions, listening, waiting = nil, {}, {}, {}
	end
end

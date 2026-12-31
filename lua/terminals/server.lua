-- Terminals for programs in other processes, over a connection each: the other side is terminals.client, and terminals.protocol has what is between them.
--
--   serving({ terminals, tools, instance }) -> serve(stream, ended): hands the terminals to who is at the other end of it, who can do all that this one can. So who may connect
--     has to be settled before. ended(): once it's over. instance: a text that no other one has: which terminals the numbers mean
--   What comes: number of the question, what is wanted, and what belongs to it. "stop" and "more" name an earlier question
--   What goes: first the version and the instance. Then the number of the question and what became of it; for one that follows, each time. 0: the list
-- Who doesn't read as fast as a program writes gets fewer screens, not old ones.
local messages = require("object_store.length_prefixed_messages")
local results = require("results")
local streams = require("net.streams")
local terminal = require("terminals.terminal")
local wire = require("terminals.protocol")

--: local Nothing = results.NoValue
--: local Terminal = terminal.Terminal
--: Options = { terminals = terminal.Terminals, event_loop = results.EventLoop, instance = String }
--: Known = { number = Number, terminal = Terminal }

-- With more waiting to leave, no screen is added (bytes). And so many other happenings are kept for who doesn't read.
local FULL, MOST_KEPT = 262144, 200
-- So many lists of lines can be gone on with.
local MOST_LISTS = 64

return function(options)
	--: is(options, Options)
	-- For all connections, so that a number still means the same terminal after one broke.
	local terminals, last, known = options.terminals, 0, {}
	--: is(known, List(Known))
	return function(stream, ended)
		--: is(stream, streams.Stream)
		--: is(ended, Function({}, {}))
		local running, mores, flushes, order = {}, {}, {}, {}
		--: is(running, Map(Number, results.Operation)); is(flushes, Map(Number, Function({}, {}))); is(order, List(Number))
		--: is(mores, Map(Number, Function({ results.ResultCallback(results.ListPage(terminal.Line)) }, { results.Operation })))
		local link = nil --: is(link, Optional(streams.Link))
		local is_over = false

		local function say(out)
			--: is(out, wire.Out)
			--: returns()
			if link then link:send(messages.encode_message(out:bytes())) end
		end
		local function answer(id)
			--: is(id, Number)
			--: returns(wire.Out)
			local out = wire.create_writer()
			out:number(id)
			return out
		end

		local function number_of(own)
			--: is(own, Terminal)
			--: returns(Number)
			for _, one in ipairs(known) do if one.terminal.is_same_as(own) then return one.number end end
			last = last + 1
			local new_one = { number = last, terminal = own } --: is(new_one, Known)
			known[#known + 1] = new_one
			return last
		end
		local function put(out, own)
			--: is(out, wire.Out)
			--: is(own, Terminal)
			--: returns()
			local history = own.history
			out:number(number_of(own))
			out:text(own.name)
			out:flag(own.point ~= nil) out:flag(own.tell_focus ~= nil) out:flag(own.resize ~= nil) out:flag(own.rename ~= nil)
			out:flag(history ~= nil) out:flag(history ~= nil and history.forget ~= nil)
		end

		-- Tells how something without a value went.
		local function plain(id)
			--: is(id, Number)
			--: returns(results.ResultCallback(Nothing))
			local function told(result)
				--: is(result, results.Result(Nothing))
				running[id] = nil
				local out = answer(id)
				if result.discriminator == "done" then out:text("done") else wire.put_trouble(out, result) end
				say(out)
			end
			--: is(told, results.ResultCallback(Nothing))
			return told
		end
		local function refuse(id, why)
			--: is(id, Number)
			--: is(why, String)
			--: returns()
			local out = answer(id)
			wire.put_trouble(out, results.failed(why))
			say(out)
		end

		local function follow(id, own)
			--: is(id, Number)
			--: is(own, Terminal)
			--: returns(results.Operation)
			local sent, kept, latest = wire.create_sent_state(), {}, nil
			--: is(kept, List(terminal.Happening)); is(latest, Optional(terminal.Screen))
			local function tell(one)
				--: is(one, terminal.Happening)
				--: returns()
				local out = answer(id)
				out:text("heard")
				wire.put_happening(out, one, sent)
				say(out)
			end
			local function flush()
				if link and link:get_buffered_byte_count() > FULL then return end
				local screen, all = latest, kept
				latest, kept = nil, {}
				if screen then tell({ discriminator = "seen", screen = screen }) end
				for _, one in ipairs(all) do tell(one) end
			end
			flushes[id] = flush
			return own.follow({ on_started = function(gap)
				local out = answer(id)
				out:text("started")
				out:flag(gap.can_have_missed_events)
				say(out)
			end, on_interrupted = function(why)
				local out = answer(id)
				out:text("interrupted")
				out:text(why)
				say(out)
			end, on_event = function(one)
				if one.discriminator == "seen" then latest = one.screen else
					if #kept < MOST_KEPT then kept[#kept + 1] = one end
				end
				flush()
			end })
		end

		local function lines(id)
			--: is(id, Number)
			--: returns(results.ResultCallback(results.ListPage(terminal.Line)))
			local function told(result)
				--: is(result, results.Result(results.ListPage(terminal.Line)))
				running[id] = nil
				local out = answer(id)
				if result.discriminator ~= "done" then wire.put_trouble(out, result) else
					local more = result.value.list_more
					out:text("done")
					wire.put_list(out, result.value.items, wire.put_line)
					out:flag(more ~= nil)
					if more then
						mores[id], order[#order + 1] = more, id
						local oldest = #order > MOST_LISTS and table.remove(order, 1)
						if oldest then mores[oldest] = nil end
					end
				end
				say(out)
			end
			--: is(told, results.ResultCallback(results.ListPage(terminal.Line)))
			return told
		end

		local function with(id, what, from, own)
			--: is(id, Number)
			--: is(what, String)
			--: is(from, wire.From)
			--: is(own, Terminal)
			--: returns(results.Operation)
			local point, tell_focus, resize, rename, history = own.point, own.tell_focus, own.resize, own.rename, own.history
			if what == "follow" then return follow(id, own) end
			if what == "read" then return own.read_screen(function(result)
				running[id] = nil
				local out = answer(id)
				if result.discriminator == "done" then
					out:text("done")
					wire.put_screen(out, result.value, wire.create_sent_state())
				else wire.put_trouble(out, result) end
				say(out)
			end) end
			if what == "type" then return own.type_text({ text = from:text() }, plain(id)) end
			if what == "press" then return own.press(wire.take_press(from), plain(id)) end
			if what == "paste" then
				local text, may_run_lines = from:text(), from:flag()
				return own.paste({ text = text, may_run_lines = may_run_lines }, plain(id))
			end
			if what == "point" and point then return point(wire.take_point(from), plain(id)) end
			if what == "focus" and tell_focus then return tell_focus({ is_in_front = from:flag() }, plain(id)) end
			if what == "resize" and resize then return resize(wire.take_size(from), plain(id)) end
			if what == "rename" and rename then return rename(from:text(), plain(id)) end
			if what == "ask to end" then return own.ask_to_end(plain(id)) end
			if what == "end now" then return own.kill_process(plain(id)) end
			if what == "remove" then return own.remove(plain(id)) end
			if what == "lines" and history then return history.list_lines(lines(id)) end
			local forget = history and history.forget
			if what == "forget" and forget then return forget(plain(id)) end
			error("unknown request: " .. what, 0)
		end

		local function heard(message)
			--: is(message, String)
			--: returns()
			local from = wire.create_reader(message)
			local id, what = from:number(), from:text()
			if what == "stop" then
				local one = running[id]
				if one then one.cancel() end
				-- Who follows isn't told that it's over.
				if flushes[id] then running[id], flushes[id] = nil, nil end
			elseif what == "more" then
				local more = mores[from:number()]
				if more then running[id] = more(lines(id)) else refuse(id, "this list isn't kept any more") end
			elseif what == "start" then
				running[id] = terminals.start(wire.take_new(from), function(result)
					running[id] = nil
					local out = answer(id)
					if result.discriminator == "done" then
						out:text("done")
						put(out, result.value)
					else wire.put_trouble(out, result) end
					say(out)
				end)
			else
				local number = from:number()
				for _, one in ipairs(known) do
					if one.number == number then
						local own = with(id, what, from, one.terminal)
						running[id] = own
						return
					end
				end
				refuse(id, "this terminal no longer exists")
			end
		end

		local listing = nil --: is(listing, Optional(results.Operation))
		local function finish()
			if is_over then return end
			is_over = true
			if listing then listing.cancel() end
			for _, one in pairs(running) do one.cancel() end
			running, flushes, mores = {}, {}, {}
			if link then link:close() end
			ended()
		end
		local read = messages.create_message_decoder()
		link = streams.create_link(stream, { on_data = function(data)
			for _, message in ipairs(read(data)) do
				if is_over then return end
				-- Only something else than ours could say what isn't understood.
				local ok, trouble = pcall(function()
					heard(message)
				end)
				if not ok then
					local out = answer(0)
					out:text("interrupted")
					out:text(trouble)
					say(out)
					return finish()
				end
			end
		end, on_ended = finish, on_bytes_sent = function() for _, flush in pairs(flushes) do flush() end end })
		local hello = wire.create_writer()
		hello:text(wire.VERSION)
		hello:text(options.instance)
		say(hello)
		listing = terminals.follow_list({ on_started = function() end, on_interrupted = function(why)
			local out = answer(0)
			out:text("interrupted")
			out:text(why)
			say(out)
		end, on_event = function(list)
			local out, still = answer(0), {}
			--: is(still, List(Known))
			for _, one in ipairs(known) do
				for _, own in ipairs(list) do if one.terminal.is_same_as(own) then still[#still + 1] = one end end
			end
			known = still
			out:text("list")
			wire.put_list(out, list, put)
			say(out)
		end })
	end
end

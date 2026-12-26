-- Whatever holds things that can be found by what is said about them (finding.property), and one search across many of these.
--
--   Findable(T): find(conditions, told): all of which all conditions hold (property.Condition), in parts, in an order that each has for itself. The losses of a part are what couldn't be looked at, so nobody knows whether
--     it fits
--
--   finding.by_looking(list, properties_of) -> a Findable: for what can only list: looks at each. list(told): tells parts
--   finding.by_asking(list, ask) -> the same where what is known of a thing has to be asked for, or some of it is an UnreadText:
--     ask(steps, thing, fail, next_): next_(properties, unread or nil)
--     fail(result): "failed": nobody knows whether this one fits, which is a loss. Anything else ends the search
--     It reads an unread text only if whether it fits depends on that alone. If that fails, it's among the losses
--   finding.at_hand(properties_of) -> an `ask` for by_asking, where nothing has to be asked for
--   finding.look(steps, properties, unread, conditions, fail, next_): whether one fits. next_(fits, loss or nil: what couldn't be read)
--   finding.changed(findable, change) -> a Findable of what change(thing) makes of each: so that things of different types become one type, for all
--   finding.all(tools, sources) -> a Findable of Arrivals. sources: { name, findable } each. Arrival.is:
--       "found": thing, source_name
--       "trouble": result: of this source comes nothing more, and why. The others go on
--     What a source lost has its name before it. A part is told as soon as any source has something. list_more waits for the next, and asks a source for more only once all that it had is told
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Running = results.Running
--: function Findable(T) return { find = results.ReadOnly(Function({ List(property.Condition), results.Told(results.Part(T)) }, { Running })) } end
--: function Source(T) return { name = String, findable = Findable(T) } end
--: function Found(T) return { is = "found", source_name = String, thing = T } end
--: SourceTrouble = { is = "trouble", source_name = String, result = results.Trouble }
--: function Arrival(T) return OneOf(Found(T), SourceTrouble) end
--: function More(T) return Optional(Function({ results.Told(results.Part(T)) }, { Running })) end

function M.look(steps, properties, unread, conditions, fail, next_)
	--: is(steps, results.Steps)
	--: is(properties, List(property.Property))
	--: is(unread, Optional(List(property.UnreadText)))
	--: is(conditions, List(property.Condition))
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({ Boolean, Optional(results.Loss) }, {}))
	local fits, first = property.fits(properties, conditions, unread)
	if not first then return next_(fits == true, nil) end
	local open = first
	steps.now(open.read(function(read)
		if read.is == "failed" then return next_(false, { what = "the " .. open.name .. " of something", content = property.texts(properties, property.names.title)[1], why = read.why }) end
		if read.is ~= "done" then return fail(read) end
		local now, left, text = {}, {}, read.value
		--: is(now, List(property.Property)); is(left, List(property.UnreadText))
		if text then now[1] = { is = "text", name = open.name, text = text } end
		for _, one in ipairs(properties) do now[#now + 1] = one end
		for _, one in ipairs(unread or {}) do if one ~= open then left[#left + 1] = one end end
		return M.look(steps, now, left, conditions, fail, next_)
	end))
end
--: is_function(M.look, { results.Steps, List(property.Property), Optional(List(property.UnreadText)), List(property.Condition), Function({ results.Trouble }, {}), Function({ Boolean, Optional(results.Loss) }, {}) }, {})

function M.by_asking(list, ask_for)
	--: is(list, Function({ results.Told(results.Part(T)) }, { Running }))
	--: is(ask_for, Function({ results.Steps, T, Function({ results.Trouble }, {}), Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}) }, {}))
	return { find = function(conditions, told)
		--: is(conditions, List(property.Condition))
		--: is(told, results.Told(results.Part(T)))
		local function go_on(steps, ask, tell)
			--: is(steps, results.Steps)
			--: is(ask, Function({ results.Told(results.Part(T)) }, { Running }))
			--: is(tell, results.Told(results.Part(T)))
			steps.now(ask(function(part)
				if part.is ~= "done" then return tell(part) end
				local some, losses, more, at = {}, {}, part.value.list_more, 0
				--: is(some, List(T)); is(losses, List(results.Loss))
				for i, one in ipairs(part.value.losses) do losses[i] = one end
				-- Each goes on by a tail call, as a part can have any number of things.
				local function next_one()
					if steps.is_stopped() then return tell({ is = "stopped" }) end
					at = at + 1
					local thing = part.value.items[at]
					if thing == nil then
						-- A part without anything tells nobody anything.
						if #some + #losses == 0 and more then return go_on(steps, more, tell) end
						return tell(results.part(some, more and function(told_more)
							local later = results.steps()
							go_on(later, more, told_more)
							return later.running
						end or nil, losses))
					end
					local function fail(result)
						--: is(result, results.Trouble)
						if result.is ~= "failed" then return tell(result) end
						losses[#losses + 1] = { what = "what is known about something", content = nil, why = result.why }
						return next_one()
					end
					--: is_function(fail, { results.Trouble }, {})
					return ask_for(steps, thing, fail, function(properties, unread)
						return M.look(steps, properties, unread, conditions, tell, function(fits, loss)
							if fits then some[#some + 1] = thing end
							losses[#losses + 1] = loss
							return next_one()
						end)
					end)
				end
				--: is_function(next_one, {}, {})
				next_one()
			end))
		end
		--: is_function(go_on, { results.Steps, Function({ results.Told(results.Part(T)) }, { Running }), results.Told(results.Part(T)) }, {})
		local steps = results.steps()
		go_on(steps, list, told)
		return steps.running
	end }
end
--: is_function(M.by_asking, { Function({ results.Told(results.Part(T)) }, { Running }), Function({ results.Steps, T, Function({ results.Trouble }, {}), Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}) }, {}) }, { Findable(T) })

function M.at_hand(properties_of)
	--: is(properties_of, Function({ T }, { List(property.Property) }))
	return function(_, thing, _, next_) return next_(properties_of(thing), nil) end
end
--: is_function(M.at_hand, { Function({ T }, { List(property.Property) }) }, { Function({ results.Steps, T, Function({ results.Trouble }, {}), Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}) }, {}) })

function M.by_looking(list, properties_of)
	--: is(list, Function({ results.Told(results.Part(T)) }, { Running }))
	--: is(properties_of, Function({ T }, { List(property.Property) }))
	return M.by_asking(list, M.at_hand(properties_of))
end
--: is_function(M.by_looking, { Function({ results.Told(results.Part(T)) }, { Running }), Function({ T }, { List(property.Property) }) }, { Findable(T) })

function M.changed(findable, change)
	--: is(findable, Findable(T))
	--: is(change, Function({ T }, { U }))
	local function hear(told)
		--: is(told, results.Told(results.Part(U)))
		return function(part)
			--: is(part, results.Result(results.Part(T)))
			if part.is ~= "done" then return told(part) end
			local all, more = {}, part.value.list_more
			--: is(all, List(U))
			for i, one in ipairs(part.value.items) do all[i] = change(one) end
			told(results.part(all, more and function(told_more) return more(hear(told_more)) end or nil, part.value.losses))
		end
	end
	--: is_function(hear, { results.Told(results.Part(U)) }, { results.Told(results.Part(T)) })
	return { find = function(conditions, told) return findable.find(conditions, hear(told)) end }
end
--: is_function(M.changed, { Findable(T), Function({ T }, { U }) }, { Findable(U) })

function M.all(tools, sources)
	--: is(tools, results.Tools)
	--: is(sources, List(Source(T)))
	return { find = function(conditions, told)
		--: is(conditions, List(property.Condition))
		--: is(told, results.Told(results.Part(Arrival(T))))
		local waiting, losses, asked, count_asked, more = {}, {}, {}, 0, {}
		--: is(waiting, List(Arrival(T))); is(losses, List(results.Loss)); is(asked, Map(Number, Running)); is(more, Map(Number, Function({ results.Told(results.Part(T)) }, { Running })))
		local listener = told
		--: is(listener, Optional(results.Told(results.Part(Arrival(T)))))
		local tell_later
		local function ask(i, source, how)
			--: is(i, Number)
			--: is(source, Source(T))
			--: is(how, Function({ results.Told(results.Part(T)) }, { Running }))
			count_asked = count_asked + 1
			more[i] = nil
			asked[i] = how(function(part)
				count_asked = count_asked - 1
				asked[i] = nil
				if part.is == "done" then
					for _, one in ipairs(part.value.items) do
						local found = { is = "found", source_name = source.name, thing = one } --: is(found, Found(T))
						waiting[#waiting + 1] = found
					end
					for _, one in ipairs(part.value.losses) do
						local own = { what = source.name .. ": " .. one.what, content = one.content, why = one.why, since_unix_seconds = one.since_unix_seconds } --: is(own, results.Loss)
						losses[#losses + 1] = own
					end
					more[i] = part.value.list_more
				else
					local trouble = { is = "trouble", source_name = source.name, result = part } --: is(trouble, SourceTrouble)
					waiting[#waiting + 1] = trouble
				end
				tell_later()
			end)
		end
		--: is_function(ask, { Number, Source(T), Function({ results.Told(results.Part(T)) }, { Running }) }, {})
		local function stop()
			listener = nil
			for _, running in pairs(asked) do running.stop() end
		end
		local function tell()
			local hear = listener
			if not hear then return end
			if #waiting + #losses == 0 then
				for i, source in ipairs(sources) do
					local how = more[i]
					if how then ask(i, source, how) end
				end
				if count_asked > 0 then return end
			end
			local some, lost = waiting, losses
			waiting, losses, listener = {}, {}, nil
			local is_all = count_asked == 0 and next(more) == nil
			local function list_more(told_more)
				--: is(told_more, results.Told(results.Part(Arrival(T))))
				listener = told_more
				tell_later()
				return { stop = stop }
			end
			--: is_function(list_more, { results.Told(results.Part(Arrival(T))) }, { Running })
			hear(results.part(some, not is_all and list_more or nil, lost))
		end
		tell_later = function() tools.wake(tell, tools.now_ms()) end
		for i, source in ipairs(sources) do ask(i, source, function(hear) return source.findable.find(conditions, hear) end) end
		if #sources == 0 then tell_later() end
		return { stop = stop }
	end }
end
--: is_function(M.all, { results.Tools, List(Source(T)) }, { Findable(Arrival(T)) })

return M

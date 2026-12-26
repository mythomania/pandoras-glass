-- Whatever holds things that can be found by what is said about them (finding.property), and one search across many of these.
--
--   Findable(T): find(wanted, told): all that fit, in parts, in an order that each has for itself
--
--   finding.by_looking(list, properties_of) -> a Findable: for what can only list: looks at each. list(told): tells parts
--   finding.changed(findable, change) -> a Findable of what change(thing) makes of each: so that things of different types become one type, for all
--   finding.all(tools, sources) -> a Findable of Arrivals. sources: { name, findable } each. Arrival.is:
--       "found": thing, source_name
--       "trouble": result: of this source comes nothing more, and why. The others go on
--     A part is told as soon as any source has something. list_more waits for the next, and asks a source for more only once all that it had is told
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Running = results.Running
--: function Findable(T) return { find = results.ReadOnly(Function({ property.Wanted, results.Told(results.Part(T)) }, { Running })) } end
--: function Source(T) return { name = String, findable = Findable(T) } end
--: function Found(T) return { is = "found", source_name = String, thing = T } end
--: SourceTrouble = { is = "trouble", source_name = String, result = results.Trouble }
--: function Arrival(T) return OneOf(Found(T), SourceTrouble) end
--: function More(T) return Optional(Function({ results.Told(results.Part(T)) }, { Running })) end

local function part_of(items, list_more)
	--: is(items, List(T))
	--: is(list_more, Optional(Function({ results.Told(results.Part(T)) }, { Running })))
	return { is = "done", value = { items = items, list_more = list_more } }
end
--: is_function(part_of, { List(T), Optional(Function({ results.Told(results.Part(T)) }, { Running })) }, { results.Done(results.Part(T)) })

function M.by_looking(list, properties_of)
	--: is(list, Function({ results.Told(results.Part(T)) }, { Running }))
	--: is(properties_of, Function({ T }, { List(property.Property) }))
	return { find = function(wanted, told)
		--: is(wanted, property.Wanted)
		--: is(told, results.Told(results.Part(T)))
		local function go_on(steps, ask, tell)
			--: is(steps, results.Steps)
			--: is(ask, Function({ results.Told(results.Part(T)) }, { Running }))
			--: is(tell, results.Told(results.Part(T)))
			steps.now(ask(function(part)
				if part.is ~= "done" then return tell(part) end
				local some, more = {}, part.value.list_more
				--: is(some, List(T))
				for _, one in ipairs(part.value.items) do if property.fits(properties_of(one), wanted) then some[#some + 1] = one end end
				-- A part without anything tells nobody anything.
				if #some == 0 and more then return go_on(steps, more, tell) end
				tell(part_of(some, more and function(told_more)
					local later = results.steps()
					go_on(later, more, told_more)
					return later.running
				end or nil))
			end))
		end
		--: is_function(go_on, { results.Steps, Function({ results.Told(results.Part(T)) }, { Running }), results.Told(results.Part(T)) }, {})
		local steps = results.steps()
		go_on(steps, list, told)
		return steps.running
	end }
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
			told(part_of(all, more and function(told_more) return more(hear(told_more)) end or nil))
		end
	end
	--: is_function(hear, { results.Told(results.Part(U)) }, { results.Told(results.Part(T)) })
	return { find = function(wanted, told) return findable.find(wanted, hear(told)) end }
end
--: is_function(M.changed, { Findable(T), Function({ T }, { U }) }, { Findable(U) })

function M.all(tools, sources)
	--: is(tools, results.Tools)
	--: is(sources, List(Source(T)))
	return { find = function(wanted, told)
		--: is(wanted, property.Wanted)
		--: is(told, results.Told(results.Part(Arrival(T))))
		local waiting, asked, count_asked, more = {}, {}, 0, {}
		--: is(waiting, List(Arrival(T))); is(asked, Map(Number, Running)); is(more, Map(Number, Function({ results.Told(results.Part(T)) }, { Running })))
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
			if #waiting == 0 then
				for i, source in ipairs(sources) do
					local how = more[i]
					if how then ask(i, source, how) end
				end
				if count_asked > 0 then return end
			end
			local some = waiting
			waiting, listener = {}, nil
			local is_all = count_asked == 0 and next(more) == nil
			local function list_more(told_more)
				--: is(told_more, results.Told(results.Part(Arrival(T))))
				listener = told_more
				tell_later()
				return { stop = stop }
			end
			--: is_function(list_more, { results.Told(results.Part(Arrival(T))) }, { Running })
			local part = { items = some, list_more = not is_all and list_more or nil } --: is(part, results.Part(Arrival(T)))
			hear({ is = "done", value = part })
		end
		tell_later = function() tools.wake(tell, tools.now_ms()) end
		for i, source in ipairs(sources) do ask(i, source, function(hear) return source.findable.find(wanted, hear) end) end
		if #sources == 0 then tell_later() end
		return { stop = stop }
	end }
end
--: is_function(M.all, { results.Tools, List(Source(T)) }, { Findable(Arrival(T)) })

return M

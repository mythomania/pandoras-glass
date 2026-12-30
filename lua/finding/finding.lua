-- The interface for anything that can be searched by properties (finding.property), and searching several of these at once.
--
--   Findable(T): find(conditions, told): everything that matches all conditions (property.Condition), in parts. Each Findable has its own order. The losses of a part are things that couldn't be examined, so it's unknown whether
--     they match
--
--   finding.by_looking(list, properties_of) -> a Findable for something that can only be listed: checks each thing. list(told): returns parts
--   finding.by_asking(list, ask) -> the same if the properties have to be requested, or if there are UnreadTexts:
--     ask(steps, thing, fail, next_): next_(properties, unread or nil)
--     fail(result): "failed" is recorded as a loss for this thing. Anything else ends the search
--     Unread texts are only read if the result depends on them. If reading fails, that is a loss
--   finding.at_hand(properties_of) -> an `ask` for by_asking, for properties that are available immediately
--   finding.look(steps, properties, unread, conditions, fail, next_): checks one thing. next_(whether it matches, loss for a text that couldn't be read, or nil)
--   finding.changed(findable, change) -> a Findable with change(thing) applied to each result, for example to convert different types to a common one for `all`
--   finding.all(tools, sources) -> a Findable of Arrivals. sources: { name, findable } each. Arrival.discriminator:
--       "found": thing, source_name
--       "trouble": result: this source failed and won't return more. The others continue
--     Losses are prefixed with the name of the source. A part is returned as soon as any source has results. list_more waits for the next results, and only requests more from a source once all of its previous results have been returned
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Running = results.Operation
--: function SearchableSource(T) return { find_items = results.ReadOnly(Function({ List(property.Condition), results.ResultCallback(results.ListPage(T)) }, { Running })) } end
--: function Source(T) return { name = String, findable = SearchableSource(T) } end
--: function Found(T) return { discriminator = "found", source_name = String, item = T } end
--: SourceTrouble = { discriminator = "trouble", source_name = String, result = results.ErrorResult }
--: function Arrival(T) return OneOf(Found(T), SourceTrouble) end
--: function More(T) return Optional(Function({ results.ResultCallback(results.ListPage(T)) }, { Running })) end

function M.check_conditions(steps, properties, unread, conditions, fail, next_)
	--: is(steps, results.OperationSequence)
	--: is(properties, List(property.Property))
	--: is(unread, Optional(List(property.UnreadText)))
	--: is(conditions, List(property.Condition))
	--: is(fail, Function({ results.ErrorResult }, {}))
	--: is(next_, Function({ Boolean, Optional(results.DataLoss) }, {}))
	--: returns()
	local fits, first = property.fits(properties, conditions, unread)
	if not first then return next_(fits == true, nil) end
	local open = first
	steps.set_current_operation(open.read(function(read)
		if read.discriminator == "failed" then return next_(false, { lost_item_description = "the " .. open.name .. " of something", content = property.texts(properties, property.names.title)[1], reason = read.error_message }) end
		if read.discriminator ~= "done" then return fail(read) end
		local now, left, text = {}, {}, read.value
		--: is(now, List(property.Property)); is(left, List(property.UnreadText))
		if text then now[1] = { discriminator = "text", name = open.name, text = text } end
		for _, one in ipairs(properties) do now[#now + 1] = one end
		for _, one in ipairs(unread or {}) do if one ~= open then left[#left + 1] = one end end
		return M.check_conditions(steps, now, left, conditions, fail, next_)
	end))
end

function M.by_asking(list, ask_for)
	--: is(list, Function({ results.ResultCallback(results.ListPage(T)) }, { Running }))
	--: is(ask_for, Function({ results.OperationSequence, T, Function({ results.ErrorResult }, {}), Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}) }, {}))
	--: returns(SearchableSource(T))
	return { find_items = function(conditions, told)
		--: is(conditions, List(property.Condition))
		--: is(told, results.ResultCallback(results.ListPage(T)))
		local function go_on(steps, ask, tell)
			--: is(steps, results.OperationSequence)
			--: is(ask, Function({ results.ResultCallback(results.ListPage(T)) }, { Running }))
			--: is(tell, results.ResultCallback(results.ListPage(T)))
			--: returns()
			steps.set_current_operation(ask(function(part)
				if part.discriminator ~= "done" then return tell(part) end
				local some, losses, more, at = {}, {}, part.value.list_more, 0
				--: is(some, List(T)); is(losses, List(results.DataLoss))
				for i, one in ipairs(part.value.losses) do losses[i] = one end
				-- Uses tail calls, because a part can have any number of things.
				local function next_one()
					--: returns()
					if steps.is_stopped() then return tell({ discriminator = "stopped" }) end
					at = at + 1
					local thing = part.value.items[at]
					if thing == nil then
						-- Skips empty parts.
						if #some + #losses == 0 and more then return go_on(steps, more, tell) end
						return tell(results.list_page_result(some, more and function(told_more)
							local later = results.create_operation_sequence()
							go_on(later, more, told_more)
							return later.operation
						end or nil, losses))
					end
					local function fail(result)
						--: is(result, results.ErrorResult)
						--: returns()
						if result.discriminator ~= "failed" then return tell(result) end
						losses[#losses + 1] = { lost_item_description = "an item's properties", content = nil, reason = result.error_message }
						return next_one()
					end
					return ask_for(steps, thing, fail, function(properties, unread)
						return M.check_conditions(steps, properties, unread, conditions, tell, function(fits, loss)
							if fits then some[#some + 1] = thing end
							losses[#losses + 1] = loss
							return next_one()
						end)
					end)
				end
				next_one()
			end))
		end
		local steps = results.create_operation_sequence()
		go_on(steps, list, told)
		return steps.operation
	end }
end

function M.at_hand(properties_of)
	--: is(properties_of, Function({ T }, { List(property.Property) }))
	--: returns(Function({ results.OperationSequence, T, Function({ results.ErrorResult }, {}), Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}) }, {}))
	return function(_, thing, _, next_) return next_(properties_of(thing), nil) end
end

function M.by_looking(list, properties_of)
	--: is(list, Function({ results.ResultCallback(results.ListPage(T)) }, { Running }))
	--: is(properties_of, Function({ T }, { List(property.Property) }))
	--: returns(SearchableSource(T))
	return M.by_asking(list, M.at_hand(properties_of))
end

function M.map_results(findable, change)
	--: is(findable, SearchableSource(T))
	--: is(change, Function({ T }, { U }))
	--: returns(SearchableSource(U))
	local function hear(told)
		--: is(told, results.ResultCallback(results.ListPage(U)))
		--: returns(results.ResultCallback(results.ListPage(T)))
		return function(part)
			--: is(part, results.Result(results.ListPage(T)))
			if part.discriminator ~= "done" then return told(part) end
			local all, more = {}, part.value.list_more
			--: is(all, List(U))
			for i, one in ipairs(part.value.items) do all[i] = change(one) end
			told(results.list_page_result(all, more and function(told_more) return more(hear(told_more)) end or nil, part.value.losses))
		end
	end
	return { find_items = function(conditions, told) return findable.find_items(conditions, hear(told)) end }
end

function M.combine_sources(tools, sources)
	--: is(tools, results.EventLoop)
	--: is(sources, List(Source(T)))
	--: returns(SearchableSource(Arrival(T)))
	return { find_items = function(conditions, told)
		--: is(conditions, List(property.Condition))
		--: is(told, results.ResultCallback(results.ListPage(Arrival(T))))
		local waiting, losses, asked, count_asked, more = {}, {}, {}, 0, {}
		--: is(waiting, List(Arrival(T))); is(losses, List(results.DataLoss)); is(asked, Map(Number, Running)); is(more, Map(Number, Function({ results.ResultCallback(results.ListPage(T)) }, { Running })))
		local listener = told
		--: is(listener, Optional(results.ResultCallback(results.ListPage(Arrival(T)))))
		local tell_later
		local function ask(i, source, how)
			--: is(i, Number)
			--: is(source, Source(T))
			--: is(how, Function({ results.ResultCallback(results.ListPage(T)) }, { Running }))
			--: returns()
			count_asked = count_asked + 1
			more[i] = nil
			asked[i] = how(function(part)
				count_asked = count_asked - 1
				asked[i] = nil
				if part.discriminator == "done" then
					for _, one in ipairs(part.value.items) do
						local found = { discriminator = "found", source_name = source.name, item = one } --: is(found, Found(T))
						waiting[#waiting + 1] = found
					end
					for _, one in ipairs(part.value.losses) do
						local own = { lost_item_description = source.name .. ": " .. one.lost_item_description, content = one.content, reason = one.reason, since_unix_seconds = one.since_unix_seconds } --: is(own, results.DataLoss)
						losses[#losses + 1] = own
					end
					more[i] = part.value.list_more
				else
					local trouble = { discriminator = "trouble", source_name = source.name, result = part } --: is(trouble, SourceTrouble)
					waiting[#waiting + 1] = trouble
				end
				tell_later()
			end)
		end
		local function stop()
			listener = nil
			for _, running in pairs(asked) do running.cancel() end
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
				--: is(told_more, results.ResultCallback(results.ListPage(Arrival(T))))
				--: returns(Running)
				listener = told_more
				tell_later()
				return { cancel = stop }
			end
			hear(results.list_page_result(some, not is_all and list_more or nil, lost))
		end
		tell_later = function() tools.schedule(tell, tools.now_ms()) end
		for i, source in ipairs(sources) do ask(i, source, function(hear) return source.findable.find_items(conditions, hear) end) end
		if #sources == 0 then tell_later() end
		return { cancel = stop }
	end }
end

return M

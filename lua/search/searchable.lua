-- The interface for anything that can be searched by properties (search.property), and searching several of these at once.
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
local property = require("search.property")
local results = require("results")

local M = {}

--: local Operation = results.Operation
--: function SearchableSource(T) return { find_items = results.ReadOnly(Function({ List(property.Condition), results.ResultCallback(results.ListPage(T)) }, { Operation })) } end
--: function NamedSource(T) return { name = String, findable = SearchableSource(T) } end
--: function ItemFromSource(T) return { discriminator = "found", source_name = String, item = T } end
--: SourceError = { discriminator = "trouble", source_name = String, source_error_result = results.ErrorResult }
--: function CombinedSearchResult(T) return OneOf(ItemFromSource(T), SourceError) end
--: function ListMore(T) return Optional(Function({ results.ResultCallback(results.ListPage(T)) }, { Operation })) end

function M.check_conditions(steps, properties, unread, conditions, fail, continuation)
	--: is(steps, results.OperationSequence)
	--: is(properties, List(property.Property))
	--: is(unread, Optional(List(property.UnreadText)))
	--: is(conditions, List(property.Condition))
	--: is(fail, Function({ results.ErrorResult }, {}))
	--: is(continuation, Function({ Boolean, Optional(results.DataLoss) }, {}))
	--: returns()
	local is_match, first_undecided_text = property.matches_conditions(properties, conditions, unread)
	if not first_undecided_text then return continuation(is_match == true, nil) end
	local undecided_text = first_undecided_text
	steps.set_current_operation(undecided_text.read(function(result)
		if result.discriminator == "failed" then return continuation(false, { lost_item_description = "the " .. undecided_text.name .. " of something", content = property.list_texts(properties, property.names.title)[1], reason = result.error_message }) end
		if result.discriminator ~= "done" then return fail(result) end
		local known_properties, remaining_texts, text = {}, {}, result.value
		--: is(known_properties, List(property.Property)); is(remaining_texts, List(property.UnreadText))
		if text then known_properties[1] = { discriminator = "text", name = undecided_text.name, text = text } end
		for _, known_property in ipairs(properties) do known_properties[#known_properties + 1] = known_property end
		for _, unread_text in ipairs(unread or {}) do if unread_text ~= undecided_text then remaining_texts[#remaining_texts + 1] = unread_text end end
		return M.check_conditions(steps, known_properties, remaining_texts, conditions, fail, continuation)
	end))
end

function M.create_searchable_from_requests(list_items, request_properties)
	--: is(list_items, Function({ results.ResultCallback(results.ListPage(T)) }, { Operation }))
	--: is(request_properties, Function({ results.OperationSequence, T, Function({ results.ErrorResult }, {}), Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}) }, {}))
	--: returns(SearchableSource(T))
	return { find_items = function(conditions, callback)
		--: is(conditions, List(property.Condition))
		--: is(callback, results.ResultCallback(results.ListPage(T)))
		local function check_next_page(steps, request_page, page_callback)
			--: is(steps, results.OperationSequence)
			--: is(request_page, Function({ results.ResultCallback(results.ListPage(T)) }, { Operation }))
			--: is(page_callback, results.ResultCallback(results.ListPage(T)))
			--: returns()
			steps.set_current_operation(request_page(function(page_result)
				if page_result.discriminator ~= "done" then return page_callback(page_result) end
				local matching_items, losses, list_more, index = {}, {}, page_result.value.list_more, 0
				--: is(matching_items, List(T)); is(losses, List(results.DataLoss))
				for i, loss in ipairs(page_result.value.data_losses) do losses[i] = loss end
				-- Uses tail calls, because a part can have any number of things.
				local function check_next_item()
					--: returns()
					if steps.is_canceled() then return page_callback({ discriminator = "stopped" }) end
					index = index + 1
					local item = page_result.value.items[index]
					if item == nil then
						-- Skips empty parts.
						if #matching_items + #losses == 0 and list_more then return check_next_page(steps, list_more, page_callback) end
						return page_callback(results.list_page_result(matching_items, list_more and function(more_callback)
							local later_steps = results.create_operation_sequence()
							check_next_page(later_steps, list_more, more_callback)
							return later_steps.operation
						end or nil, losses))
					end
					local function fail(result)
						--: is(result, results.ErrorResult)
						--: returns()
						if result.discriminator ~= "failed" then return page_callback(result) end
						losses[#losses + 1] = { lost_item_description = "an item's properties", content = nil, reason = result.error_message }
						return check_next_item()
					end
					return request_properties(steps, item, fail, function(properties, unread)
						return M.check_conditions(steps, properties, unread, conditions, page_callback, function(is_match, loss)
							if is_match then matching_items[#matching_items + 1] = item end
							losses[#losses + 1] = loss
							return check_next_item()
						end)
					end)
				end
				check_next_item()
			end))
		end
		local steps = results.create_operation_sequence()
		check_next_page(steps, list_items, callback)
		return steps.operation
	end }
end

function M.create_property_requester(get_properties)
	--: is(get_properties, Function({ T }, { List(property.Property) }))
	--: returns(Function({ results.OperationSequence, T, Function({ results.ErrorResult }, {}), Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}) }, {}))
	return function(_, item, _, continuation) return continuation(get_properties(item), nil) end
end

function M.create_searchable_from_list(list_items, get_properties)
	--: is(list_items, Function({ results.ResultCallback(results.ListPage(T)) }, { Operation }))
	--: is(get_properties, Function({ T }, { List(property.Property) }))
	--: returns(SearchableSource(T))
	return M.create_searchable_from_requests(list_items, M.create_property_requester(get_properties))
end

function M.map_results(findable, map_item)
	--: is(findable, SearchableSource(T))
	--: is(map_item, Function({ T }, { U }))
	--: returns(SearchableSource(U))
	local function create_page_callback(callback)
		--: is(callback, results.ResultCallback(results.ListPage(U)))
		--: returns(results.ResultCallback(results.ListPage(T)))
		return function(result)
			--: is(result, results.Result(results.ListPage(T)))
			if result.discriminator ~= "done" then return callback(result) end
			local mapped_items, list_more = {}, result.value.list_more
			--: is(mapped_items, List(U))
			for i, item in ipairs(result.value.items) do mapped_items[i] = map_item(item) end
			callback(results.list_page_result(mapped_items, list_more and function(more_callback) return list_more(create_page_callback(more_callback)) end or nil, result.value.data_losses))
		end
	end
	return { find_items = function(conditions, callback) return findable.find_items(conditions, create_page_callback(callback)) end }
end

function M.combine_sources(event_loop, sources)
	--: is(event_loop, results.EventLoop)
	--: is(sources, List(NamedSource(T)))
	--: returns(SearchableSource(CombinedSearchResult(T)))
	return { find_items = function(conditions, callback)
		--: is(conditions, List(property.Condition))
		--: is(callback, results.ResultCallback(results.ListPage(CombinedSearchResult(T))))
		local waiting_results, losses, operations_by_source, running_count, list_more_by_source = {}, {}, {}, 0, {}
		--: is(waiting_results, List(CombinedSearchResult(T))); is(losses, List(results.DataLoss)); is(operations_by_source, Map(Number, Operation)); is(list_more_by_source, Map(Number, Function({ results.ResultCallback(results.ListPage(T)) }, { Operation })))
		local listener = callback
		--: is(listener, Optional(results.ResultCallback(results.ListPage(CombinedSearchResult(T)))))
		local schedule_notification
		local function request_page(source_index, source, list_page)
			--: is(source_index, Number)
			--: is(source, NamedSource(T))
			--: is(list_page, Function({ results.ResultCallback(results.ListPage(T)) }, { Operation }))
			--: returns()
			running_count = running_count + 1
			list_more_by_source[source_index] = nil
			operations_by_source[source_index] = list_page(function(result)
				running_count = running_count - 1
				operations_by_source[source_index] = nil
				if result.discriminator == "done" then
					for _, item in ipairs(result.value.items) do
						local found_item = { discriminator = "found", source_name = source.name, item = item } --: is(found_item, ItemFromSource(T))
						waiting_results[#waiting_results + 1] = found_item
					end
					for _, loss in ipairs(result.value.data_losses) do
						local data_loss = { lost_item_description = source.name .. ": " .. loss.lost_item_description, content = loss.content, reason = loss.reason, since_unix_seconds = loss.since_unix_seconds } --: is(data_loss, results.DataLoss)
						losses[#losses + 1] = data_loss
					end
					list_more_by_source[source_index] = result.value.list_more
				else
					local source_error = { discriminator = "trouble", source_name = source.name, source_error_result = result } --: is(source_error, SourceError)
					waiting_results[#waiting_results + 1] = source_error
				end
				schedule_notification()
			end)
		end
		local function stop()
			listener = nil
			for _, operation in pairs(operations_by_source) do operation.cancel() end
		end
		local function notify_listener()
			local page_callback = listener
			if not page_callback then return end
			if #waiting_results + #losses == 0 then
				for i, source in ipairs(sources) do
					local list_more = list_more_by_source[i]
					if list_more then request_page(i, source, list_more) end
				end
				if running_count > 0 then return end
			end
			local combined_results, reported_losses = waiting_results, losses
			waiting_results, losses, listener = {}, {}, nil
			local is_complete = running_count == 0 and next(list_more_by_source) == nil
			local function list_more(more_callback)
				--: is(more_callback, results.ResultCallback(results.ListPage(CombinedSearchResult(T))))
				--: returns(Operation)
				listener = more_callback
				schedule_notification()
				return { cancel = stop }
			end
			page_callback(results.list_page_result(combined_results, not is_complete and list_more or nil, reported_losses))
		end
		schedule_notification = function() event_loop.schedule(notify_listener, event_loop.now_ms()) end
		for i, source in ipairs(sources) do request_page(i, source, function(page_callback) return source.findable.find_items(conditions, page_callback) end) end
		if #sources == 0 then schedule_notification() end
		return { cancel = stop }
	end }
end

return M

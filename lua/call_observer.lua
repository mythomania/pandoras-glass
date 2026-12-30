-- Seeing all that is done with an interface, whoever is behind it and without either knowing. lua/watching_from_annotations/write_wrappers.lua makes a wrapper for each of them, such as
-- lua/folders/folder_observer.lua, with what is here. Nothing is made into text: whoever is told gets what really happened, with its type.
--
-- A wrapper module, here folder_observer of folders.folder, has:
--   Folder(folder, watcher) -> a Folder whose functions tell the watcher, and so do those of all that it gives out
--   Watcher: began(call) -> went_on(call). began: for each function that is called. went_on: the same call again, with its result once there is one, or with
--     what was heard. A watcher that takes the calls of several interfaces can be handed to each: OneOf(folder_observer.Call, chat_observer.Call)
--     keeps_content(where): whether the watcher gets this content. nil: none. where: such as "Message.text" for a field, or "File.read" for what a function is
--       given or tells
--   Call.does: "file.File.replace", which tells its type apart from all others
--     on: the File, as whoever called it has it: with it, everything can be done that a File can. given: what the function was given, or no such field
--     result: nil while it runs. Otherwise the Result, as it is. For a list: `part`: the first is 1, and has_more
--     heard: for those that follow: nil at the beginning, and then a SubscriptionEvent each time
--     answer: for those that return something at once instead of telling it: nil at the beginning, and then a ReturnValue. Those that return nothing tell only that they are called
--   Given functions are called from inside. Of a table in which each function takes a value and returns nothing, such as { picture = Function({ PictureNow }, {}) }, that is told, too: what is
--     heard there
--   Types with content in them, such as Message, are there once more under the same name: the same, but Content instead of the text. The functions are there, too.
--     A password isn't there at all
--   whole_Message(message) -> the chat.Message that this was, if the watcher got all of its content; else nil
--   visit(call, visitor): hands over all things that the call has in it, whether it was called on them, given them, or told them: { File = function(file) end }. If two of the
--     interfaces in it have a File, theirs are folder_File and page_File
--   to_text(call) -> a line for people. It has the beginnings of the content that was kept
--
--   Content: "left out": only how many bytes. In an interface, results.Content and results.Password say what is content
--   SubscriptionEvent.discriminator: "started", "heard", "interrupted", "stopped": what a Follower is told, and that it was stopped
--   watching.entries(tools, changed) -> what a Watcher has as `began`: changed(entry) at each beginning and each time it goes on: { number, began_at_ms, now_ms,
--     call }: with the number that this call had before
--
-- For the wrappers: a ValueWrapper says what to do with one type of value: wrap it, if it has functions; unwrap it, if it was wrapped before; and make of it what the watcher
-- gets (create_observed_value).
local memories = require("bind.memory")
local results = require("results")

local M = {}

--: RetainedContent = { discriminator = "kept", text = String }
--: OmittedContent = { discriminator = "left out", size_bytes = Number }
--: ObservedContent = OneOf(RetainedContent, OmittedContent)
--: RedactedCredentials = { user_name = String }
--: function ObservedListPage(T) return { items = List(T), data_losses = List(ObservedDataLoss), has_more = Boolean } end
--: SubscriptionStartedEvent = { discriminator = "started", can_have_missed_events = Boolean }
--: extends(SubscriptionStartedEvent, results.SubscriptionStart)
--: function ValueReceivedEvent(T) return { discriminator = "heard", value = T } end
--: SubscriptionInterruptedEvent = { discriminator = "interrupted", error_message = String }
--: SubscriptionCanceledEvent = { discriminator = "stopped" }
--: function SubscriptionEvent(T) return OneOf(SubscriptionStartedEvent, ValueReceivedEvent(T), SubscriptionInterruptedEvent, SubscriptionCanceledEvent) end
-- value: nil if that is what it returned
--: function ReturnValue(T) return { value = T } end
--: function CallLogEntry(C) return { call_number = Number, started_at_ms = Number, updated_at_ms = Number, call = C } end
--: function CallStartedCallback(C) return Function({ C }, { Function({ C }, {}) }) end
--: function ValueWrapper(T, N) return { wrap = Function({ T }, { T }), unwrap = Function({ T }, { T }), create_observed_value = Function({ T }, { N }) } end

local MAX_PREVIEW_BYTES = 60

local function identity(value)
	--: is(value, T)
	--: returns(T)
	return value
end
M.text_wrapper = { wrap = identity, unwrap = identity, create_observed_value = identity } --: is(M.text_wrapper, ValueWrapper(String, String))
M.number_wrapper = { wrap = identity, unwrap = identity, create_observed_value = identity } --: is(M.number_wrapper, ValueWrapper(Number, Number))
M.boolean_wrapper = { wrap = identity, unwrap = identity, create_observed_value = identity } --: is(M.boolean_wrapper, ValueWrapper(Boolean, Boolean))
M.no_value_wrapper = { wrap = identity, unwrap = identity, create_observed_value = identity } --: is(M.no_value_wrapper, ValueWrapper(results.NoValue, results.NoValue))
function M.create_identity_wrapper()
	--: returns(ValueWrapper(T, T))
	return { wrap = identity, unwrap = identity, create_observed_value = identity }
end
M.credentials_wrapper = { wrap = identity, unwrap = identity, create_observed_value = function(login) return { user_name = login.user_name } end } --: is(M.credentials_wrapper, ValueWrapper(results.Credentials, RedactedCredentials))

function M.create_content_wrapper(is_retained)
	--: is(is_retained, Boolean)
	--: returns(ValueWrapper(String, ObservedContent))
	return { wrap = identity, unwrap = identity, create_observed_value = function(text)
		if is_retained then return { discriminator = "kept", text = text } end
		return { discriminator = "left out", size_bytes = #text }
	end }
end
-- Content that isn't text, such as pixels: its bytes, as they are in memory.
function M.create_binary_content_wrapper(is_retained, get_bytes)
	--: is(is_retained, Boolean)
	--: is(get_bytes, Function({ T }, { memories.Bytes }))
	--: returns(ValueWrapper(T, ObservedContent))
	return { wrap = identity, unwrap = identity, create_observed_value = function(value)
		local bytes = get_bytes(value)
		local size = bytes:size()
		if is_retained then return { discriminator = "kept", text = bytes:text(0, size) } end
		return { discriminator = "left out", size_bytes = size }
	end }
end

local function map_list(change, list)
	--: is(change, Function({ A }, { B }))
	--: is(list, List(A))
	--: returns(List(B))
	local changed_values = {} --: is(changed_values, List(B))
	for index, element in ipairs(list) do changed_values[index] = change(element) end
	return changed_values
end
function M.create_list_wrapper(element_wrapper)
	--: is(element_wrapper, ValueWrapper(T, N))
	--: returns(ValueWrapper(List(T), List(N)))
	return { wrap = function(value) return map_list(element_wrapper.wrap, value) end, unwrap = function(value) return map_list(element_wrapper.unwrap, value) end, create_observed_value = function(value) return map_list(element_wrapper.create_observed_value, value) end }
end

function M.create_map_wrapper(element_wrapper)
	--: is(element_wrapper, ValueWrapper(T, N))
	--: returns(ValueWrapper(Map(String, T), Map(String, N)))
	local function map_values(change, map)
		--: is(change, Function({ A }, { B }))
		--: is(map, Map(String, A))
		--: returns(Map(String, B))
		local changed_values = {} --: is(changed_values, Map(String, B))
		for key, element in pairs(map) do changed_values[key] = change(element) end
		return changed_values
	end
	return { wrap = function(value) return map_values(element_wrapper.wrap, value) end, unwrap = function(value) return map_values(element_wrapper.unwrap, value) end, create_observed_value = function(value) return map_values(element_wrapper.create_observed_value, value) end }
end

function M.create_optional_wrapper(value_wrapper)
	--: is(value_wrapper, ValueWrapper(T, N))
	--: returns(ValueWrapper(Optional(T), Optional(N)))
	return { wrap = function(value)
		if value == nil then return nil end
		return value_wrapper.wrap(value)
	end, unwrap = function(value)
		if value == nil then return nil end
		return value_wrapper.unwrap(value)
	end, create_observed_value = function(value)
		if value == nil then return nil end
		return value_wrapper.create_observed_value(value)
	end }
end

--: ObservedDataLoss = { lost_item_description = String, content = Optional(ObservedContent), reason = String }
--: function ObservedWithDataLosses(T) return { value = T, data_losses = List(ObservedDataLoss) } end
-- What was lost in somebody's words is content, which nobody can ask for, as losses have no place of their own in an interface.
local function observe_data_losses(data_losses)
	--: is(data_losses, List(results.DataLoss))
	--: returns(List(ObservedDataLoss))
	local observed_data_losses = {} --: is(observed_data_losses, List(ObservedDataLoss))
	for index, data_loss in ipairs(data_losses) do
		local content = data_loss.content
		local observed_content = nil --: is(observed_content, Optional(ObservedContent))
		if content then observed_content = { discriminator = "left out", size_bytes = #content } end
		observed_data_losses[index] = { lost_item_description = data_loss.lost_item_description, content = observed_content, reason = data_loss.reason }
	end
	return observed_data_losses
end
M.data_loss_wrapper = { wrap = identity, unwrap = identity, create_observed_value = function(loss) return { lost_item_description = loss.lost_item_description, content = nil, reason = loss.reason, since_unix_seconds = loss.since_unix_seconds } end } --: is(M.data_loss_wrapper, ValueWrapper(results.DataLoss, results.DataLoss))
function M.create_data_losses_wrapper(value_wrapper)
	--: is(value_wrapper, ValueWrapper(T, N))
	--: returns(ValueWrapper(results.WithDataLosses(T), ObservedWithDataLosses(N)))
	return { wrap = function(value) return { value = value_wrapper.wrap(value.value), data_losses = value.data_losses } end, unwrap = function(value) return { value = value_wrapper.unwrap(value.value), data_losses = value.data_losses } end,
		create_observed_value = function(value) return { value = value_wrapper.create_observed_value(value.value), data_losses = observe_data_losses(value.data_losses) } end }
end

function M.wrap_async_function(start_operation, value_wrapper, on_call_started, create_call)
	--: is(start_operation, Function({ results.ResultCallback(T) }, { results.Operation }))
	--: is(value_wrapper, ValueWrapper(T, N))
	--: is(on_call_started, CallStartedCallback(C))
	--: is(create_call, Function({ Optional(results.Result(N)) }, { C }))
	--: returns(Function({ results.ResultCallback(T) }, { results.Operation }))
	return function(callback)
		local on_call_updated = on_call_started(create_call(nil))
		return start_operation(function(result)
			-- Whoever watches first, as what is told can begin the next.
			if result.discriminator == "done" then
				local wrapped_value = value_wrapper.wrap(result.value)
				on_call_updated(create_call(results.success(value_wrapper.create_observed_value(wrapped_value))))
				return callback(results.success(wrapped_value))
			end
			on_call_updated(create_call(result))
			callback(result)
		end)
	end
end

-- make(part, result). part: which one of the list
function M.wrap_list_function(list_page, element_wrapper, on_call_started, create_call, page_number)
	--: is(list_page, Function({ results.ResultCallback(results.ListPage(T)) }, { results.Operation }))
	--: is(element_wrapper, ValueWrapper(T, N))
	--: is(on_call_started, CallStartedCallback(C))
	--: is(create_call, Function({ Number, Optional(results.Result(ObservedListPage(N))) }, { C }))
	--: is(page_number, Number)
	--: returns(Function({ results.ResultCallback(results.ListPage(T)) }, { results.Operation }))
	local list_wrapper = M.create_list_wrapper(element_wrapper)
	local page_wrapper = { unwrap = identity, wrap = function(page)
		local list_more = page.list_more
		return { items = list_wrapper.wrap(page.items), data_losses = page.data_losses, list_more = list_more and M.wrap_list_function(list_more, element_wrapper, on_call_started, create_call, page_number + 1) or nil }
	end, create_observed_value = function(some) return { items = list_wrapper.create_observed_value(some.items), data_losses = observe_data_losses(some.data_losses), has_more = some.list_more ~= nil } end } --: is(page_wrapper, ValueWrapper(results.ListPage(T), ObservedListPage(N)))
	return M.wrap_async_function(list_page, page_wrapper, on_call_started, function(result) return create_call(page_number, result) end)
end

-- is_watched: whether the watcher is told of a value.
function M.observe_subscription_selectively(subscribe, value_wrapper, on_call_started, create_call, is_observed)
	--: is(subscribe, Function({ results.EventListener(T) }, { results.Operation }))
	--: is(value_wrapper, ValueWrapper(T, N))
	--: is(on_call_started, CallStartedCallback(C))
	--: is(create_call, Function({ Optional(SubscriptionEvent(N)) }, { C }))
	--: is(is_observed, Function({ T }, { Boolean }))
	--: returns(Function({ results.EventListener(T) }, { results.Operation }))
	return function(listener)
		local on_call_updated, is_canceled = on_call_started(create_call(nil)), false
		local operation = subscribe({ on_started = function(subscription_start)
			on_call_updated(create_call({ discriminator = "started", can_have_missed_events = subscription_start.can_have_missed_events }))
			listener.on_started(subscription_start)
		end, on_event = function(value)
			local wrapped_value = value_wrapper.wrap(value)
			if is_observed(value) then on_call_updated(create_call({ discriminator = "heard", value = value_wrapper.create_observed_value(wrapped_value) })) end
			listener.on_event(wrapped_value)
		end, on_interrupted = function(error_message)
			on_call_updated(create_call({ discriminator = "interrupted", error_message = error_message }))
			listener.on_interrupted(error_message)
		end })
		return { cancel = function()
			if not is_canceled then
				is_canceled = true
				on_call_updated(create_call({ discriminator = "stopped" }))
			end
			operation.cancel()
		end }
	end
end
function M.observe_subscription(subscribe, value_wrapper, on_call_started, create_call)
	--: is(subscribe, Function({ results.EventListener(T) }, { results.Operation })); is(value_wrapper, ValueWrapper(T, N)); is(on_call_started, CallStartedCallback(C))
	--: is(create_call, Function({ Optional(SubscriptionEvent(N)) }, { C }))
	--: returns(Function({ results.EventListener(T) }, { results.Operation }))
	return M.observe_subscription_selectively(subscribe, value_wrapper, on_call_started, create_call, function() return true end)
end

-- Of a function that returns what it has at once.
function M.wrap_sync_function(get_value, value_wrapper, on_call_started, create_call)
	--: is(get_value, Function({}, { T }))
	--: is(value_wrapper, ValueWrapper(T, N))
	--: is(on_call_started, CallStartedCallback(C))
	--: is(create_call, Function({ Optional(ReturnValue(N)) }, { C }))
	--: returns(Function({}, { T }))
	return function()
		local on_call_updated = on_call_started(create_call(nil))
		local value = value_wrapper.wrap(get_value())
		on_call_updated(create_call({ value = value_wrapper.create_observed_value(value) }))
		return value
	end
end

-- Of a function that only compares, which nobody is told of.
function M.wrap_comparison(compare, value_wrapper)
	--: is(compare, Function({ T }, { Boolean })); is(value_wrapper, ValueWrapper(T, N))
	--: returns(Function({ T }, { Boolean }))
	return function(other_value) return compare(value_wrapper.unwrap(other_value)) end
end

function M.create_call_log_callback(event_loop, on_entry_changed)
	--: is(event_loop, results.EventLoop)
	--: is(on_entry_changed, Function({ CallLogEntry(C) }, {}))
	--: returns(CallStartedCallback(C))
	local call_count = 0
	return function(call)
		call_count = call_count + 1
		local call_number, started_at_ms = call_count, event_loop.now_ms()
		on_entry_changed({ call_number = call_number, started_at_ms = started_at_ms, updated_at_ms = started_at_ms, call = call })
		return function(updated_call) on_entry_changed({ call_number = call_number, started_at_ms = started_at_ms, updated_at_ms = event_loop.now_ms(), call = updated_call }) end
	end
end

-- What visit is made of: hand over all things in a value.
function M.walk_list(walk)
	--: is(walk, Function({ N, V }, {}))
	--: returns(Function({ List(N), V }, {}))
	return function(value, visitor) for _, element in ipairs(value) do walk(element, visitor) end end
end
function M.walk_map(walk)
	--: is(walk, Function({ N, V }, {}))
	--: returns(Function({ Map(String, N), V }, {}))
	return function(value, visitor) for _, element in pairs(value) do walk(element, visitor) end end
end
function M.walk_return_value(walk)
	--: is(walk, Function({ N, V }, {}))
	--: returns(Function({ Optional(ReturnValue(N)), V }, {}))
	return function(value, visitor) if value ~= nil then walk(value.value, visitor) end end
end
function M.walk_optional(walk)
	--: is(walk, Function({ N, V }, {}))
	--: returns(Function({ Optional(N), V }, {}))
	return function(value, visitor) if value ~= nil then walk(value, visitor) end end
end
function M.walk_with_data_losses(walk)
	--: is(walk, Function({ N, V }, {}))
	--: returns(Function({ ObservedWithDataLosses(N), V }, {}))
	return function(value, visitor) walk(value.value, visitor) end
end
function M.walk_list_page(walk)
	--: is(walk, Function({ N, V }, {}))
	--: returns(Function({ ObservedListPage(N), V }, {}))
	return function(value, visitor) for _, element in ipairs(value.items) do walk(element, visitor) end end
end
function M.walk_result(walk)
	--: is(walk, Function({ N, V }, {}))
	--: returns(Function({ Optional(results.Result(N)), V }, {}))
	return function(value, visitor)
	if value == nil or value.discriminator ~= "done" then return end
	walk(value.value, visitor)
end end
function M.walk_subscription_event(walk)
	--: is(walk, Function({ N, V }, {}))
	--: returns(Function({ Optional(SubscriptionEvent(N)), V }, {}))
	return function(value, visitor)
	if value == nil or value.discriminator ~= "heard" then return end
	walk(value.value, visitor)
end end

-- What to_text is made of.
function M.quote_text(text)
	--: is(text, String)
	--: returns(String)
	return (("%q"):format(text):gsub("\\\n", "\\n"))
end
function M.text_from_number(value)
	--: is(value, Number)
	--: returns(String)
	return tostring(value)
end
function M.text_from_boolean(value)
	--: is(value, Boolean)
	--: returns(String)
	return tostring(value)
end
function M.text_from_no_value()
	--: returns(String)
	return ""
end
function M.text_from_data_loss(value)
	--: is(value, results.DataLoss)
	--: returns(String)
	return M.quote_text(value.lost_item_description .. ": " .. value.reason)
end
function M.text_from_credentials(value)
	--: is(value, RedactedCredentials)
	--: returns(String)
	return "Login { user_name = " .. M.quote_text(value.user_name) .. " }"
end
function M.text_from_content(value)
	--: is(value, ObservedContent)
	--: returns(String)
	if value.discriminator == "left out" then return ("(%d bytes)"):format(value.size_bytes) end
	local text = value.text
	return M.quote_text(text:sub(1, MAX_PREVIEW_BYTES)) .. (#text > MAX_PREVIEW_BYTES and ("... (%d bytes)"):format(#text) or "")
end
function M.create_list_formatter(to_text)
	--: is(to_text, Function({ N }, { String }))
	--: returns(Function({ List(N) }, { String }))
	return function(value)
	local element_texts = {} --: is(element_texts, List(String))
	for index, element in ipairs(value) do element_texts[index] = to_text(element) end
	return "{ " .. table.concat(element_texts, ", ") .. " }"
end end
function M.create_map_formatter(to_text)
	--: is(to_text, Function({ N }, { String }))
	--: returns(Function({ Map(String, N) }, { String }))
	return function(value)
	local keys, entry_texts = {}, {}
	--: is(keys, List(String)); is(entry_texts, List(String))
	for key in pairs(value) do keys[#keys + 1] = key end
	table.sort(keys)
	for index, key in ipairs(keys) do
		local element = value[key]
		if element ~= nil then entry_texts[index] = key .. " = " .. to_text(element) end
	end
	return "{ " .. table.concat(entry_texts, ", ") .. " }"
end end
-- What isn't there, and an empty list, aren't told. text: of the value, where only nil gives "nil" and only an empty list "{  }"
function M.format_field(field_name, value_text)
	--: is(field_name, String)
	--: is(value_text, String)
	--: returns(String)
	if value_text == "nil" or value_text == "{  }" then return "" end
	return ", " .. field_name .. " = " .. value_text
end
function M.format_record(type_name, fields_text)
	--: is(type_name, String)
	--: is(fields_text, String)
	--: returns(String)
	if fields_text == "" then return type_name end
	return type_name .. " { " .. fields_text:sub(3) .. " }"
end
function M.create_optional_formatter(to_text)
	--: is(to_text, Function({ N }, { String }))
	--: returns(Function({ Optional(N) }, { String }))
	return function(value)
	if value == nil then return "nil" end
	return to_text(value)
end end
local function append_data_losses(text, data_losses)
	--: is(text, String)
	--: is(data_losses, List(ObservedDataLoss))
	--: returns(String)
	local parts = { text } --: is(parts, List(String))
	for _, data_loss in ipairs(data_losses) do
		local content = data_loss.content
		parts[#parts + 1] = "lost " .. data_loss.lost_item_description .. (content and " (" .. M.text_from_content(content) .. ")" or "") .. ": " .. data_loss.reason
	end
	return table.concat(parts, "; ")
end
function M.create_data_losses_formatter(to_text)
	--: is(to_text, Function({ N }, { String }))
	--: returns(Function({ ObservedWithDataLosses(N) }, { String }))
	return function(value) return append_data_losses(to_text(value.value), value.data_losses) end
end
function M.create_list_page_formatter(to_text)
	--: is(to_text, Function({ N }, { String }))
	--: returns(Function({ ObservedListPage(N) }, { String }))
	return function(value) return append_data_losses(M.create_list_formatter(to_text)(value.items) .. (value.has_more and " and more" or ""), value.data_losses) end
end
function M.create_return_value_formatter(to_text)
	--: is(to_text, Function({ N }, { String }))
	--: returns(Function({ Optional(ReturnValue(N)) }, { String }))
	return function(value)
	if value == nil then return "" end
	return " -> " .. to_text(value.value)
end end
function M.create_result_formatter(to_text)
	--: is(to_text, Function({ N }, { String }))
	--: returns(Function({ Optional(results.Result(N)) }, { String }))
	return function(value)
	if value == nil then return "" end
	if value.discriminator ~= "done" then return " -> " .. value.discriminator .. ": " .. results.error_message_from_result(value) end
	local value_text = to_text(value.value)
	return " -> done" .. (value_text ~= "" and ": " .. value_text or "")
end end
function M.create_subscription_event_formatter(to_text)
	--: is(to_text, Function({ N }, { String }))
	--: returns(Function({ Optional(SubscriptionEvent(N)) }, { String }))
	return function(value)
	if value == nil then return "" end
	if value.discriminator == "started" then return " -> started" .. (value.can_have_missed_events and ", and can have missed some" or "") end
	if value.discriminator == "heard" then return " -> heard " .. to_text(value.value) end
	if value.discriminator == "interrupted" then return " -> interrupted: " .. value.error_message end
	return " -> stopped"
end end

return M

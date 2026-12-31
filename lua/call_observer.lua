-- Observes all calls to the functions of an interface, without the implementation or the caller noticing. The generated wrapper modules,
-- such as lua/folders/folder_observer.lua, use the functions here. lua/watching_from_annotations/write_wrappers.lua generates them. A
-- watcher receives the values themselves, with their types, and not a text about them.
--
-- A wrapper module, here folder_observer for folders.folder, has:
--   Folder(folder, watcher): Returns a Folder whose functions report to the watcher, and so do those of everything that it returns.
--   Watcher:
--     began(call): Called for each function call. Returns a function that is called with the same call again, once it has a result or an
--       event. A watcher for several interfaces takes OneOf(folder_observer.Call, chat_observer.Call).
--     keeps_content(place): Returns whether the watcher receives this content. place: such as "Message.text" for a field, or "File.read"
--       for a parameter or result of a function. If the function is nil, the watcher receives no content.
--   Call:
--     does: the function, such as "file.File.replace". It tells the types of calls apart.
--     on: the wrapped object that the function was called on, with all its functions
--     given: the argument. Missing if there is none.
--     result: nil while the call runs, then its Result. For a list, `part` is the number of the part, from 1, and the value has has_more.
--     heard: for subscriptions: nil at first, then each SubscriptionEvent
--     answer: for functions that return a value directly: nil at first, then the ReturnValue. Functions that return nothing only report the
--       call.
--   Types that contain content, such as Message, under the same name: the same type, but with ObservedContent instead of the content and
--     without passwords.
--   whole_Message(message): Returns the original chat.Message if the watcher received all of its content, otherwise nil.
--   visit(call, visitor): Passes everything in the call to the visitor, whether the function was called on it, received it or returned it:
--     { File = function(file) end }. If two of the interfaces have a File, they are folder_File and page_File.
--   to_text(call): Returns a line for people. It contains the beginning of any content that was kept.
--
-- The functions of a table in which each takes a value and returns nothing, such as { picture = Function({ PictureNow }, {}) }, are called
-- by the implementation. These calls are reported, too, as events.
local memories = require("bind.memory")
local results = require("results")

local M = {}

-- Content that the watcher asked for, and content of which it only learns the size.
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
-- value: nil if the function returned nil.
--: function ReturnValue(T) return { value = T } end
--: function CallLogEntry(C) return { call_number = Number, started_at_ms = Number, updated_at_ms = Number, call = C } end
--: function CallStartedCallback(C) return Function({ C }, { Function({ C }, {}) }) end
-- What the wrappers do with values of one type.
-- wrap(value): Wraps the functions in it. unwrap(value): Reverses that.
-- create_observed_value(value): Returns what the watcher receives.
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
-- For content that isn't text, such as pixels. If it's retained, the watcher receives its bytes as they are in memory.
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
-- Always leaves out the content of data losses: keeps_content has no place name for it, so no watcher can ask for it.
local function observe_data_losses(data_losses)
	--: is(data_losses, List(results.DataLoss))
	--: returns(List(ObservedDataLoss))
	local observed_data_losses = {} --: is(observed_data_losses, List(ObservedDataLoss))
	for index, data_loss in ipairs(data_losses) do
		local content = data_loss.identifying_content
		local observed_content = nil --: is(observed_content, Optional(ObservedContent))
		if content then observed_content = { discriminator = "left out", size_bytes = #content } end
		observed_data_losses[index] = { lost_item_description = data_loss.lost_item_description, content = observed_content, reason = data_loss.reason }
	end
	return observed_data_losses
end
M.data_loss_wrapper = { wrap = identity, unwrap = identity, create_observed_value = function(loss) return { lost_item_description = loss.lost_item_description, identifying_content = nil, reason = loss.reason, changes_missing_since_unix_seconds = loss.changes_missing_since_unix_seconds } end } --: is(M.data_loss_wrapper, ValueWrapper(results.DataLoss, results.DataLoss))
function M.create_with_data_losses_wrapper(value_wrapper)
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
			-- The watcher is called first, because the callback can start the next call.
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

-- create_call(page_number, result): page_number is that of this part of the list, from 1.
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

-- is_observed(value): Returns whether the event is reported to the watcher. The listener receives all events.
function M.wrap_subscription_selectively(subscribe, value_wrapper, on_call_started, create_call, is_observed)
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
function M.wrap_subscription(subscribe, value_wrapper, on_call_started, create_call)
	--: is(subscribe, Function({ results.EventListener(T) }, { results.Operation })); is(value_wrapper, ValueWrapper(T, N)); is(on_call_started, CallStartedCallback(C))
	--: is(create_call, Function({ Optional(SubscriptionEvent(N)) }, { C }))
	--: returns(Function({ results.EventListener(T) }, { results.Operation }))
	return M.wrap_subscription_selectively(subscribe, value_wrapper, on_call_started, create_call, function() return true end)
end

-- Wraps a function that returns its value directly.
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

-- Wraps a function that only compares. These calls are not reported.
function M.wrap_comparison(compare, value_wrapper)
	--: is(compare, Function({ T }, { Boolean })); is(value_wrapper, ValueWrapper(T, N))
	--: returns(Function({ T }, { Boolean }))
	return function(other_value) return compare(value_wrapper.unwrap(other_value)) end
end

-- Returns a function for Watcher.began that calls on_entry_changed(entry) when a call starts and each time it changes. All entries of a
-- call have the same call_number.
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

-- The walk functions implement `visit`: they pass everything in a value to the visitor.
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

-- The functions from here on implement `to_text`.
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
-- Returns "" for nil and for an empty list. value_text: text of the value. "nil" stands only for nil, and "{  }" only for an empty list.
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
function M.create_with_data_losses_formatter(to_text)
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

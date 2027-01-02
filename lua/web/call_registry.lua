-- Tracks the HTTP requests of one device and their responses. A change isn't repeated if the connection breaks: the device can find out the
-- result with the key of the request. A slow response doesn't block its connection. docs/interfaces.md, "When the connection breaks", has
-- the reasons for this design.
--
-- The callbacks of handle_get, handle_post and find_response_or_block_call are called once, now or later. The returned function cancels the callback.
-- If is_patient is false and there is no response after ACCEPTED_RESPONSE_DELAY_MS, the response is a 202 with { "discriminator": "later",
-- "call": key }, and subscribe_to_completion(key) reports when the real one is ready.
local codec = require("web.codec")
local hash = require("web.hash")
local json = require("web.json")
local resource_server = require("web.resource_server")
local results = require("results")

local M = {}

local ACCEPTED_RESPONSE_DELAY_MS = 5000
-- CALL_RETENTION_MS: How long the response of a change stays available, and how long the registry of an unused device is kept.
-- UNCLAIMED_RESPONSE_RETENTION_MS: How long the response of a read is kept for a page that got a 202 for it.
local CALL_RETENTION_MS, UNCLAIMED_RESPONSE_RETENTION_MS = 60 * 60 * 1000, 60 * 1000
local MAX_RUNNING_CALLS = 256

--: local Json = json.Json
--: local HttpResponse = resource_server.HttpResponse
--: local Operation = results.Operation
--: local Progress = results.Progress
--: HttpResponseCallback = Function({ HttpResponse }, {})
--: CompletionListener = { on_call_finished = Function({}, {}), on_call_progress = Function({ Progress }, {}) }
--: is_data_type(CompletionListener)
--: PendingResponse = { send_http_response = HttpResponseCallback, accepted_response_at_ms = Optional(Number) }
-- read_request: Identifies the request if it only reads, nil for a change.
-- expires_at_ms: nil while the call is running or somebody waits for it.
--: TrackedCall = { call_key = String, read_request = Optional(String), is_accepted_response_sent = Boolean, running_operation = Optional(Operation), call_response = Optional(HttpResponse), pending_responses = List(PendingResponse), completion_listeners = List(CompletionListener), expires_at_ms = Optional(Number) }
-- program_started_at_ms: No call from before this time is known.
-- schedule_processing(): Has to make the event loop call process_pending_work() soon.
--: CallRegistryOptions = { resource_server = resource_server.ResourceServer, now_ms = Function({}, { Number }), random_bytes = Function({ Number }, { String }), program_started_at_ms = Number, schedule_processing = Function({}, {}) }
--: is_data_type(CallRegistryOptions)

local CallRegistry = {}
CallRegistry.__index = CallRegistry

function M.new(options)
	--: is(options, CallRegistryOptions)
	--: returns(CallRegistry)
	local calls_by_key = {}
	--: is(calls_by_key, Map(String, TrackedCall))
	return setmetatable({ calls_by_key = calls_by_key, resource_server = options.resource_server, now_ms = options.now_ms, random = options.random_bytes, program_started_at_ms = options.program_started_at_ms, schedule_processing = options.schedule_processing, last_used_at_ms = options.now_ms() }, CallRegistry)
end

local function create_json_response(status, body)
	--: is(status, Number)
	--: is(body, String)
	--: returns(HttpResponse)
	return { status = status, response_content_type = "application/json", body = body, response_sensitivity = "nothing private", is_response_immutable = false }
end

local function create_unavailable_response(error_message)
	--: is(error_message, String)
	--: returns(HttpResponse)
	return create_json_response(503, '{"discriminator":"not now","why":' .. json.serialize_text(error_message) .. "}")
end

local function remove_from_list(list, item)
	--: is(list, List(T))
	--: is(item, T)
	--: returns()
	for index = #list, 1, -1 do if list[index] == item then table.remove(list, index) end end
end

-- Sets when the call is forgotten, if nobody waits for it. A read that nobody waits for is canceled.
local function update_expiration(self, call)
	--: is(self, CallRegistry)
	--: is(call, TrackedCall)
	--: returns()
	if #call.pending_responses > 0 or #call.completion_listeners > 0 then
		call.expires_at_ms = nil
		return
	end
	if call.read_request and not call.is_accepted_response_sent and not call.call_response then
		self.calls_by_key[call.call_key] = nil
		local operation = call.running_operation
		if operation then operation.cancel() end
		return
	end
	if call.read_request or call.call_response then
		call.expires_at_ms = call.expires_at_ms or self.now_ms() + (call.read_request and UNCLAIMED_RESPONSE_RETENTION_MS or CALL_RETENTION_MS)
		self.schedule_processing()
	end
end

local function add_pending_response(self, call, is_patient, callback)
	--: is(self, CallRegistry)
	--: is(call, TrackedCall)
	--: is(is_patient, Boolean)
	--: is(callback, HttpResponseCallback)
	--: returns(Function({}, {}))
	local response = call.call_response
	if response then
		if call.read_request then self.calls_by_key[call.call_key] = nil end
		callback(response)
		return function() end
	end
	local accepted_response_at_ms = nil
	--: is(accepted_response_at_ms, Optional(Number))
	if not is_patient then accepted_response_at_ms = self.now_ms() + ACCEPTED_RESPONSE_DELAY_MS end
	local pending_response = { send_http_response = callback, accepted_response_at_ms = accepted_response_at_ms } --: is(pending_response, PendingResponse)
	call.pending_responses[#call.pending_responses + 1] = pending_response
	call.expires_at_ms = nil
	self.schedule_processing()
	return function()
		remove_from_list(call.pending_responses, pending_response)
		if self.calls_by_key[call.call_key] == call then update_expiration(self, call) end
	end
end

local function start_call(self, key, read_request, is_patient, callback, start_operation)
	--: is(self, CallRegistry)
	--: is(key, String)
	--: is(read_request, Optional(String))
	--: is(is_patient, Boolean)
	--: is(callback, HttpResponseCallback)
	--: is(start_operation, Function({ HttpResponseCallback }, { Operation }))
	--: returns(Function({}, {}))
	local running_count = 0
	for _, call in pairs(self.calls_by_key) do if not call.call_response then running_count = running_count + 1 end end
	if running_count >= MAX_RUNNING_CALLS then
		callback(create_unavailable_response("Too many requests at once."))
		return function() end
	end
	local new_call = { call_key = key, read_request = read_request, is_accepted_response_sent = false, running_operation = nil, call_response = nil, pending_responses = {}, completion_listeners = {}, expires_at_ms = nil }
	--: is(new_call, TrackedCall)
	local calls_by_key = self.calls_by_key
	calls_by_key[key] = new_call
	local call = calls_by_key[key]
	local stop_waiting = add_pending_response(self, call, is_patient, callback)
	local operation = start_operation(function(response)
		if call.call_response then return end
		call.call_response, call.running_operation = response, nil
		local pending_responses, completion_listeners = call.pending_responses, call.completion_listeners
		call.pending_responses, call.completion_listeners = {}, {}
		if read_request and #pending_responses > 0 then self.calls_by_key[key] = nil end
		for _, pending_response in ipairs(pending_responses) do pending_response.send_http_response(response) end
		for _, listener in ipairs(completion_listeners) do listener.on_call_finished() end
		if self.calls_by_key[key] == call then update_expiration(self, call) end
	end)
	if call.call_response then return stop_waiting end
	call.running_operation = operation
	local follow_progress = operation.subscribe_to_progress
	if follow_progress then follow_progress(function(progress) for _, listener in ipairs(call.completion_listeners) do listener.on_call_progress(progress) end end) end
	return stop_waiting
end

-- Handles a request that only reads. It is canceled when nobody waits for it anymore. After a 202, the same request returns the response of
-- the first one.
function CallRegistry:handle_get(address, name, query, is_patient, callback)
	--: is(address, String)
	--: is(name, String)
	--: is(query, String)
	--: is(is_patient, Boolean)
	--: is(callback, HttpResponseCallback)
	--: returns(Function({}, {}))
	local read_request = address .. "\n" .. name .. "\n" .. query
	for _, call in pairs(self.calls_by_key) do
		if call.read_request == read_request and call.is_accepted_response_sent then return add_pending_response(self, call, is_patient, callback) end
	end
	return start_call(self, hash.hex_from_bytes(self.random(16)), read_request, is_patient, callback, function(on_response) return self.resource_server:handle_get(address, name, query, on_response) end)
end

-- Handles a request that can change something. The device chooses the key, 32 hexadecimal digits. If a request with this key was received
-- before, doesn't repeat it, but returns its response.
function CallRegistry:handle_post(key, address, name, argument, is_patient, callback)
	--: is(key, String)
	--: is(address, String)
	--: is(name, String)
	--: is(argument, Optional(Json))
	--: is(is_patient, Boolean)
	--: is(callback, HttpResponseCallback)
	--: returns(Function({}, {}))
	local existing_call = self.calls_by_key[key]
	if existing_call then return add_pending_response(self, existing_call, is_patient, callback) end
	return start_call(self, key, nil, is_patient, callback, function(on_response) return self.resource_server:handle_post(key, address, name, argument, on_response) end)
end

-- Returns the response of an earlier change. If the key is unknown, returns a 404 with { "discriminator": "unknown", "knows_ms" }: if the
-- request was sent less than knows_ms ago, it was never received, and it won't be executed if it still arrives.
function CallRegistry:find_response_or_block_call(key, is_patient, callback)
	--: is(key, String)
	--: is(is_patient, Boolean)
	--: is(callback, HttpResponseCallback)
	--: returns(Function({}, {}))
	local existing_call = self.calls_by_key[key]
	if existing_call then return add_pending_response(self, existing_call, is_patient, callback) end
	local now_ms = self.now_ms()
	-- The request can still be on its way. The device takes this response to mean that nothing was changed, so the request must not be
	-- executed.
	local late_call = { call_key = key, read_request = nil, is_accepted_response_sent = false, running_operation = nil, call_response = create_unavailable_response("The request arrived too late."), pending_responses = {}, completion_listeners = {}, expires_at_ms = now_ms + CALL_RETENTION_MS } --: is(late_call, TrackedCall)
	self.calls_by_key[key] = late_call
	self.schedule_processing()
	callback(create_json_response(404, '{"discriminator":"unknown","knows_ms":' .. ("%d"):format(math.min(now_ms - self.program_started_at_ms, CALL_RETENTION_MS)) .. "}"))
	return function() end
end

function CallRegistry:cancel_call(key)
	--: is(key, String)
	--: returns()
	local call = self.calls_by_key[key]
	local operation = call and call.running_operation
	if operation then operation.cancel() end
end

-- Reports the progress and the end of a call. on_call_finished is also called for an unknown key. The returned function ends the reports.
function CallRegistry:subscribe_to_completion(key, listener)
	--: is(key, String)
	--: is(listener, CompletionListener)
	--: returns(Function({}, {}))
	local call = self.calls_by_key[key]
	if not call or call.call_response then
		listener.on_call_finished()
		return function() end
	end
	call.completion_listeners[#call.completion_listeners + 1] = listener
	call.expires_at_ms = nil
	return function()
		remove_from_list(call.completion_listeners, listener)
		if self.calls_by_key[key] == call then update_expiration(self, call) end
	end
end

function CallRegistry:subscribe_to_events(address, name, callback)
	--: is(address, String); is(name, String); is(callback, Function({ codec.EncodedSubscriptionEvent }, {}))
	--: returns(results.Operation)
	return self.resource_server:subscribe_to_events(address, name, callback)
end

function CallRegistry:open_content(address, callback)
	--: is(address, String); is(callback, results.ResultCallback(resource_server.ContentReader))
	--: returns(results.Operation)
	return self.resource_server:open_content(address, callback)
end

-- Has to be called while the device is connected, so that the registry doesn't expire.
function CallRegistry:mark_used()
	--: returns()
	self.last_used_at_ms = self.now_ms()
end

-- Sends due 202 responses and forgets expired calls. Returns after how many milliseconds it has to be called again, or nil.
function CallRegistry:process_pending_work()
	--: returns(Optional(Number))
	local now_ms, next_time_ms = self.now_ms(), nil
	--: is(next_time_ms, Optional(Number))
	local calls = {}
	--: is(calls, List(TrackedCall))
	for _, call in pairs(self.calls_by_key) do calls[#calls + 1] = call end
	for _, call in ipairs(calls) do
		local pending_responses = {}
		--: is(pending_responses, List(PendingResponse))
		for index, pending_response in ipairs(call.pending_responses) do pending_responses[index] = pending_response end
		for _, pending_response in ipairs(pending_responses) do
			local accepted_response_at_ms = pending_response.accepted_response_at_ms
			if accepted_response_at_ms and accepted_response_at_ms <= now_ms then
				remove_from_list(call.pending_responses, pending_response)
				call.is_accepted_response_sent = true
				pending_response.send_http_response(create_json_response(202, '{"discriminator":"later","call":' .. json.serialize_text(call.call_key) .. "}"))
				if self.calls_by_key[call.call_key] == call then update_expiration(self, call) end
			elseif accepted_response_at_ms then next_time_ms = next_time_ms and math.min(next_time_ms, accepted_response_at_ms) or accepted_response_at_ms end
		end
		local expires_at_ms = call.expires_at_ms
		if expires_at_ms and expires_at_ms <= now_ms then
			self.calls_by_key[call.call_key] = nil
			local operation = call.running_operation
			if operation then operation.cancel() end
		elseif expires_at_ms then next_time_ms = next_time_ms and math.min(next_time_ms, expires_at_ms) or expires_at_ms end
	end
	local registry_expires_at_ms = self.last_used_at_ms + CALL_RETENTION_MS
	if registry_expires_at_ms > now_ms then next_time_ms = next_time_ms and math.min(next_time_ms, registry_expires_at_ms) or registry_expires_at_ms end
	return next_time_ms and math.max(0, next_time_ms - now_ms)
end

-- Returns whether the device was away for CALL_RETENTION_MS and no call is running.
function CallRegistry:is_expired()
	--: returns(Boolean)
	if self.now_ms() - self.last_used_at_ms < CALL_RETENTION_MS then return false end
	for _, call in pairs(self.calls_by_key) do if not call.call_response then return false end end
	return true
end

-- Cancels running reads and files that a page hasn't finished writing.
function CallRegistry:close()
	--: returns()
	for _, call in pairs(self.calls_by_key) do
		local operation = call.running_operation
		if call.read_request and operation then operation.cancel() end
	end
	self.calls_by_key = {}
	self.resource_server:close()
end

M.CallRegistry = CallRegistry

return M

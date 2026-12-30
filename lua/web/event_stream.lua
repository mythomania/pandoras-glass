-- What the computer says to pages by itself, over one WebSocket for each: what is followed, how far something is, and that a late answer is there. The answer itself comes
-- over HTTP. It knows of no sockets; web.server has those. browser_client.event_stream_client is the other side.
--
--   telling.new({ calls(device), now_ms(), log(message), soon() }) -> Telling; calls(device): its web.call_registry'. soon(): turn has to be called in the next turn of the program
--   telling:connect(device, wire) -> { alive(), gone() }, or nil: the device reaches nothing. wire: { next() -> the next whole message or nil, send(text), unsent() -> how
--     many bytes haven't left yet, close(code) }; once closed, none of them is called again
--   telling:turn() -> after how many ms it has to be called again, or nil. telling:forget(device), telling:stop()
--
-- A page says, each as JSON:
--   { discriminator = "follow", id, at, name }: from then on it hears { discriminator = "started", id, can_have_missed_events }, { discriminator = "heard", id, value }, { discriminator = "interrupted", id, why }
--   { discriminator = "leave", id }
--   { discriminator = "wait", call }: how far a call is, { discriminator = "progress", call, done, total, unit }, and once { discriminator = "ready", call }: it can be asked for
--   { discriminator = "here" }: what each side answers the other's with, so that both know that the connection isn't broken
local call_registry = require("web.call_registry")
local codec = require("web.codec")
local json = require("web.json")
local results = require("results")
local json_validation = require("web.json_validation")

local M = {}

-- After so long without a message a page is asked whether it's there, and after so long without one from it, it isn't (ms).
local KEEP_ALIVE_INTERVAL_MS, SILENCE_TIMEOUT_MS = 25000, 60000
-- How often it's said how far something is (ms).
local PROGRESS_INTERVAL_MS = 250
-- With more waiting to leave (bytes), a page that follows has missed too much, and begins again.
local MAX_UNSENT_BYTES = 1024 * 1024
local MAX_SUBSCRIPTIONS = 512
local INVALID_MESSAGE_CODE, GOING_AWAY_CODE, TOO_SLOW_CODE = 4000, 1001, 4005

--: WebSocketConnection = { read_message = Function({}, { Optional(String) }), send = Function({ String }, {}), get_unsent_byte_count = Function({}, { Number }), close = Function({ Number }, {}) }
--: ConnectionListener = { on_data_received = Method({}, {}), on_connection_closed = Method({}, {}) }
--: EventStreamOptions = { find_call_registry = Function({ String }, { Optional(call_registry.CallRegistry) }), now_ms = Function({}, { Number }), log = Function({ String }, {}), schedule_processing = Function({}, {}) }

local Connection = {}
Connection.__index = Connection
local EventStream = {}
EventStream.__index = EventStream

function M.new(options)
	--: is(options, EventStreamOptions)
	--: returns(EventStream)
	local connections = {}
	--: is(connections, List(Connection))
	return setmetatable({ connections = connections, find_call_registry = options.find_call_registry, now_ms = options.now_ms, log = options.log, schedule_processing = options.schedule_processing }, EventStream)
end

-- Ends all that was begun for it.
function Connection:on_connection_closed()
	if self.is_closed then return end
	self.is_closed = true
	local connections = self.event_stream.connections
	for index = #connections, 1, -1 do if connections[index] == self then table.remove(connections, index) end end
	local subscriptions_by_id, cancel_waiting_by_call_key = self.subscriptions_by_id, self.cancel_waiting_by_call_key
	self.subscriptions_by_id, self.cancel_waiting_by_call_key = {}, {}
	for _, operation in pairs(subscriptions_by_id) do operation.cancel() end
	for _, stop_waiting in pairs(cancel_waiting_by_call_key) do stop_waiting() end
end

function Connection:on_data_received() self.last_received_at_ms = self.event_stream.now_ms() end
--: extends(Connection, ConnectionListener)

local function close_connection(self, close_code)
	--: is(self, Connection)
	--: is(close_code, Number)
	--: returns()
	if self.is_closed then return end
	self:on_connection_closed()
	self.websocket.close(close_code)
end

local function send_message(self, text)
	--: is(self, Connection)
	--: is(text, String)
	--: returns()
	if self.is_closed then return end
	if self.websocket.get_unsent_byte_count() > MAX_UNSENT_BYTES then return close_connection(self, TOO_SLOW_CODE) end
	self.last_sent_at_ms = self.event_stream.now_ms()
	self.websocket.send(text)
end

local function start_subscription(self, subscription_id, address, name)
	--: is(self, Connection)
	--: is(subscription_id, Number)
	--: is(address, String)
	--: is(name, String)
	--: returns()
	local subscription_count = 0
	for _ in pairs(self.subscriptions_by_id) do subscription_count = subscription_count + 1 end
	if self.subscriptions_by_id[subscription_id] or subscription_count >= MAX_SUBSCRIPTIONS then return json_validation.reject("another one to follow") end
	local id_json = ',"id":' .. json.serialize_number(subscription_id)
	-- Something may be told before there is a Running.
	local placeholder_operation = { cancel = function() end } --: is(placeholder_operation, results.Operation)
	self.subscriptions_by_id[subscription_id] = placeholder_operation
	local operation = self.call_registry:subscribe(address, name, function(event)
		--: is(event, codec.EncodedSubscriptionEvent)
		if self.is_closed or not self.subscriptions_by_id[subscription_id] then return end
		if event.discriminator == "started" then send_message(self, '{"discriminator":"started"' .. id_json .. ',"can_have_missed_events":' .. (event.can_have_missed_events and "true" or "false") .. "}")
		elseif event.discriminator == "interrupted" then send_message(self, '{"discriminator":"interrupted"' .. id_json .. ',"why":' .. json.serialize_surrogateescape_text(event.error_message) .. "}")
		else send_message(self, '{"discriminator":"heard"' .. id_json .. ',"value":' .. event.value .. "}") end
	end)
	if self.subscriptions_by_id[subscription_id] == placeholder_operation then self.subscriptions_by_id[subscription_id] = operation else operation.cancel() end
end

local function wait_for_call(self, call_key)
	--: is(self, Connection)
	--: is(call_key, String)
	--: returns()
	if self.cancel_waiting_by_call_key[call_key] then return end
	local call_json, last_progress_at_ms, is_finished = ',"call":' .. json.serialize_text(call_key), -PROGRESS_INTERVAL_MS, false
	local listener = { on_call_finished = function()
		is_finished = true
		self.cancel_waiting_by_call_key[call_key] = nil
		send_message(self, '{"discriminator":"ready"' .. call_json .. "}")
	end, on_call_progress = function(progress)
		--: is(progress, results.Progress)
		local now_ms, total = self.event_stream.now_ms(), progress.total
		if now_ms - last_progress_at_ms < PROGRESS_INTERVAL_MS and progress.completed_count ~= total then return end
		last_progress_at_ms = now_ms
		send_message(self, '{"discriminator":"progress"' .. call_json .. ',"done":' .. json.serialize_number(progress.completed_count) .. (total and ',"total":' .. json.serialize_number(total) or "") .. ',"unit":' .. json.serialize_text(progress.unit) .. "}")
	end } --: is(listener, call_registry.CompletionListener)
	local stop_waiting = self.call_registry:wait_for_completion(call_key, listener)
	if not is_finished then self.cancel_waiting_by_call_key[call_key] = stop_waiting end
end

local function handle_message(self, message)
	--: is(self, Connection)
	--: is(message, String)
	--: returns()
	local json_value, error_message = json.parse(message)
	if error_message then error(error_message, 0) end
	local fields = json_validation.expect_fields(json_value)
	local discriminator = json_validation.expect_text(fields.discriminator)
	if discriminator == "follow" then return start_subscription(self, json_validation.expect_number(fields.id), json_validation.expect_text(fields.at), json_validation.expect_text(fields.name)) end
	if discriminator == "wait" then return wait_for_call(self, json_validation.expect_text(fields.call)) end
	if discriminator == "leave" then
		local subscription_id = json_validation.expect_number(fields.id)
		local operation = self.subscriptions_by_id[subscription_id]
		self.subscriptions_by_id[subscription_id] = nil
		if operation then operation.cancel() end
	elseif discriminator ~= "here" then json_validation.reject("something that a page says") end
end

function EventStream:connect(device_id, websocket)
	--: is(device_id, String)
	--: is(websocket, WebSocketConnection)
	--: returns(Optional(ConnectionListener))
	local call_registry_of_device = self.find_call_registry(device_id)
	if not call_registry_of_device then return nil end
	local now_ms, subscriptions_by_id, cancel_waiting_by_call_key = self.now_ms(), {}, {}
	--: is(subscriptions_by_id, Map(Number, results.Operation))
	--: is(cancel_waiting_by_call_key, Map(String, Function({}, {})))
	local connection = setmetatable({ event_stream = self, device_id = device_id, websocket = websocket, call_registry = call_registry_of_device, subscriptions_by_id = subscriptions_by_id, cancel_waiting_by_call_key = cancel_waiting_by_call_key, last_received_at_ms = now_ms, last_sent_at_ms = now_ms, is_closed = false }, Connection)
	self.connections[#self.connections + 1] = connection
	return connection
end

local function copy_connections(self)
	--: is(self, EventStream)
	--: returns(List(Connection))
	local connections = {}
	--: is(connections, List(Connection))
	for index, connection in ipairs(self.connections) do connections[index] = connection end
	return connections
end

function EventStream:process_pending_work()
	--: returns(Optional(Number))
	local now_ms, next_time_ms, has_more_messages = self.now_ms(), nil, false
	--: is(next_time_ms, Optional(Number))
	for _, connection in ipairs(copy_connections(self)) do
		connection.call_registry:mark_used()
		local message = not connection.is_closed and connection.websocket.read_message() or nil
		if message then
			has_more_messages, connection.last_received_at_ms = true, now_ms
			local is_success, error_message = pcall(function()
				handle_message(connection, message)
			end)
			if not is_success then
				self.log("a page sent an unknown message: " .. error_message)
				close_connection(connection, INVALID_MESSAGE_CODE)
			end
		end
		if now_ms - connection.last_received_at_ms >= SILENCE_TIMEOUT_MS then close_connection(connection, GOING_AWAY_CODE) end
		if now_ms - connection.last_sent_at_ms >= KEEP_ALIVE_INTERVAL_MS then send_message(connection, '{"discriminator":"here"}') end
		if not connection.is_closed then
			local deadline_ms = math.min(connection.last_received_at_ms + SILENCE_TIMEOUT_MS, connection.last_sent_at_ms + KEEP_ALIVE_INTERVAL_MS)
			next_time_ms = next_time_ms and math.min(next_time_ms, deadline_ms) or deadline_ms
		end
	end
	return has_more_messages and 0 or next_time_ms and math.max(0, next_time_ms - now_ms)
end

function EventStream:disconnect_device(device_id)
	--: is(device_id, String)
	--: returns()
	for _, connection in ipairs(copy_connections(self)) do if connection.device_id == device_id then close_connection(connection, GOING_AWAY_CODE) end end
end

function EventStream:stop() for _, connection in ipairs(copy_connections(self)) do close_connection(connection, GOING_AWAY_CODE) end end

M.EventStream = EventStream

return M

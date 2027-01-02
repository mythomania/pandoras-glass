-- The interface that every service has, whatever protocol it speaks: a description of its operations, and a Connection that calls them.
-- Code that has a Connection can reach that one service and nothing else. create_restricted_connection() narrows it further.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: Arguments = Map(String, Json)
-- effect: What calling the operation does. "read_only": It changes nothing. "idempotent": Calling it several times has the same effect as
-- calling it once. "non_idempotent": Every call has an effect. "unknown": The description doesn't say.
-- has_partial_results: Whether the result can arrive in parts, through on_partial_result.
--: Operation = { name = String, documentation = String, argument_data_type = types.RecordDataType, result_data_type = types.DataType, effect = OneOf("read_only", "idempotent", "non_idempotent", "unknown"), has_partial_results = Boolean, is_deprecated = Boolean }
-- gaps: What the description leaves out, or what couldn't be understood of it.
--: local Gap = schema.Gap
--: Service = { name = String, description = String, operations = List(Operation), named_types = types.NamedTypes, gaps = List(Gap) }
-- CallOutcome.discriminator:
--   "answer": The operation succeeded. deviations: Where value differs from the description. next_arguments: The arguments that return the
--   next page, or nil if this was the last one.
--   "refused": The service received the call and rejected it, or reports that it failed. code: The service's own error code. value: The
--   whole error response.
--   "not now": Nothing was done, but the same call can succeed later. retry_after_ms: The delay that the service asks for, or nil.
--   "unclear": The connection ended before the response, so the operation may or may not have been carried out. Retry only what is
--   read-only or idempotent.
--   "broken": The response violates the protocol.
--   "wrong": The arguments don't match the description. Nothing was sent.
--   "stopped": The caller canceled the call. was_sent: Whether the operation can have been carried out nevertheless.
--: Answer = { discriminator = "answer", value = Json, deviations = List(String), next_arguments = Optional(Arguments) }
--: Refused = { discriminator = "refused", code = String, error_message = String, value = Json }
--: Broken = { discriminator = "broken", error_message = String }
--: Wrong = { discriminator = "wrong", problems = List(String) }
--: Stopped = { discriminator = "stopped", was_sent = Boolean }
--: CallOutcome = OneOf(Answer, Refused, results.Unavailable, results.UnknownOutcome, Broken, Wrong, Stopped)
-- on_partial_result(value): Called with each part of the result as it arrives, if the operation has partial results.
-- on_progress(completed_count, total_count): total_count is nil if unknown. The unit depends on the service, usually bytes.
--: ProgressHandlers = { on_partial_result = Optional(Function({ Json }, {})), on_progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: is_data_type(ProgressHandlers)
-- on_ended(outcome): Called exactly once, and never before call() has returned.
--: CallHandlers = { on_ended = Function({ CallOutcome }, {}), on_partial_result = Optional(Function({ Json }, {})), on_progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: is_data_type(CallHandlers)
--: extends(CallHandlers, ProgressHandlers)
-- "connected" and "disconnected" describe the connection itself, which is reopened automatically. reconnect_after_ms: The delay until then,
-- or nil if unknown.
--: ServiceConnected = { discriminator = "connected" }
--: ServiceDisconnected = { discriminator = "disconnected", error_message = String, reconnect_after_ms = Optional(Number) }
-- event_name: The service's own name for what happened. "operations": service_description has been replaced, because the service now offers
-- other operations.
--: ServiceChanged = { discriminator = "changed", event_name = String, value = Json }
--: ServiceEvent = OneOf(ServiceConnected, ServiceDisconnected, ServiceChanged)
-- call(operation_name, arguments, handlers): Returns at once. The results arrive through handlers, from the event loop.
-- subscribe_to_events(callback): Returns a function that unsubscribes. nil if the service can't report events by itself.
-- close(): Ends what the connection keeps open; no calls are possible afterwards. nil if it keeps nothing open.
local Connection = {} --: is_interface(Connection)
Connection.service_description = {} --: is_interface_field(Connection.service_description, Service)
function Connection.call(operation_name, operation_arguments, call_handlers)
	--: is(operation_name, String); is(operation_arguments, Arguments); is(call_handlers, CallHandlers)
	--: returns(results.Operation)
end
Connection.subscribe_to_events = {} --: is_interface_field(Connection.subscribe_to_events, Optional(Function({ Function({ ServiceEvent }, {}) }, { Function({}, {}) })))
Connection.close = {} --: is_interface_field(Connection.close, Optional(Function({}, {})))

-- Returns the operation with this name, or nil.
function M.find_operation(service, name)
	--: is(service, Service)
	--: is(name, String)
	--: returns(Optional(Operation))
	for _, operation in ipairs(service.operations) do
		if operation.name == name then return operation end
	end
	return nil
end

-- Returns what is wrong with the arguments, or nil if the operation accepts them.
function M.check_arguments(service, name, arguments)
	--: is(service, Service)
	--: is(name, String)
	--: is(arguments, Arguments)
	--: returns(Optional(List(String)))
	local operation = M.find_operation(service, name)
	if not operation then return { "there is no " .. name } end
	local problems = types.validate_value({ discriminator = "object", fields = arguments }, operation.argument_data_type, service.named_types)
	return #problems > 0 and problems or nil
end

-- Returns a connection that has only these operations. Calling any other operation is an error. The restricted connection can't subscribe
-- to events or close the original one.
function M.create_restricted_connection(connection, operation_names)
	--: is(connection, Connection)
	--: is(operation_names, List(String))
	--: returns(Connection)
	local service_description = connection.service_description
	local allowed_names, operations = {}, {}
	--: is(allowed_names, Set(String))
	--: is(operations, List(Operation))
	for _, name in ipairs(operation_names) do
		local operation = M.find_operation(service_description, name)
		if not operation then error("there is no " .. name) end
		allowed_names[name] = true
		operations[#operations + 1] = operation
	end
	return {
		service_description = { name = service_description.name, description = service_description.description, operations = operations, named_types = service_description.named_types, gaps = service_description.gaps },
		call = function(name, arguments, handlers)
			if not allowed_names[name] then error("this connection doesn't have " .. name) end
			return connection.call(name, arguments, handlers)
		end,
	}
end

M.Connection = Connection
return M

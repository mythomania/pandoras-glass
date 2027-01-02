-- Exchanges messages (object_store.length_prefixed_messages) over a stream that is opened when it's needed, and again if it breaks while
-- it's still needed.
local messages = require("object_store.length_prefixed_messages")
local results = require("results")
local streams = require("net.streams")

-- on_message: If it raises an error, the message is invalid, and the stream is closed. on_connection_failed(error_message): The stream
-- couldn't be opened or broke. It's closed by then.
--: MessageStreamHandlers = { is_connection_needed = Function({}, { Boolean }), on_message = Function({ String }, {}), on_connection_failed = Function({ String }, {}) }
--: is_data_type(MessageStreamHandlers)
-- send_encoded_message: Does nothing while the stream isn't open. reset_retry_delay: Call it once the peer has proven to be the right one,
-- so that the next reconnect happens soon again. close_stream: Permanent. No handler is called afterward.
--: ReconnectingMessageStream = { open_if_needed = Function({}, {}), is_stream_open = Function({}, { Boolean }), send_encoded_message = Function({ String }, {}), reset_retry_delay = Function({}, {}), close_stream = Function({}, {}) }

-- The delay doubles with each attempt.
local MIN_RETRY_DELAY_MS, MAX_RETRY_DELAY_MS = 50, 5000

local M = {}

-- closed_by_peer_message: The error message when the peer has closed the stream.
function M.create_message_stream(event_loop, connector, handlers, closed_by_peer_message)
	--: is(event_loop, results.EventLoop); is(connector, streams.Connector); is(handlers, MessageStreamHandlers); is(closed_by_peer_message, String)
	--: returns(ReconnectingMessageStream)
	local link, cancel_opening, is_opening, is_closed, retry_delay_ms = nil, nil, false, false, MIN_RETRY_DELAY_MS
	--: is(link, Optional(streams.Link)); is(cancel_opening, Optional(Function({}, {}))); is(is_opening, Boolean); is(is_closed, Boolean)
	local open

	local function disconnect(error_message)
		--: is(error_message, String)
		--: returns()
		if link then link:close() end
		link, is_opening = nil, false
		if is_closed then return end
		handlers.on_connection_failed(error_message)
		if is_closed or not handlers.is_connection_needed() then return end
		event_loop.schedule(open, event_loop.now_ms() + retry_delay_ms)
		retry_delay_ms = math.min(MAX_RETRY_DELAY_MS, retry_delay_ms * 2)
	end

	function open()
		--: returns()
		if link or is_opening or is_closed or not handlers.is_connection_needed() then return end
		is_opening = true
		cancel_opening = connector.open(function(stream, error_message)
			cancel_opening = nil
			if not stream then return disconnect(error_message or "nobody is there") end
			is_opening = false
			local decode_messages = messages.create_message_decoder()
			local opened_link = nil --: is(opened_link, Optional(streams.Link))
			opened_link = streams.create_link(stream, { on_data = function(bytes)
				for _, message in ipairs(decode_messages(bytes)) do
					if link ~= opened_link then return end
					local ok, handler_error = pcall(function()
						handlers.on_message(message)
					end)
					if not ok then return disconnect(handler_error) end
				end
			end, on_ended = function(reason) if link == opened_link then disconnect(reason == "closed" and closed_by_peer_message or reason) end end, on_bytes_sent = nil })
			link = opened_link
		end)
	end

	local message_stream = { open_if_needed = open, is_stream_open = function() return link ~= nil end, send_encoded_message = function(encoded_message)
		local open_link = link
		if open_link then open_link:send(encoded_message) end
	end, reset_retry_delay = function() retry_delay_ms = MIN_RETRY_DELAY_MS end, close_stream = function()
		is_closed = true
		if cancel_opening then cancel_opening() end
		if link then link:close() end
		link = nil
	end }
	--: is(message_stream, ReconnectingMessageStream)
	return message_stream
end

return M

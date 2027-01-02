-- Access to one topic of an ntfy server (https://docs.ntfy.sh), and to nothing else there.
local failures = require("failures")
local http_clients = require("net.http_client")

--: NtfyError = OneOf(failures.AccessRevoked, failures.ServiceUnavailable, failures.OutcomeUnknown, failures.PermissionDenied, failures.RequestRejected)
-- ntfy_message_id: the sequence ID, which all versions of a message share: up to 64 letters, digits, "-" and "_".
-- ntfy_message_title: nil: none. ntfy_priority: from 1 to 5
--: NtfyMessage = { ntfy_message_id = String, ntfy_message_title = Optional(String), ntfy_message_text = String, ntfy_priority = Number }

local NtfyTopicClient = {} --: is_interface(NtfyTopicClient)
function NtfyTopicClient.publish_ntfy_message(ntfy_message)
	--: is(ntfy_message, NtfyMessage)
	--: returns(True, Nil)
	--: returns(Nil, NtfyError)
end
-- Removes it from the devices.
function NtfyTopicClient.delete_ntfy_message(ntfy_message_id)
	--: is(ntfy_message_id, String)
	--: returns(True, Nil)
	--: returns(Nil, NtfyError)
end
-- Marks it as read on the devices.
function NtfyTopicClient.clear_ntfy_message(ntfy_message_id)
	--: is(ntfy_message_id, String)
	--: returns(True, Nil)
	--: returns(Nil, NtfyError)
end
-- Receives what is sent from now on, and what was sent after that event; nil: only from now on.
function NtfyTopicClient.open_ntfy_stream(last_ntfy_event_id)
	--: is(last_ntfy_event_id, Optional(String))
	--: returns(http_clients.StartedHttpResponse, Nil)
	--: returns(Nil, NtfyError)
end
-- Waits for the next piece, which can end in the middle of a line, or returns ServiceUnavailable if the server ended the stream. Each line is an
-- event as a JSON object.
function NtfyTopicClient.read_ntfy_stream(ntfy_stream)
	--: is(ntfy_stream, http_clients.StartedHttpResponse)
	--: returns(String, Nil)
	--: returns(Nil, NtfyError)
end
-- A call that waits for the next piece returns OutcomeUnknown.
function NtfyTopicClient.close_ntfy_stream(ntfy_stream)
	--: is(ntfy_stream, http_clients.StartedHttpResponse)
	--: returns(True, Nil)
	--: returns(Nil, NtfyError)
end

-- What a constructor needs to be given to use the topic.
--: NtfyTopicClientDependency = { ntfy_topic_client = NtfyTopicClient }

return { NtfyTopicClient = NtfyTopicClient }

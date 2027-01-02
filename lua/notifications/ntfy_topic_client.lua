-- Access to one topic of an ntfy server (https://docs.ntfy.sh), and to nothing else there.
local failures = require("failures")
local http_clients = require("net.http_client")

--: NtfyError = OneOf(failures.AccessRevoked, failures.ServiceUnavailable, failures.OutcomeUnknown, failures.PermissionDenied, failures.RequestRejected)
-- ntfy_message_id: the sequence ID, which all versions of a message share: up to 64 letters, digits, "-" and "_".
-- ntfy_message_title: nil: none. ntfy_priority: from 1 to 5
--: NtfyMessage = { ntfy_message_id = String, ntfy_message_title = Optional(String), ntfy_message_text = String, ntfy_priority = Number }
-- delete_ntfy_message(id): Removes it from the devices. clear_ntfy_message(id): Marks it as read there.
-- open_ntfy_stream(last_event_id): Receives what is sent from now on, and what was sent after that event; nil: only from now on.
-- read_ntfy_stream(stream): Waits for the next piece, which can end in the middle of a line, or returns ServiceUnavailable if the server ended
-- the stream. Each line is an event as a JSON object.
-- close_ntfy_stream(stream): A call that waits for the next piece returns OutcomeUnknown.
--: NtfyTopicClient = {
--:   publish_ntfy_message = Function({ NtfyMessage }, { True, Nil }, { Nil, NtfyError }),
--:   delete_ntfy_message = Function({ String }, { True, Nil }, { Nil, NtfyError }),
--:   clear_ntfy_message = Function({ String }, { True, Nil }, { Nil, NtfyError }),
--:   open_ntfy_stream = Function({ Optional(String) }, { http_clients.StartedHttpResponse, Nil }, { Nil, NtfyError }),
--:   read_ntfy_stream = Function({ http_clients.StartedHttpResponse }, { String, Nil }, { Nil, NtfyError }),
--:   close_ntfy_stream = Function({ http_clients.StartedHttpResponse }, { True, Nil }, { Nil, NtfyError }),
--: }
-- What a constructor needs to be given to use the topic.
--: NtfyTopicClientDependency = { ntfy_topic_client = NtfyTopicClient }

return {}

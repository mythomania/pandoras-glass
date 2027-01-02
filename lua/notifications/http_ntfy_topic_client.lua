-- Implements notifications.ntfy_topic_client over HTTP.
local failures = require("failures")
local http = require("net.http")
local http_clients = require("net.http_client")
local json = require("web.json")
local ntfy_topic_clients = require("notifications.ntfy_topic_client")
local schema = require("net.json_schema")

local M = {}

-- ntfy_access_token: nil: the topic is open to everyone who knows its name.
--: HttpNtfyTopicClientDependencies = { http_client = http_clients.HttpClient, ntfy_server_url = String, ntfy_topic_name = String, ntfy_access_token = Optional(String) }
--: extends(HttpNtfyTopicClientDependencies, http_clients.HttpClientDependency)

local STATUS_OK, STATUS_UNAUTHORIZED, STATUS_FORBIDDEN, STATUS_TOO_MANY_REQUESTS, STATUS_SERVICE_UNAVAILABLE = 200, 401, 403, 429, 503
-- The server sends a "keepalive" more often than that.
local STREAM_SILENCE_LIMIT_MS = 120000

local function ntfy_error_from_http_error(http_error)
	--: is(http_error, http_clients.HttpClientError)
	--: returns(ntfy_topic_clients.NtfyError)
	if http_error.discriminator ~= "unusable URL" then return http_error end
	local rejected = { discriminator = "request rejected", rejection_message = http_error.url_problem } --: is(rejected, failures.RequestRejected)
	return rejected
end

-- Of a response whose status isn't STATUS_OK.
local function ntfy_error_from_response(status_code, body)
	--: is(status_code, Number); is(body, String)
	--: returns(ntfy_topic_clients.NtfyError)
	if status_code == STATUS_UNAUTHORIZED or status_code == STATUS_FORBIDDEN then return failures.permission_denied end
	if status_code == STATUS_TOO_MANY_REQUESTS or status_code == STATUS_SERVICE_UNAVAILABLE then return failures.service_unavailable end
	local fields = schema.fields_from_json((json.parse(body)))
	local rejected = { discriminator = "request rejected", rejection_message = schema.text_from_json(fields and fields.error) or "HTTP status " .. status_code } --: is(rejected, failures.RequestRejected)
	return rejected
end

function M.create_http_ntfy_topic_client(dependencies)
	--: is(dependencies, HttpNtfyTopicClientDependencies)
	--: returns(ntfy_topic_clients.NtfyTopicClient)
	local http_client = dependencies.http_client
	local server_url = dependencies.ntfy_server_url:gsub("/+$", "")
	local topic_url = server_url .. "/" .. http.percent_encode(dependencies.ntfy_topic_name)

	local function read_whole_response_body(response)
		--: is(response, http_clients.StartedHttpResponse)
		--: returns(String, Nil)
		--: returns(Nil, ntfy_topic_clients.NtfyError)
		local pieces = {} --: is(pieces, List(String))
		while true do
			local piece, read_error = http_client.read_http_response(response)
			if not piece then return nil, ntfy_error_from_http_error(read_error) end
			if piece == "" then return table.concat(pieces), nil end
			pieces[#pieces + 1] = piece
		end
	end
	local function start_ntfy_request(method, url, body, silence_limit_ms)
		--: is(method, String); is(url, String); is(body, String); is(silence_limit_ms, Optional(Number))
		--: returns(http_clients.StartedHttpResponse, Nil)
		--: returns(Nil, ntfy_topic_clients.NtfyError)
		local response, send_error = http_client.send_http_request({ request_method = method, http_request_url = url, http_request_body = body, access_token = dependencies.ntfy_access_token, silence_limit_ms = silence_limit_ms })
		if not response then return nil, ntfy_error_from_http_error(send_error) end
		if response.status_code ~= STATUS_OK then return nil, ntfy_error_from_response(response.status_code, read_whole_response_body(response) or "") end
		return response, nil
	end
	local function complete_ntfy_request(method, url, body)
		--: is(method, String); is(url, String); is(body, String)
		--: returns(True, Nil)
		--: returns(Nil, ntfy_topic_clients.NtfyError)
		local response, request_error = start_ntfy_request(method, url, body, nil)
		if not response then return nil, request_error end
		local answer, read_error = read_whole_response_body(response)
		if not answer then return nil, read_error end
		return true, nil
	end

	return {
		publish_ntfy_message = function(message)
			local fields = { topic = dependencies.ntfy_topic_name, message = message.ntfy_message_text, priority = message.ntfy_priority, sequence_id = message.ntfy_message_id } --: is(fields, schema.Fields)
			local title = message.ntfy_message_title
			if title then fields.title = title end
			return complete_ntfy_request("POST", server_url .. "/", json.serialize({ discriminator = "object", fields = fields }))
		end,
		delete_ntfy_message = function(id) return complete_ntfy_request("DELETE", topic_url .. "/" .. http.percent_encode(id), "") end,
		clear_ntfy_message = function(id) return complete_ntfy_request("PUT", topic_url .. "/" .. http.percent_encode(id) .. "/clear", "") end,
		open_ntfy_stream = function(last_event_id)
			return start_ntfy_request("GET", topic_url .. "/json" .. (last_event_id and "?since=" .. http.percent_encode(last_event_id) or ""), "", STREAM_SILENCE_LIMIT_MS)
		end,
		read_ntfy_stream = function(stream)
			local piece, read_error = http_client.read_http_response(stream)
			if not piece then return nil, ntfy_error_from_http_error(read_error) end
			if piece == "" then return nil, failures.service_unavailable end
			return piece, nil
		end,
		close_ntfy_stream = function(stream) return http_client.close_http_response(stream) end,
	}
end

return M

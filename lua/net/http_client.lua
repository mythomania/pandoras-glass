-- HTTP requests whose functions wait for the answer. It uses the network of the computer, which exists once, so it only returns data: a
-- response is a record that is handed back to read on.
local condition_variables = require("condition_variable")
local failures = require("failures")
local http = require("net.http")
local networks = require("net.network")
local streams = require("net.streams")
local urls = require("net.urls")

local M = {}

-- The URL isn't http or https, or the system has no trusted certificates. url_problem: for people.
--: UnusableUrl = { discriminator = "unusable URL", url_problem = String }
--: HttpClientError = OneOf(failures.AccessRevoked, failures.ServiceUnavailable, failures.OutcomeUnknown, UnusableUrl)
-- access_token: is sent as a bearer token; nil: none. silence_limit_ms: how long nothing may arrive before the request is given up; nil: the
-- usual time.
--: HttpClientRequest = { request_method = String, http_request_url = String, http_request_body = String, access_token = Optional(String), silence_limit_ms = Optional(Number) }
--: StartedHttpResponse = { status_code = Number }
-- find_url_problem(url): Returns "" if requests can be sent to this URL, as far as that is known without sending one; otherwise why not, for people.
-- send_http_request(request): Returns once the head of the response has arrived. Redirects aren't followed.
-- read_http_response(response): Waits for the next piece of the body and returns it, or "" once the body is complete.
-- close_http_response(response): Ends the connection. A call that waits for the next piece returns OutcomeUnknown.
--: HttpClient = {
--:   find_url_problem = Function({ String }, { String, Nil }, { Nil, failures.AccessRevoked }),
--:   send_http_request = Function({ HttpClientRequest }, { StartedHttpResponse, Nil }, { Nil, HttpClientError }),
--:   read_http_response = Function({ StartedHttpResponse }, { String, Nil }, { Nil, HttpClientError }),
--:   close_http_response = Function({ StartedHttpResponse }, { True, Nil }, { Nil, failures.AccessRevoked }),
--: }
-- What a constructor needs to be given to send HTTP requests.
--: HttpClientDependency = { http_client = HttpClient }
--: NetworkHttpClientDependencies = { computer_network = networks.Network, create_condition_variable = Function({}, { condition_variables.ConditionVariable }) }
--: extends(NetworkHttpClientDependencies, condition_variables.ConditionVariableDependency)
-- unread_pieces: of the body. response_failure: why nothing more comes.
--: HttpResponseState = { unread_pieces = List(String), is_response_complete = Boolean, response_failure = Optional(HttpClientError), response_change = condition_variables.ConditionVariable, stop_request = Function({}, {}) }

local HTTPS_PORT, HTTP_PORT = 443, 80

function M.create_http_client(dependencies)
	--: is(dependencies, NetworkHttpClientDependencies)
	--: returns(HttpClient)
	local computer_network = dependencies.computer_network
	local state_by_response = weak_map() --: is(state_by_response, Map(StartedHttpResponse, HttpResponseState))

	-- Returns the connector and the target of the request line, or nil and why there is none.
	local function resolve_url(text)
		--: is(text, String)
		--: returns(streams.Connector, String)
		--: returns(Nil, String)
		local url = urls.parse_url(text)
		if not url or url.scheme ~= "https" and url.scheme ~= "http" then return nil, "it isn't an http or https URL" end
		local target = url.path .. (url.query and "?" .. url.query or "")
		if url.scheme == "http" then return computer_network.create_tcp_connector(url.host, url.port or HTTP_PORT, nil), target end
		local connector, connector_error = computer_network.create_tls_connector(url.host, url.port or HTTPS_PORT, nil)
		if not connector then return nil, connector_error or "there is no TLS" end
		return connector, target
	end

	local function send_http_request(http_request)
		--: is(http_request, HttpClientRequest)
		--: returns(StartedHttpResponse, Nil)
		--: returns(Nil, HttpClientError)
		local connector, target_or_problem = resolve_url(http_request.http_request_url)
		if not connector then
			local unusable = { discriminator = "unusable URL", url_problem = target_or_problem } --: is(unusable, UnusableUrl)
			return nil, unusable
		end
		local headers, access_token = {}, http_request.access_token --: is(headers, List(http.HeaderField))
		if access_token then headers[1] = { "Authorization", "Bearer " .. access_token } end
		local status_code = nil --: is(status_code, Optional(Number))
		local response_state = { unread_pieces = {}, is_response_complete = false, response_failure = nil, response_change = dependencies.create_condition_variable(), stop_request = function() end } --: is(response_state, HttpResponseState)
		response_state.stop_request = http.send_request(computer_network.dependencies, connector, { method = http_request.request_method, target = target_or_problem, headers = headers, body = http_request.http_request_body, idle_timeout_ms = http_request.silence_limit_ms }, {
			on_head = function(head)
				status_code = head.status
				response_state.response_change.resume_waiting_tasks()
			end,
			on_body_bytes = function(bytes)
				response_state.unread_pieces[#response_state.unread_pieces + 1] = bytes
				response_state.response_change.resume_waiting_tasks()
			end,
			on_upload_progress = nil,
			on_ended = function(ending)
				if ending.discriminator == "complete" then response_state.is_response_complete = true
				else response_state.response_failure = ending.discriminator == "unreachable" and failures.service_unavailable or failures.outcome_unknown end
				response_state.response_change.resume_waiting_tasks()
			end,
		})
		while not status_code and not response_state.is_response_complete and not response_state.response_failure do response_state.response_change.wait_for_change() end
		if not status_code then return nil, response_state.response_failure or failures.outcome_unknown end
		local started_response = { status_code = status_code } --: is(started_response, StartedHttpResponse)
		state_by_response[started_response] = response_state
		return started_response, nil
	end

	local function read_http_response(started_response)
		--: is(started_response, StartedHttpResponse)
		--: returns(String, Nil)
		--: returns(Nil, HttpClientError)
		local response_state = state_by_response[started_response]
		if not response_state then return nil, failures.outcome_unknown end
		while true do
			local piece = table.remove(response_state.unread_pieces, 1)
			if piece then return piece, nil end
			if response_state.is_response_complete then return "", nil end
			if response_state.response_failure then return nil, response_state.response_failure end
			response_state.response_change.wait_for_change()
		end
	end

	return {
		find_url_problem = function(url)
			local connector, problem = resolve_url(url)
			return connector and "" or problem, nil
		end,
		send_http_request = send_http_request,
		read_http_response = read_http_response,
		close_http_response = function(started_response)
			local response_state = state_by_response[started_response]
			if not response_state or response_state.is_response_complete or response_state.response_failure then return true, nil end
			response_state.stop_request()
			response_state.response_failure = failures.outcome_unknown
			response_state.response_change.resume_waiting_tasks()
			return true, nil
		end,
	}
end

return M

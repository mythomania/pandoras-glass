-- HTTP requests whose functions wait for the answer. Only returns data: a response is a record that is handed back to read on.
local failures = require("failures")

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

return {}

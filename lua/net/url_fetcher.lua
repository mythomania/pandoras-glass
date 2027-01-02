-- Fetches URLs and follows redirects.
local urls = require("net.urls")
local http = require("net.http")
local results = require("results")
local streams = require("net.streams")

--: local Address = urls.Url
--: UrlFetcherDependencies = { now_ms = Function({}, { Number }), now_unix_seconds = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), decoder = Function({}, { http.ContentDecoder }) }
--: is_data_type(UrlFetcherDependencies)
--: extends(UrlFetcherDependencies, http.HttpClientDependencies)
--: extends(UrlFetcherDependencies, results.EventLoop)
-- get_allowed_connector(scheme, host, port): Returns nil if access isn't allowed. It's also asked for each redirect.
-- headers: Sent with every request, such as { "User-Agent", ... }. has_cookies: Whether to store cookies as long as the fetcher exists and
-- send them back. should_follow_redirect(url): Every redirect is followed without this function.
--: UrlFetcherOptions = { dependencies = UrlFetcherDependencies, get_allowed_connector = Function({ String, String, Number }, { Optional(streams.Connector) }), headers = List(http.HeaderField), has_cookies = Boolean, should_follow_redirect = Optional(Function({ Address }, { Boolean })) }
--: is_data_type(UrlFetcherOptions)
--: UrlRequest = { method = String, url = Address, headers = List(http.HeaderField), body = String }
-- on_response_head: Gets the URL after all redirects. on_ended: Called once, with nil if the response is complete. A status other than 2xx
-- isn't an error.
--: UrlRequestHandlers = { on_response_head = Function({ Address, http.ResponseHead }, {}), on_response_bytes = Function({ String }, {}), on_ended = Function({ Optional(results.ErrorResult) }, {}) }
--: is_data_type(UrlRequestHandlers)
--: FetchedContent = { url = Address, content_type = String, content = String }
-- fetch(url, max_bytes, callback): Fetches a whole resource. Fails if it is larger than max_bytes, if nothing arrives for 20 s, or if the
-- status isn't 2xx, with "not now" for 429 and 503.
--: UrlFetcher = { request_url = Function({ UrlRequest, UrlRequestHandlers }, { results.Operation }), fetch = Function({ Address, Number, results.ResultCallback(FetchedContent) }, { results.Operation }) }
--: Cookie = { name = String, value = String, host = String, includes_subdomains = Boolean, path = String, is_secure_only = Boolean, expires_at_unix_seconds = Optional(Number) }

local MAX_REQUESTS = 20
-- How long `fetch` waits without receiving anything.
local IDLE_TIMEOUT_MS = 20000
local REDIRECT_STATUSES = { [301] = true, [302] = true, [303] = true, [307] = true, [308] = true }
--: is(REDIRECT_STATUSES, Set(Number))

local M = {}

-- After a redirect, a request keeps its method and body only for status 307 and 308 (RFC 9110, section 15.4). Otherwise it becomes a GET
-- without a body, or stays a HEAD. "Authorization" and "Cookie" headers of the request are only sent to the origin that they were meant
-- for.
function M.create_url_fetcher(options)
	--: is(options, UrlFetcherOptions)
	--: returns(UrlFetcher)
	local dependencies, cookies = options.dependencies, {}
	--: is(cookies, List(Cookie))

	local function is_same_or_subdomain(host, domain)
		--: is(host, String)
		--: is(domain, String)
		--: returns(Boolean)
		return host == domain or host:sub(-#domain - 1) == "." .. domain
	end
	-- RFC 6265. The header values were joined with commas, so they're split where a name and "=" follow a comma.
	local function store_cookies(url, header_value)
		--: is(url, Address)
		--: is(header_value, String)
		--: returns()
		for cookie_text in (header_value .. ","):gsub(",(%s*[^%s=;,]+=)", "\n%1"):gmatch("([^\n]+)") do
			local name, value, attributes = cookie_text:gsub(",$", ""):match("^%s*([^=;]+)=([^;]*)(.*)$")
			if name and value and attributes then
				local cookie = { name = name, value = value, host = url.host, includes_subdomains = false, path = url.path:match("^(.*)/") or "", is_secure_only = false, expires_at_unix_seconds = nil } --: is(cookie, Cookie)
				local is_valid = true
				for attribute_name, attribute_value in attributes:gmatch(";%s*([%w-]+)=?([^;]*)") do
					--: is(attribute_name, String); is(attribute_value, String)
					local lower_name = attribute_name:lower()
					if lower_name == "domain" then
						local domain = attribute_value:lower():gsub("^%.", "")
						-- A site at a.example.org must not set cookies for all of "org". Without a list of public suffixes, this only
						-- excludes names without a dot.
						is_valid = is_same_or_subdomain(url.host, domain) and domain:find(".", 1, true) ~= nil
						cookie.host, cookie.includes_subdomains = domain, true
					elseif lower_name == "path" and attribute_value:sub(1, 1) == "/" then cookie.path = attribute_value:gsub("/$", "")
					elseif lower_name == "secure" then cookie.is_secure_only = true
					elseif lower_name == "max-age" then cookie.expires_at_unix_seconds = dependencies.now_unix_seconds() + (tonumber(attribute_value) or 0)
					elseif lower_name == "expires" and not cookie.expires_at_unix_seconds then cookie.expires_at_unix_seconds = http.unix_seconds_from_http_date(attribute_value) end
				end
				if is_valid then
					for i = #cookies, 1, -1 do
						local existing = cookies[i]
						if existing and existing.name == cookie.name and existing.host == cookie.host and existing.path == cookie.path then table.remove(cookies, i) end
					end
					cookies[#cookies + 1] = cookie
				end
			end
		end
	end
	local function list_cookie_pairs(url)
		--: is(url, Address)
		--: returns(List(String))
		local cookie_pairs, now_unix_seconds = {}, dependencies.now_unix_seconds()
		--: is(cookie_pairs, List(String))
		for _, cookie in ipairs(cookies) do
			local expires_at = cookie.expires_at_unix_seconds
			if (cookie.includes_subdomains and is_same_or_subdomain(url.host, cookie.host) or url.host == cookie.host) and (url.path == cookie.path or url.path:sub(1, #cookie.path + 1) == cookie.path .. "/")
				and (url.scheme == "https" or not cookie.is_secure_only) and (not expires_at or expires_at > now_unix_seconds) then cookie_pairs[#cookie_pairs + 1] = cookie.name .. "=" .. cookie.value end
		end
		return cookie_pairs
	end

	local function send_request(request, handlers)
		--: is(request, UrlRequest)
		--: is(handlers, UrlRequestHandlers)
		--: returns(results.Operation)
		local stop_request, has_ended, first_url = nil, false, request.url
		--: is(stop_request, Optional(Function({}, { Boolean })))
		local function finish(error_result)
			--: is(error_result, Optional(results.ErrorResult))
			--: returns()
			if has_ended then return end
			has_ended = true
			handlers.on_ended(error_result)
		end
		local function fail_later(error_message)
			--: is(error_message, String)
			--: returns()
			dependencies.schedule(function() finish(results.failed(error_message)) end, dependencies.now_ms())
		end
		local function send_step(method, url, body, request_number)
			--: is(method, String)
			--: is(url, Address)
			--: is(body, String)
			--: is(request_number, Number)
			--: returns()
			local port = url.port
			if url.scheme ~= "http" and url.scheme ~= "https" or not port then return fail_later(url.scheme .. ": URLs aren't supported") end
			local connector = options.get_allowed_connector(url.scheme, url.host, port)
			if not connector then return fail_later("access to " .. url.host .. " isn't allowed") end
			local headers, is_same_origin = {}, url.host == first_url.host and port == first_url.port and url.scheme == first_url.scheme
			--: is(headers, List(http.HeaderField))
			for _, header in ipairs(options.headers) do headers[#headers + 1] = header end
			for _, header in ipairs(request.headers) do
				local lower_name = header[1]:lower()
				if (is_same_origin or lower_name ~= "authorization" and lower_name ~= "cookie") and (body ~= "" or lower_name ~= "content-type") then headers[#headers + 1] = header end
			end
			if options.has_cookies then
				local cookie_pairs = list_cookie_pairs(url)
				if #cookie_pairs > 0 then headers[#headers + 1] = { "Cookie", table.concat(cookie_pairs, "; ") } end
			end
			local next_action = nil
			--: is(next_action, Optional(Function({}, {})))
			stop_request = http.send_request(dependencies, connector, { method = method, target = urls.get_request_target(url), headers = headers, body = body }, { on_head = function(head)
				local set_cookie = head.headers["set-cookie"]
				if set_cookie and options.has_cookies then store_cookies(url, set_cookie) end
				local location = head.headers.location
				local redirect_url = REDIRECT_STATUSES[head.status] and location and urls.resolve_reference(url, location)
				if redirect_url then
					if request_number >= MAX_REQUESTS then
						next_action = function() finish(results.failed("too many redirects")) end
						return
					end
					if not redirect_url.fragment then redirect_url.fragment = url.fragment end
					local should_follow_redirect = options.should_follow_redirect
					if should_follow_redirect and not should_follow_redirect(redirect_url) then
						next_action = function() finish(results.failed("it redirects to another URL: " .. urls.serialize_url(redirect_url))) end
						return
					end
					local keeps_method = head.status == 307 or head.status == 308
					next_action = function() send_step(keeps_method and method or method == "HEAD" and "HEAD" or "GET", redirect_url, keeps_method and body or "", request_number + 1) end
					return
				end
				handlers.on_response_head(url, head)
			end, on_body_bytes = function(piece) if not next_action and not has_ended then handlers.on_response_bytes(piece) end end, on_ended = function(ending)
				if has_ended then return end
				local action = next_action
				if action then return action() end
				if ending.discriminator == "complete" then return finish(nil) end
				if ending.discriminator == "invalid" then return finish(results.failed("the answer isn't HTTP: " .. ending.error_message)) end
				if ending.discriminator == "interrupted" and method ~= "GET" and method ~= "HEAD" then return finish({ discriminator = "unclear", error_message = ending.error_message }) end
				finish({ discriminator = "not now", error_message = ending.error_message })
			end })
		end
		send_step(request.method, request.url, request.body, 1)
		return { cancel = function()
			local stop_now = stop_request
			if stop_now then stop_now() end
			dependencies.schedule(function() finish({ discriminator = "stopped" }) end, dependencies.now_ms())
		end }
	end
	local url_fetcher = { request_url = send_request, fetch = function(url, max_bytes, callback)
		local pieces, byte_count, final_url, content_type, error_result, operation = {}, 0, url, "", nil, nil
		--: is(pieces, List(String)); is(error_result, Optional(results.ErrorResult)); is(operation, Optional(results.Operation))
		local last_activity_ms, has_ended = dependencies.now_ms(), false
		local function check_idle_timeout()
			--: returns()
			if has_ended then return end
			if dependencies.now_ms() - last_activity_ms < IDLE_TIMEOUT_MS then return dependencies.schedule(check_idle_timeout, last_activity_ms + IDLE_TIMEOUT_MS) end
			error_result = error_result or results.failed("the server doesn't respond")
			if operation then operation.cancel() end
		end
		local request_operation = send_request({ method = "GET", url = url, headers = {}, body = "" }, { on_response_head = function(response_url, head)
			last_activity_ms = dependencies.now_ms()
			final_url, content_type = response_url, head.headers["content-type"] or ""
			if head.status < 200 or head.status > 299 then
				local retry_after_ms = http.retry_after_ms_from_headers(head.headers, dependencies.now_unix_seconds())
				error_result = (head.status == 429 or head.status == 503) and { discriminator = "not now", error_message = head.reason, retry_after_ms = retry_after_ms } or results.failed(("%d %s"):format(head.status, head.reason))
			end
		end, on_response_bytes = function(bytes)
			last_activity_ms = dependencies.now_ms()
			byte_count = byte_count + #bytes
			if not error_result and byte_count <= max_bytes then pieces[#pieces + 1] = bytes end
			if not error_result and byte_count > max_bytes then
				error_result = results.failed(("it's more than %d bytes"):format(max_bytes))
				if operation then operation.cancel() end
			end
		end, on_ended = function(request_error)
			has_ended = true
			local failure = error_result or request_error
			if failure then return callback(failure) end
			local content = { url = final_url, content_type = content_type, content = table.concat(pieces) } --: is(content, FetchedContent)
			callback(results.success(content))
		end })
		operation = request_operation
		dependencies.schedule(check_idle_timeout, last_activity_ms + IDLE_TIMEOUT_MS)
		return request_operation
	end } --: is(url_fetcher, UrlFetcher)
	return url_fetcher
end

return M

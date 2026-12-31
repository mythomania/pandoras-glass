-- Fetches a URL, following redirects.
--
--   visiting(options) -> a Visitor. options: { tools, reach_of, headers, keeps_cookies }
--     tools: net.http's, with now_unix_seconds. reach_of(scheme, host, port) -> a Reach, or nil: access there isn't allowed. Redirections go through it, too
--     follows(address): whether a redirect to it is followed; nil: always
--     headers: sent everywhere, such as { "User-Agent", ... }. keeps_cookies: whether it's told again to a site what it wanted to be told, as long as this is
--   Visitor:
--     ask(request, hearing) -> a Running. request: { method, address, headers, body }: an addresses' Address. hearing: { head(address, head), body(bytes),
--       ended(trouble) }: address: where it came from in the end. ended: nil: all is there. An answer that isn't 2xx is an answer, too
--     fetch(address, most_bytes, told): tells { address, content_type, content }; "failed" if it isn't 2xx, is more, or nothing comes for 20 s
-- Going on after a redirection, a request that has a body only keeps it if the site says so (307 and 308; RFC 9110, section 15.4). "Authorization" only goes to the
-- place for which it was meant.
local addresses = require("net.urls")
local http = require("net.http")
local results = require("results")
local streams = require("net.streams")

--: local Address = addresses.Address
--: UrlFetcherDependencies = { now_ms = Function({}, { Number }), now_unix_seconds = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), decoder = Function({}, { http.Decoder }) }
--: extends(UrlFetcherDependencies, http.HttpClientDependencies)
--: extends(UrlFetcherDependencies, results.EventLoop)
--: Options = { dependencies = UrlFetcherDependencies, reach_of = Function({ String, String, Number }, { Optional(streams.Connector) }), headers = List(http.Header), keeps_cookies = Boolean, should_follow_redirect = Optional(Function({ Address }, { Boolean })) }
--: Request = { method = String, address = Address, headers = List(http.Header), body = String }
--: Hearing = { head = Function({ Address, http.Head }, {}), body = Function({ String }, {}), on_ended = Function({ Optional(results.ErrorResult) }, {}) }
--: Fetched = { address = Address, content_type = String, content = String }
--: Visitor = { ask = Function({ Request, Hearing }, { results.Operation }), fetch = Function({ Address, Number, results.ResultCallback(Fetched) }, { results.Operation }) }
--: Cookie = { name = String, value = String, host = String, is_for_below = Boolean, path = String, needs_tls = Boolean, until_unix_seconds = Optional(Number) }

local MOST_STEPS = 20
-- After so long without any byte, fetch() gives up.
local SILENT_MS = 20000
local REDIRECTED = { [301] = true, [302] = true, [303] = true, [307] = true, [308] = true }
--: is(REDIRECTED, Set(Number))

return function(options)
	--: is(options, Options)
	local tools, cookies = options.dependencies, {}
	--: is(cookies, List(Cookie))

	local function is_below(host, outer)
		--: is(host, String)
		--: is(outer, String)
		--: returns(Boolean)
		return host == outer or host:sub(-#outer - 1) == "." .. outer
	end
	-- RFC 6265. Joined values are split again where a name with "=" follows a comma.
	local function keep(address, header)
		--: is(address, Address)
		--: is(header, String)
		--: returns()
		for one in (header .. ","):gsub(",(%s*[^%s=;,]+=)", "\n%1"):gmatch("([^\n]+)") do
			local name, value, rest = one:gsub(",$", ""):match("^%s*([^=;]+)=([^;]*)(.*)$")
			if name and value and rest then
				local new = { name = name, value = value, host = address.host, is_for_below = false, path = address.path:match("^(.*)/") or "", needs_tls = false, until_unix_seconds = nil } --: is(new, Cookie)
				local is_fine = true
				for key, said in rest:gmatch(";%s*([%w-]+)=?([^;]*)") do
					--: is(key, String); is(said, String)
					local small = key:lower()
					if small == "domain" then
						local host = said:lower():gsub("^%.", "")
						-- Whoever is at a.example.org can't speak for all of "org", as far as that can be told without a list of these.
						is_fine = is_below(address.host, host) and host:find(".", 1, true) ~= nil
						new.host, new.is_for_below = host, true
					elseif small == "path" and said:sub(1, 1) == "/" then new.path = said:gsub("/$", "")
					elseif small == "secure" then new.needs_tls = true
					elseif small == "max-age" then new.until_unix_seconds = tools.now_unix_seconds() + (tonumber(said) or 0)
					elseif small == "expires" and not new.until_unix_seconds then new.until_unix_seconds = http.seconds(said) end
				end
				if is_fine then
					for i = #cookies, 1, -1 do
						local known = cookies[i]
						if known and known.name == new.name and known.host == new.host and known.path == new.path then table.remove(cookies, i) end
					end
					cookies[#cookies + 1] = new
				end
			end
		end
	end
	local function cookies_for(address)
		--: is(address, Address)
		--: returns(List(String))
		local all, now = {}, tools.now_unix_seconds()
		--: is(all, List(String))
		for _, one in ipairs(cookies) do
			local last = one.until_unix_seconds
			if (one.is_for_below and is_below(address.host, one.host) or address.host == one.host) and (address.path == one.path or address.path:sub(1, #one.path + 1) == one.path .. "/")
				and (address.scheme == "https" or not one.needs_tls) and (not last or last > now) then all[#all + 1] = one.name .. "=" .. one.value end
		end
		return all
	end

	local function ask(request, hearing)
		--: is(request, Request)
		--: is(hearing, Hearing)
		--: returns(results.Operation)
		local stop, is_over, first = nil, false, request.address
		--: is(stop, Optional(Function({}, { Boolean })))
		local function finish(trouble)
			--: is(trouble, Optional(results.ErrorResult))
			--: returns()
			if is_over then return end
			is_over = true
			hearing.on_ended(trouble)
		end
		local function later(why)
			--: is(why, String)
			--: returns()
			tools.schedule(function() finish(results.failed(why)) end, tools.now_ms())
		end
		local function go(method, address, body, step)
			--: is(method, String)
			--: is(address, Address)
			--: is(body, String)
			--: is(step, Number)
			--: returns()
			local port = address.port
			if address.scheme ~= "http" and address.scheme ~= "https" or not port then return later(address.scheme .. ": URLs aren't supported") end
			local reach = options.reach_of(address.scheme, address.host, port)
			if not reach then return later("access to " .. address.host .. " isn't allowed") end
			local headers, is_same_place = {}, address.host == first.host and port == first.port and address.scheme == first.scheme
			--: is(headers, List(http.Header))
			for _, one in ipairs(options.headers) do headers[#headers + 1] = one end
			for _, one in ipairs(request.headers) do
				local small = one[1]:lower()
				if (is_same_place or small ~= "authorization" and small ~= "cookie") and (body ~= "" or small ~= "content-type") then headers[#headers + 1] = one end
			end
			if options.keeps_cookies then
				local all = cookies_for(address)
				if #all > 0 then headers[#headers + 1] = { "Cookie", table.concat(all, "; ") } end
			end
			local next_ = nil
			--: is(next_, Optional(Function({}, {})))
			stop = http.ask(tools, reach, { method = method, target = addresses.target(address), headers = headers, body = body }, { head = function(head)
				local set = head.headers["set-cookie"]
				if set and options.keeps_cookies then keep(address, set) end
				local leads_to = head.headers.location
				local other = REDIRECTED[head.status] and leads_to and addresses.resolve_reference(address, leads_to)
				if other then
					if step >= MOST_STEPS then
						next_ = function() finish(results.failed("too many redirects")) end
						return
					end
					if not other.fragment then other.fragment = address.fragment end
					local follows = options.should_follow_redirect
					if follows and not follows(other) then
						next_ = function() finish(results.failed("it redirects to another URL: " .. addresses.write(other))) end
						return
					end
					local keeps = head.status == 307 or head.status == 308
					next_ = function() go(keeps and method or method == "HEAD" and "HEAD" or "GET", other, keeps and body or "", step + 1) end
					return
				end
				hearing.head(address, head)
			end, body = function(piece) if not next_ and not is_over then hearing.body(piece) end end, on_ended = function(ending)
				if is_over then return end
				local go_on = next_
				if go_on then return go_on() end
				if ending.discriminator == "whole" then return finish(nil) end
				if ending.discriminator == "odd" then return finish(results.failed("the answer isn't HTTP: " .. ending.error_message)) end
				if ending.discriminator == "cut" and method ~= "GET" and method ~= "HEAD" then return finish({ discriminator = "unclear", error_message = ending.error_message }) end
				finish({ discriminator = "not now", error_message = ending.error_message })
			end })
		end
		go(request.method, request.address, request.body, 1)
		return { cancel = function()
			local own = stop
			if own then own() end
			tools.schedule(function() finish({ discriminator = "stopped" }) end, tools.now_ms())
		end }
	end
	local visitor = { ask = ask, fetch = function(address, most_bytes, told)
		local pieces, count, from, kind, problem, running = {}, 0, address, "", nil, nil
		--: is(pieces, List(String)); is(problem, Optional(results.ErrorResult)); is(running, Optional(results.Operation))
		local heard_ms, is_over = tools.now_ms(), false
		local function watch()
			--: returns()
			if is_over then return end
			if tools.now_ms() - heard_ms < SILENT_MS then return tools.schedule(watch, heard_ms + SILENT_MS) end
			problem = problem or results.failed("the server doesn't respond")
			if running then running.cancel() end
		end
		local own = ask({ method = "GET", address = address, headers = {}, body = "" }, { head = function(at, head)
			heard_ms = tools.now_ms()
			from, kind = at, head.headers["content-type"] or ""
			if head.status < 200 or head.status > 299 then
				local after = http.after_ms(head.headers, tools.now_unix_seconds())
				problem = (head.status == 429 or head.status == 503) and { discriminator = "not now", error_message = head.reason, retry_after_ms = after } or results.failed(("%d %s"):format(head.status, head.reason))
			end
		end, body = function(bytes)
			heard_ms = tools.now_ms()
			count = count + #bytes
			if not problem and count <= most_bytes then pieces[#pieces + 1] = bytes end
			if not problem and count > most_bytes then
				problem = results.failed(("it's more than %d bytes"):format(most_bytes))
				if running then running.cancel() end
			end
		end, on_ended = function(trouble)
			is_over = true
			local wrong = problem or trouble
			if wrong then return told(wrong) end
			local fetched = { address = from, content_type = kind, content = table.concat(pieces) } --: is(fetched, Fetched)
			told(results.success(fetched))
		end })
		running = own
		tools.schedule(watch, heard_ms + SILENT_MS)
		return own
	end } --: is(visitor, Visitor)
	return visitor
end

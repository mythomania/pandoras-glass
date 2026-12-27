-- Asking for whatever is at an address on the web, wherever that leads.
--
--   visiting(options) -> a Visitor. options: { tools, reach_of, headers, keeps_cookies }
--     tools: net.http's, with unix_time. reach_of(scheme, host, port) -> a Reach, or nil: whoever visits may not go there. Redirections go through it, too
--     follows(address): whether it goes on there after a redirection; nil: always
--     headers: sent everywhere, such as { "User-Agent", ... }. keeps_cookies: whether it's told again to a site what it wanted to be told, as long as this is
--   Visitor:
--     ask(request, hearing) -> a Running. request: { method, address, headers, body }: an addresses' Address. hearing: { head(address, head), body(bytes),
--       ended(trouble) }: address: where it came from in the end. ended: nil: all is there. An answer that isn't 2xx is an answer, too
--     fetch(address, most_bytes, told): tells { address, content_type, content }; "failed" if it isn't 2xx, is more, or nothing comes for 20 s
-- Going on after a redirection, a request that has a body only keeps it if the site says so (307 and 308; RFC 9110, section 15.4). "Authorization" only goes to the
-- place for which it was meant.
local addresses = require("net.addresses")
local http = require("net.http")
local results = require("results")
local streams = require("net.streams")

--: local Address = addresses.Address
--: Tools = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), decoder = Function({}, { http.Decoder }) }
--: extends(Tools, http.Tools)
--: extends(Tools, results.Tools)
--: Options = { tools = Tools, reach_of = Function({ String, String, Number }, { Optional(streams.Reach) }), headers = List(http.Header), keeps_cookies = Boolean, follows = Optional(Function({ Address }, { Boolean })) }
--: Request = { method = String, address = Address, headers = List(http.Header), body = String }
--: Hearing = { head = Function({ Address, http.Head }, {}), body = Function({ String }, {}), ended = Function({ Optional(results.Trouble) }, {}) }
--: Fetched = { address = Address, content_type = String, content = String }
--: Visitor = { ask = Function({ Request, Hearing }, { results.Running }), fetch = Function({ Address, Number, results.Told(Fetched) }, { results.Running }) }
--: Cookie = { name = String, value = String, host = String, is_for_below = Boolean, path = String, needs_tls = Boolean, until_unix_seconds = Optional(Number) }

local MOST_STEPS = 20
-- After so long without any byte, fetch() gives up.
local SILENT_MS = 20000
local REDIRECTED = { [301] = true, [302] = true, [303] = true, [307] = true, [308] = true }
--: is(REDIRECTED, Set(Number))

return function(options)
	--: is(options, Options)
	local tools, cookies = options.tools, {}
	--: is(cookies, List(Cookie))

	local function is_below(host, outer)
		--: is(host, String)
		--: is(outer, String)
		return host == outer or host:sub(-#outer - 1) == "." .. outer
	end
	-- RFC 6265. Joined values are split again where a name with "=" follows a comma.
	local function keep(address, header)
		--: is(address, Address)
		--: is(header, String)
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
					elseif small == "max-age" then new.until_unix_seconds = tools.unix_time() + (tonumber(said) or 0)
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
	--: is_function(keep, { Address, String }, {})
	local function cookies_for(address)
		--: is(address, Address)
		local all, now = {}, tools.unix_time()
		--: is(all, List(String))
		for _, one in ipairs(cookies) do
			local last = one.until_unix_seconds
			if (one.is_for_below and is_below(address.host, one.host) or address.host == one.host) and (address.path == one.path or address.path:sub(1, #one.path + 1) == one.path .. "/")
				and (address.scheme == "https" or not one.needs_tls) and (not last or last > now) then all[#all + 1] = one.name .. "=" .. one.value end
		end
		return all
	end
	--: is_function(cookies_for, { Address }, { List(String) })

	local function ask(request, hearing)
		--: is(request, Request)
		--: is(hearing, Hearing)
		local stop, is_over, first = nil, false, request.address
		--: is(stop, Optional(Function({}, { Boolean })))
		local function finish(trouble)
			--: is(trouble, Optional(results.Trouble))
			if is_over then return end
			is_over = true
			hearing.ended(trouble)
		end
		--: is_function(finish, { Optional(results.Trouble) }, {})
		local function later(why)
			--: is(why, String)
			tools.wake(function() finish(results.failed(why)) end, tools.now_ms())
		end
		local function go(method, address, body, step)
			--: is(method, String)
			--: is(address, Address)
			--: is(body, String)
			--: is(step, Number)
			local port = address.port
			if address.scheme ~= "http" and address.scheme ~= "https" or not port then return later(address.scheme .. ": addresses aren't supported") end
			local reach = options.reach_of(address.scheme, address.host, port)
			if not reach then return later("nobody may go to " .. address.host .. " from here") end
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
				local other = REDIRECTED[head.status] and leads_to and addresses.inside(address, leads_to)
				if other then
					if step >= MOST_STEPS then
						next_ = function() finish(results.failed("it only leads on to other addresses")) end
						return
					end
					if not other.fragment then other.fragment = address.fragment end
					local follows = options.follows
					if follows and not follows(other) then
						next_ = function() finish(results.failed("it leads to another address: " .. addresses.write(other))) end
						return
					end
					local keeps = head.status == 307 or head.status == 308
					next_ = function() go(keeps and method or method == "HEAD" and "HEAD" or "GET", other, keeps and body or "", step + 1) end
					return
				end
				hearing.head(address, head)
			end, body = function(piece) if not next_ and not is_over then hearing.body(piece) end end, ended = function(ending)
				if is_over then return end
				local go_on = next_
				if go_on then return go_on() end
				if ending.is == "whole" then return finish(nil) end
				if ending.is == "odd" then return finish(results.failed("the answer isn't HTTP: " .. ending.why)) end
				if ending.is == "cut" and method ~= "GET" and method ~= "HEAD" then return finish({ is = "unclear", why = ending.why }) end
				finish({ is = "not now", why = ending.why })
			end })
		end
		--: is_function(go, { String, Address, String, Number }, {})
		go(request.method, request.address, request.body, 1)
		return { stop = function()
			local own = stop
			if own then own() end
			tools.wake(function() finish({ is = "stopped" }) end, tools.now_ms())
		end }
	end
	--: is_function(ask, { Request, Hearing }, { results.Running })
	local visitor = { ask = ask, fetch = function(address, most_bytes, told)
		local pieces, count, from, kind, problem, running = {}, 0, address, "", nil, nil
		--: is(pieces, List(String)); is(problem, Optional(results.Trouble)); is(running, Optional(results.Running))
		local heard_ms, is_over = tools.now_ms(), false
		local function watch()
			if is_over then return end
			if tools.now_ms() - heard_ms < SILENT_MS then return tools.wake(watch, heard_ms + SILENT_MS) end
			problem = problem or results.failed("the server doesn't answer")
			if running then running.stop() end
		end
		--: is_function(watch, {}, {})
		local own = ask({ method = "GET", address = address, headers = {}, body = "" }, { head = function(at, head)
			heard_ms = tools.now_ms()
			from, kind = at, head.headers["content-type"] or ""
			if head.status < 200 or head.status > 299 then
				local after = http.after_ms(head.headers, tools.unix_time())
				problem = (head.status == 429 or head.status == 503) and { is = "not now", why = head.reason, again_in_ms = after } or results.failed(("%d %s"):format(head.status, head.reason))
			end
		end, body = function(bytes)
			heard_ms = tools.now_ms()
			count = count + #bytes
			if not problem and count <= most_bytes then pieces[#pieces + 1] = bytes end
			if not problem and count > most_bytes then
				problem = results.failed(("it's more than %d bytes"):format(most_bytes))
				if running then running.stop() end
			end
		end, ended = function(trouble)
			is_over = true
			local wrong = problem or trouble
			if wrong then return told(wrong) end
			local fetched = { address = from, content_type = kind, content = table.concat(pieces) } --: is(fetched, Fetched)
			told(results.done(fetched))
		end })
		running = own
		tools.wake(watch, heard_ms + SILENT_MS)
		return own
	end } --: is(visitor, Visitor)
	return visitor
end

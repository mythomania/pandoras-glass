-- Downloads one schema: over TLS, and never from this computer or the local network, whatever a name turns out to lead to, unless the person entered that address themselves.
--
--   fetching({ to, secure, tools, most_bytes }) -> fetch, as data.schemas takes it. to, secure, tools: linux.network's
local addresses = require("net.addresses")
local dns = require("net.dns")
local results = require("results")
local streams = require("net.streams")
local visiting = require("net.visiting")

--: Allowed = Optional(Function({ String }, { Boolean }))
--: Options = { create_tcp_connector = Function({ String, Number, Allowed }, { streams.Connector }), secure = Function({ String, Number, Allowed }, { Optional(streams.Connector), Optional(String) }), dependencies = visiting.UrlFetcherDependencies, most_bytes = Number }

return function(o)
	--: is(o, Options)
	local function fetch(address, is_entered, follows, told)
		--: is(address, String); is(is_entered, Boolean); is(follows, Function({ String }, { Boolean })); is(told, Function({ Optional(String), Optional(String), Optional(String) }, {}))
		--: returns()
		local goal, leads_to, no = addresses.read(address), nil, nil --: is(leads_to, Optional(String)); is(no, Optional(String))
		if not goal then return told(nil, "it isn't a URL", nil) end
		local visitor = visiting({ dependencies = o.dependencies, keeps_cookies = false, headers = { { "Accept", "application/schema+json, application/json, */*;q=0.5" } }, reach_of = function(scheme, host, port)
			local is_it = is_entered and scheme == goal.scheme and host == goal.host and port == goal.port
			if scheme == "https" then
				local reach, why = o.secure(host, port, not is_it and dns.is_public or nil)
				no = why
				return reach
			end
			-- Without TLS only within the local network.
			if not is_it then return nil end
			return o.create_tcp_connector(host, port, function(one) return not dns.is_public(one) end)
		end, should_follow_redirect = function(other)
			local text = addresses.write(other)
			if follows(text) then return true end
			leads_to = text
			return false
		end })
		visitor.fetch(goal, o.most_bytes, function(result)
			if result.discriminator == "done" then return told(result.value.content, nil, nil) end
			told(nil, no or result.discriminator ~= "stopped" and result.error_message or "canceled", leads_to)
		end)
	end
	return fetch
end

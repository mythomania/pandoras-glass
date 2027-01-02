-- Downloads one schema: over TLS, and never from this computer or the local network, whatever a name turns out to lead to, unless the person entered that address themselves.
--
--   fetching({ to, secure, tools, most_bytes }) -> fetch, as data.schemas takes it. to, secure, tools: linux.network's
local addresses = require("net.urls")
local dns = require("net.dns")
local results = require("results")
local streams = require("net.streams")
local visiting = require("net.url_fetcher")

--: Allowed = Optional(Function({ String }, { Boolean }))
--: Options = { create_tcp_connector = Function({ String, Number, Allowed }, { streams.Connector }), secure = Function({ String, Number, Allowed }, { Optional(streams.Connector), Optional(String) }), dependencies = visiting.UrlFetcherDependencies, most_bytes = Number }
--: is_data_type(Options)

return function(o)
	--: is(o, Options)
	local function fetch(address, is_entered, follows, told)
		--: is(address, String); is(is_entered, Boolean); is(follows, Function({ String }, { Boolean })); is(told, Function({ Optional(String), Optional(String), Optional(String) }, {}))
		--: returns()
		local goal, leads_to, no = addresses.parse_url(address), nil, nil --: is(leads_to, Optional(String)); is(no, Optional(String))
		if not goal then return told(nil, "it isn't a URL", nil) end
		local visitor = visiting.create_url_fetcher({ dependencies = o.dependencies, has_cookies = false, headers = { { "Accept", "application/schema+json, application/json, */*;q=0.5" } }, get_allowed_connector = function(scheme, host, port)
			local is_it = is_entered and scheme == goal.scheme and host == goal.host and port == goal.port
			if scheme == "https" then
				local reach, why = o.secure(host, port, not is_it and dns.is_public_address or nil)
				no = why
				return reach
			end
			-- Without TLS only within the local network.
			if not is_it then return nil end
			return o.create_tcp_connector(host, port, function(one) return not dns.is_public_address(one) end)
		end, should_follow_redirect = function(other)
			local text = addresses.serialize_url(other)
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

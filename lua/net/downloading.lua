-- Downloads one file that somebody asked for.
--
--   downloading.new({ to, secure, tools, most_bytes }) -> fetch. to, secure, tools: linux.network's
--   fetch(address, told) -> a Running: told({ address, content_type, content }), or told(nil, why); not called after stop(). address: the final one, after redirections
-- The first address can be in the local network and without TLS, as the person asked for it. A redirection from a public address can't lead into the local network, and one from https can't lead to http.
local addresses = require("net.addresses")
local dns = require("net.dns")
local results = require("results")
local streams = require("net.streams")
local visiting = require("net.visiting")

--: Allowed = Optional(Function({ String }, { Boolean }))
--: DownloaderOptions = { create_tcp_connector = Function({ String, Number, Allowed }, { streams.Connector }), secure = Function({ String, Number, Allowed }, { Optional(streams.Connector), Optional(String) }), dependencies = visiting.UrlFetcherDependencies, most_bytes = Number }
--: Told = Function({ Optional(visiting.Fetched), Optional(String) }, {})

local M = {}

function M.new(o)
	--: is(o, DownloaderOptions)
	--: returns(Function({ String, Told }, { results.Operation }))
	local function fetch(address, told)
		--: is(address, String); is(told, Told)
		--: returns(results.Operation)
		local goal, no = addresses.read(address), nil --: is(no, Optional(String))
		if not goal or goal.scheme ~= "http" and goal.scheme ~= "https" then
			told(nil, "only http and https URLs can be downloaded")
			return { cancel = function() end }
		end
		local is_public_so_far = false
		local visitor = visiting({ dependencies = o.dependencies, keeps_cookies = false, headers = { { "Accept", "*/*" } }, reach_of = function(scheme, host, port)
			local was_public = is_public_so_far
			local function allowed(one)
				--: is(one, String)
				--: returns(Boolean)
				local is_public = dns.is_public(one)
				if was_public and not is_public then return false end
				is_public_so_far = is_public_so_far or is_public
				return true
			end
			if scheme == "https" then
				local reach, why = o.secure(host, port, allowed)
				no = why
				return reach
			end
			return o.create_tcp_connector(host, port, allowed)
		end, should_follow_redirect = function(other)
			if other.scheme == "https" or other.scheme == "http" and goal.scheme == "http" then return true end
			no = "it redirects to an unencrypted URL"
			return false
		end })
		local function ended(result)
			--: is(result, results.Result(visiting.Fetched))
			if result.discriminator == "done" then return told(result.value, nil) end
			if result.discriminator == "stopped" then return else told(nil, no or results.error_message_from_result(result)) end
		end
		--: is(ended, results.ResultCallback(visiting.Fetched))
		return visitor.fetch(goal, o.most_bytes, ended)
	end
	return fetch
end

return M

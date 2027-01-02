-- Downloads a file at the request of the user.
local urls = require("net.urls")
local dns = require("net.dns")
local results = require("results")
local streams = require("net.streams")
local url_fetcher = require("net.url_fetcher")

-- Whether to connect to an address that a host name resolved to.
--: AddressFilter = Optional(Function({ String }, { Boolean }))
--: DownloaderOptions = { create_tcp_connector = Function({ String, Number, AddressFilter }, { streams.Connector }), create_tls_connector = Function({ String, Number, AddressFilter }, { Optional(streams.Connector), Optional(String) }), dependencies = url_fetcher.UrlFetcherDependencies, max_content_bytes = Number }
--: is_data_type(DownloaderOptions)
-- Gets the content with its final URL after redirects, or nil and an error message. It isn't called after canceling.
--: DownloadCallback = Function({ Optional(url_fetcher.FetchedContent), Optional(String) }, {})

local M = {}

-- The first URL can be in the local network and unencrypted, because the user asked for it. A public address can't redirect into the local
-- network, and https can't redirect to http.
function M.create_downloader(options)
	--: is(options, DownloaderOptions)
	--: returns(Function({ String, DownloadCallback }, { results.Operation }))
	local function download(url_text, callback)
		--: is(url_text, String); is(callback, DownloadCallback)
		--: returns(results.Operation)
		local url, specific_error = urls.parse_url(url_text), nil --: is(specific_error, Optional(String))
		if not url or url.scheme ~= "http" and url.scheme ~= "https" then
			local is_canceled = false
			options.dependencies.schedule(function() if not is_canceled then callback(nil, "only http and https URLs can be downloaded") end end, options.dependencies.now_ms())
			return { cancel = function() is_canceled = true end }
		end
		local is_public_so_far = false
		local fetcher = url_fetcher.create_url_fetcher({ dependencies = options.dependencies, has_cookies = false, headers = { { "Accept", "*/*" } }, get_allowed_connector = function(scheme, host, port)
			local was_public = is_public_so_far
			local function is_address_allowed(ip_address)
				--: is(ip_address, String)
				--: returns(Boolean)
				local is_public = dns.is_public_address(ip_address)
				if was_public and not is_public then return false end
				is_public_so_far = is_public_so_far or is_public
				return true
			end
			if scheme == "https" then
				local connector, error_message = options.create_tls_connector(host, port, is_address_allowed)
				specific_error = error_message
				return connector
			end
			return options.create_tcp_connector(host, port, is_address_allowed)
		end, should_follow_redirect = function(redirect_url)
			if redirect_url.scheme == "https" or redirect_url.scheme == "http" and url.scheme == "http" then return true end
			specific_error = "it redirects to an unencrypted URL"
			return false
		end })
		local function on_fetched(result)
			--: is(result, results.Result(url_fetcher.FetchedContent))
			if result.discriminator == "done" then return callback(result.value, nil) end
			if result.discriminator == "stopped" then return else callback(nil, specific_error or results.error_message_from_result(result)) end
		end
		--: is(on_fetched, results.ResultCallback(url_fetcher.FetchedContent))
		return fetcher.fetch(url, options.max_content_bytes, on_fetched)
	end
	return download
end

return M

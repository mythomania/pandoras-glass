-- Requests data and shows the cached result until the current one arrives. This version, for windows, has no cache. In a page,
-- page/web/stale_while_revalidate.js replaces it, because requests take longer there and the browser has a cache.
local results = require("results")

local M = {}

-- Starts a request that only reads, such as folder.list. The Boolean passed to `callback` is whether the result comes from the cache and
-- may be outdated. A cached result never comes after the current one. Returns the operation of the current request.
function M.request_cached_then_current(start_request, callback)
	--: is(start_request, Function({ results.ResultCallback(T) }, { results.Operation }))
	--: is(callback, Function({ results.Result(T), Boolean }, {}))
	--: returns(results.Operation)
	return start_request(function(result) callback(result, false) end)
end

return M

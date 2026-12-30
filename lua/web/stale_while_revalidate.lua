-- What was seen before, at once, and then what is there now. In a page, where asking takes long and something can be kept, page/web/stale_while_revalidate.js stands for this.
--
--   kept.both(call, told): call(told): one that only reads, such as folder.list. told(result, is_old): is_old: from the last time, and maybe no longer so. It comes
--     only if it's kept, and never after the new one. Returns the Running of the new one
local results = require("results")

local M = {}

function M.both(call, told)
	--: is(call, Function({ results.ResultCallback(T) }, { results.Operation }))
	--: is(told, Function({ results.Result(T), Boolean }, {}))
	--: returns(results.Operation)
	return call(function(result) told(result, false) end)
end

return M

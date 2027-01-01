-- What a file had at an earlier point that somebody compares it with, such as the last commit of a repository.
--
--   Earlier:
--     label: what that point is called, such as "last commit"
--     follow(path, told) -> stop(), or nil if it knows at once that this file has none. told(bytes): as soon as they're known, and again whenever they're others; nil: it has none, or isn't known any more
--   earlier.first(list) -> an Earlier that asks each in turn, and takes the first that doesn't answer nil at once; its label is that of the first
local M = {}

--: PreviousContentCallback = Function({ Optional(String) }, {})
--: PreviousVersionSource = { label = String, subscribe = Function({ String, PreviousContentCallback }, { Optional(Function({}, {})) }) }

function M.create_first_available_source(sources)
	--: is(sources, List(PreviousVersionSource))
	--: returns(PreviousVersionSource)
	local first_source = sources[1]
	local combined_source = { label = first_source and first_source.label or "", subscribe = function(path, callback)
		for _, source in ipairs(sources) do
			local unsubscribe = source.subscribe(path, callback)
			if unsubscribe then return unsubscribe end
		end
		return nil
	end } --: is(combined_source, PreviousVersionSource)
	return combined_source
end

return M

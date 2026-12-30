-- What a file had at an earlier point that somebody compares it with, such as the last commit of a repository.
--
--   Earlier:
--     label: what that point is called, such as "last commit"
--     follow(path, told) -> stop(), or nil if it knows at once that this file has none. told(bytes): as soon as they're known, and again whenever they're others; nil: it has none, or isn't known any more
--   earlier.first(list) -> an Earlier that asks each in turn, and takes the first that doesn't answer nil at once; its label is that of the first
local M = {}

--: PreviousContentCallback = Function({ Optional(String) }, {})
--: PreviousVersionSource = { label = String, follow = Function({ String, PreviousContentCallback }, { Optional(Function({}, {})) }) }

function M.first_available_source(list)
	--: is(list, List(PreviousVersionSource))
	--: returns(PreviousVersionSource)
	local first = list[1]
	local own = { label = first and first.label or "", follow = function(path, told)
		for _, one in ipairs(list) do
			local stop = one.follow(path, told)
			if stop then return stop end
		end
		return nil
	end } --: is(own, PreviousVersionSource)
	return own
end

return M

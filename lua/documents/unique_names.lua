-- Names for places in a text, such as headings, of which no two are the same.
local M = {}

-- Gives a name that it hasn't given yet: the one that is asked for, or else that with "-1", "-2" and so on, as GitHub and most others have it.
function M.create_unique_names()
	--: returns(Function({ String }, { String }))
	local taken_names = {}
	--: is(taken_names, Set(String))
	return function(wanted_name)
		local unique_name, count = wanted_name, 0
		while taken_names[unique_name] do
			count = count + 1
			unique_name = wanted_name .. "-" .. ("%d"):format(count)
		end
		taken_names[unique_name] = true
		return unique_name
	end
end

return M

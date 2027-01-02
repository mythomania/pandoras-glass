-- Creates unique names, for example for the headings of a document.
local M = {}

-- The generator returns the wanted name, or if it has returned that before, the name with the first free suffix "-1", "-2" and so on, like
-- GitHub's heading anchors.
function M.create_unique_name_generator()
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

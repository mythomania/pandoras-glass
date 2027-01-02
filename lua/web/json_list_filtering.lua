-- For reading a JSON value with a codec, which rejects a whole list for one item that it can't read.
local json = require("web.json")

local M = {}

--: local Json = json.Json

-- Returns the object without the items of its lists that none of the checks accepts.
function M.remove_unreadable_list_items(value, item_checks)
	--: is(value, Optional(Json)); is(item_checks, List(Function({ Json }, { Boolean })))
	--: returns(Optional(Json))
	if type(value) ~= "table" or value.discriminator ~= "object" then return value end
	local fields = {} --: is(fields, Map(String, Json))
	for name, field in pairs(value.fields) do
		if type(field) == "table" and field.discriminator == "list" then
			local items = {} --: is(items, List(Json))
			for _, item in ipairs(field.items) do
				for _, is_readable in ipairs(item_checks) do
					if is_readable(item) then
						items[#items + 1] = item
						break
					end
				end
			end
			fields[name] = { discriminator = "list", items = items }
		else fields[name] = field end
	end
	return { discriminator = "object", fields = fields }
end

return M

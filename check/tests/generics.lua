-- What mistakes_test.lua answers in place of section 5, so that it tests the translation by itself: only type parameters,
-- as nothing else is left out. A function is generic if the names of parameters say so: `any...` is an α, `maybe...` an
-- Optional(α), `anys...` a List(α), and with a `b_` before them, the same with another type parameter. See unwritten.lua.
local core = require("core")

local found = {}

return function(role, node)
	if role ~= "function" then
		return nil
	elseif found[node] ~= nil then
		return found[node] or nil
	end
	local answer = { params = {}, type_params = {} }
	local parameters = {}
	for index, param in ipairs(node.params) do
		local prefix, name = param.name:match("^(b_)(.*)$")
		name = name or param.name
		local kind = name:match("^anys") or name:match("^any") or name:match("^maybe")
		if kind then
			prefix = prefix or ""
			if not parameters[prefix] then
				parameters[prefix] = core.parameter(prefix == "" and "a" or "b")
				answer.type_params[#answer.type_params + 1] = parameters[prefix]
			end
			local alpha = parameters[prefix]
			answer.params[index] = kind == "anys" and core.map(core.number, alpha) or kind == "maybe" and core.optional(alpha)
				or alpha
		end
	end
	found[node] = #answer.type_params > 0 and answer or false
	return found[node] or nil
end

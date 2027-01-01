-- A caretaker (Redell 1974; Miller, "Robust Composition", 2006): an object with the same functions as an implementation, which forwards each call to
-- it. The implementation can be replaced while others hold the proxy, and their access to it can be revoked.
--
-- create_revocable_replaceable_proxy(implementation, access_revoked_failure) -> proxy, replace_implementation, revoke_access
-- is_revocable_replaceable_proxy(value) -> whether create_revocable_replaceable_proxy has returned it
--   implementation: a table that only has functions. Each of them can return nil and access_revoked_failure.
--   replace_implementation(new_implementation): Later calls go to the new one, which must have the same functions. Calls in progress finish in the old one.
--   revoke_access(): Later calls return nil and access_revoked_failure, and so do calls in progress once they return. Can't be undone.
--
-- Arguments and results are passed as they are. revocable_constructor.lua also cuts off objects that calls have returned.
local M = {}

local is_proxy_by_value = setmetatable({}, { __mode = "k" })

local function check_implementation(implementation)
	for function_name, implementation_function in pairs(implementation) do
		if type(implementation_function) ~= "function" then
			error("an implementation can only have functions, but '" .. tostring(function_name) .. "' is a " .. type(implementation_function), 3)
		end
	end
end

function M.create_revocable_replaceable_proxy(implementation, access_revoked_failure)
	check_implementation(implementation)
	local current_implementation, is_access_revoked = implementation, false

	local function return_unless_revoked(...)
		if is_access_revoked then return nil, access_revoked_failure end
		return ...
	end

	local proxy = {}
	is_proxy_by_value[proxy] = true
	for function_name in pairs(implementation) do
		proxy[function_name] = function(...)
			if is_access_revoked then return nil, access_revoked_failure end
			return return_unless_revoked(current_implementation[function_name](...))
		end
	end

	local function replace_implementation(new_implementation)
		check_implementation(new_implementation)
		for function_name in pairs(implementation) do
			if not new_implementation[function_name] then error("the new implementation lacks '" .. function_name .. "'", 2) end
		end
		for function_name in pairs(new_implementation) do
			if not implementation[function_name] then error("the old implementation lacks '" .. function_name .. "'", 2) end
		end
		current_implementation = new_implementation
	end
	local function revoke_access()
		is_access_revoked = true
		current_implementation = nil
	end
	return proxy, replace_implementation, revoke_access
end

function M.is_revocable_replaceable_proxy(value)
	return is_proxy_by_value[value] == true
end

return M

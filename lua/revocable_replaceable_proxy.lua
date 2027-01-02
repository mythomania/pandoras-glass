-- A membrane (Miller, "Robust Composition", 2006) around an object: a proxy with the same functions, which forwards each call to an implementation. The
-- implementation can be replaced while others hold the proxy, and their access to it can be revoked, with that to everything obtained through it.
--
-- create_revocable_replaceable_proxy(implementation, access_revoked_failure) -> proxy, replace_implementation, revoke_access
--   implementation: a table that only has functions. Each of them can return nil and access_revoked_failure.
--   replace_implementation(new_implementation): Later calls go to the new one, which must have the same functions. Calls in progress finish in the old one,
--     and objects that it has returned stay with it.
--   revoke_access(): Later calls return nil and access_revoked_failure, and so do calls in progress once they return. Can't be undone.
--
-- Functions and objects that are passed as arguments or results are wrapped as well. Data is passed as it is, so it must not contain functions: a table
-- has either only functions or only data, which its first field tells.
local M = {}

local function check_has_only_functions(object)
	for function_name, object_function in pairs(object) do
		if type(object_function) ~= "function" then
			error("an object can only have functions, but '" .. tostring(function_name) .. "' is a " .. type(object_function), 0)
		end
	end
end

function M.create_revocable_replaceable_proxy(implementation, access_revoked_failure)
	check_has_only_functions(implementation)
	local current_implementation, is_access_revoked = implementation, false
	-- Weak values too, as a wrapper refers to what it wraps.
	local wrapper_by_original, original_by_wrapper = setmetatable({}, { __mode = "kv" }), setmetatable({}, { __mode = "k" })
	local wrap_all

	local function return_unless_revoked(...)
		if is_access_revoked then return nil, access_revoked_failure end
		return wrap_all(select("#", ...), ...)
	end
	local function wrap_function(original_function)
		return function(...)
			if is_access_revoked then return nil, access_revoked_failure end
			return return_unless_revoked(original_function(wrap_all(select("#", ...), ...)))
		end
	end
	local function wrap(value)
		local value_type = type(value)
		if value_type ~= "function" and value_type ~= "table" then return value end
		-- What was passed through before, and comes back, is itself again.
		if original_by_wrapper[value] then return original_by_wrapper[value] end
		if value_type == "table" then
			if getmetatable(value) ~= nil then error("a table with a metatable can't be passed through a proxy", 0) end
			local _, first_field = next(value)
			if type(first_field) ~= "function" then return value end
		end
		local wrapper = wrapper_by_original[value]
		if wrapper then return wrapper end
		if value_type == "function" then
			wrapper = wrap_function(value)
		else
			check_has_only_functions(value)
			wrapper = {}
			for function_name, object_function in pairs(value) do wrapper[function_name] = wrap_function(object_function) end
		end
		wrapper_by_original[value], original_by_wrapper[wrapper] = wrapper, value
		return wrapper
	end
	function wrap_all(count, first, ...)
		if count == 0 then return end
		if count == 1 then return wrap(first) end
		return wrap(first), wrap_all(count - 1, ...)
	end

	local proxy = {}
	for function_name in pairs(implementation) do
		proxy[function_name] = wrap_function(function(...) return current_implementation[function_name](...) end)
	end

	local function replace_implementation(new_implementation)
		check_has_only_functions(new_implementation)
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
	end
	return proxy, replace_implementation, revoke_access
end

return M

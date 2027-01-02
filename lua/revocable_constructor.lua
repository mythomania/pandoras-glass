-- Wraps constructors from the outside, so that everything they create can be replaced and revoked. The constructors themselves are ordinary functions.
--
-- wrap_constructor_with_revocable_proxies(create_implementation, access_revoked_failure) -> create_revocable_object
--   create_implementation(dependencies): returns a table that only has functions
--   create_revocable_object(dependencies) -> proxy, replace_implementation, revoke_access
--     replace_implementation(create_new_implementation, new_dependencies): Later calls go to what this constructor returns, which must have the same functions.
--       What the old implementation has returned before, such as an open file, goes on working until the access is revoked.
--     revoke_access(): Revokes the access to the object, and that of its implementations to their dependencies. So what they have returned before can't do
--       anything any more either. To revoke the access of one user only, create an object for each user.
--
-- Dependencies pass through a membrane of their own for each object: functions and objects are wrapped, and data is passed as it is.
local proxies = require("revocable_replaceable_proxy")

return function(create_implementation, access_revoked_failure)
	return function(dependencies)
		local revoke_functions, is_access_revoked = {}, false
		local function create_with_own_proxies(create_any_implementation, shared_dependencies)
			local dependency_access, _, revoke_dependency_access = proxies.create_revocable_replaceable_proxy({
				get_dependency = function(dependency_name) return shared_dependencies[dependency_name] end,
			}, access_revoked_failure)
			revoke_functions[#revoke_functions + 1] = revoke_dependency_access
			local own_dependencies = {}
			for dependency_name in pairs(shared_dependencies) do own_dependencies[dependency_name] = dependency_access.get_dependency(dependency_name) end
			return create_any_implementation(own_dependencies)
		end

		local proxy, replace_proxied_implementation, revoke_proxy_access = proxies.create_revocable_replaceable_proxy(create_with_own_proxies(create_implementation, dependencies), access_revoked_failure)
		local function replace_implementation(create_new_implementation, new_dependencies)
			if is_access_revoked then return end
			replace_proxied_implementation(create_with_own_proxies(create_new_implementation, new_dependencies))
		end
		local function revoke_access()
			is_access_revoked = true
			revoke_proxy_access()
			for _, revoke_dependency_access in ipairs(revoke_functions) do revoke_dependency_access() end
			revoke_functions = {}
		end
		return proxy, replace_implementation, revoke_access
	end
end

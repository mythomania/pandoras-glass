-- Access that can be revoked, with the caretaker pattern (Redell 1974; Miller, "Robust Composition", 2006). The composition root creates one
-- RevocableAccess for each user of an object, and constructs the object and everything it depends on with it.
--
-- Constructors and implementations know nothing of this. Arguments and results are passed as they are: an object that an implementation creates gets its
-- proxy from its own wrapped constructor, which the implementation has as a dependency.
local M = {}

-- Whoever has it can replace implementations and revoke, so only the composition root keeps it.
--: RevocableAccess = {}

-- By RevocableAccess.
local state_by_access = setmetatable({}, { __mode = "k" })

function M.create_revocable_access(access_revoked_failure)
	--: is(access_revoked_failure, F)
	--: returns(RevocableAccess)
	local access = {}
	-- The values of forwarding_by_proxy are weak too, as an implementation can lead back to its own proxy. The functions of the proxy keep them.
	state_by_access[access] = { is_revoked = false, access_revoked_failure = access_revoked_failure, forwarding_by_proxy = setmetatable({}, { __mode = "kv" }) }
	return access
end

-- Returns an object with the same fields, whose functions forward to the implementation. Each of them must be able to return nil and the
-- access_revoked_failure, which is what they return once access is revoked. A call in progress then returns it too, as soon as it ends.
function M.create_revocable_proxy(access, implementation)
	--: is(access, RevocableAccess); is(implementation, T)
	--: returns(T)
	local state = state_by_access[access]
	local function return_unless_revoked(...)
		if state.is_revoked then return nil, state.access_revoked_failure end
		return ...
	end
	local forwarding, proxy = { implementation = implementation }, {}
	for field_name, field_value in pairs(implementation) do
		if type(field_value) == "function" then
			proxy[field_name] = function(...)
				if state.is_revoked then return nil, state.access_revoked_failure end
				return return_unless_revoked(forwarding.implementation[field_name](...))
			end
		else
			proxy[field_name] = field_value
		end
	end
	state.forwarding_by_proxy[proxy] = forwarding
	return proxy
end

-- Returns a constructor that returns proxies. After access is revoked, it returns proxies that are revoked already.
function M.wrap_constructor_with_revocable_proxy(access, create_implementation)
	--: is(access, RevocableAccess); is(create_implementation, Function({ D }, { T }))
	--: returns(Function({ D }, { T }))
	return function(dependencies) return M.create_revocable_proxy(access, create_implementation(dependencies)) end
end

local function has_functions_of(object, other)
	for field_name, field_value in pairs(other) do
		if type(field_value) == "function" and type(object[field_name]) ~= "function" then return false end
	end
	return true
end

-- Later calls go to the new implementation. Calls in progress end in the old one. Returns false, and changes nothing, if the two don't have the same
-- functions or the proxy wasn't created with this RevocableAccess.
function M.replace_proxied_implementation(access, proxy, new_implementation)
	--: is(access, RevocableAccess); is(proxy, T); is(new_implementation, T)
	--: returns(Boolean)
	local forwarding = state_by_access[access].forwarding_by_proxy[proxy]
	if not forwarding or not has_functions_of(proxy, new_implementation) or not has_functions_of(new_implementation, proxy) then return false end
	forwarding.implementation = new_implementation
	return true
end

-- Revokes all proxies that were or will be created with this RevocableAccess. Can't be undone.
function M.revoke_access(access)
	--: is(access, RevocableAccess)
	--: returns()
	state_by_access[access].is_revoked = true
end

return M

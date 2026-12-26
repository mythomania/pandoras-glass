-- From lua/declared/declared.lua. Made by tools/watched/write.lua: don't change it here.
local declared = require("declared.declared")
local plans_watched = require("plans.plan_watched")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Declared_originals = weak_map() --: is(Declared_originals, Map(declared.Declared, declared.Declared))

function kinds.Declared(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Declared"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, declared.Declared)
		return Declared_originals[value] or value
	end, wrap = function(value)
		--: is(value, declared.Declared)
		local function on() return describe() end
		local wrapped = {
			plan = watching.called(watcher, on, "plan", value.plan, plans_watched.kinds.Plan(watcher)),
			list_earlier = value.list_earlier and watching.called(watcher, on, "list_earlier", value.list_earlier, watching.list(plans_watched.kinds.Earlier(watcher))) or nil,
		} --: is(wrapped, declared.Declared)
		Declared_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Declared, { Watcher }, { watching.Kind(declared.Declared) })

function M.Declared(value, watcher)
	--: is(value, declared.Declared)
	--: is(watcher, Watcher)
	return kinds.Declared(watcher).wrap(value)
end
--: is_function(M.Declared, { declared.Declared, Watcher }, { declared.Declared })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M

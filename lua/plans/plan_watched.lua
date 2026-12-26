-- From lua/plans/plan.lua. Made by tools/watched/write.lua: don't change it here.
local plan = require("plans.plan")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Plan_originals = weak_map() --: is(Plan_originals, Map(plan.Plan, plan.Plan))
local Earlier_originals = weak_map() --: is(Earlier_originals, Map(plan.Earlier, plan.Earlier))

function kinds.ChangeKind(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, plan.ChangeKind)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, plan.ChangeKind)
		return value
	end, unwrap = function(value)
		--: is(value, plan.ChangeKind)
		return value
	end }
end
--: is_function(kinds.ChangeKind, { Watcher }, { watching.Kind(plan.ChangeKind) })

function kinds.Change(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, plan.Change)
		return "Change { is = " .. kinds.ChangeKind(watcher).describe(value.is) .. ", what = " .. watching.text(watcher, "Change.what").describe(value.what) .. ", from = " .. watching.optional(watching.text(watcher, "Change.from")).describe(value.from) .. ", to = " .. watching.optional(watching.text(watcher, "Change.to")).describe(value.to) .. ", waits_for_restart = " .. watching.boolean.describe(value.waits_for_restart) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Change, { Watcher }, { watching.Kind(plan.Change) })

function kinds.Lost(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, plan.Lost)
		return "Lost { what = " .. watching.text(watcher, "Lost.what").describe(value.what) .. ", why = " .. watching.text(watcher, "Lost.why").describe(value.why) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Lost, { Watcher }, { watching.Kind(plan.Lost) })

function kinds.Plan(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, plan.Plan)
		return "Plan { changes = " .. watching.list(kinds.Change(watcher)).describe(value.changes) .. ", losses = " .. watching.list(kinds.Lost(watcher)).describe(value.losses) .. ", unknowns = " .. watching.list(watching.text(watcher, "Plan.unknowns")).describe(value.unknowns) .. ", download_bytes = " .. watching.optional(watching.number).describe(value.download_bytes) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, plan.Plan)
		return Plan_originals[value] or value
	end, wrap = function(value)
		--: is(value, plan.Plan)
		local function on() return describe(value) end
		local wrapped = {
			changes = value.changes,
			losses = value.losses,
			unknowns = value.unknowns,
			download_bytes = value.download_bytes,
			carry_out = watching.called(watcher, on, "carry_out", value.carry_out, watching.nothing),
			give_up = value.give_up and watching.called(watcher, on, "give_up", value.give_up, watching.nothing) or nil,
		} --: is(wrapped, plan.Plan)
		Plan_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Plan, { Watcher }, { watching.Kind(plan.Plan) })

function kinds.Earlier(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, plan.Earlier)
		return "Earlier { name = " .. watching.text(watcher, "Earlier.name").describe(value.name) .. ", made_at_unix_seconds = " .. watching.optional(watching.number).describe(value.made_at_unix_seconds) .. ", is_current = " .. watching.boolean.describe(value.is_current) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, plan.Earlier)
		return Earlier_originals[value] or value
	end, wrap = function(value)
		--: is(value, plan.Earlier)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			made_at_unix_seconds = value.made_at_unix_seconds,
			is_current = value.is_current,
			plan_return = watching.called(watcher, on, "plan_return", value.plan_return, kinds.Plan(watcher)),
		} --: is(wrapped, plan.Earlier)
		Earlier_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Earlier, { Watcher }, { watching.Kind(plan.Earlier) })

function M.Earlier(value, watcher)
	--: is(value, plan.Earlier)
	--: is(watcher, Watcher)
	return kinds.Earlier(watcher).wrap(value)
end
--: is_function(M.Earlier, { plan.Earlier, Watcher }, { plan.Earlier })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M

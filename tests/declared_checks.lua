-- What holds for each impl of lua/declared/declared.lua. make(world) -> { declared, change(): what is written down is another thing from then on, look(): how it really is, as a text,
--   first, second: that text before and after, begins_empty: nothing of it is real before }
local CHECKS = {}

function CHECKS.planning_and_carrying_out(world, own, eq)
	local before = own.look()
	local plan = world.value(own.declared.plan)
	assert(#plan.changes > 0, "nothing would change")
	-- Only looked at.
	eq(own.look(), before)
	world.value(plan.carry_out)
	eq(own.look(), own.first)
	eq(world.ask(plan.carry_out).is, "failed")
	eq(#world.value(own.declared.plan).changes, 0)
	own.change()
	eq(own.look(), own.first)
	plan = world.value(own.declared.plan)
	assert(#plan.changes > 0, "nothing would change")
	world.value(plan.carry_out)
	eq(own.look(), own.second)
	eq(#world.value(own.declared.plan).changes, 0)
end

function CHECKS.a_plan_that_is_too_old(world, own, eq)
	local early = world.value(own.declared.plan)
	world.value(world.value(own.declared.plan).carry_out)
	eq(own.look(), own.first)
	eq(world.ask(early.carry_out).is, "failed")
	eq(own.look(), own.first)
end

return CHECKS

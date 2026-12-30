-- What holds for every impl of lua/settings/setting.lua: for lua/pdog_tests/settings_test.lua and lua/pdog_tests/by_hand/settings_test.lua.
--
-- An impl gives { settings, name: of a setting that is `before`, and can be `one` and `other`; overrule(state): puts `other` where it counts more than the person's own;
--   keeps_after_reset: whether what is in effect stays until the next start; more: how many places there are below the one with `before` }
local settings = require("settings.setting")

local function find(world, own, name) return world.value(function(told) return settings.get_setting(own.settings, name or own.name, told) end) end
local CHECKS = {}
local function same(eq, a, b) eq(a and settings.is_same_value(a, b), true, "not the same") end

function CHECKS.changing_and_going_back(world, own, eq)
	local setting = find(world, own)
	local state = world.value(setting.find_state)
	same(eq, state.in_effect, own.before)
	eq(state.waits_for, nil)
	same(eq, state.comes_from.value, own.before)
	local changed = world.value(function(told) return setting.change(own.one, told) end)
	eq(changed.takes_effect, "now")
	eq(changed.is_overruled, false)
	state = world.value(setting.find_state)
	same(eq, state.in_effect, own.one)
	same(eq, state.comes_from.value, own.one)
	assert(state.comes_from.forget)
	-- What is below is still there.
	same(eq, state.places[2] and state.places[#state.places - (own.more or 0)].value, own.before)
	eq(state.default, nil)
	world.value(setting.reset)
	state = world.value(setting.find_state)
	same(eq, state.in_effect, own.keeps_after_reset and own.one or own.before)
	eq(state.waits_for, own.keeps_after_reset and "after the next start of the computer" or nil)
	world.value(setting.reset)
end

function CHECKS.what_counts_more(world, own, eq)
	local setting = find(world, own)
	own.overrule(world.value(setting.find_state))
	eq(world.value(function(told) return setting.change(own.one, told) end).is_overruled, true)
	local state = world.value(setting.find_state)
	same(eq, state.places[1].value, own.other)
	if own.keeps_after_reset then
		eq(state.waits_for, "after the next start of the computer")
	else
		same(eq, state.in_effect, own.other)
		same(eq, state.comes_from.value, own.other)
		world.value(state.places[1].forget)
		same(eq, world.value(setting.find_state).in_effect, own.one)
	end
end

function CHECKS.what_is_not_there(world, own, eq)
	eq(world.ask(function(told) return settings.get_setting(own.settings, "nothing.like.this", told) end).discriminator, "failed")
	local setting = find(world, own)
	setting.find_state(function() end).cancel()
end

return CHECKS

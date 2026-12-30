-- The settings of the real git, in folders of its own: lua/pdog_tests/setting_checks.lua. GIT says where it is.
local neighbors = require("pdog_tests.neighbors")
local settings = require("settings.setting")
local support = ...

local function text(t) return { discriminator = "text", text = t } end

local IMPLS = {}
function IMPLS.git(world)
	local own = world.directory()
	own.write("system", "[color]\n\tui = never\n[credential]\n\thelper = first\n\thelper = second\n")
	local git = world.need("git", "GIT")
	local environment = { "GIT_CONFIG_SYSTEM=" .. own.path .. "/system", "GIT_CONFIG_GLOBAL=" .. own.path .. "/global" }
	assert(support.run(60, "env", "GIT_CONFIG_NOSYSTEM=1", git, "init", "--quiet", own.path .. "/repository"))
	return { settings = require("settings.git")({ tools = world.tools, program = assert(world.commands.open(git)), place = world.commands.create_path_capability(own.path .. "/repository", "write"), environment = environment, is_repository = true }),
		name = "color.ui", before = text("never"), one = text("always"), other = text("auto"), overrule = function(state)
			assert(state.places[1].name == "for this repository")
			return world.value(function(told) return state.places[1].change(text("auto"), told) end)
		end }
end

function IMPLS.git_watched(world)
	local own = IMPLS.git(world)
	own.settings = require("settings.setting_observer").Settings(own.settings, world.watcher)
	return own
end

local tests = neighbors.each(support, IMPLS, require("pdog_tests.setting_checks"))

local function find(world, own, name) return world.value(function(told) return settings.get_setting(own.settings, name, told) end) end
tests.several_values_in_git = neighbors.each(support, { it = IMPLS.git }, { it = function(world, own, eq)
	local helper = find(world, own, "credential.helper")
	eq(table.concat(world.value(helper.find_state).in_effect.texts, " "), "first second")
	world.value(function(told) return helper.change({ discriminator = "texts", texts = { "-a", "b c", "" } }, told) end)
	local state = world.value(helper.find_state)
	eq(table.concat(state.comes_from.value.texts, "|"), "-a|b c|")
	eq(state.comes_from.name, "for this person")
	-- Known to git, though nobody set it.
	state = world.value(find(world, own, "user.name").find_state)
	eq(state.in_effect, nil)
	eq(#state.places, 3)
end }).it_it

return tests

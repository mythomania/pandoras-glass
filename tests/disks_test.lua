-- What takes up the space in a folder (lua/disks/space_use.lua). Disks themselves are in tests/by_hand/disks_test.lua.
local neighbors = require("neighbors")
local space_use = require("disks.space_use")
local support = ...
local eq = support.eq

local T = {}

function T.what_takes_up_the_space()
	local world = neighbors.new(support)
	local function file(name, bytes) return { name = name, is_folder = false, bytes = bytes } end
	local function folder(name) return { name = name, is_folder = true, bytes = 0 } end
	-- "closed" can't be looked into.
	local folders = { [""] = { file("small", 10), file("large", 5000), folder("in"), folder("closed") }, ["in"] = { file("one", 3000), folder("deep") }, ["in/deep"] = { file("two", 4000) } }
	local function measure(list)
		local last
		space_use.walk(world.tools, 0, 24, list, function(state) last = state end)
		world.run(function() return last and last.is_done end)
		return last
	end
	local state = measure(function(key, told) told(folders[key]) end)
	eq(("%d %d %s"):format(state.bytes, state.files, tostring(state.why)), "12010 4 nil")
	local uses = {}
	for _, use in ipairs(state.uses) do uses[use.key] = ("%d %d %d"):format(use.bytes, use.files, use.unknown) end
	eq(uses[""], "12010 4 1")
	eq(uses["in"], "7000 2 0")
	eq(uses["in/deep"], "4000 1 0")
	eq(uses["closed"], "0 0 1")
	assert(measure(function(_, told) told(nil) end).why, "it says so if the folder itself can't be read")

	-- Stopped on the way.
	local answer, heard
	local stop = space_use.walk(world.tools, 0, 24, function(_, told) answer = told end, function(now) heard = now end)
	world.run(function() return answer end)
	stop()
	answer({ file("late", 1) })
	local last = world.tools.now_ms() + 50
	world.run(function() return world.tools.now_ms() > last end)
	eq(heard, nil)
	world.close()
end

return T

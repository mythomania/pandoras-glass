-- What is left of a store (object_store.store) after a power cut at any moment: lua/pdog_tests/store/run.lua writes and cuts, data/tests/store/recorder.c
-- notes what was written and what the disk was waited for. CUTS: how many, SEED where.
local handed = require("pdog_tests.handed")
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)

local LUAJIT, RUN = support.root .. "/bin/luajit", support.root .. "/lua/pdog_tests/store/run.lua"

local T = {}

-- Runs 600 changes while all that's written is noted, and cuts the power at `count` moments of it -> what it printed.
local function power_cuts(count, mistake)
	local compiler = support.program("CC", "cc")
	local directory = support.directory()
	local worked, printed = pcall(function()
		local recorder = directory.path .. "/recorder.so"
		local built, trouble = support.run(60, compiler, "-O2", "-fPIC", "-ffreestanding", "-fno-stack-protector", "-shared", "-nostdlib", "-o", recorder,
			support.root .. "/data/tests/store/recorder.c")
		assert(built, trouble)
		local wrote, text = support.run(60, "env", "TRACE=" .. directory.path .. "/trace", "RECORDED=" .. directory.path, "LD_PRELOAD=" .. recorder, LUAJIT, RUN, "write", directory.path, mistake or "none")
		assert(wrote, text)
		local ended, said = support.run(110, LUAJIT, RUN, "cuts", directory.path, tostring(count), tostring(support.setting("SEED", 1)))
		assert(ended, said)
		return said
	end)
	directory.remove()
	assert(worked, printed)
	return printed, assert(tonumber((printed:match("(%d+) wrong"))), printed)
end

function T.after_a_power_cut_the_changes_until_some_moment_are_there()
	local printed, wrong = power_cuts(support.setting("CUTS", 60))
	assert(wrong == 0, printed)
end

-- If these aren't found, the test above says nothing.
function T.power_cuts_find_a_store_that_never_waits_for_the_disk()
	local printed, wrong = power_cuts(20, "off")
	assert(wrong > 0, printed)
end

function T.power_cuts_find_a_settle_that_does_not_wait()
	local printed, wrong = power_cuts(20, "unsettled")
	assert(wrong > 0 and printed:find("a settled change is missing", 1, true), printed)
end

-- What is kept as a file: each tenth change names one.
function T.power_cuts_find_a_picture_that_was_named_too_early()
	for _, mistake in ipairs({ "file", "directory" }) do
		local printed, wrong = power_cuts(20, mistake)
		assert(wrong > 0 and printed:find("a picture is damaged or missing", 1, true), printed)
	end
end

return T

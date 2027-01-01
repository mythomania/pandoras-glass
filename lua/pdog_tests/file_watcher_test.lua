local support = ...
local neighbors, file_watcher = require("pdog_tests.neighbors"), require("folders.file_watcher")
local CHECK_INTERVAL_MS = require("search.index_source").DEFAULT_CHECK_INTERVAL_MS
local eq = support.eq
local T = {}

-- Watches a folder with a.txt and below/b.txt. Regular checks take place after 300 ms instead of CHECK_INTERVAL_MS.
-- wrap_folder(folder): Returns the folder that is watched in place of the outermost one.
local function watch(max_watched_folders, wrap_folder)
	local world = neighbors.new(support)
	local own = world.directory()
	assert(support.files.create_directory(own.path .. "/below"))
	own.write("a.txt", "1")
	own.write("below/b.txt", "1")
	-- Files that were changed within the last seconds are always reported again.
	support.run(5, "touch", "-d", "@1700000000", own.path .. "/a.txt", own.path .. "/below/b.txt")
	local event_loop = { now_ms = world.tools.now_ms, now_unix_seconds = world.tools.now_unix_seconds, schedule = function(run, at_ms)
		if at_ms and at_ms - world.tools.now_ms() > CHECK_INTERVAL_MS / 2 then at_ms = world.tools.now_ms() + 300 end
		world.sockets.schedule(run, at_ms)
	end }
	local reported, stop = {}, nil
	stop = file_watcher(event_loop, function(path) return path == own.path and wrap_folder and wrap_folder(world.folder(path)) or world.folder(path) end, own.path, support.files.find_file_type, max_watched_folders)(function(changes)
		if not changes then reported[#reported + 1] = "missed" end
		for _, change in ipairs(changes or {}) do reported[#reported + 1] = change.change_type .. " " .. change.path end
	end)
	world.also_close(function() stop() end)
	return { write = own.write, path = own.path, reported = reported, wait = function(ms)
		local is_over = false
		world.sockets.schedule(function() is_over = true end, world.tools.now_ms() + ms)
		world.run(function() return is_over end)
	end, wait_for = function(text)
		local ends_at = world.tools.now_ms() + 8000
		world.sockets.schedule(function() end, ends_at)
		world.run(function()
			for _, one in ipairs(reported) do if one == text then return true end end
			if world.tools.now_ms() >= ends_at then error(text .. " wasn't reported, only: " .. table.concat(reported, ", "), 0) end
			return false
		end)
	end }
end

function T.changes_are_reported_as_what_they_are()
	local own = watch(nil, nil)
	own.wait(700)
	eq(table.concat(own.reported, ", "), "", "nothing has changed")
	own.write("below/b.txt", "22")
	own.wait_for("changed below/b.txt")
	own.write("c.txt", "1")
	own.wait_for("new c.txt")
	support.files.remove_file_or_link(own.path .. "/a.txt")
	own.wait_for("gone a.txt")
end

function T.folders_beyond_the_maximum_are_listed_again()
	local own = watch(1, nil)
	own.wait(1000)
	eq(table.concat(own.reported, ", "), "", "nothing has changed")
	own.write("below/b.txt", "22")
	own.wait_for("changed below/b.txt")
	own.write("below/c.txt", "1")
	own.wait_for("new below/c.txt")
	support.files.remove_file_or_link(own.path .. "/below/b.txt")
	own.wait_for("gone below/b.txt")
end

function T.after_an_interruption_changes_are_found_again()
	local interrupt = nil
	local own = watch(nil, function(folder)
		local wrapped = {}
		for name, value in pairs(folder) do wrapped[name] = value end
		wrapped.subscribe_to_changes = function(listener)
			local subscription = folder.subscribe_to_changes(listener)
			interrupt = function()
				subscription.cancel()
				listener.on_interrupted("made up")
			end
			return subscription
		end
		return wrapped
	end)
	own.wait(700)
	assert(interrupt)()
	own.write("a.txt", "22")
	own.wait_for("changed a.txt")
end

return T

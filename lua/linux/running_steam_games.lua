-- The Steam games that are running. Steam starts each game below a process of its own: "reaper SteamLaunch AppId=440 -- ...". Its
-- registry.vdf also lists running games, but not always.
local libc = require("c.libc")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local steam = require("games.steam")

local M = {}

-- request_quit: Sends SIGTERM to the game itself, as Steam's own button does, which means to the processes below the reaper process that
-- have no children.
function M.create_running_steam_games(c, memory)
	--: is(c, libc.Library); is(memory, memories.Memory)
	--: returns(steam.RunningSteamGames)
	local files = linux_files(c, memory)
	local function read_app_id(process_id)
		--: is(process_id, Number)
		--: returns(Optional(String))
		local command_line = files.read_file(("/proc/%d/cmdline"):format(process_id)) or ""
		return command_line:match("^[^%z]*reaper%zSteamLaunch%zAppId=(%d+)%z")
	end
	local function collect_childless_processes(process_id, process_ids)
		--: is(process_id, Number)
		--: is(process_ids, List(Number))
		--: returns(List(Number))
		local has_children = false
		for child_id in (files.read_file(("/proc/%d/task/%d/children"):format(process_id, process_id)) or ""):gmatch("%d+") do
			has_children = true
			collect_childless_processes(tonumber(child_id) or 0, process_ids)
		end
		if not has_children then process_ids[#process_ids + 1] = process_id end
		return process_ids
	end
	return { list_running_games = function()
		local running_games = {}
		--: is(running_games, List(steam.RunningSteamGame))
		for _, entry in ipairs(files.list_directory("/proc") or {}) do
			local process_id = tonumber(entry.name:match("^%d+$") or "")
			local app_id = process_id and read_app_id(process_id)
			if process_id and app_id then running_games[#running_games + 1] = { app_id = app_id, process_id = process_id } end
		end
		return running_games
	end, request_quit = function(process_id)
		--: is(process_id, Number)
		-- The process ID can belong to another process by now.
		if not read_app_id(process_id) then return false end
		local is_requested = false
		for _, game_process_id in ipairs(collect_childless_processes(process_id, {})) do
			if game_process_id > 1 and game_process_id ~= process_id then is_requested = c.kill(game_process_id, c.SIGTERM) or is_requested end
		end
		return is_requested
	end }
end

return M

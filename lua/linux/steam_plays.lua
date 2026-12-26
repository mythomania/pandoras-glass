-- What Steam runs now, on Linux: each game that it starts is below a process of its own, "reaper SteamLaunch AppId=440 -- ...". Its registry.vdf says it too, but
-- only sometimes, so that isn't used.
--
--   steam_plays({ c, memory }) -> { list() -> { app_id, process_id } of each, end_play(process_id) -> whether it's asked to end }
-- end_play asks the game itself, by SIGTERM, as Steam's own button does: the processes below that one which start no others.
local files_of = require("linux.files")
local libc = require("c.libc")
local memories = require("bind.memory")

--: Options = { c = libc.Library, memory = memories.Memory }
--: Seen = { app_id = String, process_id = Number }

return function(options)
	--: is(options, Options)
	local c, files = options.c, files_of(options.c, options.memory)
	local function app_of(process_id)
		--: is(process_id, Number)
		local words = files.read_file(("/proc/%d/cmdline"):format(process_id)) or ""
		return words:match("^[^%z]*reaper%zSteamLaunch%zAppId=(%d+)%z")
	end
	--: is_function(app_of, { Number }, { Optional(String) })
	local function innermost(process_id, all)
		--: is(process_id, Number)
		--: is(all, List(Number))
		local has_some = false
		for one in (files.read_file(("/proc/%d/task/%d/children"):format(process_id, process_id)) or ""):gmatch("%d+") do
			has_some = true
			innermost(tonumber(one) or 0, all)
		end
		if not has_some then all[#all + 1] = process_id end
		return all
	end
	--: is_function(innermost, { Number, List(Number) }, { List(Number) })
	return { list = function()
		local all = {}
		--: is(all, List(Seen))
		for _, entry in ipairs(files.list("/proc") or {}) do
			local process_id = tonumber(entry.name:match("^%d+$") or "")
			local app_id = process_id and app_of(process_id)
			if process_id and app_id then all[#all + 1] = { app_id = app_id, process_id = process_id } end
		end
		return all
	end, end_play = function(process_id)
		--: is(process_id, Number)
		-- The number could be somebody else's by now.
		if not app_of(process_id) then return false end
		local is_asked = false
		for _, one in ipairs(innermost(process_id, {})) do if one > 1 and one ~= process_id then is_asked = c.kill(one, c.SIGTERM) or is_asked end end
		return is_asked
	end }
end

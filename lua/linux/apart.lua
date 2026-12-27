-- Starts a program that goes on by itself, on Linux: in a session of its own, with nothing to read, and it stays when this program ends.
-- Its standard outputs are this program's own, as with anything that a launcher starts: the journal or nothing where a desktop started this program, the terminal where a person did.
-- Nothing is opened for it to write to: the binding opens files for a new program only for reading (docs/c.md, "Files that lead into memory"), and nothing here needs more.
-- Nothing is run through a shell: the words reach the program as they are.
--
--   apart(c, memory, tools) -> start(path, words, environment, directory) -> true, or nil and why
--     path: absolute. words: its arguments, without its name. environment: "NAME=value", all that it gets. directory: where it runs
--   Whoever holds this can run any program as the user. linux.system hands it to applications.on_linux alone, which only runs what the desktop's menu names.
local files_of = require("linux.files")
local libc = require("c.libc")
local memories = require("bind.memory")
local results = require("results")

--: Start = Function({ String, List(String), List(String), String }, { Optional(Boolean), Optional(String) })

-- How often it's looked whether one has ended, so that the system can forget it.
local LOOK_MS = 5000

local function apart(c, memory, tools)
	--: is(c, libc.Library); is(memory, memories.Memory); is(tools, results.Tools)
	local files = files_of(c, memory)
	local ending = require("linux.ending")(c)
	local running = {} --: is(running, List(Number))
	local function look()
		for i = #running, 1, -1 do if c.waitpid(running[i] or 0, c.WNOHANG) ~= 0 then table.remove(running, i) end end
		if #running > 0 then tools.wake(look, tools.now_ms() + LOOK_MS) end
	end
	--: is_function(look, {}, {})
	local function start(path, words, environment, directory)
		--: is(path, String); is(words, List(String)); is(environment, List(String)); is(directory, String)
		local open, trouble = files.list("/proc/self/fd")
		if not open then return nil, trouble end
		local arguments = { path:match("[^/]*$") or path } --: is(arguments, List(String))
		for _, word in ipairs(words) do arguments[#arguments + 1] = word end
		local _, actions = c.posix_spawn_file_actions_init()
		local _, attributes = c.posix_spawnattr_init()
		local ok, why = c.posix_spawnattr_setflags(attributes, c.POSIX_SPAWN_SETSID)
		if ok then ok, why = c.posix_spawn_file_actions_addopen(actions, 0, "/dev/null", c.O_RDONLY, 0) end
		for _, entry in ipairs(open) do
			local fd = tonumber(entry.name) or 0
			if ok and fd > 2 then ok, why = c.posix_spawn_file_actions_addclose(actions, fd) end
		end
		if ok then ok, why = c.posix_spawn_file_actions_addchdir_np(actions, directory) end
		local id = nil --: is(id, Optional(Number))
		if ok then id, why = ending.spawn(path, actions, attributes, arguments, environment) end
		c.posix_spawn_file_actions_destroy(actions)
		c.posix_spawnattr_destroy(attributes)
		if not id then return nil, why and c.strerror(why) or "no reason given" end
		running[#running + 1] = id
		tools.wake(look, tools.now_ms() + LOOK_MS)
		return true, nil
	end
	--: is(start, Start)
	return start
end
--: is_function(apart, { libc.Library, memories.Memory, results.Tools }, { Start })

return apart

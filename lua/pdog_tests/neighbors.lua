-- Real servers and programs for the tests of the interfaces, each started by the test that uses it, with nothing but made-up data, and ended with it.
--
--   new(support) -> a world:
--     tools: as linux.network has them. to(port) -> a Reach on this machine. program(path, arguments, environment): a Reach that starts it
--     breakable(reach) -> a Reach, a function that breaks it and one that mends it
--     commands: linux.commands', whose programs get no more of the environment than HOME, a directory of the world, and what is said there
--     shut_in_commands(): the same, but its programs are shut in by bubblewrap (BWRAP): they get no network, and of the files only what they are given and where programs are. Its places are its own
--     directory(): a new one: support.directory's
--     finally(f): what close() calls, too, the last one first
--     folder(path) -> a folder.Folder
--     format(name) -> such as "ZIP"
--     library_opener(path, play_film) -> the media.library_opener whose copies are in this folder
--     need(name, variable): where a program is: what the variable of the environment says, or in PATH
--     serve(path, arguments, environment, port) -> { stop(), start() }: goes on once something listens there
--     port(): one that nothing listens on
--     run(is_done): until that is true, while sockets are heard; an error after a while
--     ask(start) -> the Result that start(told) tells. An error if it's told before start returns, or twice
--     value(start) -> its value, or an error with what else it was
--     also_close(close): called by close, the last first
--     close()
--   neighbors.each(support, impls, checks) -> the tests: each check with each impl
local M = {}

function M.new(support)
	local PATIENCE_MS = support.setting("PATIENCE_MS", 60000)
	local c, memory = support.libc, support.memory
	local problems, closing, count = {}, {}, 0
	local sockets = support.connections(function(text) problems[#problems + 1] = text end)
	local processes = require("linux.processes").create_process_functions(c)
	local function random(size)
		local file = assert(support.files.open_file_for_reading("/dev/urandom"))
		local bytes = assert(file:read(size))
		file:close()
		return bytes
	end
	local tools = { now_ms = processes.now_ms, now_unix_seconds = processes.now_unix_seconds, schedule = sockets.schedule, decoder = support.zlib.create_decoder, random_bytes = random }
	local dial = require("linux.tcp_client").create_tcp_client({ c = c, memory = memory, socket_event_loop = sockets, now_ms = processes.now_ms, read_file = function(path) return (support.files.read_file(path)) end, random_bytes = random })
	local world = { tools = tools, c = c, memory = memory, program = require("linux.stdio_stream").create_program_connector_factory({ c = c, memory = memory, socket_event_loop = sockets, now_ms = processes.now_ms }), sockets = sockets }

	function world.ask(start)
		local told, is_back, times = nil, false, 0
		start(function(result)
			assert(is_back, "it was told before the function returned")
			told, times = result, times + 1
			assert(times == 1, "it was told twice")
		end)
		is_back = true
		world.run(function() return told end)
		return told
	end
	function world.value(start)
		local result = world.ask(start)
		if result.discriminator ~= "done" then error(result.discriminator .. ": " .. (result.error_message or ""), 2) end
		return result.value
	end
	function world.also_close(close) closing[#closing + 1] = close end
	-- What has to be done at the end besides, the last first.
	function world.at_close(finish) closing[#closing + 1] = finish end
	function world.close()
		for i = #closing, 1, -1 do closing[i]() end
		closing = {}
	end
	return world
end

function M.each(support, impls, checks)
	local tests = {}
	for of, make in pairs(impls) do
		for name, check in pairs(checks) do
			tests[name .. "_" .. of] = function()
				local world = M.new(support)
				local function where(e) return type(e) == "table" and e or support.traceback(e) end
				local ok, trouble = xpcall(function() check(world, make(world), support.eq) end, where)
				local closed, why = xpcall(world.close, where)
				if not ok then error(trouble, 0) end
				if not closed then error(why, 0) end
			end
		end
	end
	return tests
end

return M

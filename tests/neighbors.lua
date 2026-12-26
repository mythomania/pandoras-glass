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
--     watcher: for a wrapper (lua/watching.lua), whose entries are the list `log`. texts_in_log()
--     s3() -> a port, connect(reach): a server of S3
--     format(name) -> such as "ZIP" and "7z"
--     libarchive() -> a files.libarchive, or the test is skipped
--     need(name, variable): where a program is: what the variable of the environment says, or in PATH. Without it the test is skipped
--     serve(path, arguments, environment, port) -> { stop(), start() }: goes on once something listens there
--     port(): one that nothing listens on
--     run(is_done): until that is true, while sockets are heard; an error after a while
--     ask(start) -> the Result that start(told) tells. An error if it's told before start returns, or twice
--     value(start) -> its value, or an error with what else it was
--     also_close(close): called by close, the last first
--     close()
--   neighbors.each(support, impls, checks) -> the tests: each check with each impl. neighbors.watched(impls, wrap): the same impls, each wrapped with the world's watcher
local M = {}

function M.new(support)
	local PATIENCE_MS = support.setting("PATIENCE_MS", 60000)
	local c, memory = support.libc, support.memory
	local problems, closing, count = {}, {}, 0
	local sockets = support.connections(function(text) problems[#problems + 1] = text end)
	local processes = require("linux.processes")(c)
	local function random(size)
		local file = assert(support.files.open("/dev/urandom"))
		local bytes = assert(file:read(size))
		file:close()
		return bytes
	end
	local tools = { now_ms = processes.now_ms, unix_time = processes.unix_time, wake = sockets.wake, decoder = support.zlib.decoder, random = random }
	local dial = require("linux.dialing")({ c = c, memory = memory, socket = sockets, now_ms = processes.now_ms, read_file = function(path) return (support.files.read_file(path)) end, random = random })
	local world = { tools = tools, c = c, memory = memory, program = require("linux.speaking")({ c = c, memory = memory, socket = sockets, now_ms = processes.now_ms }), sockets = sockets }

	-- What a log has of all that is wrapped with this watcher: the entries of watching.entries, but no content.
	world.log = {}
	local function note(entry) world.log[#world.log + 1] = entry end
	world.watcher = { began = require("watching").entries(tools, note) }
	-- All texts in these entries, however deep, for what must not be there.
	function world.texts_in_log()
		local found, seen = {}, {}
		local function look(value)
			if type(value) == "string" then found[#found + 1] = value
			elseif type(value) == "table" and not seen[value] then
				seen[value] = true
				for key, one in pairs(value) do
					look(key)
					look(one)
				end
			end
		end
		look(world.log)
		return table.concat(found, "\n")
	end

	function world.to(port) return dial("127.0.0.1", port) end
	-- The same way as a Reach, a function that ends all that go it and lets nobody through, and one that lets them again.
	function world.breakable(reach)
		local is_broken, open = false, {}
		return { name = reach.name, open = function(done)
			if is_broken then
				local is_wanted = true
				sockets.wake(function() if is_wanted then done(nil, "it's broken") end end, processes.now_ms())
				return function() is_wanted = false end
			end
			return reach.open(function(stream, why)
				if not stream then return done(nil, why) end
				if is_broken then
					stream:close()
					return done(nil, "it's broken")
				end
				local own = { handler = nil, is_cut = false }
				open[own] = true
				done({ read = function(_, count) if own.is_cut then return nil, "it's broken" end return stream:read(count) end,
					write = function(_, text) if own.is_cut then return nil, "it's broken" end return stream:write(text) end,
					watch = function(_, handler, what) own.handler = handler return stream:watch(handler, what) end,
					close = function() open[own] = nil return stream:close() end })
			end)
		end }, function()
			is_broken = true
			for own in pairs(open) do
				own.is_cut = true
				if own.handler then own.handler() end
			end
			open = {}
		end, function() is_broken = false end
	end
	function world.finally(f) closing[#closing + 1] = f end
	function world.directory()
		local own = support.directory()
		closing[#closing + 1] = own.remove
		return own
	end
	local home = world.directory()
	world.home = home.path
	local function commands(wall) return require("linux.commands")({ c = c, memory = memory, socket = sockets, now_ms = processes.now_ms, environment = { "HOME=" .. home.path, "LC_ALL=C.UTF-8", "PATH=/nonexistent", "TZ=UTC" }, shut_in = wall }) end
	world.commands = commands(nil)
	local watching = require("linux.watching")({ c = c, memory = memory, socket = sockets })
	local disk = require("linux.folders")({ c = c, memory = memory, architecture = support.architecture, root = support.root, socket = sockets, now_ms = processes.now_ms, watch = watching.file })
	world.folder = disk.at
	closing[#closing + 1] = function()
		disk.close()
		watching.close()
	end
	function world.need(name, variable)
		local path = support.program(variable, name)
		if not path then support.skip("there is no " .. name .. " (" .. variable .. ")") end
		return assert(support.files.realpath(path)):match("^.*/") .. name
	end
	local shut_in = nil
	function world.shut_in_commands()
		shut_in = shut_in or commands({ path = world.need("bwrap", "BWRAP"), reads = { "/nix/store", "/usr", "/lib", "/lib64", "/bin", "/etc" } })
		return shut_in
	end
	-- A server of S3 with an empty bucket "things" -> its port, and connect(reach) -> a connection for it
	function world.s3()
		local own, port = world.directory(), world.port()
		support.run(5, "mkdir", own.path .. "/things")
		world.serve(world.need("versitygw", "VERSITYGW"), { "--port", "127.0.0.1:" .. port, "--access", "made-up", "--secret", "also made up", "--quiet", "posix", own.path }, {}, port)
		local read = assert(require("net.smithy").read(assert(require("web.json").read(support.read(support.root .. "/data/net/s3.json"), 100))))
		local sign = require("net.sigv4").sign({ id = "made-up", secret = "also made up", region = "us-east-1", service = read.signs_as, host = "127.0.0.1:" .. port }, tools.unix_time)
		return port, function(reach) return require("net.routes").connect(tools, reach, read.about, read.routes, { base = "", headers = {}, failure = read.failure, sign = sign }) end
	end
	-- libarchive, as files.libarchive has it
	local start = require("apart.libraries").libraries({ c = c, memory = memory, architecture = support.architecture, root = assert(support.files.realpath(support.root)), socket = sockets, now_ms = processes.now_ms, log = function(text) problems[#problems + 1] = text end })
	function world.libarchive()
		local path = support.program("LIBARCHIVE")
		if not path then support.skip("there is no libarchive (LIBARCHIVE)") end
		path = assert(support.files.realpath(path))
		return require("files.libarchive")(tools, function() return start({ how = "archives", name = "libarchive", version = "", path = path, directories = {}, library = path, may = require("apart.libraries").nothing(), more = {} }) end)
	end
	-- A Format of lua/files/formats by its name
	function world.format(name)
		local own = { memory = memory }
		for key, value in pairs(tools) do own[key] = value end
		if name == "7z" or name == "RAR" then return require("files.formats.solid")({ tools = tools, libarchive = world.libarchive() }, name) end
		if name == "zstd" or name == "xz" or name == "bzip2" then return require("files.formats.packed")({ tools = tools, libarchive = world.libarchive() }, name) end
		local make = name == "ZIP" and require("files.formats.zip") or name == "tar" and require("files.formats.tar") or name == "gzip" and require("files.formats.gzip") or name == "asar" and require("files.formats.asar")
			or name == "Windows program" and require("files.formats.windows_program") or name == "Linux program" and require("files.formats.linux_program")
		return make(own)
	end
	local shut_in = nil
	function world.shut_in_commands()
		shut_in = shut_in or commands({ path = world.need("bwrap", "BWRAP"), reads = { "/nix/store", "/usr", "/lib", "/lib64", "/bin", "/etc" } })
		return shut_in
	end
	function world.run(is_done, what)
		local last = processes.now_ms() + PATIENCE_MS
		while not is_done() do
			if processes.now_ms() > last then error("it doesn't end" .. (what and ": " .. what() or ""), 2) end
			sockets.wait(50)
			assert(#problems == 0, problems[1])
		end
	end

	-- Those given out: one that nothing listens on yet could be given twice.
	local given = {}
	function world.port()
		while true do
			count = count + 1
			local bytes = random(2)
			-- Below those that Linux gives to who connects: one that connects to its own port gets through to itself.
			local port, is_free = 20000 + (bytes:byte(1) * 256 + bytes:byte(2)) % 12000, nil
			world.to(port).open(function(stream)
				is_free = stream == nil
				if stream then stream:close() end
			end)
			world.run(function() return is_free ~= nil end)
			if is_free and not given[port] then
				given[port] = true
				return port
			end
		end
	end

	local words = require("commands.words")
	function world.serve(path, arguments, environment, port)
		local own, run, ended, said = {}, nil, nil, ""
		local program = assert(world.commands.open(path))
		local place = world.commands.place(home.path, "write")
		function own.start()
			ended = nil
			local list = {}
			for i, one in ipairs(arguments) do list[i] = words.raw(one) end
			local function hear(bytes) said = (said .. bytes):sub(-4000) end
			run = assert(program:run(words.call(program.name, {}, list), { directory = place, environment = environment }, { output = hear, said = hear, ended = function(ending) ended = ending end }))
			local is_there, is_asking = false, false
			world.run(function()
				if ended then error(program.name .. " ended: " .. said) end
				if not is_asking and not is_there then
					is_asking = true
					world.to(port).open(function(stream)
						is_there, is_asking = stream ~= nil, false
						if stream then stream:close() end
					end)
				end
				return is_there
			end, function() return said end)
		end
		function own.stop()
			if ended then return end
			run:stop()
			world.run(function() return ended end)
		end
		function own.said() return said end
		closing[#closing + 1] = own.stop
		own.start()
		return own
	end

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
		if result.is ~= "done" then error(result.is .. ": " .. (result.why or ""), 2) end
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

-- One more of `impls`, as "name_watched": the same, but own[field] is wrapped with wrap(thing, watcher) (lua/watching.lua). So a wrapper is seen to be what
-- it wraps.
function M.add_watched(impls, name, wrap, field)
	local make = impls[name]
	impls[name .. "_watched"] = function(world)
		local own = make(world)
		own[field] = wrap(own[field], world.watcher)
		return own
	end
end

-- The tests of a file: each of `checks` for each of `impls`, as "check_name_of_impl". make(world) gives what the checks get after the world.
-- wrap(impl, watcher): such as folder_watched.Folder. So the checks of an impl are those of its wrapper, too.
function M.watched(impls, wrap)
	local all = {}
	for of, make in pairs(impls) do
		all[of] = function(world)
			local made = { make(world) }
			return wrap(made[1], world.watcher), unpack(made, 2)
		end
	end
	return all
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

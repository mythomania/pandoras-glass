-- Builds a library that is too large to come with the program, and puts it into the user's data folder, named by its SHA-256. It's built in a small Alpine
-- Linux of its own, as lua/built_from_source/native.lua wants it, so the same bytes come out on every computer.
--
--   at_home(programs, sources)(opts); sources: lua/built_from_source/pinned_downloads.lua. opts: { name, known, library, file, packages, thing, done }
--     name: of what runs this. known: the file below the repository's folder with what is needed, in a line like x86_64 = { sha256 = "...", size = ... }
--     library: as lua/built_from_source/native.lua calls it. file: what that makes. packages: of Alpine, a list. thing, done: what is said while it's built and in the end
return function(programs, sources)
	local files, must, fail = programs.files, programs.run_or_fail, programs.fail
	return function(opts)
		local function say(text) programs.write_error(opts.name .. ": " .. text .. "\n") end
		if programs.os ~= "Linux" or programs.arch ~= "x64" then fail("this can only be built on x86_64 Linux so far") end
		for _, name in ipairs({ "curl", "tar", "gzip", "bwrap" }) do
			if not programs.find_program(name) then fail(name .. " isn't installed. (bwrap is in the package bubblewrap.)") end
		end
		local sum = (files.read_file(programs.root .. "/" .. opts.known) or ""):match('x86_64 = { sha256 = "(%x*)"')
		if not sum or #sum ~= 64 then fail(opts.known .. " doesn't say which one is needed") end

		local folder = programs.find_environment_variable("XDG_DATA_HOME") or (programs.find_environment_variable("HOME") or fail("there is no HOME")) .. "/.local/share"
		folder = require("files.former_app_name").path_in(files, folder) .. "/libraries"

		local there = folder .. "/" .. sum .. ".so"
		if files.find_file_type(there) and programs.sha256_hex_from_file(there) == sum then return say("it's there already: " .. there) end
		local jobs = programs.find_environment_variable("JOBS") or ("%d"):format(math.floor((programs.count_available_processors() + 1) / 2))
		programs.make_dirs(folder)
		-- In the same folder, so that it's put in place in one step.
		programs.with_temporary_folder(function(work)
			for _, name in ipairs({ "root", "out", "tmp" }) do programs.make_dirs(work .. "/" .. name) end
			must({ "tar", "-xzf", sources.download("alpine", work), "-C", work .. "/root" })
			local function inside(words, how)
				local names = assert(files.realpath("/etc/resolv.conf"))
				local all = { "nice", "bwrap", "--bind", work .. "/root", "/", "--dev", "/dev", "--proc", "/proc", "--bind", work .. "/tmp", "/tmp", "--bind", work .. "/out", "/out", "--ro-bind", programs.root, "/pdog",
					"--ro-bind", names, "/etc/resolv.conf", "--unshare-user", "--uid", "0", "--gid", "0", "--unshare-pid", "--unshare-ipc", "--die-with-parent",
					"--clearenv", "--setenv", "PATH", "/usr/sbin:/usr/bin:/sbin:/bin", "--setenv", "HOME", "/tmp", "--setenv", "JOBS", jobs, "--chdir", "/tmp" }
				for _, word in ipairs(words) do all[#all + 1] = word end
				return programs.run(all, how)
			end
			say("getting what it's built with")
			-- Everything belongs to the one user that there is in here.
			if inside({ "apk", "add", "--quiet", "--no-cache", "--no-chown", "build-base", "curl", unpack(opts.packages) }) ~= 0 then fail("what it's built with can't be installed") end
			say("building " .. opts.thing .. " with " .. jobs .. " programs at once, which takes a few minutes")
			local code, log = inside({ "/pdog/bin/luajit", "/pdog/lua/built_from_source/native.lua", "/out", "linux-x86_64", opts.library }, { output = "text", stderr = "output" })
			if code ~= 0 then
				local lines = {}
				for line in log:gmatch("[^\n]*\n?") do lines[#lines + 1] = line ~= "" and line or nil end
				programs.write_error(table.concat(lines, "", math.max(1, #lines - 19)))
				fail("it couldn't be built. These are the last lines of what was said.")
			end
			local built = programs.sha256_hex_from_file(work .. "/out/" .. opts.file)
			if built ~= sum then
				fail("what came out isn't the same as expected, so it isn't used: " .. built .. ", and not " .. sum .. ". Alpine's compiler may have changed.")
			end
			assert(files.rename(work .. "/out/" .. opts.file, there))
		end, folder)
		say("done: " .. opts.done)
	end
end

-- Puts one mistake after the other into lua/bind/ (see mistakes.lua), in copies of the repository, and says which test notices it. Fails if one is missed. The
-- holes that the first version had have to be noticed by the random libraries. Only needed after a change to lua/bind/ or to its tests, in the development shell.
--
--   nix develop --command bin/luajit lua/pdog_tests/bind/plant.lua [first] [last]
--
-- COUNT: how many random libraries, 200 without it. JOBS: how many mistakes at the same time, a quarter of the cores without it
local ROOT = arg[0]:match("^(.*)/lua/pdog_tests/[^/]*/[^/]*$") or "."
local programs, building = dofile(ROOT .. "/lua/pdog_tests/bind/building.lua")(ROOT, "lua/pdog_tests/bind/plant.lua")
local root, files = programs.root, programs.files
local SECONDS = 60

-- A repository in which lua/ and what is kept of the claims can be changed, and all else is this one's
local function copy_to(folder)
	programs.make_dirs(folder .. "/data/c/kept")
	for _, name in ipairs({ "bin", "native" }) do assert(files.create_link(root .. "/" .. name, folder .. "/" .. name)) end
	programs.copy_all(root .. "/lua", folder .. "/lua")
	for _, within in ipairs({ "/data/", "/data/c/" }) do
		for _, name in ipairs(programs.list_names(root .. within)) do
			if not files.find_file_type(folder .. within .. name) then assert(files.create_link(root .. within .. name, folder .. within .. name)) end
		end
	end
end

-- The first line that says what went wrong
local function why_of(text)
	for line in text:gmatch("[^\n]+") do
		if not line:find("^stack") and not line:find("^%s") and not line:find("passed", 1, true) and not line:find("^=*$") then
			return (line:gsub("==%d*==", ""):gsub(" on address.*", ""):gsub(" on unknown.*", ""):sub(1, 160))
		end
	end
	return "exit without a word: " .. text:sub(-100)
end

local function plant(number, victims)
	return programs.with_temporary_folder(function(folder)
		copy_to(folder)
		local code, said = programs.run(building.bind({ "mistakes", number, folder .. "/lua/bind" }), { output = "text", stderr = "output" })
		if code ~= 0 then
			print("FAIL  " .. number .. ": " .. said)
			return 1
		end
		local by_whom, what = said:match("^(%S+) ([^\n]*)")
		-- A test looks whether each mistake has its place, which this one no longer has. That says nothing about it.
		programs.replace_file(folder .. "/lua/pdog_tests/bind/mistakes.lua", "")
		local by, why
		local function try(name, words, set)
			if by then return end
			local ended, text = programs.run(words, { working_directory = folder, environment_changes = set, timeout_seconds = SECONDS, output = "text", stderr = "output" })
			if ended ~= 0 then by, why = name, why_of(text) end
		end
		local function bind(name, words) try(name, building.bind(words, folder)) end
		if by_whom ~= "random" then
			-- What is kept holds for one lua/bind only.
			try("lua/bind/from_headers/write_bindings.lua", programs.create_luajit_command({ folder .. "/lua/bind/from_headers/write_bindings.lua" }))
			try("lua/pdog_tests/bind_test.lua", programs.create_luajit_command({ folder .. "/lua/pdog_tests/run.lua", "bind" }), { KEEP = "no" })
			bind("cases", { "cases", victims .. "/reuse.so" })
			bind("words", { "words" })
			for _, seed in ipairs({ "1", "2", "3", "4" }) do
				bind("attack", { "attack", victims .. "/reuse.so", seed, "20000" })
				bind("attack", { "attack", victims .. "/victim.so", seed, "20000" })
				bind("attack with gc", { "attack", victims .. "/reuse.so", seed, "200", "gc" })
			end
		end
		for seed = 1, tonumber(programs.find_environment_variable("COUNT")) or 200 do
			if by then break end
			local text = ("%d"):format(seed)
			try("random libraries, seed " .. text, programs.create_luajit_command({ root .. "/lua/pdog_tests/bind/one.lua", "random", text, text, folder }))
		end
		print(by and ("ok    %s: %s. Noticed by %s: %s"):format(number, what, by, why) or ("MISSED %s: %s"):format(number, what))
		return by and 0 or 1
	end)
end

programs.run_main_and_exit("plant.lua", function()
	if arg[1] == "one" then return plant(arg[2], arg[3]) end
	return programs.with_temporary_folder(function(folder)
		programs.run_or_fail(programs.create_luajit_command({ root .. "/lua/pdog_tests/bind/one.lua", "victims", folder }))
		local first, last = tonumber(arg[1]) or 1, tonumber(arg[2]) or tonumber(programs.run_or_fail(building.bind({ "mistakes" }), { output = "text" }))
		local jobs = {}
		for number = first, last do
			jobs[#jobs + 1] = { command = programs.create_luajit_command({ root .. "/lua/pdog_tests/bind/plant.lua", "one", ("%d"):format(number), folder }), options = { output = "text", stderr = "output" } }
		end
		local most = tonumber(programs.find_environment_variable("JOBS")) or math.floor((programs.count_available_processors() + 3) / 4)
		return programs.run_all(jobs, most, function(_, _, text) io.stdout:write(text) end) and 0 or 1
	end)
end)

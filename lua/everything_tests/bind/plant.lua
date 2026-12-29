-- Puts one mistake after the other into lua/bind/ (see mistakes.lua), in copies of the repository, and says which test notices it. Fails if one is missed. The
-- holes that the first version had have to be noticed by the random libraries. Only needed after a change to lua/bind/ or to its tests, in the development shell.
--
--   nix develop --command bin/luajit lua/everything_tests/bind/plant.lua [first] [last]
--
-- COUNT: how many random libraries, 200 without it. JOBS: how many mistakes at the same time, a quarter of the cores without it
local ROOT = arg[0]:match("^(.*)/lua/everything_tests/[^/]*/[^/]*$") or "."
local programs, building = dofile(ROOT .. "/lua/everything_tests/bind/building.lua")(ROOT, "lua/everything_tests/bind/plant.lua")
local root, files = programs.root, programs.files
local SECONDS = 60

-- A repository in which lua/, tools/ and what is kept of the claims can be changed, and all else is this one's
local function copy_to(folder)
	programs.make_dirs(folder .. "/data/c/kept")
	for _, name in ipairs({ "bin", "native" }) do assert(files.make_link(root .. "/" .. name, folder .. "/" .. name)) end
	for _, name in ipairs({ "lua", "tools" }) do programs.copy(root .. "/" .. name, folder .. "/" .. name) end
	for _, within in ipairs({ "/data/", "/data/c/" }) do
		for _, name in ipairs(programs.names(root .. within)) do
			if not files.kind(folder .. within .. name) then assert(files.make_link(root .. within .. name, folder .. within .. name)) end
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
	return programs.temporary(function(folder)
		copy_to(folder)
		local code, said = programs.run(building.bind({ "mistakes", number, folder .. "/lua/bind" }), { output = "text", said = "output" })
		if code ~= 0 then
			print("FAIL  " .. number .. ": " .. said)
			return 1
		end
		local by_whom, what = said:match("^(%S+) ([^\n]*)")
		-- A test looks whether each mistake has its place, which this one no longer has. That says nothing about it.
		programs.write(folder .. "/lua/everything_tests/bind/mistakes.lua", "")
		local by, why
		local function try(name, words, set)
			if by then return end
			local ended, text = programs.run(words, { at = folder, set = set, seconds = SECONDS, output = "text", said = "output" })
			if ended ~= 0 then by, why = name, why_of(text) end
		end
		local function bind(name, words) try(name, building.bind(words, folder)) end
		if by_whom ~= "random" then
			-- What is kept holds for one lua/bind only.
			try("tools/claims/keep.lua", programs.luajit({ folder .. "/tools/claims/keep.lua" }))
			try("lua/everything_tests/bind_test.lua", programs.luajit({ folder .. "/lua/everything_tests/run.lua", "bind" }), { KEEP = "no" })
			bind("cases", { "cases", victims .. "/reuse.so" })
			bind("words", { "words" })
			for _, seed in ipairs({ "1", "2", "3", "4" }) do
				bind("attack", { "attack", victims .. "/reuse.so", seed, "20000" })
				bind("attack", { "attack", victims .. "/victim.so", seed, "20000" })
				bind("attack with gc", { "attack", victims .. "/reuse.so", seed, "200", "gc" })
			end
		end
		for seed = 1, tonumber(programs.get("COUNT")) or 200 do
			if by then break end
			local text = ("%d"):format(seed)
			try("random libraries, seed " .. text, programs.luajit({ root .. "/lua/everything_tests/bind/one.lua", "random", text, text, folder }))
		end
		print(by and ("ok    %s: %s. Noticed by %s: %s"):format(number, what, by, why) or ("MISSED %s: %s"):format(number, what))
		return by and 0 or 1
	end)
end

programs.main("plant.lua", function()
	if arg[1] == "one" then return plant(arg[2], arg[3]) end
	return programs.temporary(function(folder)
		programs.must(programs.luajit({ root .. "/lua/everything_tests/bind/one.lua", "victims", folder }))
		local first, last = tonumber(arg[1]) or 1, tonumber(arg[2]) or tonumber(programs.must(building.bind({ "mistakes" }), { output = "text" }))
		local jobs = {}
		for number = first, last do
			jobs[#jobs + 1] = { words = programs.luajit({ root .. "/lua/everything_tests/bind/plant.lua", "one", ("%d"):format(number), folder }), how = { output = "text", said = "output" } }
		end
		local most = tonumber(programs.get("JOBS")) or math.floor((programs.processors() + 3) / 4)
		return programs.each(jobs, most, function(_, _, text) io.stdout:write(text) end) and 0 or 1
	end)
end)

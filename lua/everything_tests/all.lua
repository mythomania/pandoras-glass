-- Runs what lua/annotated_lua/all.lua leaves out as it is slow or needs a program of the development shell, in that shell:
--
--   nix develop --command bin/luajit lua/everything_tests/all.lua [name]...
--
-- That is each file of lua/everything_tests/by_hand/, and the longer tests of lua/bind (lua/everything_tests/bind/). With names, only those whose line has one of them in it, such as "store" or
-- "bind attack". Prints what each found once it is done, and fails if one did.
-- JOBS: how many run at the same time, a quarter of the cores without it. SEED and COUNT choose the random sequences and libraries for lua/bind, and how many.
local ROOT = arg[0]:match("^(.*)/lua/everything_tests/[^/]*$") or "."
local programs, building = dofile(ROOT .. "/lua/everything_tests/bind/building.lua")(ROOT, "lua/everything_tests/all.lua")
local root = programs.root
-- Files that take minutes, in parts that run at the same time: what the names of their tests contain. Each has to be in one.
local PARTS = { page = { "in_chromium", "in_firefox" } }

programs.main("all.lua", function()
	return programs.temporary(function(folder)
		local seed, count = tonumber(programs.get("SEED")) or 1, tonumber(programs.get("COUNT")) or 60
		local jobs, victims = {}, { "victims", folder }
		local function add(name, words)
			local is_wanted = #arg == 0
			for _, one in ipairs(arg) do is_wanted = is_wanted or name:find(one, 1, true) ~= nil end
			if is_wanted then jobs[#jobs + 1] = { name = name, words = words, how = { at = root, input = "", output = "text", said = "output" } } end
		end
		local function one(...) return programs.luajit({ root .. "/lua/everything_tests/bind/one.lua", ... }) end
		local function bind(name, ...) add("bind " .. name, building.bind({ ... })) end
		-- `parts` ranges of seeds, `each` in one
		local function seeds(parts, each, body)
			for part = 0, parts - 1 do
				local from, to = seed + math.floor(part * each), seed + math.floor((part + 1) * each) - 1
				if to >= from then body(("%d"):format(from), ("%d"):format(to)) end
			end
		end
		-- The longest first
		bind("words", "words")
		for _, name in ipairs(programs.names(root .. "/lua/everything_tests/by_hand", "_test%.lua$")) do
			local own = name:gsub("_test%.lua$", "")
			for _, part in ipairs(PARTS[own] or { "" }) do
				add(own .. (part ~= "" and " " .. part or ""), programs.luajit({ root .. "/lua/everything_tests/run.lua", "by_hand/" .. own, part ~= "" and part or nil }))
			end
		end
		for _, library in ipairs({ "box3d", "libc", "harfbuzz", "ffmpeg", "sqlite" }) do
			bind("fewer " .. library, "fewer", library)
			add("bind layouts " .. library, one("layouts", library))
		end
		seeds(6, count / 6, function(first, last) add(("bind attack %s to %s"):format(first, last), one("attack", folder, first, last)) end)
		seeds(10, count / 2, function(first, last) add(("bind random %s to %s"):format(first, last), one("random", first, last)) end)
		add("bind cases", one("cases", folder))
		local harfbuzz = ("%s/native/linux-%s/libharfbuzz.so"):format(root, programs.arch == "arm64" and "aarch64" or "x86_64")
		bind("guarded cases", "guarded", "cases", folder .. "/victim.so")
		bind("guarded attack", "guarded", "attack", folder .. "/victim.so", "1", "20000")
		bind("guarded tests", "guarded", "tests")
		bind("guarded false", "guarded", "false", harfbuzz, "4000")
		for _, own in ipairs({ "1", "2", "3" }) do bind("guarded random " .. own, "guarded", "random", harfbuzz, own, "20000") end
		add("bind any box3d", one("any", "box3d", "1", "8"))
		if #jobs == 0 then programs.fail("there is no such test") end
		for _, job in ipairs(jobs) do
			if job.name:find("^bind") then
				programs.must(one(unpack(victims)))
				break
			end
		end
		local most = tonumber(programs.get("JOBS")) or math.floor((programs.processors() + 3) / 4)
		return programs.each(jobs, most, function(job, code, text)
			text = text:gsub("\n+$", "")
			if code == 0 then print("ok    " .. job.name .. ": " .. text:match("[^\n]*$")) else print("FAIL  " .. job.name .. "\n" .. text) end
		end) and 0 or 1
	end)
end)

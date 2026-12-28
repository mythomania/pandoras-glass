-- Which folders the program keeps what is its own in, on Linux: those of the XDG Base Directory Specification (0.8), or what stands in for them in memory (files.own_places). With the C library alone, as a
-- start that only passes something on has to find the same ones.
--
--   own_places({ c, memory, files, getenv, name }) -> { place, choose, base }; files: linux.files'. name: of the program, or nil: it has no folders of its own
--     place(which) -> the Place of "state", "cache", "data" or "settings", the same each time, or nil and why. That of the state isn't begun yet
--     choose(path) -> the Place for a state folder that the person named. base(which): the folder that the system has for this of all programs
local libc = require("c.libc")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local own_places = require("files.own_places")
local path = require("path")

--: Which = OneOf("state", "cache", "data", "settings")
--: Options = { c = libc.Library, memory = memories.Memory, files = linux_files.M, getenv = Function({ String }, { Optional(String) }), name = Optional(String) }
--: Places = { place = Function({ Which }, { Optional(own_places.Place), Optional(String) }), choose = Function({ String }, { own_places.Place }), base = Function({ Which }, { String }) }

-- What the cache had is made again. Of the rest only the stores are written in place, but not their large contents. What was asked for is handed over once (everything.asked).
local BEGINS = { cache = function() return "nothing" end, data = function() return "link" end, state = function(name) return name == "asked" and "nothing" or name:find("%-contents/") and "link" or "copy" end } --: is(BEGINS, Map(String, own_places.Begins))

return function(o)
	--: is(o, Options)
	local c = o.c
	local function env(name)
		--: is(name, String)
		local v = o.getenv(name)
		return v ~= "" and v or nil
	end
	--: is_function(env, { String }, { Optional(String) })
	local function base(which)
		--: is(which, Which)
		local home = env("HOME") or "/"
		if which == "state" then return env("XDG_STATE_HOME") or path.join(home, ".local/state") end
		if which == "cache" then return env("XDG_CACHE_HOME") or path.join(home, ".cache") end
		if which == "data" then return env("XDG_DATA_HOME") or path.join(home, ".local/share") end
		return env("XDG_CONFIG_HOME") or path.join(home, ".config")
	end
	--: is_function(base, { Which }, { String })
	-- That of the session is the user's alone, says the specification. In /dev/shm everybody can create something, so the folder there counts only if it's one of this user that nobody else can open.
	-- Made only once the first one won't do.
	local function folder_in_memory(number, is_made)
		--: is(number, Number); is(is_made, Boolean)
		if number == 1 then return env("XDG_RUNTIME_DIR") or "" end
		if number > 2 then return nil end
		local shared, there = "/dev/shm/everything-" .. ("%d"):format(c.getuid()), c.new.stat(1)
		if is_made then c.mkdir(shared, 448) end -- 0700
		local mode = c.lstat(shared, there) and there:get_st_mode(0) or 0
		return mode == 16384 + 448 and there:get_st_uid(0) == c.getuid() and shared or "" -- S_IFDIR + 0700
	end
	--: is_function(folder_in_memory, { Number, Boolean }, { Optional(String) })
	local on_disk = o.files.on_disk()
	local choose = own_places.new({ files = on_disk, random = o.files.random, view = o.memory.view, in_memory = folder_in_memory })
	local chosen = {} --: is(chosen, Map(String, own_places.Place))
	local function place(which)
		--: is(which, Which)
		local name = o.name
		if not name then return nil, "this app has no directories of its own" end
		local at, begins, known = path.join(base(which), name), BEGINS[which], chosen[which]
		if known then return known end
		-- What can't be written to the settings file is kept with the state (everything.settings), so that one needs no stand-in.
		local own = begins and choose(at, begins) or own_places.here(on_disk, at)
		-- Several instances can have the same cache and data, and the libraries are looked for before it's known whether this one goes on to run.
		if which ~= "state" then own.begin() end
		chosen[which] = own
		return own
	end
	--: is_function(place, { Which }, { Optional(own_places.Place), Optional(String) })
	local out = { place = place, base = base, choose = function(at) return choose(at, assert(BEGINS.state)) end } --: is(out, Places)
	return out
end

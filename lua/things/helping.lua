-- What the process does that helps others with a store: the work that takes long, and that nobody should have to wait for. It sorts,
-- puts words into the index, and waits for the disk. linux.stores starts it, with lua/things/helping_start.lua.
--
--   helping.serve({ library, memory, path, random, clock, now_ms, wait }): returns when nobody needs it any more
--     wait(ms) -> what was said meanwhile, "" for nothing, or nil once nobody is there; ms: at most so long, -1 for any time
--     say(text): tells the other side
--   It's told "t" when there may be something to do, and "s" when all that was written until now has to be on the disk. It says "s" when
--   it is, and "t" when something is sorted that wasn't, as somebody may be waiting for that.
--   It does nothing that couldn't be ended at any time, and nothing that another helper can't do at the same time.
local c_rows = require("c.rows")
local kept_things = require("things.kept")
local memories = require("bind.memory")

local M = {}

-- From so many pages of 4 KB in it on, the log is brought into the file.
local PAGES = 1000
-- While there is much to do, at least so often (ms).
local STORE_MS = 1000
-- How long it waits before it tries again what another process was in the way of, and how long it rests at least.
local AGAIN_MS, REST_MS = 50, 1

--: Options = { library = c_rows.Library, memory = memories.Memory, path = String, random = Function({ Number }, { String }), clock = Function({}, { Number }),
--:     now_ms = Function({}, { Number }), wait = Function({ Number }, { Optional(String) }), say = Function({ String }, {}) }

function M.serve(options)
	--: is(options, Options)
	local opened, why = kept_things.open({ library = options.library, memory = options.memory, path = options.path, random = options.random, clock = options.clock,
		is_helped = true })
	if not opened then error(why, 0) end
	local kept, now_ms = opened, options.now_ms
	local more, settling, stored = true, 0, now_ms()
	local function store_log()
		local pages, is_stored = kept:store_log()
		stored = now_ms()
		-- Whoever writes next begins the log anew, and waits for the disk then. So it's this process.
		return pages < PAGES or not is_stored or kept:settle()
	end
	--: is_function(store_log, {}, { Boolean })
	while true do
		local from, is_locked = now_ms(), false
		--: is(is_locked, Boolean)
		if settling > 0 then
			-- What the log has goes into the file while others go on writing. Then little is left for what keeps them from it.
			kept:store_log()
			local asked = settling
			if kept:settle() then
				settling = 0
				options.say(("s"):rep(asked))
			else
				is_locked = true
			end
		elseif more then
			if now_ms() - stored > STORE_MS then store_log() end
			local unmade = #kept:unsorted()
			more, is_locked = kept:tidy()
			-- Only so that nobody waits longer than needed: who needs it asks again anyway.
			if #kept:unsorted() < unmade then options.say("t") end
		else
			is_locked = not store_log()
		end
		-- It rests as long as it worked, so others who want to write get their turn.
		local ms = is_locked and AGAIN_MS or (more or settling > 0) and math.max(REST_MS, math.ceil(now_ms() - from)) or -1
		local said = options.wait(ms)
		if not said then break end
		for _ in said:gmatch("s") do settling = settling + 1 end
		if said:find("t", 1, true) then more = true end
	end
	kept:close()
end

return M

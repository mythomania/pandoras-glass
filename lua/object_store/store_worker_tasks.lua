-- What the process does that helps others with a store: the work that takes long, and that nobody should have to wait for. It sorts,
-- files what things say, brings in large contents, and waits for the disk. object_store.open_store starts it, with lua/object_store/store_worker_start.lua.
--
--   helping.serve({ library, memory, path, contents, random, clock, now_ms, wait, say }): returns when nobody needs it any more
--     contents: object_store.blob_files
--     wait(ms) -> what was said meanwhile, a list of messages (object_store.length_prefixed_messages), or nil once nobody is there; ms: at most so long, -1 for any time
--     say(text): tells the other side
--   It does nothing that couldn't be ended at any time, and nothing that another helper can't do at the same time.
local c_sqlite = require("c.sqlite")
local contents_of_stores = require("object_store.blob_files")
local kept_things = require("object_store.store_database")
local memories = require("bind.memory")

local M = {}

-- From so many pages of 4 KB in it on, the log is brought into the file.
local PAGES = 1000
-- While there is much to do, at least so often (ms).
local STORE_MS = 1000
-- How long it waits before it tries again what another process was in the way of, and how long it rests at least.
local AGAIN_MS, REST_MS = 50, 1
-- For how long it goes on with a content before it looks what else there is.
local TAKING_MS = 20

--: Options = { library = c_sqlite.Library, memory = memories.Memory, path = String, contents = contents_of_stores.Contents, random_bytes = Function({ Number }, { String }), clock = Function({}, { Number }),
--:     now_ms = Function({}, { Number }), wait = Function({ Number }, { Optional(List(String)) }), say = Function({ String }, {}) }

function M.serve(options)
	--: is(options, Options)
	--: returns()
	local opened, why = kept_things.open({ library = options.library, memory = options.memory, path = options.path, random_bytes = options.random_bytes, clock = options.clock,
		now_ms = options.now_ms, is_helped = true })
	if not opened then error(why or "", 0) end
	local kept, now_ms = opened, options.now_ms
	local more, settling, stored, erasing = true, 0, now_ms(), true
	local taking = {}
	--: is(taking, List(contents_of_stores.Step))
	-- What programs left that ended while they brought something in. Once is enough.
	local sweep = options.contents:sweeping(kept)
	--: is(sweep, Optional(Function({}, { Boolean })))
	local function take()
		local step, from = taking[1], now_ms()
		if not step then return end
		repeat
			local is_done, hashed, size, reason = step()
			if is_done then
				table.remove(taking, 1)
				options.say(hashed and ("c%s%d"):format(hashed, size or 0) or "x" .. (reason or ""))
				return
			end
		until now_ms() - from >= TAKING_MS
	end
	local function store_log()
		--: returns(Boolean)
		local pages, is_stored = kept:store_log()
		stored = now_ms()
		-- Whoever writes next begins the log anew, and waits for the disk then. So it's this process.
		return pages < PAGES or not is_stored or kept:settle()
	end
	while true do
		take()
		local from, is_locked = now_ms(), false
		--: is(is_locked, Boolean)
		if settling > 0 then
			-- What the log has goes into the file while others go on writing. Then little is left for what keeps them from it.
			kept:store_log()
			local asked = settling
			if kept:settle() then
				settling = 0
				for _ = 1, asked do options.say("s") end
			else
				is_locked = true
			end
		elseif erasing then
			erasing, is_locked = kept:finish_erasing(function(named, time) options.contents:erase(named, time) end)
		elseif more then
			if now_ms() - stored > STORE_MS then store_log() end
			local unmade = #kept:unsorted()
			more, is_locked = kept:tidy()
			-- Only so that nobody waits longer than needed: who needs it asks again anyway.
			if #kept:unsorted() < unmade then options.say("t") end
		elseif sweep and not taking[1] then
			if not sweep() then sweep = nil end
		else
			is_locked = not store_log()
		end
		-- It rests as long as it worked, so others who want to write get their turn.
		local ms = is_locked and AGAIN_MS or (more or settling > 0 or erasing or sweep) and math.max(REST_MS, math.ceil(now_ms() - from)) or taking[1] and 0 or -1
		local said = options.wait(ms)
		if not said then break end
		for _, message in ipairs(said) do
			local kind = message:sub(1, 1)
			if kind == "s" then settling = settling + 1 end
			if kind == "t" then more, erasing = true, true end
			if kind == "c" then
				local name, path = message:match("^c([^%z]*)%z?(.*)$")
				if name then taking[#taking + 1] = options.contents:taking(name, path ~= "" and path or nil) end
			end
		end
	end
	kept:close()
end

return M

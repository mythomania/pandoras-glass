-- The inside of the process that helps with a store (things.helping). things.keepers is the other side.
--
--   companion({ sys, library, path }): returns when the process that started it is gone, or needs it no more; sys: companions.lua's Inside
local c_sqlite = require("c.sqlite")
local companions = require("companions")
local contents = require("things.contents")
local helping = require("things.helping")
local messages = require("things.messages")
local streams = require("net.streams")

--: Options = { sys = companions.Inside, library = c_sqlite.Library, path = String }

return function(opts)
	--: is(opts, Options)
	local sys = opts.sys
	local heard, read, is_gone = {}, messages.reader(), false
	--: is(heard, List(String))
	local link = streams.link(sys.parent, { got = function(data) for _, message in ipairs(read(data)) do heard[#heard + 1] = message end end, ended = function() is_gone = true end })
	local function random() error("nothing is made here", 0) end
	--: is_function(random, { Number }, { String })
	local ok, why = attempt(function()
		helping.serve({ library = opts.library, memory = sys.memory, path = opts.path, now_ms = sys.now_ms, clock = sys.unix_time, random = random,
		contents = contents.open({ files = sys.files, memory = sys.memory, directory = opts.path .. "-contents", random = random, clock = sys.unix_time }),
		wait = function(ms)
			if not is_gone and #heard == 0 then sys.wait(ms) end
			if is_gone then return nil end
			local said = heard
			heard = {}
			return said
		end, say = function(text) link:send(messages.framed(text)) end })
		return true
	end)
	-- Whoever is there says it: nobody hears this process.
	if not ok and not is_gone then
		link:send(messages.framed("e" .. (why or "")))
		while link:waiting() > 0 and not is_gone do sys.wait(-1) end
	end
end

-- The entry point of the indexing process (finding.filing). finding.indexes is the program's side.
--
--   filing_companion({ sys, library, is_only_read, keeping }): returns when the parent process is gone or no longer needs it; sys: companions.lua's Inside. keeping: filing.serve's
local c_rows = require("c.rows")
local companions = require("companions")
local filing = require("finding.filing")
local streams = require("net.streams")
local telling = require("finding.telling")

--: Options = { keeping = Optional(Function({ filing.Ask, Function({ List(String) }, {}) }, { filing.Keeping })), sys = companions.Inside, library = c_rows.Library, is_only_read = Boolean }

return function(opts)
	--: is(opts, Options)
	local sys = opts.sys
	local heard, read, is_gone = {}, telling.reader(), false
	--: is(heard, List(String))
	local link = streams.link(sys.parent, { got = function(data) for _, message in ipairs(read(data)) do heard[#heard + 1] = message end end, ended = function() is_gone = true end })
	if not opts.is_only_read then sys.take_low_priority() end
	filing.serve({ keeping = opts.keeping, wake = sys.wake, is_only_read = opts.is_only_read, library = opts.library, memory = sys.memory, now_ms = sys.now_ms, wait = function(ms)
		local until_ms = sys.now_ms() + ms
		-- An incomplete question isn't returned, so keep reading.
		while #heard == 0 and not is_gone do
			local left = ms < 0 and -1 or math.ceil(until_ms - sys.now_ms())
			if ms >= 0 and left <= 0 then break end
			sys.wait(left)
		end
		if is_gone then return nil end
		local said = heard
		heard = {}
		return said
	end, say = function(text) link:send(telling.packed({ text })) end, remove = function(path)
		for _, behind in ipairs({ "", "-wal", "-shm" }) do sys.files.remove(path .. behind) end
	end })
end

-- Saves files for files.saving, in a process of its own, as waiting for a disk can take a second and more.
--
--   saving_companion(sys): returns when the program is gone or has nothing left to save; sys: companions.lua's Inside
--
-- Each message is a list of texts for files.saving_work. They're carried out in order, and each is answered with a list of one text: "", or what went wrong.
local companions = require("companions")
local streams = require("net.streams")
local telling = require("finding.telling")
local work = require("files.saving_work")

return function(sys)
	--: is(sys, companions.WorkerContext)
	local perform, read, is_gone = work(sys.files, sys.memory), telling.reader(), false
	local link = nil --: is(link, Optional(streams.Link))
	link = streams.link(sys.parent, { on_data = function(data)
		for _, message in ipairs(read(data)) do
			local why = perform(telling.unpacked(message))
			if link then link:send(telling.packed({ telling.packed({ why }) })) end
		end
	end, on_ended = function() is_gone = true end })
	while not is_gone do sys.wait(-1) end
end

-- The inside of the process that waits for a disk instead of the program (files.disks): does one thing after the other until the program is gone. If that happens while it does
-- something, what is half done is a file that hasn't got its name yet.
--
--   companion(sys): companions.lua's Inside
local apart_values = require("apart.values")
local companions = require("companions")
local disk_work = require("files.disk_work")
local streams = require("net.streams")

return function(sys)
	--: is(sys, companions.Inside)
	local read, is_gone = apart_values.reader(), false
	local work = disk_work.work(sys.files, sys.memory, sys.random)
	local link = nil
	--: is(link, Optional(streams.Link))
	link = streams.link(sys.parent, { got = function(data)
		local messages, own = read(data), link
		if not messages or not own then
			is_gone = true
			return
		end
		for _, message in ipairs(messages) do
			local list, why = nil, nil
			--: is(list, Optional(List(apart_values.Value))); is(why, Optional(String))
			local ok, trouble = attempt(function()
				list, why = work(message.name, message.values)
				return true
			end)
			if not ok then list, why = nil, trouble end
			local answer = { word = list and "done" or "failed", id = message.id, name = "", values = list or { why or "it can't be done" } }
			--: is(answer, apart_values.Message)
			own:send(apart_values.write(answer))
		end
	end, ended = function() is_gone = true end })
	while not is_gone do sys.wait(-1) end
end

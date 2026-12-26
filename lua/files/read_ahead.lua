-- Reading many small files one after the other without waiting for each: while one is processed, the next ones are being read.
--
--   read_ahead.of(list) -> read(i, told) -> a Running: reads the file at that index, for whoever reads most of them in this order. The reads of those after it begin as well, up to AHEAD files and BYTES, but
--     not those of files larger than SMALL. What was read ahead is given once; what is never asked for is dropped together with the function
local files = require("files.file")
local results = require("results")

local M = {}

--: local Told = results.Told(results.Content(String))
-- told: who waits for it. got: if nobody has asked yet.
--: Reading = { told = Optional(Told), got = Optional(results.Result(results.Content(String))) }

local AHEAD, BYTES, SMALL = 64, 2 ^ 20, 2 ^ 17

function M.of(list)
	--: is(list, List(files.File))
	local reading, last = {}, 0 --: is(reading, Map(Number, Reading))
	local function begin(i, file)
		--: is(i, Number); is(file, files.File)
		local own = { told = nil, got = nil } --: is(own, Reading)
		reading[i], last = own, math.max(last, i)
		file.read(function(result)
			local told = own.told
			own.told = nil
			if told then told(result) else own.got = result end
		end)
	end
	--: is_function(begin, { Number, files.File }, {})
	local function ahead(from)
		--: is(from, Number)
		-- Only once half of them are used up, so that many are asked for together.
		if last - from > AHEAD / 2 then return end
		local bytes = 0
		for i = from + 1, math.min(from + AHEAD, #list) do
			local file = list[i]
			local size = file and file.size_bytes
			if file and size and size <= SMALL then
				bytes = bytes + size
				if bytes > BYTES then return end
				if i > last then begin(i, file) end
			end
		end
	end
	--: is_function(ahead, { Number }, {})
	return function(i, told)
		--: is(i, Number); is(told, Told)
		local file = list[i] or error("no file " .. i)
		local own = reading[i]
		reading[i] = nil
		ahead(i)
		if not own then return file.read(told) end
		local got = own.got
		if got then
			told(got)
			return { stop = function() end }
		end
		own.told = told
		return { stop = function()
			if own.told ~= told then return end
			own.told = nil
			told({ is = "stopped" })
		end }
	end
end
--: is_function(M.of, { List(files.File) }, { Function({ Number, Told }, { results.Running }) })

return M

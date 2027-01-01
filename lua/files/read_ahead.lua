-- Reads many small files in order without waiting for each: while one is processed, the next ones are being read.
local files = require("files.file")
local results = require("results")

local M = {}

--: local Told = results.ResultCallback(results.Content(String))
-- callback: Of whoever waits for the result. nil if nobody has asked for it yet.
-- result: Set if the file was read before somebody asked for it.
--: ReadAhead = { callback = Optional(Told), result = Optional(results.Result(results.Content(String))) }

-- How many files and bytes are read in advance. Files that are larger than MAX_FILE_BYTES aren't.
local MAX_FILES_AHEAD, MAX_BYTES_AHEAD, MAX_FILE_BYTES = 64, 2 ^ 20, 2 ^ 17

-- Returns a function that reads the file at an index and starts to read the files after it. Most of the files should be read in the order
-- of the list. Each result that was read in advance is returned once. Those that are never requested are released together with the
-- function.
function M.create_read_ahead_reader(file_list)
	--: is(file_list, List(files.File))
	--: returns(Function({ Number, Told }, { results.Operation }))
	local read_by_index, last_started_index = {}, 0 --: is(read_by_index, Map(Number, ReadAhead))
	local function start_read(index, file)
		--: is(index, Number); is(file, files.File)
		--: returns()
		local started_read = { callback = nil, result = nil } --: is(started_read, ReadAhead)
		read_by_index[index], last_started_index = started_read, math.max(last_started_index, index)
		file.read(function(result)
			local callback = started_read.callback
			started_read.callback = nil
			if callback then callback(result) else started_read.result = result end
		end)
	end
	local function start_next_reads(current_index)
		--: is(current_index, Number)
		--: returns()
		-- Wait until half of them are used, so that many are requested together.
		if last_started_index - current_index > MAX_FILES_AHEAD / 2 then return end
		local total_bytes = 0
		for index = current_index + 1, math.min(current_index + MAX_FILES_AHEAD, #file_list) do
			local file = file_list[index]
			local size_bytes = file and file.size_bytes
			if file and size_bytes and size_bytes <= MAX_FILE_BYTES then
				total_bytes = total_bytes + size_bytes
				if total_bytes > MAX_BYTES_AHEAD then return end
				if index > last_started_index then start_read(index, file) end
			end
		end
	end
	return function(index, callback)
		--: is(index, Number); is(callback, Told)
		local file = file_list[index] or error("no file " .. index)
		local started_read = read_by_index[index]
		read_by_index[index] = nil
		start_next_reads(index)
		if not started_read then return file.read(callback) end
		local result = started_read.result
		if result then
			callback(result)
			return { cancel = function() end }
		end
		started_read.callback = callback
		return { cancel = function()
			if started_read.callback ~= callback then return end
			started_read.callback = nil
			callback({ discriminator = "stopped" })
		end }
	end
end

return M

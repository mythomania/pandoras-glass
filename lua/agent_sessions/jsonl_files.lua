-- Files with one line for each thing that happened, which another program can be writing: those of Claude Code and Codex.
--
--   Source: folder, name: where the file is
--   lines.before(source, end_byte, told): the whole lines that end at this byte or before, the last first, as many as are had in one go. end_byte: nil: the end of the file. More: what
--     to ask with for those before, or nil if there are none. A line that isn't finished isn't there
--   lines.beginning(source, count_bytes, told): the first whole lines
--   lines.each(source, take, told): take(line) for all of them, the last first
--   lines.follow(folder_changes, source, follower): the lines that are added from now on. folder_changes: the folder's subscribe_to_changes
--
-- A File can't be read any more once it has changed (files.file). These files only grow, so the file is looked up again each time, and the places in it stay right.
local folders = require("folders.folder")
local results = require("results")

local M = {}

--: local Running = results.Operation
--: Source = { folder = folders.Folder, name = String }
--: Line = { text = String, from_byte = Number }
--: Lines = { lines = List(Line), more = Optional(Number) }

local PIECE = 262144
-- How often it's tried when it's written to just while it's read.
local TRIES = 5

local function find(steps, source, told, next_)
	--: is(steps, results.OperationSequence)
	--: is(source, Source)
	--: is(told, results.ResultCallback(T))
	--: is(next_, Function({ folders.FileEntry, Number }, {}))
	--: returns()
	steps.set_current_operation(folders.get_entry_by_name(source.folder, source.name, function(result)
		if result.discriminator ~= "done" then return told(result) end
		local entry = result.value
		if entry.discriminator ~= "file" then return told(results.failed(source.name .. " isn't a file")) end
		next_(entry, entry.file.size_bytes or 0)
	end))
end

-- range(size) -> from which byte and how many. next(bytes, from, size)
local function read(steps, source, range, told, next_)
	--: is(steps, results.OperationSequence)
	--: is(source, Source)
	--: is(range, Function({ Number }, { Number, Number }))
	--: is(told, results.ResultCallback(T))
	--: is(next_, Function({ String, Number, Number }, {}))
	--: returns()
	local function try(left)
		--: is(left, Number)
		--: returns()
		find(steps, source, told, function(entry, size)
			local from, count = range(size)
			if count <= 0 then return next_("", from, size) end
			steps.set_current_operation(entry.file.read_part({ from_byte = from, count_bytes = count }, function(result)
				if result.discriminator == "done" then return next_(result.value, from, size) end
				if left <= 1 or result.discriminator == "stopped" then return told(result) end
				try(left - 1)
			end))
		end)
	end
	try(TRIES)
end

-- The whole lines of `text`, which begins at from_byte with a new line.
local function cut(text, from_byte)
	--: is(text, String)
	--: is(from_byte, Number)
	--: returns(List(Line), Number)
	local all, at = {}, 1
	--: is(all, List(Line))
	while true do
		local stop = text:find("\n", at, true)
		if not stop then return all, at end
		if stop > at then all[#all + 1] = { text = text:sub(at, stop - 1), from_byte = from_byte + at - 1 } end
		at = stop + 1
	end
end

function M.read_lines_before(source, end_byte, told)
	--: is(source, Source)
	--: is(end_byte, Optional(Number))
	--: is(told, results.ResultCallback(Lines))
	--: returns(Running)
	local steps, kept = results.create_operation_sequence(), ""
	local function go(stop)
		--: is(stop, Optional(Number))
		--: returns()
		read(steps, source, function(size)
			local last = math.min(stop or size, size)
			local from = math.max(0, last - PIECE)
			return from, last - from
		end, told, function(bytes, from)
			local text = bytes .. kept
			-- What begins in the middle of a line, unless it's the beginning of the file.
			local start = from == 0 and 1 or (text:find("\n", 1, true) or #text) + 1
			local found, reverse = cut(text:sub(start), from + start - 1), {}
			--: is(reverse, List(Line))
			if #found == 0 and from > 0 then
				kept = text
				return go(from)
			end
			for i = #found, 1, -1 do reverse[#reverse + 1] = found[i] end
			local more = nil --: is(more, Optional(Number))
			if from > 0 then more = from + start - 1 end
			local lines = { lines = reverse, more = more } --: is(lines, Lines)
			told(results.success(lines))
		end)
	end
	go(end_byte)
	return steps.operation
end

function M.beginning(source, count_bytes, told)
	--: is(source, Source)
	--: is(count_bytes, Number)
	--: is(told, results.ResultCallback(List(Line)))
	--: returns(Running)
	local steps = results.create_operation_sequence()
	read(steps, source, function(size) return 0, math.min(size, count_bytes) end, told, function(bytes)
		local found = cut(bytes, 0)
		told(results.success(found))
	end)
	return steps.operation
end

function M.for_each_line_reversed(source, take, told)
	--: is(source, Source)
	--: is(take, Function({ String }, {}))
	--: is(told, results.ResultCallback(results.NoValue))
	--: returns(Running)
	local steps = results.create_operation_sequence()
	local function go(end_byte)
		--: is(end_byte, Optional(Number))
		--: returns()
		steps.set_current_operation(M.read_lines_before(source, end_byte, function(result)
			if result.discriminator ~= "done" then return told(result) end
			for _, line in ipairs(result.value.lines) do take(line.text) end
			local more = result.value.more
			if more then go(more) else told(results.success_without_value) end
		end))
	end
	go(nil)
	return steps.operation
end

function M.follow(folder_changes, source, follower)
	--: is(folder_changes, Function({ results.EventListener(String) }, { Running }))
	--: is(source, Source)
	--: is(follower, results.EventListener(Line))
	--: returns(Running)
	local steps, own, is_over, at, piece, is_looking, is_wanted, is_another = results.create_operation_sequence(), results.create_order_enforcing_listener(follower), false, nil, PIECE, false, false, false
	--: is(at, Optional(Number))
	local look
	local function trouble(result)
		--: is(result, results.Result(results.NoValue))
		is_looking = false
		if is_over or result.discriminator == "done" then return end
		-- The next change looks again.
		own.on_interrupted(results.error_message_from_result(result))
	end
	--: is(trouble, results.ResultCallback(results.NoValue))
	function look()
		--: returns()
		if is_over then return end
		if is_looking then
			is_wanted = true
			return
		end
		is_looking = true
		read(steps, source, function(size)
			local from = at
			-- One that is smaller than before is another file.
			if not from or from > size then
				if from then own.on_interrupted("the file was replaced") end
				is_another, at = from ~= nil, nil
				return math.max(0, size - PIECE), math.min(size, PIECE)
			end
			return from, math.min(size - from, piece)
		end, trouble, function(bytes, from, size)
			if is_over then return end
			local found, rest = cut(bytes, from)
			local is_first = not at
			at = from + rest - 1
			own.on_started({ can_have_missed_events = is_another })
			is_another = false
			for _, line in ipairs(is_first and {} or found) do if not is_over then own.on_event(line) end end
			-- A line that is longer than what was read.
			piece = rest == 1 and #bytes >= piece and piece * 2 or PIECE
			is_looking = false
			if is_wanted or from + #bytes < size then
				is_wanted = false
				look()
			end
		end)
	end
	local changes = folder_changes({ on_started = function() look() end, on_interrupted = function(why) if not is_over then own.on_interrupted(why) end end, on_event = function(name)
		if name == source.name then look() end
	end })
	return { cancel = function()
		is_over = true
		changes.cancel()
		steps.operation.cancel()
	end }
end

return M

-- A file: content with metadata and properties. It has no name or location, because one file can have several or none. What holds files is in lua/files/collection.lua and
-- lua/folders/folder.lua, and what is inside a file in lua/files/container_formats.lua. docs/interfaces.md, "Files", has the reasons.
--
--   File: a snapshot, which later events don't change
--     is_same_as(other): the same file, possibly at another time or found through another path. Only true if that's known; most servers don't say that two names are one file
--     size_bytes: nil if it's only known after reading everything. For a file in an archive it's what the archive claims, and reading fails if that's wrong
--     changed_at_unix_seconds: nil if unknown. is_program: whether it's executable; nil if the storage has no such flag
--     version: changes with the content or any metadata, such as a server's ETag. nil: only size and time are available
--     unpacks_before_bytes: nil: any part can be read directly. Otherwise reading a part first unpacks everything before it, and at least this many bytes for the first part. Reading
--       at or after the previous end continues from there
--     loses_if_changed: what any change of the content destroys, such as a signature, including those of files that contain this one
--     read(told): the whole content. Fails above file.MOST_AT_ONCE
--     read_part(range, told): returns fewer bytes only at the end of the file. Fails if the file was changed by others since this snapshot, so that all parts belong together
--     replace(content, told): returns the new File, which is the same file. Fails if the file was changed by others. An already replaced File can't be replaced again; use the new one
--     replace_in_pieces(coming, told), set_is_program(whether, told): likewise. coming.size_bytes: the size, or nil if unknown, which fails if is_size_needed_first is true. A wrong
--       size fails at the end
--     set_changed_at(unix_seconds, told): likewise; what changed_at_unix_seconds is from then on, for a copy that keeps the time of its original
--     delete_everywhere(told): deletes the file at all of its places. nil if they aren't all known
--     Properties: tags and other metadata, as in search.property. list_properties(told)
--       set_property(property, told): replaces all properties of that name. add_another_property(property, told): keeps them; done if it already exists, and fails if the storage allows
--         a name only once. remove_property(property, told): removes exactly this one; done if it doesn't exist. This File remains usable
--   Writing: write(piece, told): sequential; wait for each result. finish(told): only this makes the file visible, and only if nothing prevents it by then. give_up(told): discards
--     everything. After any result but "done", only give_up may be called
--   A failed or unclear change leaves the file either as it was or completely changed.
--
-- For any file:
--   file.read_in_pieces(file, piece_bytes, take, told): calls take(piece, told) for each piece, waiting for the result; a Writing's write fits. The Running has progress
--   file.write_content(from, begin, told): copies the content of `from` into the Writing that begin(told) returns
-- For implementations:
--   file.write_whole(begin, content, piece_bytes, told)
--   file.read_whole(file, told): implements `read` with read_part
--   file.find_size(file, told): size_bytes, or else reads everything to find it
--   file.problem_of_size(bytes) -> why this is too much to read at once, or nil
local property = require("search.property")
local results = require("results")

local M = {}

M.MOST_AT_ONCE = 2 ^ 28
-- The piece size for copying.
M.PIECE = 8 * 2 ^ 20

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: ExpectedContentSize = { size_bytes = Optional(Number) }
--: Range = { from_byte = Number, count_bytes = Number }
--: Writing = results.ContentWriter(File)
--: File = { is_same_as = Function({ File }, { Boolean }), size_bytes = Optional(Number), changed_at_unix_seconds = Optional(Number), version = Optional(String), is_program = Optional(Boolean), unpacks_before_bytes = Optional(Number), data_losses_on_change = List(results.DataLoss), read = results.ImmutableResult(Function({ results.ResultCallback(results.Content(String)) }, { Running })), read_part = results.ReadOnly(Function({ Range, results.ResultCallback(results.Content(String)) }, { Running })), replace = Optional(results.Idempotent(results.Destructive(Function({ results.Content(String), results.ResultCallback(File) }, { Running })))), replace_in_pieces = Optional(Function({ ExpectedContentSize, results.ResultCallback(Writing) }, { Running })), is_size_needed_first = Optional(Boolean), set_is_program = Optional(results.Idempotent(Function({ Boolean, results.ResultCallback(File) }, { Running }))), set_changed_at = Optional(results.Idempotent(Function({ Number, results.ResultCallback(File) }, { Running }))), delete_everywhere = Optional(results.Idempotent(results.Destructive(Function({ results.ResultCallback(Nothing) }, { Running })))), list_properties = Optional(results.ReadOnly(Function({ results.ResultCallback(List(property.Property)) }, { Running }))), set_property = Optional(results.Idempotent(Function({ property.Property, results.ResultCallback(Nothing) }, { Running }))), add_another_property = Optional(results.Idempotent(Function({ property.Property, results.ResultCallback(Nothing) }, { Running }))), remove_property = Optional(results.Idempotent(results.Destructive(Function({ property.Property, results.ResultCallback(Nothing) }, { Running })))) }

function M.problem_of_size(bytes)
	--: is(bytes, Number)
	--: returns(Optional(String))
	if bytes > M.MOST_AT_ONCE then return ("it's too large to load at once (%.0f bytes)"):format(bytes) end
	return nil
end

local function finish(steps, writing, told)
	--: is(steps, results.OperationSequenceWithProgress)
	--: is(writing, results.ContentWriter(T))
	--: is(told, results.ResultCallback(T))
	--: returns()
	steps.set_current_operation(writing.finish(function(result)
		if result.discriminator == "done" then return told(result) end
		writing.cancel(function() told(result) end)
	end))
end

function M.write_whole(begin, content, piece_bytes, told)
	--: is(begin, Function({ results.ResultCallback(results.ContentWriter(T)) }, { Running }))
	--: is(content, String)
	--: is(piece_bytes, Number)
	--: is(told, results.ResultCallback(T))
	--: returns(Running)
	local steps = results.create_operation_sequence_with_progress()
	steps.set_current_operation(begin(function(begun)
		--: is(begun, results.Result(results.ContentWriter(T)))
		if begun.discriminator ~= "done" then return told(begun) end
		local writing, at = begun.value, 0
		local function go_on()
			--: returns()
			if steps.is_canceled() then
				writing.cancel(function() told({ discriminator = "stopped" }) end)
				return
			end
			if at >= #content then return finish(steps, writing, told) end
			steps.set_current_operation(writing.write(content:sub(at + 1, at + piece_bytes), function(result)
				if result.discriminator ~= "done" then return writing.cancel(function() told(result) end) end
				at = math.min(at + piece_bytes, #content)
				steps.report_progress({ completed_count = at, total_count = #content, unit = "bytes" })
				go_on()
			end))
		end
		go_on()
	end))
	return steps.operation
end

function M.read_in_pieces(file, piece_bytes, take, told)
	--: is(file, File)
	--: is(piece_bytes, Number)
	--: is(take, Function({ String, results.ResultCallback(Nothing) }, { Running }))
	--: is(told, results.ResultCallback(Nothing))
	--: returns(Running)
	local steps, at, size = results.create_operation_sequence_with_progress(), 0, file.size_bytes
	local function go_on()
		--: returns()
		if steps.is_canceled() then return told({ discriminator = "stopped" }) end
		steps.set_current_operation(file.read_part({ from_byte = at, count_bytes = piece_bytes }, function(part)
			if part.discriminator ~= "done" then return told(part) end
			local piece = part.value
			if piece == "" then
				if size and at < size then return told(results.failed("the file is shorter than expected")) end
				return told(results.success_without_value)
			end
			steps.set_current_operation(take(piece, function(taken)
				if taken.discriminator ~= "done" then return told(taken) end
				at = at + #piece
				steps.report_progress({ completed_count = at, total_count = size, unit = "bytes" })
				if size and at >= size then return told(results.success_without_value) end
				go_on()
			end))
		end))
	end
	go_on()
	return steps.operation
end

function M.read_whole(file, told)
	--: is(file, File)
	--: is(told, results.ResultCallback(String))
	--: returns(Running)
	local steps, pieces, count = results.create_operation_sequence_with_progress(), {}, 0
	--: is(pieces, List(String))
	local function go_on()
		--: returns()
		steps.set_current_operation(file.read_part({ from_byte = count, count_bytes = M.PIECE }, function(part)
			if part.discriminator ~= "done" then return told(part) end
			local piece = part.value
			pieces[#pieces + 1] = piece
			count = count + #piece
			local why = M.problem_of_size(count)
			if why then return told(results.failed(why)) end
			steps.report_progress({ completed_count = count, total_count = file.size_bytes, unit = "bytes" })
			if #piece < M.PIECE then return told(results.success(table.concat(pieces))) end
			if steps.is_canceled() then return told({ discriminator = "stopped" }) end
			go_on()
		end))
	end
	go_on()
	return steps.operation
end

function M.find_size(file, told)
	--: is(file, File)
	--: is(told, results.ResultCallback(Number))
	--: returns(Running)
	local steps, count, size = results.create_operation_sequence(), 0, file.size_bytes
	local function go_on()
		--: returns()
		steps.set_current_operation(file.read_part({ from_byte = count, count_bytes = size and 1 or M.PIECE }, function(part)
			if part.discriminator ~= "done" then return told(part) end
			if size then return told(results.success(size)) end
			count = count + #part.value
			if #part.value < M.PIECE then return told(results.success(count)) end
			if steps.is_canceled() then return told({ discriminator = "stopped" }) end
			go_on()
		end))
	end
	go_on()
	return steps.operation
end

function M.write_content(from, begin, told)
	--: is(from, File)
	--: is(begin, Function({ results.ResultCallback(results.ContentWriter(T)) }, { Running }))
	--: is(told, results.ResultCallback(T))
	--: returns(Running)
	local steps = results.create_operation_sequence_with_progress()
	steps.set_current_operation(begin(function(begun)
		--: is(begun, results.Result(results.ContentWriter(T)))
		if begun.discriminator ~= "done" then return told(begun) end
		local writing = begun.value
		local reading = M.read_in_pieces(from, M.PIECE, writing.write, function(result)
			if result.discriminator == "done" then return finish(steps, writing, told) end
			writing.cancel(function() told(result) end)
		end)
		local follow = reading.subscribe_to_progress
		if follow then follow(steps.report_progress) end
		steps.set_current_operation(reading)
	end))
	return steps.operation
end

return M

-- A file: content with metadata and properties. It has no name or location, because one file can have several or none. What holds files is in lua/files/collection.lua and
-- lua/folders/folder.lua, and what is inside a file in lua/files/inside.lua. docs/interfaces.md, "Files", has the reasons.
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
--     Properties: tags and other metadata, as in finding.property. list_properties(told)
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
local property = require("finding.property")
local results = require("results")

local M = {}

M.MOST_AT_ONCE = 2 ^ 28
-- The piece size for copying.
M.PIECE = 8 * 2 ^ 20

--: local Running = results.Running
--: local Nothing = results.Nothing
--: Coming = { size_bytes = Optional(Number) }
--: Range = { from_byte = Number, count_bytes = Number }
--: Writing = results.Writing(File)
--: File = { is_same_as = Function({ File }, { Boolean }), size_bytes = Optional(Number), changed_at_unix_seconds = Optional(Number), version = Optional(String), is_program = Optional(Boolean), unpacks_before_bytes = Optional(Number), loses_if_changed = List(results.Loss), read = results.Lasting(Function({ results.Told(results.Content(String)) }, { Running })), read_part = results.ReadOnly(Function({ Range, results.Told(results.Content(String)) }, { Running })), replace = Optional(results.Idempotent(results.Destructive(Function({ results.Content(String), results.Told(File) }, { Running })))), replace_in_pieces = Optional(Function({ Coming, results.Told(Writing) }, { Running })), is_size_needed_first = Optional(Boolean), set_is_program = Optional(results.Idempotent(Function({ Boolean, results.Told(File) }, { Running }))), set_changed_at = Optional(results.Idempotent(Function({ Number, results.Told(File) }, { Running }))), delete_everywhere = Optional(results.Idempotent(results.Destructive(Function({ results.Told(Nothing) }, { Running })))), list_properties = Optional(results.ReadOnly(Function({ results.Told(List(property.Property)) }, { Running }))), set_property = Optional(results.Idempotent(Function({ property.Property, results.Told(Nothing) }, { Running }))), add_another_property = Optional(results.Idempotent(Function({ property.Property, results.Told(Nothing) }, { Running }))), remove_property = Optional(results.Idempotent(results.Destructive(Function({ property.Property, results.Told(Nothing) }, { Running })))) }

function M.problem_of_size(bytes)
	--: is(bytes, Number)
	if bytes > M.MOST_AT_ONCE then return ("it has %.0f bytes, which is too much to load at once"):format(bytes) end
	return nil
end
--: is_function(M.problem_of_size, { Number }, { Optional(String) })

local function finish(steps, writing, told)
	--: is(steps, results.ProgressingSteps)
	--: is(writing, results.Writing(T))
	--: is(told, results.Told(T))
	steps.now(writing.finish(function(result)
		if result.is == "done" then return told(result) end
		writing.give_up(function() told(result) end)
	end))
end
--: is_function(finish, { results.ProgressingSteps, results.Writing(T), results.Told(T) }, {})

function M.write_whole(begin, content, piece_bytes, told)
	--: is(begin, Function({ results.Told(results.Writing(T)) }, { Running }))
	--: is(content, String)
	--: is(piece_bytes, Number)
	--: is(told, results.Told(T))
	local steps = results.steps_with_progress()
	steps.now(begin(function(begun)
		--: is(begun, results.Result(results.Writing(T)))
		if begun.is ~= "done" then return told(begun) end
		local writing, at = begun.value, 0
		local function go_on()
			if steps.is_stopped() then return writing.give_up(function() told({ is = "stopped" }) end) end
			if at >= #content then return finish(steps, writing, told) end
			steps.now(writing.write(content:sub(at + 1, at + piece_bytes), function(result)
				if result.is ~= "done" then return writing.give_up(function() told(result) end) end
				at = math.min(at + piece_bytes, #content)
				steps.tell_progress({ done = at, total = #content, unit = "bytes" })
				go_on()
			end))
		end
		--: is_function(go_on, {}, {})
		go_on()
	end))
	return steps.running
end
--: is_function(M.write_whole, { Function({ results.Told(results.Writing(T)) }, { Running }), String, Number, results.Told(T) }, { Running })

function M.read_in_pieces(file, piece_bytes, take, told)
	--: is(file, File)
	--: is(piece_bytes, Number)
	--: is(take, Function({ String, results.Told(Nothing) }, { Running }))
	--: is(told, results.Told(Nothing))
	local steps, at, size = results.steps_with_progress(), 0, file.size_bytes
	local function go_on()
		if steps.is_stopped() then return told({ is = "stopped" }) end
		steps.now(file.read_part({ from_byte = at, count_bytes = piece_bytes }, function(part)
			if part.is ~= "done" then return told(part) end
			local piece = part.value
			if piece == "" then
				if size and at < size then return told(results.failed("the file is shorter than expected")) end
				return told(results.nothing)
			end
			steps.now(take(piece, function(taken)
				if taken.is ~= "done" then return told(taken) end
				at = at + #piece
				steps.tell_progress({ done = at, total = size, unit = "bytes" })
				if size and at >= size then return told(results.nothing) end
				go_on()
			end))
		end))
	end
	--: is_function(go_on, {}, {})
	go_on()
	return steps.running
end
--: is_function(M.read_in_pieces, { File, Number, Function({ String, results.Told(Nothing) }, { Running }), results.Told(Nothing) }, { Running })

function M.read_whole(file, told)
	--: is(file, File)
	--: is(told, results.Told(String))
	local steps, pieces, count = results.steps_with_progress(), {}, 0
	--: is(pieces, List(String))
	local function go_on()
		steps.now(file.read_part({ from_byte = count, count_bytes = M.PIECE }, function(part)
			if part.is ~= "done" then return told(part) end
			local piece = part.value
			pieces[#pieces + 1] = piece
			count = count + #piece
			local why = M.problem_of_size(count)
			if why then return told(results.failed(why)) end
			steps.tell_progress({ done = count, total = file.size_bytes, unit = "bytes" })
			if #piece < M.PIECE then return told(results.done(table.concat(pieces))) end
			if steps.is_stopped() then return told({ is = "stopped" }) end
			go_on()
		end))
	end
	--: is_function(go_on, {}, {})
	go_on()
	return steps.running
end
--: is_function(M.read_whole, { File, results.Told(String) }, { Running })

function M.find_size(file, told)
	--: is(file, File)
	--: is(told, results.Told(Number))
	local steps, count, size = results.steps(), 0, file.size_bytes
	local function go_on()
		steps.now(file.read_part({ from_byte = count, count_bytes = size and 1 or M.PIECE }, function(part)
			if part.is ~= "done" then return told(part) end
			if size then return told(results.done(size)) end
			count = count + #part.value
			if #part.value < M.PIECE then return told(results.done(count)) end
			if steps.is_stopped() then return told({ is = "stopped" }) end
			go_on()
		end))
	end
	--: is_function(go_on, {}, {})
	go_on()
	return steps.running
end
--: is_function(M.find_size, { File, results.Told(Number) }, { Running })

function M.write_content(from, begin, told)
	--: is(from, File)
	--: is(begin, Function({ results.Told(results.Writing(T)) }, { Running }))
	--: is(told, results.Told(T))
	local steps = results.steps_with_progress()
	steps.now(begin(function(begun)
		--: is(begun, results.Result(results.Writing(T)))
		if begun.is ~= "done" then return told(begun) end
		local writing = begun.value
		local reading = M.read_in_pieces(from, M.PIECE, writing.write, function(result)
			if result.is == "done" then return finish(steps, writing, told) end
			writing.give_up(function() told(result) end)
		end)
		local follow = reading.follow_progress
		if follow then follow(steps.tell_progress) end
		steps.now(reading)
	end))
	return steps.running
end
--: is_function(M.write_content, { File, Function({ results.Told(results.Writing(T)) }, { Running }), results.Told(T) }, { Running })

return M

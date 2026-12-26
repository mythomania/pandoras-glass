-- A file: content, and what is known about it. It knows no name and no place, as it can have several or none (docs/interfaces.md). What holds files is
-- lua/files/collection.lua and lua/folders/folder.lua, and what is in one lua/files/inside.lua.
--
--   File: as it was when it was told. It isn't changed by what happens later
--     is_same_as(other): the same file, one of them perhaps as it was before, or as it was found somewhere else. Only true if that's known: most servers don't say that two
--       names are one file
--     size_bytes: nil if only reading all of it tells. A file in an archive has the size that the archive says, and reading fails if it's another
--     changed_at_unix_seconds: nil if nobody knows. is_program: whether it can be run; nil: files here don't have that
--     version: another one once the content or anything that is said about it is another, such as the ETag of a server. nil: nobody says, so only size and time tell
--     unpacks_before_bytes: nil: any part can be read right away. Else the content is packed: reading a part unpacks all that is before it, and so many bytes
--       before the first one. Not again if the part begins where the last one ended, or behind that
--     loses_if_changed: what is lost by changing the content in any way, such as a signature, also that of a file that this one is in
--     read(told): the whole content, as it is now. Fails above file.MOST_AT_ONCE
--     read_part(range, told): fewer bytes only if the file ends before. Fails if somebody else has changed the file since this one was told, so all parts belong
--       together
--     replace(content, told): the new File, which is the same one. Fails for the same reason, so nothing is lost that nobody has seen. A File that was replaced can't be
--       replaced again, but the new one can
--     replace_in_pieces(coming, told), set_is_program(whether, told): likewise. coming.size_bytes: how much it will be, or nil if that isn't known. If
--       is_size_needed_first is true, it fails without that. Fails at the end if it was another
--     delete_everywhere(told): whatever has it, it isn't there any more. nil, too, if it's in several places and not all of them are known
--     Properties: what somebody or some program says about it, as finding.property has it: tags, texts, numbers. list_properties(told)
--       set_property(property, told): the only one with that name, from now on. add_another_property(property, told): beside those with that name; done, too, if it's there already.
--         Fails where a name can be there only once. remove_property(property, told): this very one; done, too, if there is none. The File stays the one that was told
--   Writing: write(piece, told): one after the other, the next once this was told. finish(told): only now it's there, and only if nothing is in its way
--     then. give_up(told): nothing has happened then. After any other result than "done", only give_up is left
--   A change that failed or is unclear leaves a file as it was, or as it was to become, and never something in between.
--
-- What is made of these, for any file:
--   file.read_in_pieces(file, piece_bytes, take, told): take(piece, told) for each, the next once this was told, such as a Writing's write. The Running has progress
--   file.write_content(from, begin, told): begin(told) tells a Writing, which gets the content of `from`
-- For impls:
--   file.write_whole(begin, content, piece_bytes, told)
--   file.read_whole(file, told): `read` by reading parts, for what has nothing better
--   file.find_size(file, told): size_bytes, or how much it is by reading all of it
--   file.problem_of_size(bytes) -> why that can't be had at once, or nil
local property = require("finding.property")
local results = require("results")

local M = {}

M.MOST_AT_ONCE = 2 ^ 28
-- Bytes that are copied at once.
M.PIECE = 8 * 2 ^ 20

--: local Running = results.Running
--: local Nothing = results.Nothing
--: Coming = { size_bytes = Optional(Number) }
--: Range = { from_byte = Number, count_bytes = Number }
--: Writing = results.Writing(File)
--: File = { is_same_as = Function({ File }, { Boolean }), size_bytes = Optional(Number), changed_at_unix_seconds = Optional(Number), version = Optional(String), is_program = Optional(Boolean), unpacks_before_bytes = Optional(Number), loses_if_changed = List(results.Loss), read = results.ReadOnly(Function({ results.Told(results.Content(String)) }, { Running })), read_part = results.ReadOnly(Function({ Range, results.Told(results.Content(String)) }, { Running })), replace = Optional(results.Idempotent(results.Destructive(Function({ results.Content(String), results.Told(File) }, { Running })))), replace_in_pieces = Optional(Function({ Coming, results.Told(Writing) }, { Running })), is_size_needed_first = Optional(Boolean), set_is_program = Optional(results.Idempotent(Function({ Boolean, results.Told(File) }, { Running }))), delete_everywhere = Optional(results.Idempotent(results.Destructive(Function({ results.Told(Nothing) }, { Running })))), list_properties = Optional(results.ReadOnly(Function({ results.Told(List(property.Property)) }, { Running }))), set_property = Optional(results.Idempotent(Function({ property.Property, results.Told(Nothing) }, { Running }))), add_another_property = Optional(results.Idempotent(Function({ property.Property, results.Told(Nothing) }, { Running }))), remove_property = Optional(results.Idempotent(results.Destructive(Function({ property.Property, results.Told(Nothing) }, { Running })))) }

function M.problem_of_size(bytes)
	--: is(bytes, Number)
	if bytes > M.MOST_AT_ONCE then return ("it has %.0f bytes, which is too much to have at once"):format(bytes) end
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
				if size and at < size then return told(results.failed("the file ended too early")) end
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

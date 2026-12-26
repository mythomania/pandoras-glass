-- What a locked process does with a text that is to be colored: locked.process starts it, and writing.tree_colors asks. Nothing here can be relied on by the side that asks, since a text or a grammar may
-- have taken this over.
--
-- What it is to read is written into its file before it is asked. First that has the languages, from the line "count" on, seven lines for each: the path of the library, its function, whether it's shipped (1), whether the first pattern wins (1), what texts call it with
-- spaces around, and how many bytes its two queries have (0 for none). Then come all queries, one after the other. The first language is that of the text. The first question has to be "names".
--
--   "names" language -> size, number, mistake, other mistake. Written: the names that its marks can have, each followed by a zero byte. Size below 0: this language can't be used. number: what it has in
--     marks. The mistakes are places in its two queries from 1 on, or 0: such a query isn't used
--   "text" size: the text is in the file, from its first byte on
--   "find" edits, size, from, to -> count, length. `size` bytes with this many edits are in the file (colors.h, colors_edit). Written: what stands between from and to after them, as colors_find gives it,
--     and after that this many bytes, as colors_missing gives them: languages that parts of the text are in and that aren't there
local c_colors = require("c.colors")
local libc = require("c.libc")
local memories = require("bind.memory")

--: System = { c = libc.Library, memory = memories.Memory, libraries = { colors = c_colors.Library } }
--: Asked = { path = String, symbol = String, is_shipped = Boolean, first_wins = Number, names = String, colors = Number, inner = Number }

-- The most stretches that are given at once.
local MOST = 60000
local MOST_MISSING = 1024 -- COLORS_MISSING

return function(sys)
	--: is(sys, System)
	local c, colors, memory = sys.c, sys.libraries.colors, sys.memory

	local function read(file, at, size)
		--: is(file, libc.Descriptor); is(at, Number); is(size, Number)
		local room, got = memory.Bytes(size), 0
		while got < size do
			local n, reason = c.pread(file, room:part(got, size - got), at + got)
			if n == 0 or not n and reason ~= c.EINTR then error("something is missing", 0) end
			got = got + (n or 0)
		end
		return room
	end
	--: is_function(read, { libc.Descriptor, Number, Number }, { memories.Bytes })

	return function(place)
		--: is(place, libc.Descriptor)
		local given = assert((c.dup(0)), "there are no languages")
		local all = colors.colors_new()
		if not all then error("there isn't enough memory", 0) end
		local head, size = "", 0
		repeat
			head = head .. read(given, #head, 1):text(0, 1)
		until head:sub(-1) == "\n"
		local count = tonumber((head:match("^(%d+)")) or "") or 0
		size = tonumber((head:match(" (%d+)")) or "") or 0
		local lines = {} --: is(lines, List(String))
		for line in read(given, #head, size):text(0, size):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
		local at = #head + size
		local asked, files = {}, {}
		--: is(asked, List(Asked)); is(files, List(String))
		for i = 1, count do
			local function line(j) return lines[(i - 1) * 7 + j] or "" end
			asked[i] = { path = line(1), symbol = line(2), is_shipped = line(3) == "1", first_wins = tonumber(line(4)) or 0, names = line(5), colors = tonumber(line(6)) or 0, inner = tonumber(line(7)) or 0 }
			files[i] = line(1) .. "\n"
		end
		-- What nobody has looked at runs only where it can do nothing, also before the lock.
		local is_shut = colors.colors_shut(table.concat(files)) ~= nil
		local numbers = {} --: is(numbers, Map(Number, Number))
		for i, one in ipairs(asked) do
			if is_shut or one.is_shipped then numbers[i] = colors.colors_language(all, one.path, one.symbol, one.names) end
		end
		local are_there, mistakes, inner_mistakes = false, {}, {}
		--: is(mistakes, Map(Number, Number)); is(inner_mistakes, Map(Number, Number))
		-- Reading them takes time, for which nobody has to wait who starts this.
		local function read_queries()
			are_there = true
			for i, one in ipairs(asked) do
				local number = numbers[i]
				if number and one.colors > 0 then
					local unknown, why = colors.colors_query(all, number, 0, one.first_wins, read(given, at, one.colors))
					mistakes[i] = not unknown and -(why or 0) or 0
				end
				if number and one.inner > 0 then
					local unknown, why = colors.colors_query(all, number, 1, 0, read(given, at + one.colors, one.inner))
					inner_mistakes[i] = not unknown and -(why or 0) or 0
				end
				at = at + one.colors + one.inner
			end
		end
		local function write(bytes, where)
			--: is(bytes, memories.Bytes); is(where, Number)
			local sent = 0
			while sent < bytes:size() do
				local n, reason = c.pwrite(place, bytes:part(sent, bytes:size() - sent), where + sent)
				if not n and reason ~= c.EINTR then error("cannot write", 0) end
				sent = sent + (n or 0)
			end
		end
		local found, missing = memory.Bytes(MOST * 12), memory.Bytes(MOST_MISSING)

		return function(numbers_asked, text)
			--: is(numbers_asked, List(Number)); is(text, String)
			local a, b, from, to = numbers_asked[1] or 0, numbers_asked[2] or 0, numbers_asked[3] or 0, numbers_asked[4] or 0
			if not are_there then read_queries() end
			if text == "names" then
				local number = numbers[a]
				if not number then return { -1 }, "" end
				local n = colors.colors_names(all, number, memory.Bytes(1))
				local room = memory.Bytes(math.max(1, n))
				colors.colors_names(all, number, room)
				write(room, 0)
				return { n, number, mistakes[a] or 0, inner_mistakes[a] or 0 }, ""
			elseif text == "text" then
				local number = numbers[1]
				if not number then error("its grammar can't be used", 0) end
				if not colors.colors_text(all, number, read(given, 0, a)) then error("there isn't enough memory", 0) end
				return {}, ""
			elseif text == "find" then
				if a > 0 and not colors.colors_edit(all, a, read(given, 0, b)) then error("these edits are of another text", 0) end
				if not colors.colors_read(all) then error("it can't be read", 0) end
				local n = colors.colors_find(all, from, to, found)
				if not n then error("there isn't enough memory", 0) end
				if n > 0 then write(found:part(0, n * 12), 0) end
				local length = colors.colors_missing(all, missing) or 0
				if length > 0 then write(missing:part(0, length), n * 12) end
				return { n, length }, ""
			end
			error("nobody asks that", 0)
		end
	end
end

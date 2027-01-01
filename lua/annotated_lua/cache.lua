-- Keeps results between runs, each in a file named after a hash of everything that it depends on. So nothing in it is ever
-- out of date, any number of runs and checkouts can use it at once, and all of it can be deleted at any time.
--
-- cache(version, sha256, buffer, files, place) -> store. version: a text that stands for the program and what runs it. buffer: LuaJIT's string.buffer. files: files.get_file_system
--   place: { directory, most }: where it is, which ends in "/", and its limit in KB
--   store.key(text...) -> the key for what follows from these texts and the version. Texts that differ in where one ends
--     and the next begins have another key
--   store.encode(list) -> a text, the same for equal lists of numbers, strings and booleans. store.decode(text) -> the list
--   store.stream() -> one, store.add(one, value), store.key_of(one) -> a key for numbers, strings and booleans as they
--     come, the same only for the same values in the same order. store.text_of(one) -> a text that is so too
--   store.get(key) -> the value, or nil. store.has(key): whether it is there, without reading it
--   store.put(key, value): value: of numbers, strings, booleans and tables. store.finish(): keeps the size within limits
--
-- What is written or used goes to `new`. Once that has grown to the limit, it becomes `old`, and the `old` before it is deleted. So what is
-- used stays, and there are never more than two limits and what the runs of the moment write. Whatever fails here, such as a full disk, only
-- costs time.

-- A list as bytes. string.buffer takes 9 for each number, and here most are small.
-- A byte below SMALL is that number, and otherwise what follows: FALSE and TRUE nothing; NEW a string, its length first; SAME the number of a
-- string that was there; NEGATIVE and POSITIVE an integer; OTHER a number as string.buffer writes it, its length first. An integer has seven bits in each
-- byte, the lowest first, and 128 more in all but the last.
local SMALL, FALSE, TRUE, NEW, SAME, NEGATIVE, POSITIVE, OTHER = 248, 248, 249, 250, 251, 252, 253, 254
local HEX = ("%02x"):rep(32)

return function(version, sha256, buffer, files, place)
	local function encode(list)
		local out, numbers, count = buffer.new(8 * #list), {}, 0
		local bytes, at, other = nil, 0, nil
		local function put_integer(value)
			while value >= 128 do
				bytes[at], at = value % 128 + 128, at + 1
				value = math.floor(value / 128)
			end
			bytes[at], at = value, at + 1
		end
		for index = 1, #list do
			local value = list[index]
			bytes, at = out:reserve(16), 0
			if type(value) == "number" then
				if value % 1 ~= 0 or math.abs(value) > 2 ^ 53 or value == 0 and 1 / value < 0 then
					other = buffer.encode(value)
					bytes[0], bytes[1], at = OTHER, #other, 2
				elseif value >= 0 and value < SMALL then
					bytes[0], at = value, 1
				else
					bytes[0], at = value < 0 and NEGATIVE or POSITIVE, 1
					put_integer(math.abs(value))
				end
			elseif type(value) == "boolean" then
				bytes[0], at = value and TRUE or FALSE, 1
			elseif numbers[value] then
				bytes[0], at = SAME, 1
				put_integer(numbers[value])
			else
				count = count + 1
				numbers[value], bytes[0], at = count, NEW, 1
				put_integer(#value)
			end
			out:commit(at)
			if type(value) == "string" and bytes[0] == NEW then
				out:put(value)
			elseif other then
				out:put(other)
				other = nil
			end
		end
		return out:tostring()
	end

	local function decode(text)
		local whole = buffer.new():set(text)
		local bytes, at = whole:ref(), 0
		local list, size, strings, count = {}, 0, {}, 0
		local function get_integer()
			local value, unit = 0, 1
			while bytes[at] >= 128 do
				value, unit, at = value + (bytes[at] - 128) * unit, unit * 128, at + 1
			end
			at = at + 1
			return value + bytes[at - 1] * unit
		end
		while at < #text do
			local kind, value = bytes[at], nil
			at = at + 1
			if kind < SMALL then
				value = kind
			elseif kind == FALSE or kind == TRUE then
				value = kind == TRUE
			elseif kind == NEW then
				local length = get_integer()
				value, at, count = text:sub(at + 1, at + length), at + length, count + 1
				strings[count] = value
			elseif kind == SAME then
				value = strings[get_integer()]
			elseif kind == OTHER then
				local length = bytes[at]
				value, at = buffer.decode(text:sub(at + 2, at + 1 + length)), at + 1 + length
			else
				value = get_integer()
				value = kind == NEGATIVE and -value or value
			end
			size = size + 1
			list[size] = value
		end
		return list
	end

	local root = place.directory
	local new, old, gone = root .. "new/", root .. "old/", root .. "gone"
	files.create_private_directories(root .. "new")
	-- How large a directory is, in KB, and deleting it
	local function size_of(directory)
		local size = 0
		for _, one in ipairs(files.list_directory(directory) or {}) do
			local status = files.status(directory .. "/" .. one.name)
			size = size + (status and status.size or 0) / 1024
		end
		return size
	end
	local function delete(directory)
		for _, one in ipairs(files.list_directory(directory) or {}) do files.remove_file_or_link(directory .. "/" .. one.name) end
		files.remove_empty_directory(directory)
	end

	local store = { encode = encode, decode = decode }
	local has_written = false

	function store.key(...)
		local parts = { version, ... }
		for index, part in ipairs(parts) do
			parts[index] = #part .. " " .. part
		end
		return HEX:format(sha256(table.concat(parts)):byte(1, 32))
	end

	-- Opens it in `new`, where it is moved to if it isn't there.
	function store.stream()
		-- The bytes, the number of each string that is in them, and how many there are.
		return { buffer.new(), {}, 0 }
	end
	function store.add(one, value)
		-- As `encode` writes them.
		local kind = type(value)
		local out = one[1]
		local bytes, at = out:reserve(16), 1
		if kind == "number" then
			if value >= 0 and value < SMALL and value % 1 == 0 and (value ~= 0 or 1 / value > 0) then
				bytes[0] = value
			elseif value % 1 ~= 0 or math.abs(value) > 2 ^ 53 or value == 0 then
				local other = buffer.encode(value)
				bytes[0], bytes[1] = OTHER, #other
				out:commit(2)
				out:put(other)
				return
			else
				bytes[0] = value < 0 and NEGATIVE or POSITIVE
				value = math.abs(value)
				while value >= 128 do
					bytes[at], at = value % 128 + 128, at + 1
					value = math.floor(value / 128)
				end
				bytes[at], at = value, at + 1
			end
			out:commit(at)
		elseif kind == "string" then
			local length = one[2][value]
			if length then
				bytes[0] = SAME
			else
				one[3] = one[3] + 1
				one[2][value], bytes[0], length = one[3], NEW, #value
			end
			local is_new = bytes[0] == NEW
			while length >= 128 do
				bytes[at], at = length % 128 + 128, at + 1
				length = math.floor(length / 128)
			end
			bytes[at] = length
			out:commit(at + 1)
			if is_new then
				out:put(value)
			end
		elseif kind == "boolean" then
			bytes[0] = value and TRUE or FALSE
			out:commit(1)
		else
			error("a stream can't have a " .. kind)
		end
	end
	function store.text_of(one)
		return one[1]:tostring()
	end
	function store.key_of(one)
		return store.key("stream", sha256(one[1]:tostring()))
	end

	function store.has(key) return files.find_file_type(new .. key) == "file" or files.rename_and_replace(old .. key, new .. key) == true end
	function store.get(key)
		local bytes = files.read_file(new .. key) or files.rename_and_replace(old .. key, new .. key) and files.read_file(new .. key)
		if not bytes then
			return nil
		elseif #bytes < 32 or sha256(bytes:sub(33)) ~= bytes:sub(1, 32) then
			-- The computer stopped while it was written. Without it, it is found and written anew.
			files.remove_file_or_link(new .. key)
			return nil
		end
		return buffer.decode(bytes:sub(33))
	end

	function store.put(key, value)
		local bytes = buffer.encode(value)
		has_written = true
		files.replace_file_without_sync(new .. key, sha256(bytes) .. bytes)
	end

	function store.finish()
		if has_written and size_of(root .. "new") > place.most then
			-- Whoever does this at the same time finds one of the names taken, and goes on without.
			delete(gone)
			files.rename_and_replace(root .. "old", gone)
			files.rename_and_replace(root .. "new", root .. "old")
			delete(gone)
		end
	end

	return store
end

-- Keeps results between runs, each in a file named after a hash of everything that it depends on. So nothing in it is ever
-- out of date, any number of runs and checkouts can use it at once, and all of it can be deleted at any time.
--
-- cache(version, sha256, given) -> store, or nil if there is no place for it. version: a text that stands for the program and what runs it
--   given?: { directory, most, files, id }: another place, which ends in "/"; its limit in KB; files.on_disk, so that no other program is run; and
--     what tells this process from others that write there
--   store.key(text...) -> the key for what follows from these texts and the version. Texts that differ in where one ends
--     and the next begins have another key
--   store.encode(list) -> a text, the same for equal lists of numbers, strings and booleans. store.decode(text) -> the list
--   store.stream() -> one, store.add(one, value), store.key_of(one) -> a key for numbers, strings and booleans as they
--     come, the same only for the same values in the same order. store.text_of(one) -> a text that is so too
--   store.get(key) -> the value, or nil. store.has(key): whether it is there, without reading it
--   store.put(key, value): value: of numbers, strings, booleans and tables. store.finish(): keeps the size within limits
--
-- It is in $XDG_CACHE_HOME/everything-check, or in ~/.cache. What is written or used goes to `new`. Once that has grown to
-- LIMIT, it becomes `old`, and the `old` before it is deleted. So what is used stays, and there are never more than two
-- limits and what the runs of the moment write. Whatever fails here, such as a full disk, only costs time.
local ffi = require("ffi")
local buffer = require("string.buffer")

-- In KB. The results for the whole repository take about 40 MB, and for a changed file only its own.
local LIMIT = 256 * 1024

ffi.cdef([[
	int mkdir(const char *path, unsigned int mode);
	int getpid(void);
]])

-- A list as bytes. string.buffer takes 9 for each number, and here most are small.
-- A byte below SMALL is that number, and otherwise what follows: FALSE and TRUE nothing; NEW a string, its length first; SAME the number of a
-- string that was there; NEGATIVE and POSITIVE an integer; OTHER a number as it is in memory. An integer has seven bits in each
-- byte, the lowest first, and 128 more in all but the last.
local SMALL, FALSE, TRUE, NEW, SAME, NEGATIVE, POSITIVE, OTHER = 248, 248, 249, 250, 251, 252, 253, 254
local number_box = ffi.new("double[1]")
local HEX = ("%02x"):rep(32)

local function encode(list)
	local out, numbers, count = buffer.new(8 * #list), {}, 0
	local bytes, at = nil, 0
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
				number_box[0], bytes[0] = value, OTHER
				ffi.copy(bytes + 1, number_box, 8)
				at = 9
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
		end
	end
	return out:tostring()
end

local function decode(text)
	local bytes, at = ffi.cast("const uint8_t *", text), 0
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
			ffi.copy(number_box, bytes + at, 8)
			value, at = number_box[0], at + 8
		else
			value = get_integer()
			value = kind == NEGATIVE and -value or value
		end
		size = size + 1
		list[size] = value
	end
	return list
end

return function(version, sha256, given)
	local base = given and given.directory or os.getenv("XDG_CACHE_HOME")
	if not base or base:sub(1, 1) ~= "/" then
		local home = os.getenv("HOME")
		base = home and home:sub(1, 1) == "/" and home .. "/.cache"
	end
	if not base or jit.os == "Windows" and not given then
		return nil
	end
	local root = given and base or base .. "/everything-check/"
	local new, old = root .. "new/", root .. "old/"
	local function make_new()
		if given then
			given.files.make_private(new:sub(1, -2))
		else
			ffi.C.mkdir(base, 448)
			ffi.C.mkdir(root, 448)
			ffi.C.mkdir(new, 448)
		end
	end
	make_new()
	local process_id = given and given.id or ffi.C.getpid()
	-- What replaces a directory: how large it is, in KB, and deleting it.
	local function size_of(directory)
		local size = 0
		for _, one in ipairs(given.files.list(directory) or {}) do
			local status = given.files.status(directory .. "/" .. one.name)
			size = size + (status and status.size or 0) / 1024
		end
		return size
	end
	local function delete(directory)
		for _, one in ipairs(given.files.list(directory) or {}) do given.files.remove(directory .. "/" .. one.name) end
		given.files.remove_dir(directory)
	end

	local store = { encode = encode, decode = decode }
	local written = 0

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
				number_box[0], bytes[0] = value, OTHER
				ffi.copy(bytes + 1, number_box, 8)
				at = 9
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

	local function open(key)
		return io.open(new .. key, "rb") or os.rename(old .. key, new .. key) and io.open(new .. key, "rb")
	end
	function store.has(key)
		local file = open(key)
		if file then
			file:close()
		end
		return file and true or false
	end
	function store.get(key)
		local file = open(key)
		local bytes = file and file:read("*a")
		if file then
			file:close()
		end
		if not bytes then
			return nil
		elseif #bytes < 32 or sha256(bytes:sub(33)) ~= bytes:sub(1, 32) then
			-- The computer stopped while it was written. Without it, it is found and written anew.
			os.remove(new .. key)
			return nil
		end
		return buffer.decode(bytes:sub(33))
	end

	function store.put(key, value)
		local bytes = buffer.encode(value)
		written = written + 1
		local part = ("%spart-%d-%d"):format(new, process_id, written)
		local file = io.open(part, "wb")
		if not file then
			-- Another run has just made it `old`.
			make_new()
			file = io.open(part, "wb")
		end
		if not file then
			return
		end
		local good = file:write(sha256(bytes), bytes)
		if file:close() and good then
			os.rename(part, new .. key)
		else
			os.remove(part)
		end
	end

	function store.finish()
		if written == 0 then
			return
		end
		if given then
			if size_of(new:sub(1, -2)) > given.most then
				delete(old:sub(1, -2))
				os.rename(new:sub(1, -2), old:sub(1, -2))
			end
			return
		end
		local function quoted(path)
			return "'" .. path:gsub("'", "'\\''") .. "'"
		end
		local process = io.popen("du -sk " .. quoted(new) .. " 2>/dev/null")
		local size = process and tonumber(process:read("*a"):match("^%d+"))
		if process then
			process:close()
		end
		if size and size > LIMIT then
			local gone = root .. "gone-" .. ffi.C.getpid()
			os.rename(old:sub(1, -2), gone)
			os.rename(new:sub(1, -2), old:sub(1, -2))
			os.execute("rm -rf " .. quoted(gone))
		end
	end

	return store
end

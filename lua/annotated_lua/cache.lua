-- Keeps results between runs in one SQLite database, under keys that are hashes of everything that a result depends on. So nothing in it is ever out of
-- date, any number of runs and checkouts can use it at once, and it can be deleted at any time.
--
-- cache(version, program, sha256, buffer, files, library, place) -> store. If the database can't be opened, it keeps nothing. version: a text that stands
--   for the program and what runs it. program: what it is called, the same for all its versions. buffer: LuaJIT's string.buffer. files: files.get_file_system.
--   library: c.sqlite. place: { directory }: where it is, which ends in "/"
--   store.key(text...) -> a hash of these texts and the version, in hexadecimal digits. Texts that differ in where one ends and the next begins have another
--   store.entry_key(name, text...) -> the key for what follows from these texts and the version, as bytes. name: what it is a result for, such as a path:
--     results of a program for one name take each other's place, see "What goes"
--   store.beside(key, kind, text...) -> the key for another kind of result for the same name, which follows from that of `key` and these texts
--   store.encode(list) -> a text, the same for equal lists of numbers, strings and booleans. store.decode(text) -> the list
--   store.stream() -> one, store.add(one, value), store.key_of(one) -> a hash as of store.key for numbers, strings and booleans as they
--     come, the same only for the same values in the same order. store.text_of(one) -> a text that is so too
--   store.get(key) -> the value, or nil. store.has(key...): whether all of these are there, without reading them
--   store.put(key, value, replaces?): value: of numbers, strings, booleans and tables. What is there already stays, unless `replaces`
--   store.finish(): a check is over: counts what it used. What was put is there without it, too
--
-- What goes: by frecency, in which time is counted in new results and not in days. Each name has a clock for each kind of result, which goes on by one with
-- each new one. A use counts 1, and half as much each HALF_LIFE new results later. A result whose uses count less than 1/2 together is deleted. So
--   nothing goes unless something new for the same name comes: what nobody changes stays as it is, however long that is, however much it is, and however
--   often anything is checked
--   what was used n times stays for HALF_LIFE * (1 + log2(n)) newer ones, so the size follows from how much different code there is
-- An entry has one number for that, `last`: the last time of its clock at which its uses count 1/2.
--
-- Uses are counted by chance, so that a check which finds everything writes little: with the chance p, as 1 / p uses. p is how far one use would move
-- `last`, in half-lives. One number is drawn for a whole check, as what it uses was often written together.
--
-- Nothing waits for the disk. A run that is killed leaves the database whole. When the computer stops, pages can be missing or old: then SQLite fails, and
-- the database is deleted; or a value doesn't have the SHA-256 that it begins with, and counts as missing. When the disk is full, or another process stands
-- still while it writes, this process goes on without the database. All of that only costs time.
local sqlite_database = require("object_store.sqlite_database")

-- Another schema needs another name, as checkouts with both can use the directory at once.
local NAME = "results-1"
-- clock: see above. results, contents: apart, so that counting uses writes few pages. key: begins with that of its name, so that all of a name are together
local SCHEMA = [[
	create table if not exists names(name integer primary key, clock integer not null);
	create table if not exists results(id integer primary key, last integer not null);
	create table if not exists contents(id integer primary key, value blob not null);
	create table if not exists keys(key blob primary key, id integer not null) without rowid;
]]
-- Our choice, in new results for the same name. More keeps more versions of the code, and takes as much more space.
local HALF_LIFE = 16
-- How long another process may write
local PATIENCE_MS = 5000
-- Of a key, the bytes that stand for its name, and all
local NAME_BYTES, KEY_BYTES = 6, 22

-- Without `returning` and `in`: SQLite makes a table for these each time.
local STATEMENTS = {
	move_clock = "insert into names values (?, 1) on conflict (name) do update set clock = clock + 1",
	-- Outside of a transaction, each statement takes the lock of the database and gives it back, which takes longer than all that it finds.
	begin_reading = "begin", end_reading = "commit",
	-- "left": after damage a key can be there without its value, and has to be found to be deleted.
	get = "select id, last, clock, value from keys join results using (id) join names on name = ? left join contents using (id) where key = ?",
	find = "select id, last, clock from keys join results using (id) join names on name = ? where key = ?",
	add_result = "insert into results (last) select clock + ? from names where name = ?",
	get_added = "select last_insert_rowid()",
	add_value = "insert into contents values (?, ?)",
	add_key = "insert or replace into keys values (?, ?)",
	count = "update results set last = max(last, (select clock from names where name = ?) + ?) where id = (select id from keys where key = ?)",
	list_gone = "select key, id from keys join results using (id) where key >= ? and key < ? and last < (select clock from names where name = ?)",
	delete_result = "delete from results where id = ?",
	delete_value = "delete from contents where id = ?",
	delete_key = "delete from keys where key = ?",
}
-- What SQLite says, and run_transaction below, when nothing is wrong with the file
local PASSING = { "database is locked", "another process writes", "database or disk is full", "disk I/O error", "unable to open database file", "readonly database",
	"out of memory" }

-- A list as bytes. string.buffer takes 9 for each number, and here most are small.
-- A byte below SMALL is that number, and otherwise what follows: FALSE and TRUE nothing; NEW a string, its length first; SAME the number of a
-- string that was there; NEGATIVE and POSITIVE an integer; OTHER a number as string.buffer writes it, its length first. An integer has seven bits in each
-- byte, the lowest first, and 128 more in all but the last.
local SMALL, FALSE, TRUE, NEW, SAME, NEGATIVE, POSITIVE, OTHER = 248, 248, 249, 250, 251, 252, 253, 254
local HEX = ("%02x"):rep(32)

return function(version, program, sha256, buffer, files, library, place)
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

	files.create_private_directories((place.directory:gsub("/$", "")))
	local path = place.directory .. NAME
	local database, statements = nil, {}
	-- After a failure nothing is asked anymore. Deletes the database, unless the failure is one that a whole one can have: damage shows in many ways, and
	-- with a damaged one that stays, no run would keep anything again. Returns whether it did.
	local function give_up(why)
		if database then
			-- It could have a lock that others wait for.
			pcall(database.close, database)
			database = nil
		end
		for _, passing in ipairs(PASSING) do
			if tostring(why):find(passing, 1, true) then
				return false
			end
		end
		files.remove_file_or_link(path)
		files.remove_file_or_link(path .. "-journal")
		return true
	end
	-- Returns whether there was a damaged one, which is deleted now.
	local function open()
		local worked, why = pcall(function()
			local native, trouble = files.native_path_from_path(path), nil
			database, trouble = sqlite_database.open_cache_database(library, native, SCHEMA, PATIENCE_MS)
			if not database then
				-- Nothing follows the path when there is no file and none can be made.
				local said = trouble:sub(#("cannot open " .. native .. ": ") + 1)
				error(said == "" and "unable to open database file" or said, 0)
			end
			for name, text in pairs(STATEMENTS) do statements[name] = database:prepare(text) end
		end)
		return not worked and give_up(why)
	end
	if open() then open() end

	local store = { encode = encode, decode = decode }
	local function hash_of(...)
		local parts = { version, ... }
		for index, part in ipairs(parts) do
			parts[index] = #part .. " " .. part
		end
		return sha256(table.concat(parts))
	end
	function store.key(...) return HEX:format(hash_of(...):byte(1, 32)) end
	-- Without the version, so that results of different versions of a program take each other's place. Those of another program stay, as both are used.
	function store.entry_key(name, ...) return sha256(program .. "\0" .. name):sub(1, NAME_BYTES) .. hash_of(name, ...):sub(1, KEY_BYTES - NAME_BYTES) end
	function store.beside(key, kind, ...)
		return sha256(key:sub(1, NAME_BYTES) .. kind):sub(1, NAME_BYTES) .. hash_of(key, kind, ...):sub(1, KEY_BYTES - NAME_BYTES)
	end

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

	local blob = sqlite_database.blob_from_bytes

	-- uses[key]: of what this check used, how far `last` is from the clock. own[key]: whether it's from this check, or from a process that helps it, and so
	--   has its first use
	local uses, own = {}, {}

	-- What body() returns, or nil after a failure
	local function try(body)
		if not database then
			return nil
		end
		local worked, result = pcall(body)
		if worked then
			return result
		end
		give_up(result)
		return nil
	end
	-- Calls body() in a transaction
	local function write(body)
		try(function()
			if not database:run_transaction(body) then
				error("another process writes", 0)
			end
		end)
	end

	-- The name of a key as a number
	local function name_of(key)
		local number = 0
		for index = 1, NAME_BYTES do number = number * 256 + key:byte(index) end
		return number
	end
	local function delete(key, id)
		statements.delete_key:execute({ blob(key) })
		statements.delete_result:execute({ id })
		statements.delete_value:execute({ id })
	end

	function store.has(...)
		local keys = { ... }
		return try(function()
			local find, has_all = statements.find, true
			statements.begin_reading:execute({})
			for _, key in ipairs(keys) do
				if find:read_first_row({ name_of(key), blob(key) }) then
					uses[key] = find:get_number(2) - find:get_number(3)
				else
					-- If it is there later in this check, a process that helps made it.
					own[key], has_all = true, false
				end
			end
			statements.end_reading:execute({})
			return has_all
		end) == true
	end
	function store.get(key)
		local id, value
		try(function()
			local get = statements.get
			if get:read_first_row({ name_of(key), blob(key) }) then
				id, value = get:get_number(1), get:get_text_or_blob(4)
				uses[key] = get:get_number(2) - get:get_number(3)
			else
				own[key] = true
			end
		end)
		if not id then
			return nil
		elseif type(value) ~= "string" or sha256(key .. value:sub(33)) ~= value:sub(1, 32) then
			own[key] = true
			write(function() delete(key, id) end)
			return nil
		end
		return buffer.decode(value:sub(33))
	end

	function store.put(key, value, replaces)
		if not database or not replaces and store.has(key) then
			return
		end
		local bytes = buffer.encode(value)
		local digest = sha256(key .. bytes)
		write(function()
			local find, name = statements.find, name_of(key)
			local old = find:read_first_row({ name, blob(key) }) and find:get_number(1)
			if old and not replaces then
				-- Another run was faster.
				return
			elseif old then
				delete(key, old)
			else
				statements.move_clock:execute({ name })
				local gone, short = {}, key:sub(1, NAME_BYTES)
				statements.list_gone:for_each_row({ blob(short), blob(short .. ("\255"):rep(KEY_BYTES)), name }, function()
					gone[#gone + 1] = { statements.list_gone:get_text_or_blob(1), statements.list_gone:get_number(2) }
				end)
				for _, one in ipairs(gone) do delete(one[1], one[2]) end
			end
			own[key] = true
			statements.add_result:execute({ HALF_LIFE, name })
			statements.get_added:read_first_row({})
			local id = statements.get_added:get_number(1)
			statements.add_value:execute({ id, blob(digest .. bytes) })
			statements.add_key:execute({ blob(key), id })
		end)
	end

	-- How far `last` is from the clock after so many more uses
	local function distance_after(distance, count)
		return HALF_LIFE * math.log(2 * (2 ^ (distance / HALF_LIFE - 1) + count)) / math.log(2)
	end
	function store.finish()
		-- From 0 to 1. The address of a new table is another one in each process.
		local first, second, third = sha256(tostring({})):byte(1, 3)
		local drawn = (first + second / 256 + third / 65536) / 256
		local counted = {}
		for key, distance in pairs(uses) do
			local chance = math.min(1, (distance_after(distance, 1) - distance) / HALF_LIFE)
			if not own[key] and drawn < chance then
				counted[#counted + 1] = { name_of(key), math.floor(distance_after(distance, 1 / chance) + 0.5), blob(key) }
			end
		end
		uses, own = {}, {}
		if #counted > 0 then
			write(function()
				for _, values in ipairs(counted) do statements.count:execute(values) end
			end)
		end
	end

	return store
end

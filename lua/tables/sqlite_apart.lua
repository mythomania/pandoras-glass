-- One database file, by the SQLite that comes with the program (lua/library_process/database.lua), in processes that reach nothing but that file: whoever made it can't do more with it than give wrong answers.
--
--   sqlite_apart.new({ tools, start, library, files, path }) -> a sqlite.Asking, for tables.sqlite. start: of library_process.libraries. library: the path of libsqlite.so. files: kind, realpath: of linux.files. path: of the database, which is made if it isn't there and something is changed
--
-- Each lane has a process of its own. Stopping what is asked ends the process, as SQLite can't be told anything while it works; the next question starts another.
-- Those that only read can't write at all. One that changes something gets the directory of the file, as SQLite makes another file beside it meanwhile, and is there for that one change.
local libraries = require("library_process.libraries")
local results = require("results")
local sqlite = require("tables.sqlite")
local tables = require("tables.table")
local values = require("library_process.protocol")

local M = {}

local Files = {} --: is_interface(Files)
function Files.find_file_type(file_path)
	--: is(file_path, String)
	--: returns(Optional(String))
end
function Files.realpath(file_path)
	--: is(file_path, String)
	--: returns(Optional(String))
end
--: Options = { event_loop = results.EventLoop, start = Function({ libraries.LibraryDescription }, { Optional(libraries.Library), Optional(String) }), library = String, files = Files, path = String }
--: is_data_type(Options)
-- used: goes up with each question, to see that there was none for a while
--: Process = { library = libraries.Library, used = Number }
--: Lane = { process = Optional(Process) }

-- One that nobody asks anything any more ends after so long.
local IDLE_MS = 5000

-- 4 bytes, the lowest first. All processors that this runs on have their numbers so.
local function whole(bytes, at)
	--: is(bytes, String); is(at, Number)
	--: returns(Number)
	local a, b, c, d = bytes:byte(at, at + 3)
	return (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (d or 0) * 16777216
end
local function integer(low, high)
	--: is(low, Number); is(high, Number)
	--: returns(tables.Value)
	local is_below = high >= 2 ^ 31
	if is_below then
		high = high >= 2 ^ 32 - 2 ^ 21 and high - 2 ^ 32 or high
		if high < 0 and high * 2 ^ 32 + low > -2 ^ 53 then return high * 2 ^ 32 + low end
		if high < 0 then high = high + 2 ^ 32 end
		-- What it is without its sign.
		high, low = 2 ^ 32 - 1 - high, 2 ^ 32 - low
		if low == 2 ^ 32 then high, low = high + 1, 0 end
	elseif high < 2 ^ 21 then return high * 2 ^ 32 + low end
	-- In two parts, as a Number can't hold it.
	local rest = high % 1e6 * 2 ^ 32 + low
	local first = math.floor(high / 1e6) * 2 ^ 32 + math.floor(rest / 1e6)
	return { discriminator = "integer", digits = (is_below and "-" or "") .. ("%.0f%06.0f"):format(first, rest % 1e6) }
end
-- IEEE 754, binary64.
local function double(low, high)
	--: is(low, Number); is(high, Number)
	--: returns(Number)
	local sign = high >= 2 ^ 31 and -1 or 1
	high = high % 2 ^ 31
	local exponent, fraction = math.floor(high / 2 ^ 20), high % 2 ^ 20 * 2 ^ 32 + low
	if exponent == 2047 then return fraction == 0 and sign * math.huge or 0 / 0 end
	if exponent == 0 then return sign * fraction * 2 ^ -1074 end
	return sign * (fraction + 2 ^ 52) * 2 ^ (exponent - 1075)
end

-- The rows in bytes as lua/library_process/database.lua describes them, one after the other.
local function answer_of(columns, bytes)
	--: is(columns, Number); is(bytes, String)
	--: returns(sqlite.Answer)
	local at = 1
	return { next = function()
		if at > #bytes or columns < 1 then return nil end
		local row = {}
		--: is(row, List(tables.Value))
		for i = 1, columns do
			local kind = bytes:byte(at)
			if kind == 1 or kind == 2 then
				local low, high = whole(bytes, at + 1), whole(bytes, at + 5)
				if kind == 1 then row[i] = integer(low, high) else row[i] = double(low, high) end
				at = at + 9
			elseif kind == 3 or kind == 4 then
				local size = whole(bytes, at + 1)
				local inside = bytes:sub(at + 5, at + 4 + size)
				if kind == 3 then row[i] = inside else row[i] = { discriminator = "bytes", bytes = inside } end
				at = at + 5 + size
			else
				row[i] = tables.NOTHING
				at = at + 1
			end
		end
		return row
	end }
end

function M.new(o)
	--: is(o, Options)
	--: returns(sqlite.DatabaseClient)
	local tools, files = o.event_loop, o.files
	local quick, long, change = { process = nil }, { process = nil }, { process = nil }
	--: is(quick, Lane); is(long, Lane); is(change, Lane)
	local function lane_of(name)
		--: is(name, sqlite.LaneName)
		--: returns(Lane)
		if name == "quick" then return quick elseif name == "long" then return long else return change end
	end

	local function finish(own, process)
		--: is(own, Lane); is(process, Process)
		--: returns()
		if own.process == process then own.process = nil end
		process.library:close()
	end

	-- One in which the question can be asked, or nil and why.
	local function process_of(own, is_change)
		--: is(own, Lane); is(is_change, Boolean)
		--: returns(Optional(Process), Optional(String))
		local known = own.process
		if known and known.library:state() ~= "gone" then return known, nil end
		local path = files.realpath(o.path) or o.path
		local may = libraries.no_permissions()
		if is_change then
			local directory = path:match("^(.*)/[^/]*$") or ""
			may.write = { directory ~= "" and directory or "/" }
		else
			for _, ending in ipairs({ "", "-wal", "-shm", "-journal" }) do if files.find_file_type(path .. ending) then may.read[#may.read + 1] = path .. ending end end
			if #may.read == 0 then return nil, "the file doesn't exist" end
		end
		local library, why = o.start({ adapter_name = "database", name = "SQLite", version = "", path = o.library, directories = {}, library = o.library, permissions = may, adapter_options = { path = { path } } })
		if not library then return nil, why end
		local process = { library = library, used = 0 } --: is(process, Process)
		own.process = process
		return process, nil
	end

	local function ask(name, statements, steps, fail, next_)
		--: is(name, sqlite.LaneName); is(statements, List(String)); is(steps, results.OperationSequence); is(fail, Function({ results.ErrorResult }, {})); is(next_, Function({ List(sqlite.Answer) }, {}))
		--: returns()
		local own, is_change = lane_of(name), name == "change"
		local given = {}
		--: is(given, List(values.Value))
		for i, one in ipairs(statements) do given[i] = one end
		local function try(is_again)
			--: is(is_again, Boolean)
			--: returns()
			local process, why = process_of(own, is_change)
			if not process then
				tools.schedule(function() fail(results.failed(why or "")) end, tools.now_ms())
				return
			end
			process.used = process.used + 1
			local used, is_stopped, is_over = process.used, false, false
			process.library:call("run", { is_change and "change" or "read", { discriminator = "items", items = given } }, function(told, trouble)
				is_over = true
				if is_change then finish(own, process) end
				if is_stopped then return fail({ discriminator = "stopped" }) end
				if trouble then
					if is_change and trouble.discriminator == "gone" then return fail({ discriminator = "unclear", error_message = "the process that changed it ended: " .. trouble.text }) end
					if not is_change and not is_again and (trouble.discriminator == "again" or trouble.discriminator == "gone") then
						finish(own, process)
						return try(true)
					end
					if trouble.discriminator == "again" or trouble.text:find("database is locked", 1, true) then return fail({ discriminator = "not now", error_message = trouble.text, retry_after_ms = nil }) end
					return fail(results.failed(trouble.text))
				end
				local answers = {}
				--: is(answers, List(sqlite.Answer))
				for i, one in ipairs(told or {}) do
					if type(one) == "table" then
						if one.discriminator == "items" then
							local columns, bytes = one.items[1], one.items[2]
							if type(columns) == "number" and type(bytes) == "string" then answers[i] = answer_of(columns, bytes) end
						else continue end
					end
				end
				if #answers ~= #statements then return fail(results.failed("the SQLite process returned an invalid answer")) end
				if not is_change then tools.schedule(function() if process.used == used then finish(own, process) end end, tools.now_ms() + IDLE_MS) end
				next_(answers)
			end)
			steps.set_current_operation({ cancel = function()
				-- A change is one transaction, which is over soon: whether it was made is known then, and not if it was stopped.
				if is_change or is_over then return end
				is_stopped = true
				finish(own, process)
			end })
		end
		try(false)
	end

	return { ask = ask }
end

M.Files = Files

return M

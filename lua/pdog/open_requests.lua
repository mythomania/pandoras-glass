-- Passes the files and folders to open from a new start of the program to the running instance, or to itself if there is none. They're written to a directory that only this user can access. So the signal to the other
-- instance (only_one) carries no data, and other users can't make the program open files.
--
--   asked.files_in(args, tools) -> paths, problems: reads command line arguments: absolute or relative paths, or file:// addresses. problems: a message for each invalid one
--     tools: path_from_native_path, find_file_type: files.file_system's
--   asked.new({ files, directory, now_unix_seconds, random }) -> { put, put_given, put_action, take, has_ticket }; files: files.file_system's Files; random(n) -> n random bytes
--   put(paths, token) -> true, or nil and why. token: allows the new windows to come to the front (window.window's ask_to_show), or nil
--   put_given(text, token): the same for something that was dropped on another program, as pdog.external_drop reads it
--   asked.action_in(args) -> id, arguments, the other args: reads `do ID [ARGUMENTS]`
--   put_action(id, args, token, ticket): the same for an action that needs no window (`pdog do ID [ARGUMENTS]`). args: a JSON object as text, or ""
--     ticket: by which whoever asks waits for the action's result (pdog.startup.action_results); "" if nobody waits
--     -> true, nil and the path of the file that carries it, which whoever gives up waiting removes again; or nil and why
--   asked.TAKES_INPUT: the actions that take the standard input of their start as the thing they're about
--   asked.input_path(directory, ticket): where that input is handed over, in the same directory
--   asked.EXIT: how `pdog do` ends, by what became of its action (docs/asking.md)
--   asked.result_path(directory, ticket): where the result of an action is left for a caller that isn't connected, in the same directory
--   asked.forget_results(files, directory, now_unix_seconds): removes those that nobody has fetched for a day, as their caller was killed
--   take(only) -> all requests since the last call, oldest first, and removes them. One that can't be removed isn't taken, as it would be again each time. only: an action's id: others stay
--   has_ticket(ticket): whether an action with this ticket waits to be taken
local on_disk = require("files.file_system")
local taking = require("data_transfer.received_data")

-- given: the text that put_given got. Then there are no paths.
--: Action = { id = String, args = String, ticket = Optional(String) }
--: Asked = { paths = List(String), action = Optional(Action), given = Optional(String), token = Optional(String) }
--: Options = { files = on_disk.FileSystem, directory = String, now_unix_seconds = Function({}, { Number }), random_bytes = Function({ Number }, { String }) }
--: is_data_type(Options)
--: Tools = { path_from_native_path = Function({ String }, { Optional(String) }), find_file_type = Function({ String }, { Optional(String) }) }
--: is_data_type(Tools)
--: Asking = { put_action = Function({ String, String, Optional(String), String }, { Optional(Boolean), Optional(String), Optional(String) }), put_given = Function({ String, Optional(String) }, { Optional(Boolean), Optional(String) }), put = Function({ List(String), Optional(String) }, { Optional(Boolean), Optional(String) }), take = Function({ Optional(String) }, { List(Asked) }), has_ticket = Function({ String }, { Boolean }) }

local M = {}

-- Incomplete files have a different extension. Paths can contain any byte except NUL.
-- accepted: also of an action that asks nothing. closed: the person closed the window without answering. unreachable: the program ended first, or couldn't be started.
-- wrong: there is no such action, or it doesn't take these arguments.
M.EXIT = { accepted = 0, given_up = 1, closed = 2, unreachable = 3, wrong = 4 }

local ENDING, GIVEN, ACTION, UNFINISHED, RESULT = ".asked", ".given", ".do", ".new", ".result"
-- Seconds.
local DAY = 86400
M.TAKES_INPUT = { ask = true, show = true } --: is(M.TAKES_INPUT, Set(String))

function M.input_path(directory, ticket)
	--: is(directory, String); is(ticket, String)
	--: returns(String)
	return directory .. "/" .. ticket .. ".input"
end

function M.result_path(directory, ticket)
	--: is(directory, String); is(ticket, String)
	--: returns(String)
	return directory .. "/" .. ticket .. RESULT
end

function M.forget_results(files, directory, unix_time)
	--: is(files, on_disk.FileSystem); is(directory, String); is(unix_time, Number)
	--: returns()
	for _, one in ipairs(files.list_directory(directory) or {}) do
		local path = directory .. "/" .. one.name
		local status = one.name:sub(-#RESULT) == RESULT and files.status(path) or nil
		if status and unix_time - status.mtime > DAY then files.remove_file_or_link(path) end
	end
end

function M.files_in(args, tools)
	--: is(args, List(String)); is(tools, Tools)
	--: returns(List(String), List(String))
	local paths, problems = {}, {}
	--: is(paths, List(String)); is(problems, List(String))
	for _, one in ipairs(args) do
		local path, is_address = tools.path_from_native_path(one), one:find("^%a[%w+.-]*:") ~= nil
		if one:find("^[Ff][Ii][Ll][Ee]:") then path = taking.addresses("file" .. one:sub(5))[1] end
		if path and tools.find_file_type(path) then paths[#paths + 1] = path
		elseif is_address and not one:find("^%a:[\\/]") and not one:find("^[Ff][Ii][Ll][Ee]:/") then problems[#problems + 1] = "Can't open " .. one .. ": only files on this computer can be opened."
		else problems[#problems + 1] = "Can't open " .. one .. ": it doesn't exist." end
	end
	return paths, problems
end

-- `do ID [ARGUMENTS]` among command line arguments, where a path could begin: the id, the arguments ("" if none) and the other arguments; without it nil, "" and all of them.
function M.action_in(args)
	--: is(args, List(String))
	--: returns(Optional(String), String, List(String))
	local rest = {} --: is(rest, List(String))
	for i, one in ipairs(args) do
		if one == "do" then
			for j = i + 3, #args do rest[#rest + 1] = args[j] end
			return args[i + 1] or "", args[i + 2] or "", rest
		end
		-- An option, such as state=DIR. Anything else is a path, and so is all after "--".
		if not one:find("^%l+=") then return nil, "", args end
		rest[#rest + 1] = one
	end
	return nil, "", args
end

function M.new(o)
	--: is(o, Options)
	--: returns(Asking)
	local files, directory, count = o.files, o.directory, 0
	local function write(text, ending)
		--: is(text, String); is(ending, String)
		--: returns(Optional(Boolean), Optional(String), Optional(String))
		local ok, why = files.create_private_directories(directory)
		if not ok then return nil, why end
		count = count + 1
		-- The names sort by time.
		local name = ("%s/%014d %03d %s"):format(directory, o.now_unix_seconds(), count, (o.random_bytes(8):gsub(".", function(c) return ("%02x"):format(c:byte() or 0) end)))
		ok, why = files.replace_file(name .. UNFINISHED, text)
		if ok then ok, why = files.rename_and_replace(name .. UNFINISHED, name .. ending) end
		return ok, why, ok and name .. ending or nil
	end
	-- The parts of an action that was handed over.
	local function parts_of(rest)
		--: is(rest, String)
		--: returns(Optional(String), Optional(String), Optional(String))
		return rest:match("^(%Z+)%z(%Z*)%z(.*)$")
	end
	return { has_ticket = function(ticket)
		for _, one in ipairs(files.list_directory(directory) or {}) do
			if one.name:sub(-#ACTION) == ACTION then
				local _, waiting = parts_of((files.read_file(directory .. "/" .. one.name) or ""):match("^%Z*%z(.*)$") or "")
				if waiting == ticket then return true end
			end
		end
		return false
	end, put = function(paths, token)
		local ok, why = write((token or "") .. "\0" .. table.concat(paths, "\0"), ENDING)
		return ok, why
	end, put_given = function(text, token)
		local ok, why = write((token or "") .. "\0" .. text, GIVEN)
		return ok, why
	end, put_action = function(id, args, token, ticket) return write((token or "") .. "\0" .. id .. "\0" .. ticket .. "\0" .. args, ACTION) end, take = function(only)
		local out = {} --: is(out, List(Asked))
		local names = {} --: is(names, List(String))
		for _, one in ipairs(files.list_directory(directory) or {}) do if one.name:sub(-#ENDING) == ENDING or one.name:sub(-#GIVEN) == GIVEN or one.name:sub(-#ACTION) == ACTION then names[#names + 1] = one.name end end
		table.sort(names)
		for _, name in ipairs(names) do
			local path = directory .. "/" .. name
			local text = files.read_file(path)
			if only and (name:sub(-#ACTION) ~= ACTION or parts_of((text or ""):match("^%Z*%z(.*)$") or "") ~= only) then continue end
			local is_taken = files.remove_file_or_link(path)
			local token, rest = (is_taken and text or ""):match("^(%Z*)%z(.*)$")
			if token and rest then
				local paths = {} --: is(paths, List(String))
				local given = name:sub(-#GIVEN) == GIVEN and rest or nil
				local id, args = nil, nil --: is(id, Optional(String)); is(args, Optional(String))
				local ticket = nil --: is(ticket, Optional(String))
				if name:sub(-#ACTION) == ACTION then id, ticket, args = parts_of(rest) end
				if not given and name:sub(-#ACTION) ~= ACTION then for one in rest:gmatch("%Z+") do paths[#paths + 1] = one end end
				out[#out + 1] = { paths = paths, action = id and { id = id, args = args or "", ticket = ticket ~= "" and ticket or nil } or nil, given = given, token = token ~= "" and token or nil }
			end
		end
		return out
	end }
end

return M

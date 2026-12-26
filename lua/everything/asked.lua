-- What a new start of the program wants opened, handed over to the instance that runs already, or to itself if there is none: as files in a folder that only this user can use. So neither
-- needs to know how the other is called up (only_one), and other users of the computer can't ask for anything.
--
--   asked.files_in(args, tools) -> paths, problems: what the arguments of a program name. Each is a path, absolute or relative to the working directory, or a file:// address. problems: a
--     sentence for each that can't be opened
--     tools: written, kind: files.on_disk's
--   asked.new({ files, directory, unix_time, random }) -> { put, take }; files: files.on_disk's Files; random(n) -> n random bytes
--   put(paths, token) -> true, or nil and why. token: lets the new windows come to the front in the name of whoever started the program (window.window's ask_to_show), or nil
--   take() -> what was put there since the last call, the oldest first. It's removed
local on_disk = require("files.on_disk")
local taking = require("loose.taking")

--: Asked = { paths = List(String), token = Optional(String) }
--: Options = { files = on_disk.Files, directory = String, unix_time = Function({}, { Number }), random = Function({ Number }, { String }) }
--: Tools = { written = Function({ String }, { Optional(String) }), kind = Function({ String }, { Optional(String) }) }
--: Asking = { put = Function({ List(String), Optional(String) }, { Optional(Boolean), Optional(String) }), take = Function({}, { List(Asked) }) }

local M = {}

-- What is still being written has another ending. Paths can hold any byte but NUL.
local ENDING, UNFINISHED = ".asked", ".new"

function M.files_in(args, tools)
	--: is(args, List(String)); is(tools, Tools)
	local paths, problems = {}, {}
	--: is(paths, List(String)); is(problems, List(String))
	for _, one in ipairs(args) do
		local path, is_address = tools.written(one), one:find("^%a[%w+.-]*:") ~= nil
		if one:find("^[Ff][Ii][Ll][Ee]:") then path = taking.addresses("file" .. one:sub(5))[1] end
		if path and tools.kind(path) then paths[#paths + 1] = path
		elseif is_address and not one:find("^%a:[\\/]") and not one:find("^[Ff][Ii][Ll][Ee]:/") then problems[#problems + 1] = "Can't open " .. one .. ": only files on this computer can be opened."
		else problems[#problems + 1] = "Can't open " .. one .. ": it doesn't exist." end
	end
	return paths, problems
end
--: is_function(M.files_in, { List(String), Tools }, { List(String), List(String) })

function M.new(o)
	--: is(o, Options)
	local files, directory, count = o.files, o.directory, 0
	return { put = function(paths, token)
		local ok, why = files.make_private(directory)
		if not ok then return nil, why end
		count = count + 1
		-- By name in the order of time.
		local name = ("%s/%014d %03d %s"):format(directory, o.unix_time(), count, (o.random(8):gsub(".", function(c) return ("%02x"):format(c:byte() or 0) end)))
		ok, why = files.replace_file(name .. UNFINISHED, (token or "") .. "\0" .. table.concat(paths, "\0"))
		if ok then ok, why = files.rename(name .. UNFINISHED, name .. ENDING) end
		return ok, why
	end, take = function()
		local out = {} --: is(out, List(Asked))
		local names = {} --: is(names, List(String))
		for _, one in ipairs(files.list(directory) or {}) do if one.name:sub(-#ENDING) == ENDING then names[#names + 1] = one.name end end
		table.sort(names)
		for _, name in ipairs(names) do
			local path = directory .. "/" .. name
			local text = files.read_file(path)
			files.remove(path)
			local token, rest = (text or ""):match("^(%Z*)%z(.*)$")
			if token and rest then
				local paths = {} --: is(paths, List(String))
				for one in rest:gmatch("%Z+") do paths[#paths + 1] = one end
				out[#out + 1] = { paths = paths, token = token ~= "" and token or nil }
			end
		end
		return out
	end }
end
--: is_function(M.new, { Options }, { Asking })

return M

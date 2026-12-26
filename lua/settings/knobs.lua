-- What the kernel tells in files, one value in each, as in /proc/sys and /sys: all below one directory, and nothing else.
--
--   knobs(c, memory) -> at(root) -> a Tree: list() -> the paths below it of all files, sorted. read(path) -> its text without the end of the line, or nil and why
--     can_write(path) -> whether it can be written at all: not whether this user may
local libc = require("c.libc")
local memories = require("bind.memory")

--: Tree = { list = Function({}, { List(String) }), read = Function({ String }, { Optional(String), Optional(String) }), can_write = Function({ String }, { Boolean }) }

return function(c, memory)
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	local files = require("linux.files")(c, memory)
	return function(root)
		--: is(root, String)
		local function whole(path)
			--: is(path, String)
			for part in path:gmatch("[^/]+") do if part == ".." then return nil end end
			if path == "" or path:find("\0", 1, true) then return nil end
			return root .. "/" .. path
		end
		--: is_function(whole, { String }, { Optional(String) })
		local function gather(below, all)
			--: is(below, String)
			--: is(all, List(String))
			for _, entry in ipairs(files.list(root .. "/" .. below) or {}) do
				local path = below == "" and entry.name or below .. "/" .. entry.name
				local status = files.status(root .. "/" .. path)
				-- Links in /sys lead around in circles.
				if status and status.kind == "dir" then gather(path, all) elseif status and status.kind == "file" then all[#all + 1] = path end
			end
		end
		--: is_function(gather, { String, List(String) }, {})
		return { list = function()
			local all = {} --: is(all, List(String))
			gather("", all)
			table.sort(all)
			return all
		end, read = function(path)
			--: is(path, String)
			local own = whole(path)
			if not own then return nil, "there is no such file: " .. path end
			local text, why = files.read_file(own)
			if not text then return nil, why end
			return (text:gsub("\n$", ""))
		end, can_write = function(path)
			--: is(path, String)
			local own = whole(path)
			local status = own and files.status(own)
			return status ~= nil and math.floor(status.rights / 128) % 2 == 1 -- 0200
		end }
	end
end

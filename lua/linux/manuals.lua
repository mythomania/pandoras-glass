-- Finds the manual pages of a program among those installed, and reads what they say. Running nothing, it's safe for any program.
--
--   manuals(opts) -> { names, read }; opts: { files, decompress, directories }: files: linux.files; decompress(bytes, max_size) -> them
--     unpacked, or nil and why (inflate); directories: such as /usr/share/man, each with man1, man8 and so on in it
--   names() -> the names of all pages about commands, sorted
--   read(name) -> what is known of that program and all commands below it (commands.command_description), none if there's no page, and what
--     couldn't be read. `git` also reads git-log and the others.
local description = require("commands.command_description")
local path = require("path")
local sources = require("commands.description_reader")

-- Sections of the manual that are about commands: for everybody, games, and for who looks after the system.
local SECTIONS = { "man1", "man6", "man8" }
local MAX_PAGE_SIZE = 2 ^ 26

--: local Entry = path.DirectoryEntry
--: Files = { list_directory = Function({ String }, { Optional(List(Entry)), Optional(String) }), read_file = Function({ String }, { Optional(String), Optional(String) }) }
--: Options = { files = Files, decompress = Function({ String, Number }, { Optional(String), Optional(String) }), directories = List(String) }

return function(opts)
	--: is(opts, Options)
	local pages = nil --: is(pages, Optional(Map(String, String)))
	local M = {}

	local function index()
		--: returns(Map(String, String))
		if pages then return pages end
		local found = {} --: is(found, Map(String, String))
		for _, directory in ipairs(opts.directories) do
			for _, section in ipairs(SECTIONS) do
				for _, entry in ipairs(opts.files.list_directory(path.join(directory, section)) or {}) do
					local name = entry.name:match("^(.+)%.%d[%w]*$") or entry.name:match("^(.+)%.%d[%w]*%.%l[%w]*$")
					-- As `man` does, the first directory wins.
					if name and not found[name] then found[name] = path.join(directory, section, entry.name) end
				end
			end
		end
		pages = found
		return found
	end

	local function text_of(where)
		--: is(where, String)
		--: returns(Optional(String), Optional(String))
		local bytes, why = opts.files.read_file(where)
		if not bytes then return nil, why end
		if bytes:sub(1, 2) == "\31\139" then return opts.decompress(bytes, MAX_PAGE_SIZE) end
		-- bzip2, xz and zstd
		if bytes:find("^BZh") or bytes:find("^\2537zXZ") or bytes:find("^\40\181\47\253") then return nil, where .. " is packed in a way that can't be read here" end
		return bytes
	end

	-- ".so man1/other.1" names a file below the directory of all sections, which may be packed.
	local function included(name)
		--: is(name, String)
		--: returns(Optional(String))
		local base = name:match("([^/]+)%.%d[%w]*$")
		local where = base and index()[base]
		return where and (text_of(where)) or nil
	end

	function M.names()
		local names = {}
		for name in pairs(index()) do names[#names + 1] = name end
		table.sort(names)
		return names
	end

	function M.read(program)
		--: is(program, String)
		--: returns(List(description.Command), List(String))
		local commands, problems = {}, {}
		--: is(commands, List(description.Command)); is(problems, List(String))
		for _, name in ipairs(M.names()) do
			local where = index()[name]
			if where and (name == program or name:sub(1, #program + 1) == program .. "-") then
				local text, why = text_of(where)
				if not text then problems[#problems + 1] = why or where
				else
					for _, command in ipairs(sources.read_descriptions((where:match("[^/]*$") or where):gsub("%.gz$", ""), text, included)) do
						-- git-lfs.1 can be a program of its own.
						if command.command_path[1] == program then commands[#commands + 1] = command end
					end
				end
			end
		end
		return commands, problems
	end

	return M
end

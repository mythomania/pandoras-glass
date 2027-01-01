-- Finds and reads the installed manual pages of a program. Doesn't run the program, so this is safe for any program.
local command_description = require("commands.command_description")
local description_reader = require("commands.description_reader")
local file_system = require("files.file_system")
local path = require("path")

-- decompress(data, max_bytes): Of gzip (inflate). manual_folder_paths: Such as /usr/share/man. They contain man1, man8 and so on.
--: ManualPageDependencies = { manual_files = file_system.FileSystem, decompress = Function({ String, Number }, { Optional(String), Optional(String) }), manual_folder_paths = List(String) }
-- list_page_names(): Returns the names of all pages about commands, sorted.
-- read_commands(program): Returns the descriptions of the program and its subcommands, and the error messages of pages that couldn't be
--   read. Both are empty if there is no page. `git` includes git-log and so on.
--: ManualPages = { list_page_names = Function({}, { List(String) }), read_commands = Function({ String }, { List(command_description.Command), List(String) }) }

-- The sections about commands: user commands, games and system administration (man-pages.7).
local COMMAND_SECTIONS = { "man1", "man6", "man8" }
local MAX_PAGE_BYTES = 2 ^ 26

local M = {}

function M.create_manual_pages(dependencies)
	--: is(dependencies, ManualPageDependencies)
	--: returns(ManualPages)
	local manual_files = dependencies.manual_files
	local cached_page_paths = nil --: is(cached_page_paths, Optional(Map(String, String)))

	-- Returns the paths by page name.
	local function find_page_paths()
		--: returns(Map(String, String))
		if cached_page_paths then return cached_page_paths end
		local page_paths = {} --: is(page_paths, Map(String, String))
		for _, folder_path in ipairs(dependencies.manual_folder_paths) do
			for _, section in ipairs(COMMAND_SECTIONS) do
				for _, entry in ipairs(manual_files.list_directory(path.join(folder_path, section)) or {}) do
					local page_name = entry.name:match("^(.+)%.%d[%w]*$") or entry.name:match("^(.+)%.%d[%w]*%.%l[%w]*$")
					-- The first folder has priority, as in man(1).
					if page_name and not page_paths[page_name] then page_paths[page_name] = path.join(folder_path, section, entry.name) end
				end
			end
		end
		cached_page_paths = page_paths
		return page_paths
	end

	local function read_page(page_path)
		--: is(page_path, String)
		--: returns(Optional(String), Optional(String))
		local bytes, read_error = manual_files.read_file(page_path)
		if not bytes then return nil, read_error end
		if bytes:sub(1, 2) == "\31\139" then return dependencies.decompress(bytes, MAX_PAGE_BYTES) end
		-- bzip2, xz and Zstandard.
		if bytes:find("^BZh") or bytes:find("^\2537zXZ") or bytes:find("^\40\181\47\253") then return nil, page_path .. " is packed in a way that can't be read here" end
		return bytes
	end

	-- The path after .so in a page, such as "man1/other.1", is relative to the manual folder and doesn't have the extension of a compressed
	-- file.
	local function read_included_page(included_path)
		--: is(included_path, String)
		--: returns(Optional(String))
		local page_name = included_path:match("([^/]+)%.%d[%w]*$")
		local page_path = page_name and find_page_paths()[page_name]
		return page_path and (read_page(page_path)) or nil
	end

	local function list_page_names()
		--: returns(List(String))
		local page_names = {} --: is(page_names, List(String))
		for page_name in pairs(find_page_paths()) do page_names[#page_names + 1] = page_name end
		table.sort(page_names)
		return page_names
	end

	return { list_page_names = list_page_names, read_commands = function(program)
		local commands, error_messages = {}, {}
		--: is(commands, List(command_description.Command)); is(error_messages, List(String))
		for _, page_name in ipairs(list_page_names()) do
			local page_path = find_page_paths()[page_name]
			if page_path and (page_name == program or page_name:sub(1, #program + 1) == program .. "-") then
				local text, error_message = read_page(page_path)
				if not text then error_messages[#error_messages + 1] = error_message or page_path
				else
					for _, command in ipairs(description_reader.read_descriptions((page_path:match("[^/]*$") or page_path):gsub("%.gz$", ""), text, read_included_page)) do
						-- Not all such pages are about subcommands: git-lfs.1 can describe a program of its own.
						if command.command_path[1] == program then commands[#commands + 1] = command end
					end
				end
			end
		end
		return commands, error_messages
	end }
end

return M

-- The system's libarchive, for archive formats that the program can't read itself (files.libarchive). Reads each archive in a process of
-- its own, without access to files or the network.
local libarchives = require("files.libarchive")
local libraries = require("library_process.libraries")
local linux_files = require("linux.files")

-- The soname since libarchive 3.0 (2012).
local LIBRARY_NAME = "libarchive.so.13"

local M = {}

-- Uses the same library as the system's loader: from a folder in LD_LIBRARY_PATH, as on NixOS, or else the one that the loader finds by its
-- name. If there is none, reading an archive fails with an error message that says so.
function M.create_system_libarchive(options, getenv)
	--: is(options, libraries.LibraryStarterOptions); is(getenv, Function({ String }, { Optional(String) }))
	--: returns(libarchives.Libarchive)
	local start_library = nil --: is(start_library, Optional(Function({ libraries.LibraryDescription }, { Optional(libraries.Library), Optional(String) })))
	return libarchives({ now_ms = options.now_ms, schedule = options.socket.schedule }, function()
		local files = linux_files(options.c, options.memory)
		local root, library_path = files.realpath(options.root) or options.root, LIBRARY_NAME
		for folder in (getenv("LD_LIBRARY_PATH") or ""):gmatch("[^:]+") do
			local found_path = files.realpath(folder .. "/" .. LIBRARY_NAME)
			if found_path then library_path = found_path break end
		end
		local start = start_library or libraries.libraries({ c = options.c, memory = options.memory, architecture = options.architecture, root = root, socket = options.socket, now_ms = options.now_ms, log = options.log })
		start_library = start
		local description = { adapter_name = "archives", name = LIBRARY_NAME, version = "", path = library_path, directories = {}, library = library_path, permissions = libraries.no_permissions(), adapter_options = {} }
		--: is(description, libraries.LibraryDescription)
		return start(description)
	end)
end

return M

-- The system's libarchive, for the formats that nothing of our own reads (files.libarchive): each archive in a process of its own, which reaches no files and no network.
--
--   archives(opts, getenv) -> a files.libarchive's Libarchive; opts: { c, memory, architecture, root, socket, now_ms, log }, as for library_process.libraries
--
-- The library is the one that the system's loader would take: in a directory of LD_LIBRARY_PATH, which is how it's given on systems without common directories (NixOS), or else by its name.
-- Without it, reading says that it's missing.
local libarchives = require("files.libarchive")
local libraries = require("library_process.libraries")
local linux_files = require("linux.files")

-- What libarchive 3 is called since 2012 on every distribution that has it (its ABI version 13).
local NAME = "libarchive.so.13"

return function(opts, getenv)
	--: is(opts, libraries.LibraryStarterOptions); is(getenv, Function({ String }, { Optional(String) }))
	local start = nil --: is(start, Optional(Function({ libraries.LibraryDescription }, { Optional(libraries.Library), Optional(String) })))
	return libarchives({ now_ms = opts.now_ms, schedule = opts.socket.schedule }, function()
		local files = linux_files(opts.c, opts.memory)
		local root, path = files.realpath(opts.root) or opts.root, NAME
		for directory in (getenv("LD_LIBRARY_PATH") or ""):gmatch("[^:]+") do
			local there = files.realpath(directory .. "/" .. NAME)
			if there then path = there break end
		end
		local begin = start or libraries.libraries({ c = opts.c, memory = opts.memory, architecture = opts.architecture, root = root, socket = opts.socket, now_ms = opts.now_ms, log = opts.log })
		start = begin
		local what = { adapter_name = "archives", name = NAME, version = "", path = path, directories = {}, library = path, permissions = libraries.no_permissions(), adapter_options = {} } --: is(what, libraries.LibraryDescription)
		return begin(what)
	end)
end

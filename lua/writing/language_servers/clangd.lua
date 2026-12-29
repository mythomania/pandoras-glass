-- clangd (clangd.llvm.org), for C and C++.
--
-- How a file is compiled it reads from compile_commands.json or compile_flags.txt in the folder or above the file, else it guesses. It runs no compiler of theirs unless --query-driver allows it, which isn't given: so
-- headers that only another compiler knows aren't found. It indexes all files that compile_commands.json names, each time it starts, as it can't write its index into the folder (.cache/clangd).
-- Without compile_commands.json, it finds uses only in the open texts.
local server_entry = require("writing.language_servers.server_entry")

local entry = { setting_name = "clangd", people_name = "clangd", of_languages = { "c", "cpp" }, needs_root = false,
	language_ids = { c = "c", h = "c", cpp = "cpp", cc = "cpp", cxx = "cpp", ["c++"] = "cpp", hpp = "cpp", hh = "cpp", hxx = "cpp", ["h++"] = "cpp", ino = "cpp", ipp = "cpp" },
	root_names = { "compile_commands.json", "compile_flags.txt", ".clangd" }, find_start = server_entry.installed("clangd", {}) }
--: is(entry, server_entry.ServerEntry)
return entry

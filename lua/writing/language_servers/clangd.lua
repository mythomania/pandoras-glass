-- clangd (clangd.llvm.org), for C and C++.
--
-- It reads from compile_commands.json or compile_flags.txt how a file is compiled, and guesses otherwise. It would only run the project's
-- compiler with --query-driver, which isn't passed, so it doesn't find headers that only another compiler knows. It indexes all files in
-- compile_commands.json at each start, because it can't write its index to the folder (.cache/clangd). Without compile_commands.json, it
-- only finds references in open texts.
local server_entry = require("writing.language_servers.server_entry")

local entry = { setting_name = "clangd", display_name = "clangd", language_names = { "c", "cpp" }, requires_root_marker = false,
	language_id_by_extension = { c = "c", h = "c", cpp = "cpp", cc = "cpp", cxx = "cpp", ["c++"] = "cpp", hpp = "cpp", hh = "cpp", hxx = "cpp", ["h++"] = "cpp", ino = "cpp", ipp = "cpp" },
	root_marker_paths = { "compile_commands.json", "compile_flags.txt", ".clangd" }, find_start = server_entry.find_installed_server("clangd", {}) }
--: is(entry, server_entry.ServerEntry)
return entry

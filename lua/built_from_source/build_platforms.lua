-- What the builds of lua/built_from_source/native.lua and lua/built_from_source/luajit.lua share.
--
--   platforms(programs) -> { host, folder, sysroot }; programs: lua/script_host.lua
--     host() -> the platform that this runs on, such as "linux-x86_64"
--     folder(path) -> its absolute path; it's made if it isn't there
--     sysroot(arch, work, packages) -> a folder in `work` with these packages of Alpine for the other processor. Needs apk, on Alpine
return function(programs)
	local M, files = {}, programs.files
	local NAMES = { x64 = "x86_64", arm64 = "aarch64" }
	function M.host() return programs.os:lower() .. "-" .. (NAMES[programs.arch] or programs.arch) end
	function M.folder(path)
		local at = files.path_from_native_path(path) or programs.fail("which folder is " .. path .. "?")
		programs.make_dirs(at)
		return assert(files.realpath(at))
	end
	function M.sysroot(arch, work, packages)
		local root, keys = work .. "/sysroot", "/usr/share/apk/keys/" .. arch
		programs.make_dirs(root .. "/etc/apk/keys")
		for _, name in ipairs(programs.list_names(keys)) do programs.replace_file(root .. "/etc/apk/keys/" .. name, programs.read_file(keys .. "/" .. name)) end
		programs.run_or_fail({ "apk", "add", "--quiet", "--no-cache", "--root", root, "--arch", arch, "--initdb", "--no-scripts", "--repositories-file", "/etc/apk/repositories", unpack(packages) })
		return root
	end
	return M
end

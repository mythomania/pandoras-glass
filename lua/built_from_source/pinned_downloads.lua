-- The downloads that data/built_from_source/sources.txt pins, each with its version, its SHA-256 and its address.
--
--   sources(programs) -> { line, names, download, fetch }; programs: lua/script_host.lua
--     line(name) -> its fields, a list as they stand there, or nil. names(pattern) -> what the pattern captures of the names, in their order there
--     download(name, folder) -> the path of the file, which goes into the folder; its checksum is compared. Needs curl
--     fetch(name, folder) -> the folder that it unpacked to, in that one. Needs curl, and tar with what packed it
return function(programs)
	local M, lines, order = {}, {}, {}
	for line in programs.read_file(programs.root .. "/data/built_from_source/sources.txt"):gmatch("[^\n]+") do
		local fields = {}
		for field in line:gmatch("%S+") do fields[#fields + 1] = field end
		if line:find("^[^#%s]") then lines[fields[1]], order[#order + 1] = fields, fields[1] end
	end
	function M.line(name) return lines[name] end
	function M.names(pattern)
		local all = {}
		for _, name in ipairs(order) do all[#all + 1] = name:match(pattern) end
		return all
	end
	function M.download(name, folder)
		local fields = lines[name] or programs.fail("data/built_from_source/sources.txt has no " .. name)
		local version, sum, url = fields[2], fields[3], fields[4]
		local file = folder .. "/" .. url:match("[^/]*$")
		programs.run_or_fail({ "curl", "-fsSL", "-o", file, url })
		local actual = programs.sha256_hex_from_file(file)
		if actual ~= sum then programs.fail(name .. " " .. version .. " checksum mismatch: " .. actual) end
		return file
	end
	function M.fetch(name, folder)
		local file = M.download(name, folder)
		local top = programs.run_or_fail({ "tar", "-tf", file }, { output = "text" }):match("^[^/\n]*")
		programs.run_or_fail({ "tar", "-xf", file, "-C", folder })
		return folder .. "/" .. top
	end
	return M
end

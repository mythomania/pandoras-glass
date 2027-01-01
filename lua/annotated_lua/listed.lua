-- listed(files, root, is_wanted) -> the paths of the files below root that are wanted, from there on, sorted by bytes, each followed by a zero byte: what the
-- programs here read. files: files.get_file_system. Not what is in .git or in the foreign folders of repository.lua, and
-- not what a link leads to.
local on_disk = require("files.file_system")

local foreign = {}
for _, folder in ipairs(require("pdog.conventions").foreign) do foreign[folder] = true end

local function listed(files, root, is_wanted)
	--: is(files, on_disk.FileSystem); is(root, String); is(is_wanted, Function({ String }, { Boolean }))
	--: returns(String)
	local all = {}
	local function look(below)
		for _, entry in ipairs(assert((files.list_directory(below == "" and root or root .. "/" .. below)))) do
			local path = below == "" and entry.name or below .. "/" .. entry.name
			if entry.name ~= ".git" and not foreign[path] then
				if is_wanted(path) then all[#all + 1] = path end
				if entry.file_type == "dir" then look(path) end
			end
		end
	end
	look("")
	table.sort(all)
	return #all > 0 and table.concat(all, "\0") .. "\0" or ""
end
return listed

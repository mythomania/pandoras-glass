-- The folder that a tar is, into which GNU tar puts something, too: lua/pdog_tests/folder_checks.lua.
local CHECKS = require("pdog_tests.folder_checks")
local folders = require("folders.folder")
local neighbors = require("pdog_tests.neighbors")
local support = ...

local IMPLS = {}
function IMPLS.in_tar(world)
	local own, beside, all = world.directory(), world.directory(), {}
	local outer = world.folder(own.path)
	own.write("things.tar", "")
	local function look()
		local found = world.value(function(told) return folders.get_entry_by_name(outer, "things.tar", told) end)
		all.folder = world.value(function(told) return world.format("tar").read_inner_content(found.file, told) end).folder
	end
	look()
	local function pack(name)
		local ok, printed = support.run(20, "sh", "-c", 'cd "$1"; "$3" --append --file "$2" "$4"', "sh", beside.path, own.path .. "/things.tar", world.need("tar", "TAR"), name)
		assert(ok, printed)
		look()
	end
	function all.put(name, content)
		beside.write(name, content)
		pack(name)
	end
	function all.put_all(names)
		for _, name in ipairs(names) do beside.write(name, "") end
		pack(".")
	end
	return all
end

return neighbors.each(support, IMPLS, CHECKS)

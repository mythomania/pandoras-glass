-- The descriptors of files that linux.files has opened, for starting processes with them. Code without this module can only read such a
-- file.
local libc = require("c.libc")
local on_disk = require("files.file_system")

local descriptors = weak_map() --: is(descriptors, Map(on_disk.OpenFile, libc.Descriptor))
local M = {}

function M.register_descriptor(file, descriptor)
	--: is(file, on_disk.OpenFile)
	--: is(descriptor, libc.Descriptor)
	--: returns()
	descriptors[file] = descriptor
end

-- Returns nil if linux.files hasn't opened the file.
function M.descriptor_of(file)
	--: is(file, on_disk.OpenFile)
	--: returns(Optional(libc.Descriptor))
	return descriptors[file]
end

return M

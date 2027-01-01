-- The descriptor of a file that linux.files opened, for what starts processes with it. Whoever has the file elsewhere can only read it.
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

-- nil if it wasn't opened here
function M.descriptor_of(file)
	--: is(file, on_disk.OpenFile)
	--: returns(Optional(libc.Descriptor))
	return descriptors[file]
end

return M

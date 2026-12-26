-- The descriptor of a file that linux.files opened, for what starts processes with it. Whoever has the file elsewhere can only read it.
local libc = require("c.libc")
local on_disk = require("files.on_disk")

local descriptors = weak_map() --: is(descriptors, Map(on_disk.File, libc.Descriptor))
local M = {}

function M.note(file, descriptor)
	--: is(file, on_disk.File)
	--: is(descriptor, libc.Descriptor)
	descriptors[file] = descriptor
end

-- nil if it wasn't opened here
function M.descriptor_of(file)
	--: is(file, on_disk.File)
	return descriptors[file]
end
--: is_function(M.descriptor_of, { on_disk.File }, { Optional(libc.Descriptor) })

return M

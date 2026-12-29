-- build.lua <repository> <directory> [argument]...: runs lua/annotated_lua/page.lua with the files of this computer. See page/build.
local root, directory = ...
local sandbox = dofile(root .. "/lua/sandbox.lua")
sandbox.modules(root .. "/lua/").install()
local given = dofile(root .. "/lua/linux.lua")({ root = root, only_c = true })
local files = require("linux.files")(given.c, given.memory).on_disk()
root = assert(files.realpath(root))
if directory:sub(1, 1) ~= "/" then directory = assert(files.cwd()) .. "/" .. directory end
os.exit(loadfile(root .. "/lua/annotated_lua/start.lua")({ sandbox = sandbox, directory = root .. "/lua/annotated_lua/", program = "page.lua", arguments = { directory, select(3, ...) },
	outside = { files = files, root = root, unix_time = os.time } }))

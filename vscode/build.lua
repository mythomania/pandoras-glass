-- build.lua <repository> <directory>: runs check/extension.lua with the files of this computer. See vscode/build.
local root, directory = ...
if not directory then
	io.stderr:write("vscode/build <directory>\n")
	os.exit(1)
end
local sandbox = dofile(root .. "/lua/sandbox.lua")
sandbox.modules(root .. "/lua/").install()
local given = dofile(root .. "/lua/linux.lua")({ root = root, only_c = true })
local files = require("linux.files")(given.c, given.memory).on_disk()
root = assert(files.realpath(root))
if directory:sub(1, 1) ~= "/" then directory = assert(files.cwd()) .. "/" .. directory end
os.exit(loadfile(root .. "/check/start.lua")({ sandbox = sandbox, directory = root .. "/check/", program = "extension.lua", arguments = { directory },
	outside = { files = files, root = root } }))

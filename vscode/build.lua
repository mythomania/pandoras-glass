-- build.lua <repository> <file>: runs lua/annotated_lua/extension.lua with the files of this computer, and packs what it makes. See vscode/build.
local root, path = ...
if not path then
	io.stderr:write("vscode/build <file.vsix>\n")
	os.exit(1)
end
local sandbox = dofile(root .. "/lua/sandbox.lua")
sandbox.modules(root .. "/lua/").install()
local given = dofile(root .. "/lua/linux.lua")({ root = root, only_c = true })
local files = require("linux.files")(given.c, given.memory).on_disk()
root = assert(files.realpath(root))
if path:sub(1, 1) ~= "/" then path = assert(files.cwd()) .. "/" .. path end
local made = {}
local is_made = loadfile(root .. "/lua/annotated_lua/start.lua")({ sandbox = sandbox, directory = root .. "/lua/annotated_lua/", program = "extension.lua", arguments = {},
	outside = { files = files, root = root, add = function(name, text) made[name] = text end } })
if not is_made then os.exit(1) end
local manifest = assert(files.read_file(root .. "/vscode/package.json"))
assert(files.replace_file(path, require("packages.vsix")(require("inflate")(given.memory).crc32, manifest, made), true))
print("made " .. path)

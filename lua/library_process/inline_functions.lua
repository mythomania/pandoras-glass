-- Makes a library of the inline functions in headers, for library_process.libraries with how = "headers":
--
--   bin/luajit lua/library_process/inline_functions.lua OUT.c DIRECTORY[,DIRECTORY...] HEADER[,HEADER...] [WHERE]
--
-- Only functions declared below the first directory, or whose path has WHERE in it, are taken. Then a compiler of the system makes it, linked with the
-- library itself so that one file has both:
--   cc -shared -fPIC -O1 -w -I... -o OUT.so OUT.c -Wl,--no-as-needed -Wl,-rpath,... libpipewire-0.3.so
local out, directories, headers, where = ...
local root = arg and arg[0]:match("^(.*)/lua/library_process/") or "."
local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")

local function read(path)
	local file = io.open(path, "rb")
	local bytes = file and file:read("*a")
	if file then file:close() end
	return bytes
end
local function split(text)
	local list = {}
	for one in text:gmatch("[^,]+") do list[#list + 1] = one end
	return list
end

local c = root .. "/data/c/"
local paths = {}
for _, directory in ipairs(split(directories)) do paths[#paths + 1] = directory .. "/" end
local first = paths[1]
for _, directory in ipairs({ "LIBC/", "linux/ARCH/", "linux/" }) do paths[#paths + 1] = c .. directory end
local names = split(headers)
local library, trouble = modules.require("bind.library")({ name = "", version = "", headers = names, directories = paths, defines = {}, claims = {}, root = "", kept = "", builds = {} }, read, jit.arch == "arm64" and "linux-aarch64" or "linux-x86_64")
if not library then error(trouble.file .. ": " .. trouble.message, 0) end
local text, done = modules.require("bind.inline_functions")(library.header, names, function(file) return file:sub(1, #first) == first or where ~= nil and file:find(where, 1, true) ~= nil end)
local file = assert(io.open(out, "wb"))
file:write(text)
file:close()
print(#done .. " functions")

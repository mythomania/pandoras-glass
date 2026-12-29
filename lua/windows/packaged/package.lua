-- Puts together a download for Windows: all that is needed to run the program, as a ZIP file with one folder, "everything", in it. Runs on Linux, with git and coreutils.
--
--   bin/luajit lua/windows/packaged/package.lua LANGUAGES OUT.zip
--
-- LANGUAGES: the grammars, as `bin/luajit lua/built_from_source/native.lua DIR windows-x86_64 languages` writes them into DIR/languages. They aren't in the repository. Everything else is what git has here, as it is in the working tree.
-- Also writes OUT.zip.sha256, and says how large it is. It publishes nothing. Whoever does has to put the sources of FFmpeg and dav1d (data/built_from_source/sources.txt) beside it, as the LGPL wants them from the same place.
local root = arg[0]:match("^(.*)/lua/windows/packaged/[^/]*$") or "."
local languages, out = arg[1], arg[2]
if not languages or not out then
	io.stderr:write("Usage: bin/luajit lua/windows/packaged/package.lua LANGUAGES OUT.zip\n")
	os.exit(1)
end
local TOP = "everything/"
local NATIVE = "native/windows-x86_64/"

local function quoted(text) return "'" .. text:gsub("'", "'\\''") .. "'" end
local function said(command)
	local pipe = assert(io.popen(command, "r"))
	local text = pipe:read("*a")
	assert(pipe:close(), command)
	return text
end
local function content(path)
	local file = assert(io.open(path, "rb"))
	local bytes = file:read("*a")
	file:close()
	return bytes
end
local function number(value, bytes)
	local text = {}
	for i = 1, bytes do text[i], value = string.char(value % 256), math.floor(value / 256) end
	return table.concat(text)
end

-- What it consists of, by the name that it gets.
local files, names = {}, {}
local function add(name, path)
	assert(not files[name], name)
	files[name], names[#names + 1] = path, name
end
local git = "git -C " .. quoted(root) .. " "
for name in said(git .. "ls-files -z bin/everything.exe bin/luajit.exe bin/lua " .. NATIVE .. " lua data licenses"):gmatch("[^%z]+") do
	-- What is kept of bindings for Linux
	if not name:find("^data/c/kept/.*%.linux%-") then add(name, root .. "/" .. name) end
end
add("README.txt", root .. "/data/built_from_source/windows/download.txt")
for name in ("bin/everything.exe bin/luajit.exe bin/lua/jit/vmdef.lua " .. NATIVE .. "win.dll " .. NATIVE .. "shut.dll " .. NATIVE .. "colors.dll " .. NATIVE .. "ffmpeg.dll " .. NATIVE .. "harfbuzz.dll " .. NATIVE .. "sqlite.dll " .. NATIVE .. "tls.dll"):gmatch("%S+") do
	assert(files[name], "git doesn't have " .. name)
end
local grammars = 0
for name in content(languages .. "/checksums.txt"):gmatch("%x+ [ *]([^\n]+)") do
	add(NATIVE .. "languages/" .. name .. ".gz", languages .. "/" .. name .. ".gz")
	grammars = grammars + 1
end
assert(grammars > 0, "there are no grammars")
add(NATIVE .. "languages/checksums.txt", languages .. "/checksums.txt")
table.sort(names)

local work = said("mktemp -d"):gsub("\n$", "")
local list = {}
for _, name in ipairs(names) do list[#list + 1] = files[name] .. "\0" end
local paths = assert(io.open(work .. "/paths", "wb"))
paths:write(table.concat(list))
paths:close()
local sums, at = {}, 0
for sum in said("xargs -0 sha256sum -b < " .. quoted(work .. "/paths")):gmatch("\\?(%x+) [^\n]+\n") do
	at = at + 1
	sums[at] = sum .. " *" .. names[at] .. "\n"
end
assert(at == #names, "a checksum is missing")
local summary = assert(io.open(work .. "/checksums.txt", "wb"))
summary:write(table.concat(sums))
summary:close()
add("checksums.txt", work .. "/checksums.txt")

-- APPNOTE.TXT of PKWARE, 4.3.7 and 4.3.12. gzip packs, and has the CRC-32 at its end. The time is that of the last commit, so the same files give the same download.
local when = os.date("!*t", tonumber(said(git .. "log -1 --format=%ct")))
local time = number(when.hour * 2048 + when.min * 32 + math.floor(when.sec / 2), 2) .. number((when.year - 1980) * 512 + when.month * 32 + when.day, 2)
local zip, listed, offset, plain = assert(io.open(out, "wb")), {}, 0, 0
for _, name in ipairs(names) do
	local bytes = content(files[name])
	local packed = said("gzip -9nc < " .. quoted(files[name]))
	local crc, method, data = packed:sub(-8, -5), 8, packed:sub(11, -9)
	if #data >= #bytes then method, data = 0, bytes end
	local about = number(20, 2) .. number(0x800, 2) .. number(method, 2) .. time .. crc .. number(#data, 4) .. number(#bytes, 4) .. number(#(TOP .. name), 2) .. number(0, 2)
	zip:write("PK\3\4", about, TOP, name, data)
	listed[#listed + 1] = "PK\1\2" .. number(20, 2) .. about .. number(0, 10) .. number(offset, 4) .. TOP .. name
	offset, plain = offset + 30 + #TOP + #name + #data, plain + #bytes
end
local directory = table.concat(listed)
zip:write(directory, "PK\5\6", number(0, 4), number(#names, 2), number(#names, 2), number(#directory, 4), number(offset, 4), number(0, 2))
assert(zip:close())
os.remove(work .. "/paths")
os.remove(work .. "/checksums.txt")
os.remove(work)
local folder, name = out:match("^(.*)/([^/]*)$")
assert(os.execute("cd " .. quoted(folder or ".") .. " && sha256sum -b " .. quoted(name or out) .. " > " .. quoted((name or out) .. ".sha256")) == 0)
print(("%d files, %d grammars, %.1f MB, unpacked %.1f MB"):format(#names, grammars, (offset + #directory + 22) / 1e6, plain / 1e6))
print((content(out .. ".sha256"):gsub("\n$", "")))

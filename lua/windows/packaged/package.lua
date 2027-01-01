-- Creates the download for Windows: a ZIP file that contains everything that the program needs, in the folder "pdog". Runs on Linux, and
-- needs git, gzip, findutils and coreutils.
--
--   bin/luajit lua/windows/packaged/package.lua LANGUAGES OUT.zip
--
-- LANGUAGES: The folder with the grammars, which aren't in the repository. `bin/luajit lua/built_from_source/native.lua DIR windows-x86_64
-- languages` writes them to DIR/languages. All other files are those that git tracks, with the content that they have in the working tree.
-- Also writes OUT.zip.sha256, and prints the size. Doesn't publish anything. If you publish the download, also publish the sources of
-- FFmpeg and dav1d (data/built_from_source/sources.txt) in the same place, because the LGPL requires it.
local root = arg[0]:match("^(.*)/lua/windows/packaged/[^/]*$") or "."
local languages_folder_path, zip_path = arg[1], arg[2]
if not languages_folder_path or not zip_path then
	io.stderr:write("Usage: bin/luajit lua/windows/packaged/package.lua LANGUAGES OUT.zip\n")
	os.exit(1)
end
local ROOT_FOLDER = "pdog/"
local NATIVE_FOLDER = "native/windows-x86_64/"

local function quote_shell_argument(text) return "'" .. text:gsub("'", "'\\''") .. "'" end
local function read_command_output(command)
	local process = assert(io.popen(command, "r"))
	local text = process:read("*a")
	assert(process:close(), command)
	return text
end
local function read_file(path)
	local file = assert(io.open(path, "rb"))
	local bytes = file:read("*a")
	file:close()
	return bytes
end
local function encode_little_endian(value, byte_count)
	local characters = {}
	for byte_index = 1, byte_count do characters[byte_index], value = string.char(value % 256), math.floor(value / 256) end
	return table.concat(characters)
end

-- The names are the paths in the ZIP file, without ROOT_FOLDER.
local source_path_by_name, names = {}, {}
local function add_file(name, source_path)
	assert(not source_path_by_name[name], name)
	source_path_by_name[name], names[#names + 1] = source_path, name
end
local git_command = "git -C " .. quote_shell_argument(root) .. " "
for name in read_command_output(git_command .. "ls-files -z bin/pdog.exe bin/luajit.exe bin/lua " .. NATIVE_FOLDER .. " lua data licenses"):gmatch("[^%z]+") do
	-- Skip the saved bindings for Linux.
	if not name:find("^data/c/kept/.*%.linux%-") then add_file(name, root .. "/" .. name) end
end
add_file("README.txt", root .. "/data/built_from_source/windows/download.txt")
for name in ("bin/pdog.exe bin/luajit.exe bin/lua/jit/vmdef.lua " .. NATIVE_FOLDER .. "win.dll " .. NATIVE_FOLDER .. "shut.dll " .. NATIVE_FOLDER .. "colors.dll " .. NATIVE_FOLDER .. "ffmpeg.dll " .. NATIVE_FOLDER .. "harfbuzz.dll " .. NATIVE_FOLDER .. "sqlite.dll " .. NATIVE_FOLDER .. "tls.dll"):gmatch("%S+") do
	assert(source_path_by_name[name], "git doesn't have " .. name)
end
local grammar_count = 0
for name in read_file(languages_folder_path .. "/checksums.txt"):gmatch("%x+ [ *]([^\n]+)") do
	add_file(NATIVE_FOLDER .. "languages/" .. name .. ".gz", languages_folder_path .. "/" .. name .. ".gz")
	grammar_count = grammar_count + 1
end
assert(grammar_count > 0, "there are no grammars")
add_file(NATIVE_FOLDER .. "languages/checksums.txt", languages_folder_path .. "/checksums.txt")
table.sort(names)

local work_folder_path = read_command_output("mktemp -d"):gsub("\n$", "")
local source_paths = {}
for _, name in ipairs(names) do source_paths[#source_paths + 1] = source_path_by_name[name] .. "\0" end
local paths_file = assert(io.open(work_folder_path .. "/paths", "wb"))
paths_file:write(table.concat(source_paths))
paths_file:close()
local checksum_lines, file_index = {}, 0
for checksum in read_command_output("xargs -0 sha256sum -b < " .. quote_shell_argument(work_folder_path .. "/paths")):gmatch("\\?(%x+) [^\n]+\n") do
	file_index = file_index + 1
	checksum_lines[file_index] = checksum .. " *" .. names[file_index] .. "\n"
end
assert(file_index == #names, "a checksum is missing")
local checksums_file = assert(io.open(work_folder_path .. "/checksums.txt", "wb"))
checksums_file:write(table.concat(checksum_lines))
checksums_file:close()
add_file("checksums.txt", work_folder_path .. "/checksums.txt")

-- The format is described in PKWARE's APPNOTE.TXT, sections 4.3.7 and 4.3.12. gzip provides the compressed data and, at its end, the
-- CRC-32. All entries have the time of the last commit, so the same files result in the same download.
local commit_date = os.date("!*t", tonumber(read_command_output(git_command .. "log -1 --format=%ct")))
local dos_timestamp = encode_little_endian(commit_date.hour * 2048 + commit_date.min * 32 + math.floor(commit_date.sec / 2), 2) .. encode_little_endian((commit_date.year - 1980) * 512 + commit_date.month * 32 + commit_date.day, 2)
local zip_file, central_directory_parts, local_header_offset, uncompressed_byte_count = assert(io.open(zip_path, "wb")), {}, 0, 0
for _, name in ipairs(names) do
	local bytes = read_file(source_path_by_name[name])
	local gzip_content = read_command_output("gzip -9nc < " .. quote_shell_argument(source_path_by_name[name]))
	local crc, compression_method, data = gzip_content:sub(-8, -5), 8, gzip_content:sub(11, -9)
	if #data >= #bytes then compression_method, data = 0, bytes end
	local entry_header = encode_little_endian(20, 2) .. encode_little_endian(0x800, 2) .. encode_little_endian(compression_method, 2) .. dos_timestamp .. crc .. encode_little_endian(#data, 4) .. encode_little_endian(#bytes, 4) .. encode_little_endian(#(ROOT_FOLDER .. name), 2) .. encode_little_endian(0, 2)
	zip_file:write("PK\3\4", entry_header, ROOT_FOLDER, name, data)
	central_directory_parts[#central_directory_parts + 1] = "PK\1\2" .. encode_little_endian(20, 2) .. entry_header .. encode_little_endian(0, 10) .. encode_little_endian(local_header_offset, 4) .. ROOT_FOLDER .. name
	local_header_offset, uncompressed_byte_count = local_header_offset + 30 + #ROOT_FOLDER + #name + #data, uncompressed_byte_count + #bytes
end
local central_directory = table.concat(central_directory_parts)
zip_file:write(central_directory, "PK\5\6", encode_little_endian(0, 4), encode_little_endian(#names, 2), encode_little_endian(#names, 2), encode_little_endian(#central_directory, 4), encode_little_endian(local_header_offset, 4), encode_little_endian(0, 2))
assert(zip_file:close())
os.remove(work_folder_path .. "/paths")
os.remove(work_folder_path .. "/checksums.txt")
os.remove(work_folder_path)
local zip_folder_path, zip_file_name = zip_path:match("^(.*)/([^/]*)$")
assert(os.execute("cd " .. quote_shell_argument(zip_folder_path or ".") .. " && sha256sum -b " .. quote_shell_argument(zip_file_name or zip_path) .. " > " .. quote_shell_argument((zip_file_name or zip_path) .. ".sha256")) == 0)
print(("%d files, %d grammars, %.1f MB, unpacked %.1f MB"):format(#names, grammar_count, (local_header_offset + #central_directory + 22) / 1e6, uncompressed_byte_count / 1e6))
print((read_file(zip_path .. ".sha256"):gsub("\n$", "")))

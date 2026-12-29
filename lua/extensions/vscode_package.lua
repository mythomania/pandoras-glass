-- Reads an extension for VS Code and its relatives from the folder that it's in: the "extension" folder of a .vsix file, or where a program has installed it.
--
--   vscode_package.read(folder, told) -> a Running. told: an ExtensionPackage; it fails if the folder has no package.json that can be read
--   vscode_package.find_inside(folder, told): the "extension" folder of an opened .vsix file, which is all of the file that is installed
--   ExtensionPackage: package_manifest: extensions.vscode_manifest's. readme_text: of its readme as it's written, cut off after MOST_README bytes; nil: there is none
--     file_count, content_bytes: how many files there are and their size, as the archive or the disk says. is_all_counted: false where there are more than MOST_FILES
--     compiled_files: the paths of those that are compiled programs or libraries, by their endings, or by how they begin where they have none
local files = require("files.file")
local folders = require("folders.folder")
local manifests = require("extensions.vscode_manifest")
local results = require("results")
local texts = require("unicode.texts")

local M = {}

--: ExtensionPackage = {
--:   package_manifest = manifests.ExtensionManifest,
--:   readme_text = Optional(String),
--:   file_count = Number,
--:   content_bytes = Number,
--:   is_all_counted = Boolean,
--:   compiled_files = List(String),
--: }

local MOST_JSON, MOST_README, MOST_FILES = 8 * 2 ^ 20, 2 ^ 19, 20000
local COMPILED = { node = true, exe = true, dll = true, so = true, dylib = true } --: is(COMPILED, Set(String))

-- ELF; Mach-O for one processor, in either byte order, and for several.
local BEGINS = { ["\127ELF"] = true, ["\207\250\237\254"] = true, ["\206\250\237\254"] = true, ["\202\254\186\190"] = true } --: is(BEGINS, Set(String))

function M.find_inside(folder, told)
	--: is(folder, folders.Folder); is(told, results.Told(folders.Folder))
	return folder.find_one("extension", function(found)
		if found.is ~= "done" then return told(found) end
		local entry = found.value
		if not entry or entry.is ~= "folder" then return told(results.failed("it has no folder “extension”")) end
		told(results.done(entry))
	end)
end
--: is_function(M.find_inside, { folders.Folder, results.Told(folders.Folder) }, { results.Running })

function M.read(folder, told)
	--: is(folder, folders.Folder); is(told, results.Told(ExtensionPackage))
	local steps = results.steps()

	-- The text of a file, at most this much of it, and whether that is all.
	local function read_text(file, most, next_)
		--: is(file, files.File); is(most, Number); is(next_, Function({ String, Boolean }, {}))
		steps.now(file.read_part({ from_byte = 0, count_bytes = most + 1 }, function(read)
			if read.is ~= "done" then return told(read) end
			next_(read.value:sub(1, most), #read.value <= most)
		end))
	end
	--: is_function(read_text, { files.File, Number, Function({ String, Boolean }, {}) }, {})

	local function count(manifest, readme)
		--: is(manifest, manifests.ExtensionManifest); is(readme, Optional(String))
		local package = { package_manifest = manifest, readme_text = readme, file_count = 0, content_bytes = 0, is_all_counted = true, compiled_files = {} } --: is(package, ExtensionPackage)
		local waiting = { { unread_folder = folder, path_there = "" } } --: is(waiting, List({ unread_folder = folders.Folder, path_there = String }))
		local nameless = {} --: is(nameless, List({ nameless_file = files.File, nameless_path = String }))
		-- One that can't be read isn't what the page is for, so it's left out.
		local function look_into(i)
			--: is(i, Number)
			local one = nameless[i]
			if not one then
				table.sort(package.compiled_files)
				return told(results.done(package))
			end
			steps.now(one.nameless_file.read_part({ from_byte = 0, count_bytes = 4 }, function(read)
				if read.is == "stopped" then return told(read) end
				if read.is == "done" and BEGINS[read.value:sub(1, 4)] then package.compiled_files[#package.compiled_files + 1] = one.nameless_path else end
				look_into(i + 1)
			end))
		end
		--: is_function(look_into, { Number }, {})
		local function look()
			local place = table.remove(waiting)
			if not place then return look_into(1) end
			steps.now(results.list_all(place.unread_folder.list, function(listed)
				if listed.is ~= "done" then return told(listed) end
				for _, entry in ipairs(listed.value) do
					if package.file_count >= MOST_FILES then
						package.is_all_counted = false
						return look_into(1)
					end
					if entry.is == "folder" then waiting[#waiting + 1] = { unread_folder = entry, path_there = place.path_there .. entry.name .. "/" }
					else
						package.file_count = package.file_count + 1
						if entry.is == "file" then
							package.content_bytes = package.content_bytes + (entry.file.size_bytes or 0)
							local ending, path = entry.name:match("%.([^.]+)$"), place.path_there .. entry.name
							if not ending then nameless[#nameless + 1] = { nameless_file = entry.file, nameless_path = path }
							elseif COMPILED[texts.fold(ending)] then package.compiled_files[#package.compiled_files + 1] = path end
						else end
					end
				end
				look()
			end))
		end
		--: is_function(look, {}, {})
		look()
	end
	--: is_function(count, { manifests.ExtensionManifest, Optional(String) }, {})

	steps.now(results.list_all(folder.list, function(listed)
		if listed.is ~= "done" then return told(listed) end
		local manifest_file, translations, readme = nil, nil, nil --: is(manifest_file, Optional(folders.PlacedFile)); is(translations, Optional(folders.PlacedFile)); is(readme, Optional(folders.PlacedFile))
		for _, entry in ipairs(listed.value) do
			if entry.is ~= "file" then continue end
			local name = texts.fold(entry.name)
			if entry.name == "package.json" then manifest_file = entry
			elseif entry.name == "package.nls.json" then translations = entry
			-- As VS Code finds it (extensionsScannerService.ts).
			elseif name == "readme.md" or name == "readme.txt" or name == "readme" then readme = entry end
		end
		if not manifest_file then return told(results.failed("it has no package.json")) end
		read_text(manifest_file.file, MOST_JSON, function(text, is_all)
			if not is_all then return told(results.failed("its package.json is too large")) end
			local function go_on(translated)
				--: is(translated, Optional(String))
				local manifest, why = manifests.read(text, translated)
				if not manifest then return told(results.failed(why or "its package.json can't be read")) end
				local file = readme
				if not file then return count(manifest, nil) end
				read_text(file.file, MOST_README, function(read, is_whole)
					-- Cut off at the end of a line.
					count(manifest, is_whole and read or read:match("^(.*)\n") or "")
				end)
			end
			--: is_function(go_on, { Optional(String) }, {})
			local file = translations
			if not file then return go_on(nil) end
			read_text(file.file, MOST_JSON, function(translated, is_whole) go_on(is_whole and translated or nil) end)
		end)
	end))
	return steps.running
end
--: is_function(M.read, { folders.Folder, results.Told(ExtensionPackage) }, { results.Running })

return M

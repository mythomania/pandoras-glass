-- The files that are made for other programs, in the cache.
--
--   given_files(file_system, create_app_folder, get_current_unix_seconds) -> given: file_with(name, content) -> the path of a file with it, or nil. address_with(name, content): the same as an address. place(key) -> a folder of its own for what is unpacked, or nil.
--     holds(path): whether it's in there, so that it's removed one day
local app_folders = require("files.app_folders")
local file_systems = require("files.file_system")
local percent = require("web.percent_encoding")

return function(file_system, create_app_folder, get_current_unix_seconds)
	--: is(file_system, file_systems.FileSystem); is(create_app_folder, Function({ app_folders.AppFolderKind }, { Optional(String), Optional(String) })); is(get_current_unix_seconds, Function({}, { Number }))
	local hash = require("web.hash")
	local function made(path) return file_system.create_private_directories(path) and path or nil end
	-- Pictures that are only seen in part have no file, and other programs want one. By their content, so that the same one is there once. After a week nobody needs one any more (seconds).
	local cache, KEPT_FOR = create_app_folder("cache"), 7 * 86400
	local given = cache and made(cache .. "/given")
	-- With all in it, as what was unpacked for another program can be a folder (docs/archives.md). Links aren't followed.
	local function remove_given(path)
		--: is(path, String)
		--: returns()
		for _, each in ipairs(file_system.list_directory(path) or {}) do
			local own = path .. "/" .. each.name
			local there = file_system.status(own)
			if there and there.file_type == "dir" then remove_given(own) else file_system.remove_file_or_link(own) end
		end
		file_system.remove_empty_directory(path)
	end
	local all = given and file_system.list_directory(given) or {}
	for _, one in ipairs(all) do
		local own = (given or "") .. "/" .. one.name
		local there = file_system.status(own)
		if there and there.file_type == "dir" and there.mtime < get_current_unix_seconds() - KEPT_FOR then remove_given(own) end
	end
	local function file_with(name, content)
		--: is(name, String); is(content, String)
		--: returns(Optional(String))
		local place = given and made(given .. "/" .. hash.hex_from_bytes(hash.sha256(content)):sub(1, 24))
		local path = place and place .. "/" .. name:gsub("/", " ")
		local there = path and file_system.status(path)
		if not path or not (there and there.size == #content or file_system.replace_file_without_sync(path, content)) then return nil end
		return path
	end
	return { file_with = file_with, address_with = function(name, content)
		local path = file_with(name, content)
		return path and percent.file_url_from_path(path)
	end, place = function(key) return given and made(given .. "/" .. key) or nil end, holds = function(path)
		--: is(path, String)
		return given ~= nil and path:sub(1, #given + 1) == given .. "/"
	end }
end

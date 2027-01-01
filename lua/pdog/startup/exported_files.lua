-- The files that are made for other programs, in the cache.
--
--   given_files({ sys }) -> given: file_with(name, content) -> the path of a file with it, or nil. address_with(name, content): the same as an address. place(key) -> a folder of its own for what is unpacked, or nil.
--     holds(path): whether it's in there, so that it's removed one day
local abilities = require("computer.platform_interface")
local percent = require("web.percent_encoding")

--: Options = { sys = abilities.Computer }

return function(o)
	--: is(o, Options)
	local sys, hash = o.sys, require("web.hash")
	local function made(path) return sys.files.create_private_directories(path) and path or nil end
	-- Pictures that are only seen in part have no file, and other programs want one. By their content, so that the same one is there once. After a week nobody needs one any more (seconds).
	local cache, KEPT_FOR = sys.create_app_folder("cache"), 7 * 86400
	local given = cache and made(cache .. "/given")
	-- With all in it, as what was unpacked for another program can be a folder (docs/archives.md). Links aren't followed.
	local function remove_given(path)
		--: is(path, String)
		--: returns()
		for _, each in ipairs(sys.files.list_directory(path) or {}) do
			local own = path .. "/" .. each.name
			local there = sys.files.status(own)
			if there and there.file_type == "dir" then remove_given(own) else sys.files.remove_file_or_link(own) end
		end
		sys.files.remove_empty_directory(path)
	end
	local all = given and sys.files.list_directory(given) or {}
	for _, one in ipairs(all) do
		local own = (given or "") .. "/" .. one.name
		local there = sys.files.status(own)
		if there and there.file_type == "dir" and there.mtime < sys.now_unix_seconds() - KEPT_FOR then remove_given(own) end
	end
	local function file_with(name, content)
		--: is(name, String); is(content, String)
		--: returns(Optional(String))
		local place = given and made(given .. "/" .. hash.hex_from_bytes(hash.sha256(content)):sub(1, 24))
		local path = place and place .. "/" .. name:gsub("/", " ")
		local there = path and sys.files.status(path)
		if not path or not (there and there.size == #content or sys.replace_file_without_sync(path, content)) then return nil end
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

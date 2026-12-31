-- Where the library is that writes pictures in more formats than the program does itself (WebP, AVIF, GIF): lua/built_from_source/image_encoder_build.lua builds it into the person's data folder, as it's too large
-- to come with the program (docs/converting.md, section 7).
--
--   libraries.find({ files, root, architecture, folder }) -> find() -> the library as linux.lua takes it, or nil and what to tell the person. folder: where it's put; nil: nowhere
--     It's looked for each time, so nothing has to be restarted after it was built
local file_system = require("files.file_system")

-- As lua/built_from_source/image_encoder_build.lua builds it: its SHA-256, which is its file's name, too, and its size in bytes. lua/built_from_source/image_encoder_build.lua reads this line.
--: ImageEncoderBuild = { sha256 = String, byte_count = Number }
local BUILDS = {
	x86_64 = { sha256 = "1bf566e0c74e2ef53bd5fce035d3961b4b203f5d63f67ab1de8eefd3cfc93023", byte_count = 6557120 },
}
--: is(BUILDS, Map(String, ImageEncoderBuild))

local M = {}

--: LibraryFinderOptions = { files = file_system.Files, root = String, architecture = String, folder = Optional(String) }

function M.create_library_finder(o)
	--: is(o, LibraryFinderOptions)
	--: returns(Function({}, { Optional(String), Optional(String) }))
	return function()
		local build, folder = BUILDS[o.architecture], o.folder
		if not build or not folder then return nil, "Writing WebP, AVIF and GIF isn't supported on this platform." end
		-- What it consists of was compared when it was put there. lua/bind looks at all of it again whenever it's loaded.
		local path = folder .. "/" .. build.sha256 .. ".so"
		local file_status = o.files.stat(path)
		if file_status and file_status.size == build.byte_count then return "write=" .. path end
		local root = o.files.realpath(o.root) or o.root
		return nil, "WebP, AVIF and GIF need a library that isn't installed. To build it, run " .. o.files.native_path_from_path(root .. "/bin/luajit") .. " " .. o.files.native_path_from_path(root .. "/lua/built_from_source/image_encoder_build.lua") .. "."
	end
end

return M

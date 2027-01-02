-- Finds the library that writes the image formats that the app has no encoder for (WebP, AVIF, GIF).
-- lua/built_from_source/image_encoder_build.lua builds it into the user's data folder, because it's too large to come with the app
-- (docs/converting.md, "Image, audio and video encoders").
local file_system = require("files.file_system")

-- The libraries that lua/built_from_source/image_encoder_build.lua builds. sha256 is also the name of the file.
--: ImageEncoderBuild = { sha256 = String, byte_count = Number }
local BUILDS = {
	x86_64 = { sha256 = "1bf566e0c74e2ef53bd5fce035d3961b4b203f5d63f67ab1de8eefd3cfc93023", byte_count = 6557120 },
}
--: is(BUILDS, Map(String, ImageEncoderBuild))

local M = {}

-- folder: Where the built library is, or nil if nothing can be installed.
--: LibraryFinderOptions = { files = file_system.FileSystem, root = String, architecture = String, folder = Optional(String) }

-- create_library_finder(options): Returns find(), which returns the library in the form that linux.lua loads, or nil and a message for the
-- user. find() checks the folder each time, so a newly built library works without a restart.
function M.create_library_finder(options)
	--: is(options, LibraryFinderOptions)
	--: returns(Function({}, { Optional(String), Optional(String) }))
	return function()
		local build, folder = BUILDS[options.architecture], options.folder
		if not build or not folder then return nil, "Writing WebP, AVIF and GIF isn't supported on this platform." end
		-- The hash was verified when the file was installed. lua/bind verifies it again whenever the library is loaded.
		local path = folder .. "/" .. build.sha256 .. ".so"
		local file_status = options.files.stat(path)
		if file_status and file_status.size == build.byte_count then return "write=" .. path end
		local root = options.files.realpath(options.root) or options.root
		return nil, "WebP, AVIF and GIF need a library that isn't installed. To build it, run " .. options.files.native_path_from_path(root .. "/bin/luajit") .. " " .. options.files.native_path_from_path(root .. "/lua/built_from_source/image_encoder_build.lua") .. "."
	end
end

return M

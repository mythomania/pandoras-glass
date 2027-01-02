-- Finds the libraries that write the image formats that the app has no encoder of its own for (WebP, AVIF).
-- lua/built_from_source/image_encoder_build.lua builds them into the user's data folder, because they're too large to come with the app
-- (docs/converting.md, "Image, audio and video encoders").
local file_system = require("files.file_system")

-- The libraries that lua/built_from_source/image_encoder_build.lua builds, by name and processor. sha256 is also the name of the file.
--: ImageEncoderBuild = { sha256 = String, byte_count = Number }
local BUILDS = {
	webp = {
		x86_64 = { sha256 = "dc07c37a807f606950bca350ec4086e200e08807ba3cfec7236f1a552ebc5f30", byte_count = 591824 },
	},
	avif = {
		x86_64 = { sha256 = "eb79479f034265789f33207d388c1260096497200ef92457973369887778a7aa", byte_count = 6131040 },
	},
}
--: is(BUILDS, Map(String, Map(String, ImageEncoderBuild)))
local FORMAT_NAMES = { webp = "WebP", avif = "AVIF" } --: is(FORMAT_NAMES, Map(String, String))

local M = {}

-- encoder_library_name: "webp" or "avif". folder: Where built libraries are, or nil if nothing can be installed.
--: LibraryFinderOptions = { files = file_system.FileSystem, root = String, architecture = String, folder = Optional(String), encoder_library_name = String }

-- create_encoder_library_finder(options): Returns find(), which returns the library in the form that linux.lua loads, as a list, or nil and a
-- message for the user. find() checks the folder each time, so a newly built library works without a restart.
function M.create_encoder_library_finder(options)
	--: is(options, LibraryFinderOptions)
	--: returns(Function({}, { Optional(List(String)), Optional(String) }))
	local library_name = options.encoder_library_name
	local format_name = FORMAT_NAMES[library_name] or library_name
	return function()
		local builds_by_architecture = BUILDS[library_name]
		local build, folder = builds_by_architecture and builds_by_architecture[options.architecture], options.folder
		if not build or not folder then return nil, "Writing " .. format_name .. " isn't supported on this platform." end
		-- The hash was verified when the file was installed. lua/bind verifies it again whenever the library is loaded.
		local path = folder .. "/" .. build.sha256 .. ".so"
		local file_status = options.files.stat(path)
		if file_status and file_status.size == build.byte_count then return { library_name .. "=" .. path } end
		local root = options.files.realpath(options.root) or options.root
		return nil, format_name .. " needs a library that isn't installed. To build it, run " .. options.files.native_path_from_path(root .. "/bin/luajit") .. " " .. options.files.native_path_from_path(root .. "/lua/built_from_source/image_encoder_build.lua") .. " " .. library_name .. "."
	end
end

return M

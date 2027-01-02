-- Builds the libraries that write WebP (libwebp) and AVIF (libavif with libaom), and puts each into the user's data folder, where
-- lua/image/libraries.lua finds it (lua/built_from_source/user_library_build.lua).
--
--   bin/luajit lua/built_from_source/image_encoder_build.lua [webp|avif]...
--
-- Without a name, both. Needs: x86_64 Linux, curl, tar with gzip, and bubblewrap (bwrap); 700 MB of room until it's done, and about
-- 170 MB of downloads. JOBS: how many programs run at once; by default, half as many as there are processors.
local ROOT = arg[0]:match("^(.*)/lua/built_from_source/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local programs = dofile(ROOT .. "/lua/script_host.lua")(ROOT, modules)
local LIBRARY_NAMES = { "webp", "avif" }
local LIBRARIES = {
	webp = { packages = {}, thing = "libwebp", done = "pictures can be saved as WebP now" },
	avif = { packages = { "cmake", "nasm", "perl" }, thing = "libavif and libaom", done = "pictures can be saved as AVIF now" },
}
local requested_names = { ... }
programs.run_main_and_exit("image_encoder_build.lua", function()
	local build = modules.load_file(ROOT .. "/lua/built_from_source/user_library_build.lua")()(programs, modules.load_file(ROOT .. "/lua/built_from_source/pinned_downloads.lua")()(programs))
	for _, name in ipairs(#requested_names > 0 and requested_names or LIBRARY_NAMES) do
		local library = LIBRARIES[name] or programs.fail("there is no library called " .. name .. ". There are: " .. table.concat(LIBRARY_NAMES, ", "))
		build({ name = "image_encoder_build.lua", known = "lua/image/libraries.lua", library = name, file = "lib" .. name .. ".so", packages = library.packages, thing = library.thing, done = library.done })
	end
end)

-- Builds the library that writes WebP, AVIF and GIF (data/c/write/source/write.c with libwebp, libavif and libaom), and puts it into the user's data folder, where
-- lua/image/libraries.lua finds it (lua/built_from_source/user_library_build.lua).
--
--   bin/luajit lua/built_from_source/image_encoder_build.lua
--
-- Needs: x86_64 Linux, curl, tar with gzip, and bubblewrap (bwrap); 700 MB of room until it's done, and about 170 MB of downloads.
-- JOBS: how many programs run at once; by default, half as many as there are processors.
local ROOT = arg[0]:match("^(.*)/lua/built_from_source/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local programs = dofile(ROOT .. "/lua/script_host.lua")(ROOT, modules)
programs.run_main_and_exit("image_encoder_build.lua", function()
	modules.load_file(ROOT .. "/lua/built_from_source/user_library_build.lua")()(programs, modules.load_file(ROOT .. "/lua/built_from_source/pinned_downloads.lua")()(programs))({ name = "image_encoder_build.lua", known = "lua/image/libraries.lua", library = "write",
		file = "libwrite.so", packages = { "cmake", "nasm", "perl" }, thing = "it", done = "pictures can be saved as WebP, AVIF and GIF now" })
end)

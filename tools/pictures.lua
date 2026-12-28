-- Builds the library that writes WebP, AVIF and GIF (tools/write.c with libwebp, libavif and libaom), and puts it into the user's data folder, where
-- lua/picture/libraries.lua finds it (tools/at_home.lua).
--
--   bin/luajit tools/pictures.lua
--
-- Needs: x86_64 Linux, curl, tar with gzip, and bubblewrap (bwrap); 700 MB of room until it's done, and about 170 MB of downloads.
-- JOBS: how many programs run at once; by default, half as many as there are processors.
local ROOT = arg[0]:match("^(.*)/tools/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local programs = dofile(ROOT .. "/tools/programs.lua")(ROOT, modules)
programs.main("pictures.lua", function()
	modules.load(ROOT .. "/tools/at_home.lua")()(programs, modules.load(ROOT .. "/tools/sources.lua")()(programs))({ name = "pictures.lua", known = "lua/picture/libraries.lua", library = "write",
		file = "libwrite.so", packages = { "cmake", "nasm", "perl" }, thing = "it", done = "pictures can be saved as WebP, AVIF and GIF now" })
end)

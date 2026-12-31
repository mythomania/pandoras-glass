-- Builds the full FFmpeg, which films need, and puts it into the user's data folder, where lua/video/ffmpeg_libraries.lua finds it (lua/built_from_source/user_library_build.lua).
--
--   bin/luajit lua/built_from_source/ffmpeg_build.lua
--
-- Needs: x86_64 Linux, curl, tar with gzip, and bubblewrap (bwrap); 1.5 GB of room until it's done, and about 300 MB of downloads.
-- JOBS: how many programs run at once; by default, half as many as there are processors.
local ROOT = arg[0]:match("^(.*)/lua/built_from_source/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local programs = dofile(ROOT .. "/lua/script_host.lua")(ROOT, modules)
programs.run_main_and_exit("ffmpeg_build.lua", function()
	modules.load_file(ROOT .. "/lua/built_from_source/user_library_build.lua")()(programs, modules.load_file(ROOT .. "/lua/built_from_source/pinned_downloads.lua")()(programs))({ name = "ffmpeg_build.lua", known = "lua/video/ffmpeg_libraries.lua", library = "ffmpeg",
		file = "libffmpeg.so", packages = { "meson", "nasm", "patch", "pkgconf" }, thing = "FFmpeg", done = "films can be opened now" })
end)

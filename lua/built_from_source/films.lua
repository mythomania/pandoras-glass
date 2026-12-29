-- Builds the full FFmpeg, which films need, and puts it into the user's data folder, where lua/film/libraries.lua finds it (lua/built_from_source/at_home.lua).
--
--   bin/luajit lua/built_from_source/films.lua
--
-- Needs: x86_64 Linux, curl, tar with gzip, and bubblewrap (bwrap); 1.5 GB of room until it's done, and about 300 MB of downloads.
-- JOBS: how many programs run at once; by default, half as many as there are processors.
local ROOT = arg[0]:match("^(.*)/lua/built_from_source/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local programs = dofile(ROOT .. "/lua/programs.lua")(ROOT, modules)
programs.main("films.lua", function()
	modules.load(ROOT .. "/lua/built_from_source/at_home.lua")()(programs, modules.load(ROOT .. "/lua/built_from_source/sources.lua")()(programs))({ name = "films.lua", known = "lua/film/libraries.lua", library = "ffmpeg",
		file = "libffmpeg.so", packages = { "meson", "nasm", "patch", "pkgconf" }, thing = "FFmpeg", done = "films can be opened now" })
end)

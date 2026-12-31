-- Where FFmpeg is. There are two builds of it (lua/built_from_source/native.lua): the small one comes with the app and reads images and music. Videos need the full
-- one, which is too large for that: lua/built_from_source/ffmpeg_build.lua builds it, or it's downloaded, and then it's in the person's data folder.
--
--   libraries.find({ files, root, architecture, folder }) -> a Libraries. root: the directory that holds native/. folder: where the full one is put; nil: nowhere
--   libraries.fetch({ visitor, saving, tools, folder, architecture, address }, told) -> a Running: downloads the full one from `address` and puts it there, if it's the right one. Tells its path.
--     visitor: a net.fetch_url's. saving: a files.save_queue. Nobody calls it yet, as it hasn't been published anywhere
--   Libraries: small, full() -> a library each as linux.lua takes it: a name, or NAME=PATH. small is nil where there is only the full one. full gives nil and what to tell the person if
--     there is none; broken(full, why) -> what to tell the person if that one doesn't work, or nil if that isn't why. why: of a video.video_reader that couldn't be opened
--     full is looked for each time, so nothing has to be restarted after it was built
local addresses = require("net.urls")
local hash = require("web.hash")
local on_disk = require("files.file_system")
local savings = require("files.save_queue")
local results = require("results")

--: Libraries = { minimal_library = Optional(String), find_full_library = Function({}, { Optional(String), Optional(String) }), broken = Function({ String, String }, { Optional(String) }) }
--: Options = { files = on_disk.Files, root = String, architecture = String, folder = Optional(String) }
--: Visitor = { fetch = Function({ addresses.Address, Number, results.ResultCallback({ address = addresses.Address, content_type = String, content = String }) }, { results.Operation }) }
--: Fetching = { visitor = Visitor, saving = savings.Saving, tools = results.EventLoop, folder = String, architecture = String, address = addresses.Address }

-- The full one as lua/built_from_source/ffmpeg_build.lua builds it: its SHA-256, which is its file's name, too, and its size in bytes. lua/built_from_source/ffmpeg_build.lua reads this line.
--: Build = { sha256 = String, size = Number }
local BUILDS = {
	x86_64 = { sha256 = "76c8f39a47eb81b4be6542332e180c4ad50179d73968eb03e3ba873b7252a1be", size = 23873480 },
}
--: is(BUILDS, Map(String, Build))

-- The hash of a whole library takes a third of a second, so it's calculated in pieces of this size (bytes), for so long at a time (ms).
local PIECE, SLICE_MS = 16384, 3

local M = {}

local function path_in(folder, build)
	--: is(folder, String); is(build, Build)
	--: returns(String)
	return folder .. "/" .. build.sha256 .. ".so"
end

function M.find_libraries(o)
	--: is(o, Options)
	--: returns(Libraries)
	local native = o.root .. "/native/linux-" .. o.architecture .. "/lib"
	local function script()
		--: returns(String)
		local root = o.files.realpath(o.root) or o.root
		return o.files.native_path_from_path(root .. "/bin/luajit") .. " " .. o.files.native_path_from_path(root .. "/lua/built_from_source/ffmpeg_build.lua")
	end
	local function full()
		--: returns(Optional(String), Optional(String))
		local build, folder = BUILDS[o.architecture], o.folder
		if build and folder then
			-- What it consists of was compared when it was put there. lua/bind looks at all of it again whenever it's loaded.
			local path = path_in(folder, build)
			local there = o.files.stat(path)
			if there and there.size == build.size then return "ffmpeg=" .. path end
		end
		if o.files.find_file_type(native .. "ffmpeg.so") then return "ffmpeg=" .. native .. "ffmpeg.so" end
		return nil, "FFmpeg isn't installed. To build it, run " .. script() .. "."
	end
	local function broken(library, why)
		--: is(library, String); is(why, String)
		--: returns(Optional(String))
		local name = library:match("[^/]*$") or library
		local at = why:find(name .. ": ", 1, true)
		if at then return "FFmpeg can't be loaded (" .. why:sub(at) .. "). To rebuild it, run " .. script() .. "." end
		local signal = why:match("^signal (%d+) ended it$")
		return signal and "FFmpeg crashed (signal " .. signal .. "). If it crashes on every video, rebuild it: run " .. script() .. "." or nil
	end
	local small = native .. "ffmpeg_small.so"
	-- There is none for ARM yet.
	return { minimal_library = o.files.find_file_type(small) and "ffmpeg=" .. small or nil, find_full_library = full, broken = broken }
end

function M.fetch(o, told)
	--: is(o, Fetching)
	--: is(told, results.ResultCallback(String))
	--: returns(results.Operation)
	local build = BUILDS[o.architecture]
	if not build then error("there is no build for " .. o.architecture) end
	local steps = results.create_operation_sequence()
	steps.set_current_operation(o.visitor.fetch(o.address, build.size, function(got)
		if got.discriminator ~= "done" then return told(got) end
		local content, path = got.value.content, path_in(o.folder, build)
		local sum, at = hash.create_sha256_digest(), 1
		local function go_on()
			--: returns()
			if steps.is_canceled() then return told({ discriminator = "stopped" }) end
			local until_ = o.tools.now_ms() + SLICE_MS
			while at <= #content and o.tools.now_ms() < until_ do
				sum.add_bytes(content:sub(at, at + PIECE - 1))
				at = at + PIECE
			end
			if at <= #content then return o.tools.schedule(go_on, 0) end
			if hash.hex_from_bytes(sum.finish()) ~= build.sha256 then return told(results.failed("The FFmpeg download has the wrong checksum.")) end
			o.saving.replace(path, content, function(ok, why)
				told(ok and results.success(path) or results.failed("Can't save FFmpeg: " .. (why or "")))
			end)
		end
		go_on()
	end))
	return steps.operation
end

return M

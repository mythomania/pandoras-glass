-- Where FFmpeg is. There are two builds of it (tools/native.sh): the small one comes with the program and reads pictures and songs. Films need the full
-- one, which is too large for that: tools/films.sh builds it, or it's downloaded, and then it's in the person's data folder.
--
--   libraries.find({ files, root, architecture, folder }) -> a Libraries. root: the directory that holds native/. folder: where the full one is put; nil: nowhere
--   libraries.fetch({ visitor, saving, tools, folder, architecture, address }, told) -> a Running: downloads the full one from `address` and puts it there, if it's the right one. Tells its path.
--     visitor: a net.visiting's. saving: a files.saving. Nobody calls it yet, as it hasn't been published anywhere
--   Libraries: small, full() -> a library each as linux.lua takes it: a name, or NAME=PATH. small is nil where there is only the full one. full gives nil and what to tell the person if
--     there is none; broken(full, why) -> what to tell the person if that one doesn't work, or nil if that isn't why. why: of a film.film that couldn't be opened
--     full is looked for each time, so nothing has to be restarted after it was built
local addresses = require("net.addresses")
local hash = require("web.hash")
local on_disk = require("files.on_disk")
local savings = require("files.saving")
local results = require("results")

--: Libraries = { small = Optional(String), full = Function({}, { Optional(String), Optional(String) }), broken = Function({ String, String }, { Optional(String) }) }
--: Options = { files = on_disk.Files, root = String, architecture = String, folder = Optional(String) }
--: Visitor = { fetch = Function({ addresses.Address, Number, results.Told({ address = addresses.Address, content_type = String, content = String }) }, { results.Running }) }
--: Fetching = { visitor = Visitor, saving = savings.Saving, tools = results.Tools, folder = String, architecture = String, address = addresses.Address }

-- The full one as tools/films.sh builds it: its SHA-256, which is its file's name, too, and its size in bytes. tools/films.sh reads this line.
--: Build = { sha256 = String, size = Number }
local BUILDS = {
	x86_64 = { sha256 = "76c8f39a47eb81b4be6542332e180c4ad50179d73968eb03e3ba873b7252a1be", size = 23873480 },
}
--: is(BUILDS, Map(String, Build))

-- The hash of a whole library takes a third of a second, so it's calculated in pieces of this size (bytes), for so long at a time (ms).
local PIECE, SLICE_MS = 16384, 3

local M = {}

local function path_in(folder, build) return folder .. "/" .. build.sha256 .. ".so" end
--: is_function(path_in, { String, Build }, { String })

function M.find(o)
	--: is(o, Options)
	local native = o.root .. "/native/linux-" .. o.architecture .. "/lib"
	local function script() return o.files.shown((o.files.realpath(o.root) or o.root) .. "/tools/films.sh") end
	--: is_function(script, {}, { String })
	local function full()
		local build, folder = BUILDS[o.architecture], o.folder
		if build and folder then
			-- What it consists of was compared when it was put there. lua/bind looks at all of it again whenever it's loaded.
			local path = path_in(folder, build)
			local there = o.files.stat(path)
			if there and there.size == build.size then return "ffmpeg=" .. path end
		end
		if o.files.kind(native .. "ffmpeg.so") then return "ffmpeg=" .. native .. "ffmpeg.so" end
		return nil, "Films need FFmpeg, which isn't installed. To build it, run " .. script() .. ". That takes a few minutes."
	end
	--: is_function(full, {}, { Optional(String), Optional(String) })
	local function broken(library, why)
		--: is(library, String); is(why, String)
		local name = library:match("[^/]*$") or library
		local at = why:find(name .. ": ", 1, true)
		if at then return "Films need FFmpeg, but its library is damaged or from another version (" .. why:sub(at) .. "). To build it again, run " .. script() .. ". That takes a few minutes." end
		local signal = why:match("^signal (%d+) ended it$")
		return signal and "FFmpeg crashed (signal " .. signal .. "). The file may be damaged. If this happens with every film, FFmpeg is damaged: to build it again, run " .. script() .. "." or nil
	end
	--: is_function(broken, { String, String }, { Optional(String) })
	local small = native .. "ffmpeg_small.so"
	-- There is none for ARM yet.
	return { small = o.files.kind(small) and "ffmpeg=" .. small or nil, full = full, broken = broken }
end
--: is_function(M.find, { Options }, { Libraries })

function M.fetch(o, told)
	--: is(o, Fetching)
	--: is(told, results.Told(String))
	local build = BUILDS[o.architecture]
	if not build then error("there is no build for " .. o.architecture) end
	local steps = results.steps()
	steps.now(o.visitor.fetch(o.address, build.size, function(got)
		if got.is ~= "done" then return told(got) end
		local content, path = got.value.content, path_in(o.folder, build)
		local sum, at = hash.sha256_in_pieces(), 1
		local function go_on()
			if steps.is_stopped() then return told({ is = "stopped" }) end
			local until_ = o.tools.now_ms() + SLICE_MS
			while at <= #content and o.tools.now_ms() < until_ do
				sum.add(content:sub(at, at + PIECE - 1))
				at = at + PIECE
			end
			if at <= #content then return o.tools.wake(go_on, 0) end
			if hash.hex(sum.finish()) ~= build.sha256 then return told(results.failed("The download doesn't match the expected version of FFmpeg.")) end
			o.saving.replace(path, content, function(ok, why)
				told(ok and results.done(path) or results.failed("FFmpeg can't be saved: " .. (why or "")))
			end)
		end
		--: is_function(go_on, {}, {})
		go_on()
	end))
	return steps.running
end
--: is_function(M.fetch, { Fetching, results.Told(String) }, { results.Running })

return M

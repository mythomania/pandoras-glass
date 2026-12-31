-- Finds the FFmpeg libraries. There are two builds (lua/built_from_source/native.lua). The minimal one is part of the app and reads images
-- and sound. Videos need the full one, which is too large for that. lua/built_from_source/ffmpeg_build.lua builds it, or it's downloaded
-- into the user's data folder.
local urls = require("net.urls")
local hash = require("web.hash")
local file_system = require("files.file_system")
local save_queues = require("files.save_queue")
local results = require("results")

-- Libraries are "NAME=PATH", as linux.system loads them. `minimal_library` is nil if there is only the full one. `find_full_library`
-- returns nil and an error message for the user if there is none. It searches again for each call, so that a new build works without a
-- restart. `explain_failure` receives a library and an error message of video.video_reader and returns an error message for the user, or
-- nil if the library isn't the reason.
--: FfmpegLibraries = { minimal_library = Optional(String), find_full_library = Function({}, { Optional(String), Optional(String) }), explain_failure = Function({ String, String }, { Optional(String) }) }
-- `root` is the directory that contains `native`. `folder` is where the full library is downloaded to, or nil.
--: FfmpegLibraryOptions = { files = file_system.Files, root = String, architecture = String, folder = Optional(String) }
--: LibraryDownloader = { fetch = Function({ urls.Address, Number, results.ResultCallback({ address = urls.Address, content_type = String, content = String }) }, { results.Operation }) }
--: FfmpegDownloadOptions = { downloader = LibraryDownloader, save_queue = save_queues.Saving, event_loop = results.EventLoop, folder = String, architecture = String, address = urls.Address }

-- The full library that lua/built_from_source/ffmpeg_build.lua builds. The file is named after its SHA-256. ffmpeg_build.lua reads the
-- entries of BUILDS.
--: FfmpegBuild = { sha256 = String, byte_count = Number }
local BUILDS = {
	x86_64 = { sha256 = "76c8f39a47eb81b4be6542332e180c4ad50179d73968eb03e3ba873b7252a1be", byte_count = 23873480 },
}
--: is(BUILDS, Map(String, FfmpegBuild))

-- Hashing the whole library takes a third of a second, so it's done in pieces of this size (bytes), for this long at a time (ms).
local HASHED_PIECE_BYTES, HASHING_SLICE_MS = 16384, 3

local M = {}

local function get_library_path(folder, build)
	--: is(folder, String); is(build, FfmpegBuild)
	--: returns(String)
	return folder .. "/" .. build.sha256 .. ".so"
end

function M.find_libraries(options)
	--: is(options, FfmpegLibraryOptions)
	--: returns(FfmpegLibraries)
	local library_path_prefix = options.root .. "/native/linux-" .. options.architecture .. "/lib"
	local function get_build_command()
		--: returns(String)
		local root_path = options.files.realpath(options.root) or options.root
		return options.files.native_path_from_path(root_path .. "/bin/luajit") .. " " .. options.files.native_path_from_path(root_path .. "/lua/built_from_source/ffmpeg_build.lua")
	end
	local function find_full_library()
		--: returns(Optional(String), Optional(String))
		local build, folder = BUILDS[options.architecture], options.folder
		if build and folder then
			-- The content was verified when it was saved. lua/bind verifies all of it again each time it's loaded.
			local path = get_library_path(folder, build)
			local file_status = options.files.stat(path)
			if file_status and file_status.size == build.byte_count then return "ffmpeg=" .. path end
		end
		if options.files.find_file_type(library_path_prefix .. "ffmpeg.so") then return "ffmpeg=" .. library_path_prefix .. "ffmpeg.so" end
		return nil, "FFmpeg isn't installed. To build it, run " .. get_build_command() .. "."
	end
	local function explain_failure(ffmpeg_library, error_message)
		--: is(ffmpeg_library, String); is(error_message, String)
		--: returns(Optional(String))
		local file_name = ffmpeg_library:match("[^/]*$") or ffmpeg_library
		local name_position = error_message:find(file_name .. ": ", 1, true)
		if name_position then return "FFmpeg can't be loaded (" .. error_message:sub(name_position) .. "). To rebuild it, run " .. get_build_command() .. "." end
		local signal_number = error_message:match("^signal (%d+) ended it$")
		return signal_number and "FFmpeg crashed (signal " .. signal_number .. "). If it crashes on every video, rebuild it: run " .. get_build_command() .. "." or nil
	end
	local minimal_library_path = library_path_prefix .. "ffmpeg_small.so"
	-- There is no minimal library for ARM yet.
	return { minimal_library = options.files.find_file_type(minimal_library_path) and "ffmpeg=" .. minimal_library_path or nil, find_full_library = find_full_library, explain_failure = explain_failure }
end

-- Downloads the full library, verifies and saves it. The callback receives its path. Nothing calls this yet, because the library isn't
-- published.
function M.download_full_library(options, callback)
	--: is(options, FfmpegDownloadOptions)
	--: is(callback, results.ResultCallback(String))
	--: returns(results.Operation)
	local build = BUILDS[options.architecture]
	if not build then error("there is no build for " .. options.architecture) end
	local operation_sequence = results.create_operation_sequence()
	operation_sequence.set_current_operation(options.downloader.fetch(options.address, build.byte_count, function(download_result)
		if download_result.discriminator ~= "done" then return callback(download_result) end
		local content, path = download_result.value.content, get_library_path(options.folder, build)
		local sha256_digest, next_byte = hash.create_sha256_digest(), 1
		local function hash_next_slice()
			--: returns()
			if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
			local slice_end_ms = options.event_loop.now_ms() + HASHING_SLICE_MS
			while next_byte <= #content and options.event_loop.now_ms() < slice_end_ms do
				sha256_digest.add_bytes(content:sub(next_byte, next_byte + HASHED_PIECE_BYTES - 1))
				next_byte = next_byte + HASHED_PIECE_BYTES
			end
			if next_byte <= #content then return options.event_loop.schedule(hash_next_slice, 0) end
			if hash.hex_from_bytes(sha256_digest.finish()) ~= build.sha256 then return callback(results.failed("The FFmpeg download has the wrong checksum.")) end
			options.save_queue.replace(path, content, function(is_saved, error_message)
				callback(is_saved and results.success(path) or results.failed("Can't save FFmpeg: " .. (error_message or "")))
			end)
		end
		hash_next_slice()
	end))
	return operation_sequence.operation
end

return M

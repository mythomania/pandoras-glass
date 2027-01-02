-- The file of a 3D model for model_3d.open_model, wherever it is: both kinds answer the same, so a model opens from an archive as from a folder.
--
--   model_files({ files, read_model, wake }) -> ModelFiles. files: files.file_system's. read_model: linux.system's. wake: linux.system's
--     on_disk(path) -> a File of model_3d.open_model for the file at this path. What the model names is only read below the folder of
--       that file, also where links lead
--     reached(file, beside) -> one for a files.file.File that has no path, such as an entry of an archive. It's read as a whole,
--       so only up to file.MAX_BYTES_AT_ONCE. beside(names, told): the file that these names lead to from its folder, as
--       pdog.resource_file's beside tells it
local files = require("files.file")
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local openings = require("model_3d.open_model")
local reading = require("model_3d.model_reader")
local results = require("results")
local sources = require("video.media_source")

local min = math.min

-- How many bytes of a file beside a model are read at once.
local PIECE = 4 * 2 ^ 20

--: Beside = Function({ List(String), results.ResultCallback(files.File) }, {})
--: Options = { files = on_disk.FileSystem, read_model = Function({ sources.MediaSource, reading.ModelReadCallback }, {}), wake = Function({ Function({}, {}), Optional(Number) }, {}) }
--: is_data_type(Options)
--: ModelFiles = { on_disk = Function({ String }, { openings.File }), reached = Function({ files.File, Beside }, { openings.File }) }

return function(o)
	--: is(o, Options)
	local function path_beside(path, names)
		--: is(path, String); is(names, List(String))
		--: returns(Optional(String))
		local folder = path:match("^(.*)/[^/]*$") or ""
		local real_folder, real = o.files.realpath(folder == "" and "/" or folder), o.files.realpath(folder .. "/" .. table.concat(names, "/"))
		if not real_folder or not real or real:sub(1, #real_folder + 1) ~= (real_folder == "/" and "/" or real_folder .. "/") then return nil end
		return real
	end
	local function at_path(path)
		--: is(path, String)
		--: returns(openings.File)
		local own = { read = function(done) o.read_model({ path = path, bytes = nil }, done) end, read_referenced_file = function(names, into, done)
			local real = path_beside(path, names)
			if not real then return done("it isn't in the model's folder") end
			local file = o.files.open_file_for_reading(real)
			if not file then return done("it can't be opened") end
			-- In pieces, between which everything else gets its turn: the file can be large and on a slow disk.
			local at, size = 0, into:size()
			local function go_on()
				local count = min(PIECE, size - at)
				local got = count > 0 and file:read_into(into:subarray(at, count)) or 0
				at = at + count
				if got ~= count or at >= size then
					file:close()
					return done(got ~= count and "it's shorter than the model says" or nil)
				end
				o.wake(go_on, 0)
			end
			go_on()
		end, picture_beside = function(names, done)
			local real = path_beside(path, names)
			done(real and { path = real, bytes = nil } or nil)
		end } --: is(own, openings.File)
		return own
	end
	local function reached(file, beside)
		--: is(file, files.File); is(beside, Beside)
		--: returns(openings.File)
		local own = { read = function(done)
			local size = file.size_bytes
			if size and size > files.MAX_BYTES_AT_ONCE then
				return o.wake(function() done(nil, ("Can't read this model: files over %d MiB can only be read from a disk."):format(files.MAX_BYTES_AT_ONCE / 2 ^ 20)) end, 0)
			end
			file.read(function(content)
				if content.discriminator ~= "done" then return done(nil, results.error_message_from_result(content)) end
				o.read_model({ path = nil, bytes = content.value }, done)
			end)
		end, read_referenced_file = function(names, into, done)
			beside(names, function(found)
				if found.discriminator ~= "done" then return done("it isn't in the model's folder") end
				local other, at, size = found.value, 0, into:size()
				local function go_on()
					local count = min(PIECE, size - at)
					if count <= 0 then return done(nil) end
					other.read_part({ from_byte = at, byte_count = count }, function(part)
						if part.discriminator ~= "done" then return done("it can't be read") end
						if #part.value ~= count then return done("it's shorter than the model says") end
						into:write_string(at, part.value)
						at = at + count
						o.wake(go_on, 0)
					end)
				end
				go_on()
			end)
		end, picture_beside = function(names, done)
			beside(names, function(found)
				if found.discriminator ~= "done" then return done(nil) end
				found.value.read(function(content) done(content.discriminator == "done" and { path = nil, bytes = content.value } or nil) end)
			end)
		end } --: is(own, openings.File)
		return own
	end
	local own = { on_disk = at_path, reached = reached } --: is(own, ModelFiles)
	return own
end

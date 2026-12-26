-- Makes the small pictures of picture.small.
--
-- It writes them a few ms at a time, as windows would stand still for it.
--
-- Those that it made last are kept, so that one that is asked for again, such as by a page that wants to know whether it's still the same, isn't made again.
--
--   making_small.new({ tools, read_picture (linux.system's), write_jpeg, write_png }) -> a Smalls. write_jpeg, write_png: a picture's bytes, as
--     picture.jpeg_file and draw.png_file make them; only what is opaque gets to write_jpeg
local files = require("files.file")
local picture = require("picture.picture")
local raster = require("draw.raster")
local results = require("results")
local small = require("picture.small")
local source = require("film.source")

local M = {}

-- Of all that are kept (bytes): some thousands.
local MOST = 64 * 1024 * 1024
-- For how long it writes until the program can do something else (ms).
local SLICE = 4

--: local Smalls = small.Smalls
--: Made = { file = files.File, bytes = String }
--: Write = Function({ raster.Image, Optional(Function({}, {})) }, { String })
--: Tools = { tools = results.Tools, read_picture = Function({ source.From, picture.Wanted, picture.Shown }, { picture.Request }), write_jpeg = Write, write_png = Write }

function M.new(o)
	--: is(o, Tools)
	-- By size and time of the file and the size of the picture; those in `before` are forgotten when `now` is half full.
	local now, before, count = {}, {}, 0
	--: is(now, Map(String, Made))
	--: is(before, Map(String, Made))
	local function keep(name, made)
		--: is(name, String)
		--: is(made, Made)
		if now[name] then return end
		if count + #made.bytes > MOST / 2 then before, now, count = now, {}, 0 end
		now[name], count = made, count + #made.bytes
	end
	local function read(wanted, told)
		--: is(wanted, small.Wanted)
		--: is(told, results.Told(results.Content(String)))
		local file, made_of = wanted.file, nil
		--: is(made_of, Optional(String))
		local size, changed_at = file.size_bytes, file.changed_at_unix_seconds
		-- Otherwise nobody knows whether it's still what it was made from.
		if size and changed_at then made_of = ("%d %.17g %.17g %.17g"):format(size, changed_at, wanted.width, wanted.height) end
		local name = made_of
		local made = name and (now[name] or before[name])
		local steps = results.steps()
		if name and made then
			local is_same = made.file.is_same_as(file)
			if is_same then
				keep(name, made)
				return results.later(o.tools, told, results.done(made.bytes))
			end
		end
		steps.now(wanted.file.read(function(got)
			if got.is ~= "done" then return told(got) end
			local is_over = false
			local request = o.read_picture({ bytes = got.value }, { fit = { width = wanted.width, height = wanted.height } }, function(image, why)
				if is_over then return end
				if not image then
					is_over = true
					return told(results.failed(why or "It can't be read."))
				end
				local bytes = ""
				local go_on = in_pieces(function(pause)
					local is_opaque = true
					for i = 0, image.w * image.h - 1 do is_opaque = is_opaque and image.px:get(i) % 2 ^ 32 >= 0xFF000000 end
					bytes = (is_opaque and o.write_jpeg or o.write_png)(image, pause)
				end)
				local function some()
					if is_over then return end
					local until_ = o.tools.now_ms() + SLICE
					while not go_on() do
						if o.tools.now_ms() >= until_ then return o.tools.wake(some, 0) end
					end
					is_over = true
					if name then
						now[name] = nil
						local own = { file = file, bytes = bytes } --: is(own, Made)
						keep(name, own)
					end
					told(results.done(bytes))
				end
				some()
			end)
			steps.now({ stop = function()
				if is_over then return end
				is_over = true
				request:cancel()
				told({ is = "stopped" })
			end })
		end))
		return steps.running
	end
	return { read = read }
end
--: is_function(M.new, { Tools }, { Smalls })

return M

-- Pictures as files for who is far away, written a few ms at a time, as windows would stand still for it; and those written last, so that one that is asked for again
-- isn't made again.
--
--   written.new({ tools, write_jpeg, write_png }) -> Written. write_jpeg, write_png: as picture.jpeg_file and draw.png_file make them; only what is opaque gets to
--     write_jpeg
--   write(image, told, is_exact) -> a Running: told(bytes), later. is_exact: as a PNG, also if it's opaque
--   find(file, what) -> the bytes that were kept as `what` of this file, or nil. keep(file, what, bytes)
local files = require("files.file")
local raster = require("draw.raster")
local results = require("results")

local M = {}

-- Of all that are kept (bytes): some thousands.
local MOST = 64 * 1024 * 1024
-- For how long it writes until the program can do something else (ms).
local SLICE = 4

--: Write = Function({ raster.Image, Optional(Function({}, {})) }, { String })
--: Options = { tools = results.Tools, write_jpeg = Write, write_png = Write }
--: Written = { write = Function({ raster.Image, results.Told(String), Optional(Boolean) }, { results.Running }), find = Function({ files.File, String }, { Optional(String) }), keep = Function({ files.File, String, String }, {}) }
--: Kept = { file = files.File, bytes = String }

function M.new(o)
	--: is(o, Options)
	-- By size and time of the file, and by what of it; those in `before` are forgotten when `now` is half full.
	local now, before, count = {}, {}, 0
	--: is(now, Map(String, Kept))
	--: is(before, Map(String, Kept))
	local function name_of(file, what)
		--: is(file, files.File)
		--: is(what, String)
		local size, changed_at = file.size_bytes, file.changed_at_unix_seconds
		-- Otherwise nobody knows whether it's still what it was made from.
		return size and changed_at and ("%d %.17g %s"):format(size, changed_at, what) or nil
	end
	--: is_function(name_of, { files.File, String }, { Optional(String) })
	local function put(name, kept)
		--: is(name, String)
		--: is(kept, Kept)
		if count + #kept.bytes > MOST / 2 then before, now, count = now, {}, 0 end
		now[name], count = kept, count + #kept.bytes
	end
	local function find(file, what)
		--: is(file, files.File)
		--: is(what, String)
		local name = name_of(file, what)
		local kept = name and (now[name] or before[name])
		if not name or not kept then return nil end
		local is_same = kept.file.is_same_as(file)
		if not is_same then return nil end
		if not now[name] then put(name, kept) end
		return kept.bytes
	end
	--: is_function(find, { files.File, String }, { Optional(String) })
	local function keep(file, what, bytes)
		--: is(file, files.File)
		--: is(what, String)
		--: is(bytes, String)
		local name = name_of(file, what)
		if name then put(name, { file = file, bytes = bytes }) end
	end
	local function write(image, told, is_exact)
		--: is(is_exact, Optional(Boolean))
		--: is(image, raster.Image)
		--: is(told, results.Told(String))
		local bytes, is_over = "", false
		local go_on = in_pieces(function(pause)
			local is_opaque = not is_exact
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
			told(results.done(bytes))
		end
		o.tools.wake(some, 0)
		return { stop = function()
			if is_over then return end
			is_over = true
			o.tools.wake(function() told({ is = "stopped" }) end, 0)
		end }
	end
	--: is_function(write, { raster.Image, results.Told(String), Optional(Boolean) }, { results.Running })
	return { write = write, find = find, keep = keep }
end
--: is_function(M.new, { Options }, { Written })

return M

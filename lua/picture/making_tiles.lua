-- Makes the tiles of picture.tiles.
--
--   making_tiles.new({ tools, open_picture (linux.system's), written (picture.written) }) -> a Tiles
local files = require("files.file")
local picture = require("picture.picture")
local recognizing = require("media.recognizing")
local results = require("results")
local source = require("film.source")
local steps = require("picture.steps")
local tiles = require("picture.tiles")
local writtens = require("picture.written")

local M = {}

-- What every browser shows, by what a Picture calls it, and its media type.
local SHOWN = { mjpeg = "image/jpeg", png = "image/png", apng = "image/png", gif = "image/gif", webp = "image/webp", webp_anim = "image/webp", bmp = "image/bmp", av1 = "image/avif", svg = "image/svg+xml" } --: is(SHOWN, Map(String, String))
-- Up to so many pixels, a file of steps.SMALL is shown itself, as a browser decodes all of it.
local SMALL_PIXELS = 2 ^ 25
-- A small look is taken where it has less than this part of the bytes of the file.
local CLEARLY = 0.8
-- Bytes. Anything can be asked for, as whoever asks may only know names. What doesn't begin like a picture is tried nevertheless, as some formats have nothing that says so, but only up to this size.
local MOST_UNKNOWN = 2 ^ 24
-- For how long a picture stays open for its next tile (ms), and how many do. Each can have one of the four processes that the windows also need.
local STAYS_MS, MOST_OPEN = 10000, 2

--: Tools = { tools = results.Tools, open_picture = Function({ source.From, picture.Opened }, { picture.Request }), written = writtens.Written }
-- users: how many use it now; asked: how often it was asked for
--: Open = { file = files.File, picture = Optional(picture.Picture), content = String, users = Number, asked = Number, is_gone = Boolean, waiting = List(Function({ results.Result(Open) }, {})) }

function M.new(o)
	--: is(o, Tools)
	local written, wake, all = o.written, o.tools.wake, {}
	--: is(all, List(Open))

	local function let_go(one)
		--: is(one, Open)
		for i = #all, 1, -1 do if all[i] == one then table.remove(all, i) end end
		one.is_gone = true
		local opened = one.picture
		if opened and one.users == 0 then
			one.picture = nil
			opened:close()
		end
	end
	local function done_with(one)
		--: is(one, Open)
		one.users = one.users - 1
		if one.is_gone then return let_go(one) end
		local asked = one.asked
		wake(function() if one.users == 0 and one.asked == asked then let_go(one) end end, STAYS_MS)
	end
	-- told gets the open one, which is to be given back with done_with.
	local function open(file, told)
		--: is(file, files.File)
		--: is(told, results.Told(Open))
		local size, changed_at = file.size_bytes, file.changed_at_unix_seconds
		for i, one in ipairs(all) do
			local is_same = one.file.is_same_as(file)
			if is_same and size and changed_at and one.file.size_bytes == size and one.file.changed_at_unix_seconds == changed_at then
				table.remove(all, i)
				all[#all + 1] = one
				one.asked, one.users = one.asked + 1, one.users + 1
				if one.picture then
					wake(function() told(results.done(one)) end, 0)
				else
					one.waiting[#one.waiting + 1] = told
				end
				return
			end
		end
		local new = { file = file, picture = nil, content = "", users = 1, asked = 1, is_gone = false, waiting = { told } }
		--: is(new, Open)
		all[#all + 1] = new
		if #all > MOST_OPEN and all[1] then let_go(all[1]) end
		local function tell(result)
			--: is(result, results.Result(Open))
			local waiting = new.waiting
			new.waiting = {}
			if result.is == "done" then
				-- Whoever asked gives it back.
			else
				new.users = 0
				let_go(new)
			end
			for _, one in ipairs(waiting) do one(result) end
		end
		file.read_part({ from_byte = 0, count_bytes = recognizing.MOST_BYTES }, function(begins)
			if begins.is ~= "done" then return tell(begins) end
			if not recognizing.picture(begins.value) and (recognizing.film(begins.value) or (size or 0) > MOST_UNKNOWN) then return tell(results.failed("This isn't an image.")) end
			file.read(function(got)
				if got.is ~= "done" then return tell(got) end
				new.content = got.value
				o.open_picture({ bytes = got.value }, function(opened, why)
					if not opened then return tell(results.failed(why or "The image can't be read.")) end
					new.picture = opened
					tell(results.done(new))
				end)
			end)
		end)
	end
	-- Whoever stops it hears so at once, and what was opened for it can still be good for the next.
	local function with(file, told, run)
		--: is(file, files.File)
		--: is(told, results.Told(T))
		--: is(run, Function({ picture.Picture, String, results.Steps, results.Told(T) }, {}))
		local own, is_over = results.steps(), false
		local function tell(result)
			--: is(result, results.Result(T))
			if is_over then return end
			is_over = true
			told(result)
		end
		own.now({ stop = function() wake(function() tell({ is = "stopped" }) end, 0) end })
		open(file, function(got)
			if got.is ~= "done" then return tell(got) end
			local one = got.value
			local opened = one.picture
			if is_over or not opened then return done_with(one) end
			run(opened, one.content, own, function(result)
				done_with(one)
				tell(result)
			end)
		end)
		return own.running
	end
	--: is_function(with, { files.File, results.Told(T), Function({ picture.Picture, String, results.Steps, results.Told(T) }, {}) }, { results.Running })

	local function is_shown(opened, size)
		--: is(opened, picture.Picture)
		--: is(size, Number)
		-- Of an image inside another file, a browser would get that file.
		if not SHOWN[opened.format] or opened.is_packed then return false end
		-- A browser plays what moves, and a tile of each of its pictures would be far more.
		return opened.count > 1 or size <= steps.SMALL and (opened.finest < 0 or opened.width * opened.height <= SMALL_PIXELS)
	end
	--: is_function(is_shown, { picture.Picture, Number }, { Boolean })

	local function look(file, told)
		--: is(file, files.File)
		--: is(told, results.Told(tiles.Look))
		return with(file, told, function(opened, content, _, tell)
			local problem = opened.problem
			local seen = { width = opened.width, height = opened.height, count = opened.count, has_alpha = opened.has_alpha, is_small = is_shown(opened, #content), media_type = SHOWN[opened.format] or "", finest = opened.finest, problem = problem and problem:sub(1, 1):upper() .. problem:sub(2) .. "." or nil, shows_preview = opened.shows_preview }
			--: is(seen, tiles.Look)
			tell(results.done(seen))
		end)
	end

	-- keeps: what it's kept as.
	local function read(file, tile, keeps, told)
		--: is(file, files.File)
		--: is(tile, Optional(tiles.Tile))
		--: is(keeps, String)
		--: is(told, results.Told(results.Content(String)))
		local there = written.find(file, keeps)
		if there then return results.later(o.tools, told, results.done(there)) end
		return with(file, told, function(opened, content, own, tell)
			local w, h = opened.width, opened.height
			local all_of_it = { step = steps.last(w, h), column = 0, row = 0, number = 0 } --: is(all_of_it, tiles.Tile)
			-- Without pixels, it's as sharp in a list as that needs.
			while all_of_it.step > opened.finest and steps.size(math.max(w, h), all_of_it.step - 1) <= steps.TILE do all_of_it.step = all_of_it.step - 1 end
			local one = tile or all_of_it
			local step = one.step
			local is_there = step >= opened.finest and step <= steps.last(w, h) and step % 1 == 0 and one.number >= 0 and one.number < opened.count and one.number % 1 == 0
				and one.column >= 0 and one.row >= 0 and one.column % 1 == 0 and one.row % 1 == 0
				and one.column * steps.TILE < steps.size(w, step) and one.row * steps.TILE < steps.size(h, step)
			if not is_there then return tell(results.failed("This tile doesn't exist.")) end
			local at, is_over = steps.place(w, h, one), false
			local request = opened:read({ number = one.number, part = { x = at.x, y = at.y, width = math.min(at.w, w - at.x), height = math.min(at.h, h - at.y) },
				size = { width = at.across, height = at.down }, is_mean = true }, function(image, why)
				if is_over then return end
				is_over = true
				if not image then return tell(results.failed(why or "The image can't be read.")) end
				own.now(written.write(image, function(made)
					if made.is == "done" then
						local bytes = made.value
						if not tile and SHOWN[opened.format] and not opened.is_packed and opened.finest == 0 and opened.count == 1 and #bytes >= CLEARLY * #content then bytes = content end
						written.keep(file, keeps, bytes)
						return tell(results.done(bytes))
					end
					tell(made)
				end))
			end)
			own.now({ stop = function()
				if is_over then return end
				is_over = true
				request:cancel()
				tell({ is = "stopped" })
			end })
		end)
	end
	--: is_function(read, { files.File, Optional(tiles.Tile), String, results.Told(results.Content(String)) }, { results.Running })

	return { look = look, read_small = function(file, told) return read(file, nil, "small", told) end, read_tile = function(wanted, told)
		return read(wanted.file, wanted.tile, steps.name(wanted.tile), told)
	end }
end
--: is_function(M.new, { Tools }, { tiles.Tiles })

return M

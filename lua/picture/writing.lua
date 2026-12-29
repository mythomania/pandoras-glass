-- Writes images in the formats of the library that lua/built_from_source/pictures.lua builds (WebP, AVIF, GIF), in a locked process of its own (locked.process), as the encoders are large
-- programs in C and take long: picture.write_work is what runs there. docs/converting.md, section 7.
--
--   writing.new({ files, memory, root, start, library }) -> a Writing. start: of locked.process. library() -> the library as linux.lua takes it ("write=PATH"), or nil and what to tell
--     the person; it's asked each time, so nothing has to be restarted after it was built
--   Writing:
--     has(format) -> whether such a file can be made now: "webp", "avif", "gif". missing() -> what to tell the person if none can, or nil
--     begin(what) -> a Job, or nil and why. What: format; width, height; quality: 0 (smallest) to 100 (closest), 101: exact; effort: 0 (fast) to 10 (smallest file);
--       loops: how often an animation plays, 0: forever; icc, exif (as in a TIFF file), xmp: what goes with it, or nil
--   Job: add(pixels, duration_ms): one image, or the next frame of an animation: red, green, blue, alpha, a byte each, not multiplied by the alpha; nil and why if it can't be taken
--     finish(told) -> a Running: told(bytes), or told(nil, why). drop(): it isn't wanted any more
local memories = require("bind.memory")
local on_disk = require("files.on_disk")
local processes = require("locked.process")
local results = require("results")

local M = {}

-- What the library has (data/c/write/source/write.c).
local FORMATS = { webp = true, avif = true, gif = true } --: is(FORMATS, Set(String))
-- For how long it may calculate (ms): a large AVIF takes minutes. And until it has started.
local MOST_MS, START_MS = 1800000, 20000
-- The encoders need several times the picture.
local MEMORY = 2 ^ 32
-- What is written to the file at once (bytes).
local PIECE = 2 ^ 22
local MOST_SIDE, MOST_PICTURES = 65535, 2 ^ 16

--: Options = { files = on_disk.Files, memory = memories.Memory, root = String, start = Function({ processes.Work }, { Optional(processes.Process), Optional(String) }), library = Function({}, { Optional(String), Optional(String) }) }
--: What = { format = String, width = Number, height = Number, quality = Number, effort = Number, loops = Number, icc = Optional(String), exif = Optional(String), xmp = Optional(String) }
--: Told = Function({ Optional(String), Optional(String) }, {})
--: Job = { add = Function({ memories.Bytes, Number }, { Optional(Boolean), Optional(String) }), finish = Function({ Told }, { results.Running }), drop = Function({}, {}) }
--: Writing = { has = Function({ String }, { Boolean }), missing = Function({}, { Optional(String) }), begin = Function({ What }, { Optional(Job), Optional(String) }) }

local function four(n)
	--: is(n, Number)
	return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, math.floor(n / 2 ^ 24) % 256)
end
--: is_function(four, { Number }, { String })

function M.new(o)
	--: is(o, Options)
	local function begin(what)
		--: is(what, What)
		local library, missing = o.library()
		if not library then return nil, missing end
		if not FORMATS[what.format] then return nil, "this format can't be written" end
		local w, h = what.width, what.height
		if w < 1 or h < 1 or w > MOST_SIDE or h > MOST_SIDE or w % 1 > 0 or h % 1 > 0 then return nil, "an image of this size can't be written" end
		local icc, exif, xmp = what.icc or "", what.exif or "", what.xmp or ""
		-- What the process reads: these three, and then each picture after how long it's seen (ms, 4 bytes, the lowest first).
		local file, why = o.files.in_memory("picture to write", icc .. exif .. xmp)
		if not file then return nil, why end
		local count, is_over, process = 0, false, nil --: is(process, Optional(processes.Process))
		local function drop()
			if is_over then return end
			is_over = true
			if process then process:close() end
			file:close()
		end
		--: is_function(drop, {}, {})
		local function add(pixels, duration_ms)
			--: is(pixels, memories.Bytes); is(duration_ms, Number)
			if is_over or process then return nil, "it's over" end
			if pixels:size() ~= w * h * 4 or count >= MOST_PICTURES then return nil, "an image of another size, or too many" end
			local ok, trouble = file:write(o.memory.view(four(math.max(0, math.min(2 ^ 31 - 1, math.floor(duration_ms + 0.5))))))
			local at = 0
			while ok and at < pixels:size() do
				local some = math.min(PIECE, pixels:size() - at)
				ok, trouble = file:write(pixels:view(at, some))
				at = at + some
			end
			if not ok then
				drop()
				return nil, trouble or "it can't be written"
			end
			count = count + 1
			return true
		end
		--: is_function(add, { memories.Bytes, Number }, { Optional(Boolean), Optional(String) })
		local function finish(told)
			--: is(told, Told)
			local function fail(trouble)
				--: is(trouble, Optional(String))
				drop()
				told(nil, trouble or "the image can't be written")
			end
			--: is_function(fail, { Optional(String) }, {})
			local running = { stop = function()
				if not is_over then fail("it was stopped") end
			end } --: is(running, results.Running)
			if is_over or process or count == 0 then
				fail("there is nothing to write")
				return running
			end
			-- What comes back is rarely larger than what went in, and exact ones can be for noise.
			local work = { directory = o.root .. "/lua/", module = "picture/write_work", libraries = { library }, film = file, readable = {},
				limits = { memory = MEMORY, file = math.min(2 ^ 31, w * h * 4 * count * 2 + 2 ^ 20) }, start_ms = START_MS } --: is(work, processes.Work)
			local new, trouble = o.start(work)
			if not new then
				fail(trouble)
				return running
			end
			process = new
			new:ask({ w, h, what.quality, what.effort, what.loops, count, #icc, #exif }, what.format .. " " .. #xmp, MOST_MS, function(answer, later)
				if is_over then return end
				local size = answer and answer.numbers[1] or 0
				if not answer or size < 1 or size > 2 ^ 31 then return fail(later or "the image can't be written") end
				local into = o.memory.Bytes(size)
				if not new:read(0, into) then return fail("the image can't be written") end
				local bytes = into:text(0, size)
				drop()
				told(bytes)
			end)
			return running
		end
		--: is_function(finish, { Told }, { results.Running })
		local job = { add = add, finish = finish, drop = drop } --: is(job, Job)
		return job
	end
	--: is_function(begin, { What }, { Optional(Job), Optional(String) })
	local out = { has = function(format) return FORMATS[format] == true and o.library() ~= nil end, missing = function()
		local _, why = o.library()
		return why
	end, begin = begin } --: is(out, Writing)
	return out
end
--: is_function(M.new, { Options }, { Writing })

return M

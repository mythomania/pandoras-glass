-- Reads the files of picture.flattened: takes the image out of one, for picture.picture, and reads what it says about itself. The archive is read by files.formats.zip, in the program and
-- in memory, with the limits of every archive; the image in it is as untrusted as any other, and whoever asked for it has it decoded in a locked process.
--
--   flattened_reading.new(tools) -> a Reading. tools: those of files.formats.zip
--   Reading:
--     begins(first) -> whether a file that begins so is one
--     take(file, fit, done): the image in it, as the bytes of its own file. file: of files.on_disk, open; fit: nil for the full one; { width, height }: the small preview is enough if it has
--       3/4 of that width or height. done(bytes, why, taken)
--     read_facts(file, told): told(Found), or told(nil, why) if it isn't such a file or can't be read. file: a files.file File
--     read_facts_of(bytes, told): the same of a file's content
--   Taken: note: what of the file isn't shown, a fragment, or nil. width, height: of the full image, if the bytes are those of the small one instead
--   Found: format: picture.flattened's. facts: its Facts
local archives = require("documents.archive")
local files = require("files.file")
local flattened = require("picture.flattened")
local krita = require("picture.flattened.krita")
local on_disk = require("files.on_disk")
local pictures = require("picture.picture")
local results = require("results")
local zips = require("files.formats.zip")

local M = {}

--: local Size = pictures.Size
--: local Taken = pictures.Taken
--: Found = { format = flattened.Format, facts = krita.Facts }
--: Reading = {
--:   begins = Function({ String }, { Boolean }),
--:   take = Function({ on_disk.File, Optional(Size), Function({ Optional(String), Optional(String), Optional(Taken) }, {}) }, {}),
--:   read_facts = Function({ files.File, Function({ Optional(Found), Optional(String) }, {}) }, { results.Running }),
--:   read_facts_of = Function({ String, Function({ Optional(Found), Optional(String) }, {}) }, { results.Running }),
--: }
--: extends(Reading, pictures.Containers)

-- Bytes, unpacked: of a small preview, of all entries that say something about the file, and of the entry `mimetype`.
local MOST_SMALL, MOST_ABOUT, MOST_NAME = 2 ^ 24, 2 ^ 25, 256
-- A small preview is enough with so much of what is asked for, as a kept thumbnail is (picture.thumbnails).
local SHARE = 3 / 4
-- A PNG file begins with its signature and the chunk IHDR, whose first two numbers are the width and the height (PNG, third edition, 5.2 and 11.2.1).
local PNG, PNG_BEGINS = "\137PNG\r\n\26\n", 24

local function measure_png(begins)
	--: is(begins, String)
	if #begins < PNG_BEGINS or begins:sub(1, 8) ~= PNG or begins:sub(13, 16) ~= "IHDR" then return nil end
	local function read_number(at)
		--: is(at, Number)
		local a, b, c, d = begins:byte(at, at + 3)
		return (a or 0) * 2 ^ 24 + (b or 0) * 65536 + (c or 0) * 256 + (d or 0)
	end
	--: is_function(read_number, { Number }, { Number })
	local width, height = read_number(17), read_number(21)
	if width < 1 or height < 1 then return nil end
	local size = { width = width, height = height } --: is(size, Size)
	return size
end
--: is_function(measure_png, { String }, { Optional(Size) })

function M.new(tools)
	--: is(tools, zips.Tools)

	-- An open file of the disk as the File that the archive's reader takes. Only what that asks for is read.
	local function adapt(file)
		--: is(file, on_disk.File)
		local function read_part(range, told)
			--: is(range, files.Range); is(told, results.Told(String))
			local view = file:bytes(range.from_byte, range.count_bytes)
			return results.later(tools, told, view and results.done(view:text(0, view:size())) or results.failed("the file can't be read"))
		end
		--: is_function(read_part, { files.Range, results.Told(String) }, { results.Running })
		local size = file:size() or 0
		local own = { is_same_as = function() return true end, size_bytes = size, changed_at_unix_seconds = nil, is_program = nil, loses_if_changed = {}, read = function(told)
			if files.problem_of_size(size) then return results.later(tools, told, results.failed(files.problem_of_size(size) or "")) end
			return read_part({ from_byte = 0, count_bytes = size }, told)
		end, read_part = read_part } --: is(own, files.File)
		return own
	end
	--: is_function(adapt, { on_disk.File }, { files.File })

	-- told(format, archive), or told(nil, nil, why).
	local function open(steps, file, told)
		--: is(steps, results.Steps); is(file, files.File); is(told, Function({ Optional(flattened.Format), Optional(archives.Archive), Optional(String) }, {}))
		steps.now(archives.open_file(tools, file, function(opened)
			if opened.is ~= "done" then return told(nil, nil, results.why(opened)) end
			local archive = opened.value
			local named = archive.files.mimetype
			if not named or (named.size_bytes or MOST_NAME + 1) > MOST_NAME then return told(nil, nil, "it has no entry “mimetype”") end
			steps.now(named.read(function(said)
				if said.is ~= "done" then return told(nil, nil, results.why(said)) end
				local format = flattened.find(said.value)
				if not format then return told(nil, nil, "its format isn't supported") end
				told(format, archive, nil)
			end))
		end))
	end

	-- told(content), or told(nil, why). most: bytes, as the archive says them; reading fails if it has more than it says.
	local function read_entry(steps, entry, most, told)
		--: is(steps, results.Steps); is(entry, files.File); is(most, Number); is(told, Function({ Optional(String), Optional(String) }, {}))
		local size = entry.size_bytes
		if not size or size > most then return told(nil, ("the image in it is too large (%.0f MB)"):format((size or 0) / 1e6)) end
		steps.now(entry.read(function(read)
			if read.is ~= "done" then return told(nil, results.why(read)) end
			told(read.value, nil)
		end))
	end

	local function take(file, fit, done)
		--: is(file, on_disk.File); is(fit, Optional(Size)); is(done, Function({ Optional(String), Optional(String), Optional(Taken) }, {}))
		local steps = results.steps()
		open(steps, adapt(file), function(format, archive, why)
			if not format or not archive then return done(nil, why, nil) end
			local full, small = format.full and archive.files[format.full] or nil, format.small and archive.files[format.small] or nil
			local function take_full()
				if not full then return done(nil, "it has no flattened image", nil) end
				read_entry(steps, full, files.MOST_AT_ONCE, function(bytes, trouble) done(bytes, trouble, {}) end)
			end
			--: is_function(take_full, {}, {})
			if not small or full and not fit then return take_full() end
			read_entry(steps, small, MOST_SMALL, function(bytes, trouble)
				if not bytes then
					if full then return take_full() end
					return done(nil, trouble, nil)
				end
				if not full then return done(bytes, nil, { note = "preview only: the file has no full-size image" }) end
				local size = measure_png(bytes)
				if not size or not fit or size.width < fit.width * SHARE and size.height < fit.height * SHARE then return take_full() end
				-- What the full image begins with says how large it is, and nothing more of it is unpacked for that.
				steps.now(full.read_part({ from_byte = 0, count_bytes = PNG_BEGINS }, function(begins)
					local whole = begins.is == "done" and measure_png(begins.value) or nil
					if not whole then return take_full() end
					done(bytes, nil, { width = whole.width, height = whole.height })
				end))
			end)
		end)
	end

	local function read_facts(file, told)
		--: is(file, files.File); is(told, Function({ Optional(Found), Optional(String) }, {}))
		local steps = results.steps()
		open(steps, file, function(format, archive, why)
			if not format or not archive then return told(nil, why) end
			local texts, left = {}, MOST_ABOUT --: is(texts, Map(String, String))
			local function read_from(i)
				--: is(i, Number)
				local path = format.about[i]
				if not path then
					local facts, trouble = attempt(function() return format.read_facts(texts) end)
					if not facts then return told(nil, trouble) end
					return told({ format = format, facts = facts }, nil)
				end
				local entry = archive.files[path]
				if not entry then return read_from(i + 1) end
				read_entry(steps, entry, left, function(text)
					if text then texts[path], left = text, left - #text end
					read_from(i + 1)
				end)
			end
			--: is_function(read_from, { Number }, {})
			read_from(1)
		end)
		return steps.running
	end
	--: is_function(read_facts, { files.File, Function({ Optional(Found), Optional(String) }, {}) }, { results.Running })

	local new = { begins = function(first) return flattened.recognize(first) ~= nil end, take = take, read_facts = read_facts, read_facts_of = function(bytes, told)
		local held = { is_same_as = function() return true end, size_bytes = #bytes, changed_at_unix_seconds = nil, is_program = nil, loses_if_changed = {}, read = function(heard) return results.later(tools, heard, results.done(bytes)) end,
			read_part = function(range, heard) return results.later(tools, heard, results.done(bytes:sub(range.from_byte + 1, range.from_byte + range.count_bytes))) end } --: is(held, files.File)
		return read_facts(held, told)
	end } --: is(new, Reading)
	return new
end
--: is_function(M.new, { zips.Tools }, { Reading })

return M

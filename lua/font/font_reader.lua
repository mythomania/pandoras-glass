-- Opens font files. Each is read by a sandboxed process of its own (font.sandboxed_font_reader), which can only access that file. All its
-- answers are validated here, because a malicious file may have taken over the process.
local contents = require("web.json")
local faces = require("font.font_face")
local files = require("files.file_system")
local harfbuzz = require("text.harfbuzz")
local memories = require("bind.memory")
local message = require("sandboxed_process.message")
local pixel_images = require("draw.pixel_image")
local processes = require("sandboxed_process.process")
local values = require("web.json_validation")

local M = {}

-- Limits for the CPU time of all threads of the process: until it's ready, for a whole file or face, and for one text.
local START_MS, OPEN_MS, TEXT_MS = 20000, 20000, 10000
-- Limits for the address space of the process, and for the shared memory with its answer, in bytes.
local MOST_MEMORY, MOST_FILE = 2 ^ 30, 2 ^ 26
local MOST_FACES, MOST_DOUBLES, MOST_SAID, MOST_SIDE = 10000, 2 ^ 23, 2 ^ 24, 8192
-- The largest coordinate that is accepted, in font units or pixels.
local FARTHEST = 1e7
-- The number of outlines after which all are discarded. A CJK font has 60,000 glyphs.
local MOST_KEPT = 4000
-- PIECE: Bytes of text in one request. Their hexadecimal digits have to fit into a message. MOST_TEXT: Bytes of a whole text.
local PIECE, MOST_TEXT = 90, 2 ^ 14
-- As in font.sandboxed_font_reader.
local COLORED = -1
local WRONG = "its reader answered wrongly"

--: local Contour = harfbuzz.Contour
-- contours: As in text.harfbuzz, in font units with y pointing up. Is nil for a glyph with colors, see draw_color_glyph.
--: GlyphOutline = { contours = Optional(List(Contour)) }
-- glyph_positions: Three numbers for each glyph: its ID, and the x and y of its origin in logical pixels from the top left.
--: LaidOutText = { height_px = Number, glyph_positions = List(Number) }
--: FontCharacter = { character_code_point = Number, character_glyph_id = Number }
-- left_px, top_px: The position of the image relative to the origin of the glyph, with y pointing up.
--: ColorGlyphImage = { image = pixel_images.PixelImage, left_px = Number, top_px = Number }
-- All functions with a callback call it with nil and an error message on failure, unless noted otherwise. No callback is called after
-- close_font.
--
-- face_count: Faces are numbered from 1.
-- read_face_names(callback): Passes the names of the faces, including their styles, or as many as were read in a short time. Passes an
--   empty list on failure.
-- select_face(index, callback): Makes all other functions use this face, with the defaults of its axes and features. Also passes the text
--   that font.font_face parses, as the third argument.
-- set_axes_and_features(axes, features): Sets values by tag. All others get their defaults.
-- lay_out_text(text, size, width, callback): Breaks the text into lines that fit into the width. Both are in logical pixels.
-- read_characters(first_index, max_count, callback): Passes at least one character, in the order of the code points.
-- get_glyph_outline(glyph_id): Returns what lay_out_text and read_characters have loaded so far, or nil.
-- draw_color_glyph(glyph_id, size, text_color, callback): Draws a glyph with colors at `size` device pixels per em. text_color: 0xAARRGGBB.
--   Passes nil without a message on failure.
--: OpenedFont = {
--:   face_count = Number,
--:   read_face_names = Function({ Function({ List(String) }, {}) }, {}),
--:   select_face = Function({ Number, Function({ Optional(faces.FaceDescription), Optional(String), Optional(String) }, {}) }, {}),
--:   set_axes_and_features = Function({ Map(String, Number), Map(String, Number) }, {}),
--:   lay_out_text = Function({ String, Number, Number, Function({ Optional(LaidOutText), Optional(String) }, {}) }, {}),
--:   read_characters = Function({ Number, Number, Function({ Optional(List(FontCharacter)), Optional(String) }, {}) }, {}),
--:   get_glyph_outline = Function({ Number }, { Optional(GlyphOutline) }),
--:   draw_color_glyph = Function({ Number, Number, Number, Function({ Optional(ColorGlyphImage) }, {}) }, {}),
--:   close_font = Function({}, {}),
--: }
--: FontReader = { open_font_file = Function({ String, Function({ Optional(OpenedFont), Optional(String) }, {}) }, {}) }
--: FontReaderOptions = {
--:   start_sandboxed_process = Function({ processes.SandboxedProcessOptions }, { Optional(processes.SandboxedProcess), Optional(String) }),
--:   files = files.Files,
--:   memory = memories.Memory,
--:   program_folder_path = String,
--:   schedule = Function({ Function({}, {}), Optional(Number) }, {}),
--:   now_ms = Function({}, { Number }),
--: }

local function hex(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub(".", function(one) return ("%02x"):format(one:byte() or 0) end))
end

local function new_font(o, process, file, count)
	--: is(o, FontReaderOptions); is(process, processes.SandboxedProcess); is(file, files.File); is(count, Number)
	--: returns(OpenedFont)
	local memory = o.memory
	local is_closed = false
	local glyphs, kept, asked_axes, asked_features = {}, 0, {}, {} --: is(glyphs, Map(Number, GlyphOutline)); is(asked_axes, Map(String, Number)); is(asked_features, Map(String, Number))
	local told_text = nil --: is(told_text, Optional(String))

	-- take(numbers): Gets the answer, and raises an error if it's invalid.
	local function ask(numbers, text, most_ms, take, lost)
		--: is(numbers, List(Number)); is(text, String); is(most_ms, Number); is(take, Function({ List(Number) }, {})); is(lost, Function({ String }, {}))
		--: returns()
		process:send_request(numbers, text, most_ms, function(answer, why)
			--: is(answer, Optional(message.Message)); is(why, Optional(String))
			if is_closed then return end
			if not answer then return lost(why or "it can't be read") end
			local ok, trouble = pcall(function()
				take(answer.numbers)
			end)
			if not ok then lost(trouble) end
		end)
	end
	local function tell_only(numbers, text)
		--: is(numbers, List(Number)); is(text, String)
		--: returns()
		process:send_request(numbers, text, TEXT_MS, function() end)
	end

	local function doubles(size)
		--: is(size, Number)
		--: returns(memories.Doubles)
		if not (size >= 0 and size <= MOST_DOUBLES) then error(WRONG, 0) end
		local out = memory.Doubles(math.max(1, size))
		if size > 0 and not process:read_from_shared_memory(0, out:subarray(0, size):bytes()) then error(WRONG, 0) end
		return out
	end

	local function take_outlines(all, at, size)
		--: is(all, memories.Doubles); is(at, Number); is(size, Number)
		--: returns()
		local function number()
			--: returns(Number)
			if at >= size then error(WRONG, 0) end
			at = at + 1
			return faces.expect_finite(all:get(at - 1), FARTHEST)
		end
		for _ = 1, number() do
			local id, how_many = number(), number()
			if how_many == COLORED then
				local new = { contours = nil } --: is(new, GlyphOutline)
				glyphs[id] = new
			else
				local contours = {} --: is(contours, List(Contour))
				for i = 1, how_many do
					local contour, controls = {}, 0 --: is(contour, Contour)
					for k = 1, number() do
						local x, y, kind = number(), number(), number()
						local is_on = kind == 1 or kind == 3
						-- One control point of a quadratic curve or two of a cubic one lie between points on the curve.
						if not is_on and kind ~= 0 and kind ~= 2 or k == 1 and not is_on then error(WRONG, 0) end
						if is_on then
							if controls == 1 then error(WRONG, 0) end
							controls = 0
						elseif kind == 0 then
							if controls ~= 0 then error(WRONG, 0) end
							controls = 3
						else
							if controls > 1 then error(WRONG, 0) end
							controls = controls + 1
						end
						contour[k] = { x, y, kind }
					end
					if controls == 1 then error(WRONG, 0) end
					contours[i] = contour
				end
				local new = { contours = contours } --: is(new, GlyphOutline)
				glyphs[id] = new
			end
			kept = kept + 1
		end
	end
	-- Call this between two requests, because the process only sends outlines that it hasn't sent since the last "forget".
	local function forget()
		--: returns()
		if kept < MOST_KEPT then return end
		glyphs, kept = {}, 0
		tell_only({}, "forget")
	end

	local own = { face_count = count, read_face_names = function(told)
		ask({}, "names", OPEN_MS, function(numbers)
			local size, out = numbers[1] or 0, {} --: is(out, List(String))
			if not (size > 0 and size <= MOST_SAID) then error(WRONG, 0) end
			local room = memory.Bytes(size)
			if not process:read_from_shared_memory(0, room) then error(WRONG, 0) end
			for i, one in ipairs(values.expect_items((contents.parse(room:text(0, size))))) do if i <= count then out[i] = values.expect_text(one) end end
			told(out)
		end, function() told({}) end)
	end, select_face = function(index, told)
		ask({ index - 1 }, "face", OPEN_MS, function(numbers)
			local size = numbers[1] or 0
			if not (size > 0 and size <= MOST_SAID) then error(WRONG, 0) end
			local room = memory.Bytes(size)
			if not process:read_from_shared_memory(0, room) then error(WRONG, 0) end
			local text = room:text(0, size)
			local face = faces.parse_face_description(text)
			glyphs, kept, asked_axes, asked_features = {}, 0, {}, {}
			told(face, nil, text)
		end, function(why) told(nil, why, nil) end)
	end, set_axes_and_features = function(axes, features)
		local is_axis, is_feature = false, false
		for tag, value in pairs(axes) do is_axis = is_axis or asked_axes[tag] ~= value end
		for tag in pairs(asked_axes) do is_axis = is_axis or axes[tag] == nil end
		for tag, value in pairs(features) do is_feature = is_feature or asked_features[tag] ~= value end
		for tag in pairs(asked_features) do is_feature = is_feature or features[tag] == nil end
		if not is_axis and not is_feature then return end
		asked_axes, asked_features = {}, {}
		tell_only({}, "usual")
		for tag, value in pairs(axes) do
			asked_axes[tag] = value
			tell_only({ math.floor(value * 65536 + 0.5) }, "axis " .. hex(tag))
		end
		for tag, value in pairs(features) do
			asked_features[tag] = value
			tell_only({ value }, "feature " .. hex(tag))
		end
	end, lay_out_text = function(text, size, width, told)
		if #text > MOST_TEXT then return told(nil, "the text is too long") end
		if text ~= told_text then
			told_text = text
			for at = 1, math.max(1, #text), PIECE do tell_only({ at == 1 and 1 or 0 }, "text " .. hex(text:sub(at, at + PIECE - 1))) end
		end
		ask({ math.floor(size * 64 + 0.5), math.floor(width * 64) }, "lay", TEXT_MS, function(numbers)
			local how_many, height, all_size = numbers[1] or -1, numbers[2] or -1, numbers[3] or -1
			if how_many < 0 or height < 0 or how_many * 3 > all_size then error(WRONG, 0) end
			local all, places = doubles(all_size), {} --: is(places, List(Number))
			for i = 0, how_many * 3 - 1 do places[i + 1] = faces.expect_finite(all:get(i), FARTHEST) end
			take_outlines(all, how_many * 3, all_size)
			told({ height_px = faces.expect_finite(height / 64, FARTHEST), glyph_positions = places }, nil)
			forget()
		end, function(why) told(nil, why) end)
	end, read_characters = function(first, most, told)
		ask({ first - 1, most }, "characters", TEXT_MS, function(numbers)
			local how_many, all_size = numbers[1] or -1, numbers[2] or -1
			if how_many < 1 or how_many > most or how_many * 2 > all_size then error(WRONG, 0) end
			local all, out = doubles(all_size), {} --: is(out, List(FontCharacter))
			for i = 0, how_many - 1 do
				local code = all:get(i * 2)
				if not (code >= 0 and code <= 0x10FFFF and code % 1 == 0) then error(WRONG, 0) end
				out[i + 1] = { character_code_point = code, character_glyph_id = faces.expect_finite(all:get(i * 2 + 1), FARTHEST) }
			end
			take_outlines(all, how_many * 2, all_size)
			told(out, nil)
			forget()
		end, function(why) told(nil, why) end)
	end, get_glyph_outline = function(id) return glyphs[id] end, draw_color_glyph = function(id, size, color, told)
		ask({ id, size, color }, "color", TEXT_MS, function(numbers)
			local w, h, left, top = numbers[1] or 0, numbers[2] or 0, numbers[3] or 0, numbers[4] or 0
			if w == 0 then return told(nil) end
			if not (w > 0 and h > 0 and w <= MOST_SIDE and h <= MOST_SIDE and math.abs(left) <= MOST_SIDE and math.abs(top) <= MOST_SIDE) then error(WRONG, 0) end
			local px = memory.UInt32s(w * h)
			if not process:read_from_shared_memory(0, px:bytes()) then error(WRONG, 0) end
			told({ image = { pixels = px, width = w, height = h }, left_px = left, top_px = top })
		end, function() told(nil) end)
	end, close_font = function()
		if is_closed then return end
		is_closed = true
		process:close()
		file:close()
	end }
	--: is(own, OpenedFont)
	return own
end

function M.create_font_reader(o)
	--: is(o, FontReaderOptions)
	--: returns(FontReader)
	local reader = { open_font_file = function(path, told)
		local file, why = o.files.open(path)
		if not file then return told(nil, why or "it can't be read") end
		local own = file
		local size = own:size()
		local work = { module_folder_path = o.program_folder_path .. "/lua/", module_name = "font/sandboxed_font_reader", libraries = { "harfbuzz" }, input_file = own, readable_file_paths = { o.program_folder_path .. "/data/brotli/dictionary.bin.gz" }, limits = { max_memory_bytes = MOST_MEMORY, max_shared_memory_bytes = MOST_FILE }, max_start_cpu_ms = START_MS }
		--: is(work, processes.SandboxedProcessOptions)
		local process, cause = nil, nil --: is(process, Optional(processes.SandboxedProcess)); is(cause, Optional(String))
		if size then process, cause = o.start_sandboxed_process(work) end
		if not process then
			own:close()
			return told(nil, cause or "it can't be read")
		end
		local running = process
		running:send_request({ size or 0 }, "open", OPEN_MS, function(answer, stops)
			--: is(answer, Optional(message.Message)); is(stops, Optional(String))
			local numbers = answer and answer.numbers
			local count = numbers and numbers[2] or 0
			if numbers and numbers[1] == 1 and count >= 1 and count <= MOST_FACES then return told(new_font(o, running, own, count), nil) end
			running:close()
			own:close()
			if not numbers then return told(nil, stops or "its reader failed") end
			told(nil, "it isn't a font file, or it's damaged")
		end)
	end }
	--: is(reader, FontReader)
	return reader
end

return M

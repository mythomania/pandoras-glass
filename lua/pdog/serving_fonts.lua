-- Has the FontViews (pdog.font_views) for the font files of this computer: what a page needs besides the file, which its browser reads itself.
--
--   serving_fonts.new({ tools, reader, path_of, names, line }) -> a FontViews. reader: font.font_reader's. path_of(file): where one of the files that the device got is, or nil. names(): unicode.character_names'. line: of serving_fonts.line(), for all devices: how many files are read at the same time
local characters = require("font.characters")
local faces = require("font.font_face")
local files = require("files.file")
local harfbuzz = require("text.harfbuzz")
local letters = require("font.font_thumbnail")
local names = require("unicode.character_names")
local readings = require("font.font_reader")
local results = require("results")
local views = require("pdog.font_views")

local M = {}

-- running: how many files are read now. waits: what begins when one of them is done.
--: Line = { running = Number, waits = List(Function({}, {})) }
--: Options = { line = Line, tools = results.EventLoop, reader = readings.FontReader, path_of = Function({ files.File }, { Optional(String) }), names = Function({}, { names.CharacterNames }) }
--: is_data_type(Options)

local FAR = "This font can't be read here."

-- The outlines as an SVG path, with one digit after the point: a hundredth of the size at which they're seen in a preview.
local function path_of_letters(placed, scale)
	--: is(placed, List(letters.PlacedGlyphOutline)); is(scale, Number)
	--: returns(String)
	local out = {} --: is(out, List(String))
	for _, one in ipairs(placed) do
		local function at(point)
			--: is(point, harfbuzz.OutlinePoint)
			--: returns(String)
			return ("%.1f %.1f"):format(one.x + point[1] * scale, one.y - point[2] * scale)
		end
		for _, contour in ipairs(one.glyph.contours or {}) do
			local first, controls = contour[1], {} --: is(controls, List(String))
			if first then
				out[#out + 1] = "M" .. at(first)
				for i = 2, #contour + 1 do
					local point = contour[i] or first
					-- On the curve, or a control point: font.font_reader has checked that there are one or two of these before the next one on it.
					if i > #contour or point[3] == 1 or point[3] == 3 then
						local word = #controls == 0 and "L" or #controls == 1 and "Q" or "C"
						controls[#controls + 1] = at(point)
						out[#out + 1] = word .. table.concat(controls, " ")
						controls = {}
					else
						controls[#controls + 1] = at(point)
					end
				end
				out[#out + 1] = "Z"
			end
		end
	end
	return table.concat(out)
end

-- Each file is read by a process of its own.
local MOST_AT_ONCE = 2

function M.line()
	--: returns(Line)
	return { running = 0, waits = {} }
end

function M.new(o)
	--: is(o, Options)
	--: returns(views.FontViews)
	local tools, line = o.tools, o.line
	local function next_one()
		--: returns()
		while line.running < MOST_AT_ONCE and #line.waits > 0 do
			local begin = table.remove(line.waits, 1)
			line.running = line.running + 1
			if begin then begin() end
		end
	end
	-- Tells one of the two, later. then_(font, face, its text, close): close() comes before what is told, as the font can't be used after it.
	local function with_face(file, index, steps, lost, then_)
		--: is(file, files.File); is(index, Number); is(steps, results.OperationSequence); is(lost, Function({ results.ErrorResult }, {})); is(then_, Function({ readings.OpenedFont, faces.FaceDescription, String, Function({}, {}) }, {}))
		--: returns()
		line.waits[#line.waits + 1] = function()
			local function over()
				--: returns()
				line.running = line.running - 1
				tools.schedule(next_one, tools.now_ms())
			end
			local function fail(why)
				--: is(why, String)
				--: returns()
				over()
				lost(results.failed("Can't show this font: " .. why .. "."))
			end
			local path = o.path_of(file)
			if steps.is_canceled() then
				over()
				return lost({ discriminator = "stopped" })
			end
			if not path then return fail("it can't be read here") end
			o.reader.open_font_file(path, function(font, why)
				if not font then return fail(why or "it can't be read") end
				local own = font
				local function close()
					--: returns()
					own.close_font()
					over()
				end
				if index % 1 ~= 0 or index < 1 or index > own.face_count then
					own.close_font()
					return fail("there's no such font in this file")
				end
				own.select_face(index, function(face, trouble, text)
					if face and text then return then_(own, face, text, close) end
					own.close_font()
					fail(trouble or "it can't be read")
				end)
			end)
		end
		tools.schedule(next_one, tools.now_ms())
	end

	local own = { describe = function(wanted, told)
		local steps = results.create_operation_sequence()
		with_face(wanted.file, wanted.index, steps, told, function(font, face, text, close)
			local function tell(all)
				--: is(all, List(String))
				--: returns()
				local sections = {} --: is(sections, List(views.Section))
				for i, one in ipairs(characters.list_block_sections(face.code_point_ranges, o.names().blocks)) do sections[i] = { name = one.section_block_name, first = one.first_character_index, count = one.character_count } end
				local out = { faces = font.face_count, names = all, face = text, sections = sections } --: is(out, views.FontDescription)
				close()
				told(results.success(out))
			end
			if font.face_count > 1 then font.read_face_names(tell) else tell({}) end
		end)
		return steps.operation
	end, names = function(wanted, told)
		if #wanted.codes > views.MOST then return results.deliver_later(tools, told, results.failed("That's too many characters at once.")) end
		local out, known = {}, o.names() --: is(out, List(String))
		for i, code in ipairs(wanted.codes) do out[i] = known.find_character_name(code) or "" end
		local all = { names = out } --: is(all, views.Named)
		return results.deliver_later(tools, told, results.success(all))
	end, letters = function(file, told)
		local steps = results.create_operation_sequence()
		with_face(file, 1, steps, told, function(font, face, _, close)
			letters.lay_out_sample_letters(font, face, function(placed, bounds, colored_id)
				local out = { text = colored_id and face.sample_letters or "", path = "", left = 0, top = 0, width = 0, height = 0 } --: is(out, views.Letters)
				if placed and bounds then out = { text = face.sample_letters, path = path_of_letters(placed, letters.PIXELS_PER_EM / face.units_per_em), left = bounds.x0, top = bounds.y0, width = bounds.x1 - bounds.x0, height = bounds.y1 - bounds.y0 } end
				close()
				told(results.success(out))
			end)
		end)
		return steps.operation
	end } --: is(own, views.FontViews)
	return own
end

return M

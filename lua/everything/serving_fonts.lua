-- Has the FontViews (everything.font_views) for the font files of this computer: what a page needs besides the file, which its browser reads itself.
--
--   serving_fonts.new({ tools, reader, path_of, names, line }) -> a FontViews. reader: font.reading's. path_of(file): where one of the files that the device got is, or nil. names(): unicode.names'. line: of serving_fonts.line(), for all devices: how many files are read at the same time
local characters = require("font.characters")
local faces = require("font.face")
local files = require("files.file")
local harfbuzz = require("text.harfbuzz")
local letters = require("font.letters")
local names = require("unicode.names")
local readings = require("font.reading")
local results = require("results")
local views = require("everything.font_views")

local M = {}

-- running: how many files are read now. waits: what begins when one of them is done.
--: Line = { running = Number, waits = List(Function({}, {})) }
--: Options = { line = Line, tools = results.Tools, reader = readings.Reader, path_of = Function({ files.File }, { Optional(String) }), names = Function({}, { names.Names }) }

local FAR = "This font can't be read here."

-- The outlines as an SVG path, with one digit after the point: a hundredth of the size at which they're seen in a preview.
local function path_of_letters(placed, scale)
	--: is(placed, List(letters.Placed)); is(scale, Number)
	local out = {} --: is(out, List(String))
	for _, one in ipairs(placed) do
		local function at(point)
			--: is(point, harfbuzz.Point)
			return ("%.1f %.1f"):format(one.x + point[1] * scale, one.y - point[2] * scale)
		end
		--: is_function(at, { harfbuzz.Point }, { String })
		for _, contour in ipairs(one.glyph.contours or {}) do
			local first, controls = contour[1], {} --: is(controls, List(String))
			if first then
				out[#out + 1] = "M" .. at(first)
				for i = 2, #contour + 1 do
					local point = contour[i] or first
					-- On the curve, or a control point: font.reading has checked that there are one or two of these before the next one on it.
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
--: is_function(path_of_letters, { List(letters.Placed), Number }, { String })

-- Each file is read by a process of its own.
local MOST_AT_ONCE = 2

function M.line() return { running = 0, waits = {} } end
--: is_function(M.line, {}, { Line })

function M.new(o)
	--: is(o, Options)
	local tools, line = o.tools, o.line
	local function next_one()
		while line.running < MOST_AT_ONCE and #line.waits > 0 do
			local begin = table.remove(line.waits, 1)
			line.running = line.running + 1
			if begin then begin() end
		end
	end
	--: is_function(next_one, {}, {})
	-- Tells one of the two, later. then_(font, face, its text, close): close() comes before what is told, as the font can't be used after it.
	local function with_face(file, index, steps, lost, then_)
		--: is(file, files.File); is(index, Number); is(steps, results.Steps); is(lost, Function({ results.Trouble }, {})); is(then_, Function({ readings.Font, faces.Face, String, Function({}, {}) }, {}))
		line.waits[#line.waits + 1] = function()
			local function over()
				line.running = line.running - 1
				tools.wake(next_one, tools.now_ms())
			end
			--: is_function(over, {}, {})
			local function fail(why)
				--: is(why, String)
				over()
				lost(results.failed("Can't show this font: " .. why .. "."))
			end
			--: is_function(fail, { String }, {})
			local path = o.path_of(file)
			if steps.is_stopped() then
				over()
				return lost({ is = "stopped" })
			end
			if not path then return fail("it can't be read here") end
			o.reader.open(path, function(font, why)
				if not font then return fail(why or "it can't be read") end
				local own = font
				local function close()
					own.close()
					over()
				end
				--: is_function(close, {}, {})
				if index % 1 ~= 0 or index < 1 or index > own.faces then
					own.close()
					return fail("there's no such font in this file")
				end
				own.face(index, function(face, trouble, text)
					if face and text then return then_(own, face, text, close) end
					own.close()
					fail(trouble or "it can't be read")
				end)
			end)
		end
		tools.wake(next_one, tools.now_ms())
	end
	--: is_function(with_face, { files.File, Number, results.Steps, Function({ results.Trouble }, {}), Function({ readings.Font, faces.Face, String, Function({}, {}) }, {}) }, {})

	local own = { describe = function(wanted, told)
		local steps = results.steps()
		with_face(wanted.file, wanted.index, steps, told, function(font, face, text, close)
			local function tell(all)
				--: is(all, List(String))
				local sections = {} --: is(sections, List(views.Section))
				for i, one in ipairs(characters.sections(face.ranges, o.names().blocks)) do sections[i] = { name = one.name, first = one.first, count = one.count } end
				local out = { faces = font.faces, names = all, face = text, sections = sections } --: is(out, views.Described)
				close()
				told(results.done(out))
			end
			--: is_function(tell, { List(String) }, {})
			if font.faces > 1 then font.names(tell) else tell({}) end
		end)
		return steps.running
	end, names = function(wanted, told)
		if #wanted.codes > views.MOST then return results.later(tools, told, results.failed("That's too many characters at once.")) end
		local out, known = {}, o.names() --: is(out, List(String))
		for i, code in ipairs(wanted.codes) do out[i] = known.of(code) or "" end
		local all = { names = out } --: is(all, views.Named)
		return results.later(tools, told, results.done(all))
	end, letters = function(file, told)
		local steps = results.steps()
		with_face(file, 1, steps, told, function(font, face, _, close)
			letters.outlined(font, face, function(placed, bounds, colored_id)
				local out = { text = colored_id and face.letters or "", path = "", left = 0, top = 0, width = 0, height = 0 } --: is(out, views.Letters)
				if placed and bounds then out = { text = face.letters, path = path_of_letters(placed, letters.SIZE / face.units), left = bounds.x0, top = bounds.y0, width = bounds.x1 - bounds.x0, height = bounds.y1 - bounds.y0 } end
				close()
				told(results.done(out))
			end)
		end)
		return steps.running
	end } --: is(own, views.FontViews)
	return own
end
--: is_function(M.new, { Options }, { views.FontViews })

return M

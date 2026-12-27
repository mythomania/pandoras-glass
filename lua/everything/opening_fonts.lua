-- Opens font files for everything.ways.font in a window.
--
--   opening_fonts({ reader, path_of, names, memory }) -> an Opener. reader: font.reading's. names(): unicode.names'
local faces = require("font.face")
local characters = require("font.view")

local font_way = require("everything.ways.font")
local letters = require("font.letters")
local names = require("unicode.names")
local readings = require("font.reading")
local selections = require("window.selections")
local way = require("everything.way")

--: extends(characters.View, font_way.Shown)
--: Options = { reader = readings.Reader, path_of = Function({ String }, { Optional(String) }), names = Function({}, { names.Names }) }

return function(o)
	--: is(o, Options)
	local opener = { open = function(around, hears, told)
		local path = o.path_of(around.at())
		if not path then return told(nil, "it isn't a file on this computer") end
		o.reader.open(path, function(font, why)
			if not font then return told(nil, why) end
			local nothing = { family = "", style = "", version = "", manufacturer = "", designer = "", description = "", license = "", license_url = "", copyright = "", glyphs = 0, characters = 0, units = 1000, ascender = 0, descender = 0,
				ranges = {}, axes = {}, styles = {}, features = {}, sample = "", letters = "", is_incomplete = false } --: is(nothing, faces.Face)
			local function seen() return around.seen("font", around.thing) end
			local view = characters.new({ font = font, face = nothing, names = o.names(), timers = around.timers, person = around.person, colors = function()
				local now = seen()
				return { ink = now.document.ink, pale = now.document.pale, line = now.panel.line, over = now.document.raised, fill = now.panel.fill }
			end, controls = function() return seen().panel end, copy = function(text) around.copy(selections.text(text)) end, said = around.say, set_axis = hears.set_axis })
			told({ faces = font.faces, names = font.names, face = function(index, hear)
				font.face(index, function(face, trouble)
					if face then view:set_face(face) end
					hear(face, trouble)
				end)
			end, shown = view, close = function() view:close() end }, nil)
		end)
	end, small = function(side, told, of)
		local path = o.path_of(of.at)
		if not path then return told(nil) end
		o.reader.open(path, function(font)
			if not font then return told(nil) end
			local own = font
			local function done(small)
				--: is(small, Optional(way.Small))
				own.close()
				told(small)
			end
			--: is_function(done, { Optional(way.Small) }, {})
			own.face(1, function(face)
				if not face then return done(nil) end
				letters.small(own, face, side, done)
			end)
		end)
	end } --: is(opener, font_way.Opener)
	return opener
end

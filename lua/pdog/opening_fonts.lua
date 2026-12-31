-- Opens font files for pdog.viewers.font in a window.
--
--   opening_fonts({ reader, path_of, names, memory }) -> an Opener. reader: font.font_reader's. names(): unicode.character_names'
local faces = require("font.font_face")
local characters = require("font.view")

local font_way = require("pdog.viewers.font")
local letters = require("font.font_thumbnail")
local names = require("unicode.character_names")
local readings = require("font.font_reader")
local selections = require("window.data_exchange")
local way = require("pdog.viewer")

--: extends(characters.View, font_way.FontPreview)
--: Options = { reader = readings.FontReader, path_of = Function({ String }, { Optional(String) }), names = Function({}, { names.CharacterNames }) }

return function(o)
	--: is(o, Options)
	local opener = { open = function(around, hears, told)
		local path = o.path_of(around.get_address())
		if not path then return told(nil, "it isn't a file on this computer") end
		o.reader.open(path, function(font, why)
			if not font then return told(nil, why) end
			local nothing = { family = "", style = "", version = "", manufacturer = "", designer = "", description = "", license = "", license_url = "", copyright = "", glyphs = 0, characters = 0, units = 1000, ascender = 0, descender = 0,
				ranges = {}, axes = {}, styles = {}, features = {}, sample = "", letters = "", is_incomplete = false } --: is(nothing, faces.Face)
			local function seen() return around.get_theme("font", around.resource) end
			local view = characters.new({ font = font, face = nothing, names = o.names(), timers = around.timers, person = around.person, colors = function()
				local now = seen()
				return { ink = now.document.ink, secondary_text_color = now.document.pale, line = now.panel.line, hover_background_color = now.document.raised, fill = now.panel.fill }
			end, controls = function() return seen().panel end, copy = function(text) around.copy(selections.create_text_source(text)) end, show_message = around.show_message, set_axis = hears.set_axis })
			told({ faces = font.faces, names = font.names, face = function(index, hear)
				font.face(index, function(face, trouble)
					if face then view:set_face(face) end
					hear(face, trouble)
				end)
			end, font_preview = view, close = function() view:close() end }, nil)
		end)
	end, create_thumbnail = function(side, told, of)
		local path = o.path_of(of.at)
		if not path then return told(nil) end
		o.reader.open(path, function(font)
			if not font then return told(nil) end
			local own = font
			local function done(small)
				--: is(small, Optional(way.Thumbnail))
				--: returns()
				own.close()
				told(small)
			end
			own.face(1, function(face)
				if not face then return done(nil) end
				letters.create_thumbnail(own, face, side, done)
			end)
		end)
	end } --: is(opener, font_way.Opener)
	return opener
end

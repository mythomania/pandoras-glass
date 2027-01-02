-- Says which fonts and background pictures of the settings can't be used.
--
--   checking_names({ log, look, settings, home, shipped_face, say }, font_library, read_image, event_loop) -> pdog.checking_backgrounds. say(text): beside a window, if there is one
local media_sources = require("video.media_source")
local image_readers = require("image.image_reader")
local results = require("results")
local abilities = require("computer.platform_interface")
local fonts = require("text.fonts")
local looks = require("pdog.appearance")
local own_settings = require("pdog.settings")

--: Options = { log = Function({ String }, {}), look = looks.Looks, settings = own_settings.Settings, home = String, shipped_face = fonts.Face, say = Function({ String }, {}) }
--: is_data_type(Options)

return function(o, font_library, read_image, event_loop)
	--: is(o, Options)
	--: is(font_library, fonts.Fonts); is(read_image, Function({ media_sources.MediaSource, image_readers.ImageReadOptions, image_readers.ImageReadCallback }, { image_readers.Request })); is(event_loop, results.EventLoop)
	local log, look, settings, home, shipped_face = o.log, o.look, o.settings, o.home, o.shipped_face
	local choice_of = require("pdog.appearance_layers").choice_of
	local function own_layers()
		local appearance = settings.now().appearance
		local layers = { appearance.default, appearance.light, appearance.dark }
		for _, all in ipairs({ appearance.by_type, appearance.by_path }) do for _, name in ipairs(all.names) do layers[#layers + 1] = all.get_table(name) end end
		return layers
	end
	local backgrounds = require("pdog.checking_backgrounds").new({ read = read_image, home = home, told = function(text, why)
		log(text .. " " .. why)
		o.say(text)
	end })
	-- Which fonts and background pictures of the settings can't be used is told once they have stayed the same for a moment, as a name may still be typed.
	local NAMES_SETTLED_MS = 1500
	local fonts_told, names_changed_at = {}, 0
	local function check_names()
		if event_loop.now_ms() < names_changed_at + NAMES_SETTLED_MS - 5 then return end
		local wrong, new, layers = {}, {}, own_layers()
		backgrounds.check_all(layers)
		for _, one in ipairs(layers) do
			for _, font in ipairs({ one.font, one.code_font }) do
				local _, faults = font_library.resolve_font_choice(choice_of(font), font == one.code_font and "fixed" or nil, shipped_face)
				for _, why in ipairs(faults) do
					if not wrong[why] and not fonts_told[why] then new[#new + 1] = why end
					wrong[why] = true
				end
			end
		end
		fonts_told = wrong
		if #new > 0 then
			table.sort(new)
			local text = "Font settings: " .. table.concat(new, "; ") .. ". The next font in the order is used."
			log(text)
			o.say(text)
		end
	end
	local function names_changed()
		names_changed_at = event_loop.now_ms()
		event_loop.schedule(check_names, names_changed_at + NAMES_SETTLED_MS)
	end
	look.follow(names_changed)
	names_changed()
	return backgrounds
end

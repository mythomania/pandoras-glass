-- Which fonts there are, and who reads text with them.
--
--   fonts({ sys, root }) -> fonts: families() -> what can be chosen as a font, the general ones first. usual(is_code) -> the name of the font without a setting. shipped_face: the program's own font.
--     person_of(seen) -> a ui.user_preferences with the fonts of what seen() gives, whatever that currently says. be_still(is_still): for all of them
local abilities = require("computer.platform_interface")
local data = require("pdog.viewers.data")
local font_file = require("text.fonts")
local seens = require("pdog.theme")
local layouts = require("text.layout")

--: extends(font_file.FontList, layouts.LayoutFonts)
--: Options = { sys = abilities.Computer, root = String }

return function(o)
	--: is(o, Options)
	local sys, root = o.sys, o.root
	local lettered, choices, persons = {}, require("text.font_choice"), require("ui.user_preferences")
	-- For what the system has no font for, or if it's chosen.
	local shipped_face = assert((sys.fonts.load_face(root .. "/data/fonts/MPLUS1p-Regular.ttf")))
	-- The fonts for each choice that was made, false for those that there would be anyway.
	local chosen_fonts = {}
	local function fonts_for(choice, letters)
		local key = (letters or "") .. "\0" .. choices.get_cache_key(choice)
		if chosen_fonts[key] == nil then chosen_fonts[key] = sys.fonts.resolve_font_choice(choice, letters, shipped_face) or false end
		return chosen_fonts[key] or nil
	end
	local function letters_of(letters)
		if lettered[letters] == nil then
			local choice = choices.create_empty()
			choice.family = letters == "fixed" and "monospace" or letters
			lettered[letters] = fonts_for(choice, letters == "fixed" and letters or nil) or false
		end
		return lettered[letters] or nil
	end
	local fonts = assert(letters_of("sans-serif"))
	-- The name of the font without a setting.
	local function usual_font(is_code)
		local name = is_code and "monospace" or "sans-serif"
		return sys.fonts.load_preferred_face({ name }, nil, nil) and name or sys.fonts.get_family_name(shipped_face)
	end
	-- What can be chosen as a font: first those that the system's settings (fontconfig) have for the general names, and the program's own.
	local known = nil --: is(known, Optional(List(data.Family)))
	local function font_families()
		if known then return known end
		local shipped_name = sys.fonts.get_family_name(shipped_face)
		local font_choices = {} --: is(font_choices, List(data.Family))
		for _, name in ipairs({ "sans-serif", "serif", "monospace" }) do
			local face = sys.fonts.load_preferred_face({ name }, nil, nil)
			if face then font_choices[#font_choices + 1] = { name = name, label = name .. " (" .. sys.fonts.get_family_name(face) .. ")", is_fixed = name == "monospace", is_general = true } end
		end
		font_choices[#font_choices + 1] = { name = shipped_name, label = shipped_name .. " (built-in)", is_fixed = false, is_general = true }
		for _, one in ipairs(sys.fonts.list_families()) do
			if one.name ~= shipped_name then font_choices[#font_choices + 1] = { name = one.name, label = one.name, is_fixed = one.is_monospaced, is_general = false } end
		end
		known = font_choices
		return font_choices
	end
	local is_still_now, all_persons = false, weak_map()
	-- Whoever reads text with the fonts of a look, whatever it currently says.
	local function person_of(seen)
		--: is(seen, Function({}, { seens.Theme }))
		local new = persons.new(fonts, 1, false, nil, letters_of, function(letters)
			local look_now = seen()
			local choice = look_now.font
			if letters == "fixed" then choice = look_now.code_font end
			return choice and { fonts = fonts_for(choice, letters), size_factor = choice.size_scale or 1 } or nil
		end)
		new.prefers_reduced_motion, all_persons[new] = is_still_now, true
		return new
	end
	return { families = font_families, usual = usual_font, shipped_face = shipped_face, person_of = person_of, be_still = function(is_still)
		is_still_now = is_still
		for one in pairs(all_persons) do one.prefers_reduced_motion = is_still end
	end }
end

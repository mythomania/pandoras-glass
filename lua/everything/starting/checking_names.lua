-- Says which fonts and background pictures of the settings can't be used.
--
--   checking_names({ sys, log, look, home, shipped_face, say }) -> everything.checking_backgrounds. say(text): beside a window, if there is one
return function(o)
	local sys, log, look, home, shipped_face = o.sys, o.log, o.look, o.home, o.shipped_face
	local function own_partials()
		local layers = look.own()
		local partials = { layers.all, layers.light, layers.dark }
		for _, all in ipairs({ layers.types, layers.things }) do for _, one in pairs(all) do partials[#partials + 1] = one end end
		return partials
	end
	local backgrounds = require("everything.checking_backgrounds").new({ read = sys.read_picture, home = home, told = function(text, why)
		log(text .. " " .. why)
		o.say(text)
	end })
	-- Which fonts and background pictures of the settings can't be used is told once they have stayed the same for a moment, as a name may still be typed.
	local NAMES_SETTLED_MS = 1500
	local fonts_told, names_changed_at = {}, 0
	local function check_names()
		if sys.now_ms() < names_changed_at + NAMES_SETTLED_MS - 5 then return end
		local wrong, new, partials = {}, {}, own_partials()
		backgrounds.check_all(partials)
		for _, one in ipairs(partials) do
			for _, choice in pairs({ font = one.font, fixed = one.code_font }) do
				local _, faults = sys.fonts.chosen(choice, choice == one.code_font and "fixed" or nil, shipped_face)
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
		names_changed_at = sys.now_ms()
		sys.wake(check_names, names_changed_at + NAMES_SETTLED_MS)
	end
	look.follow(names_changed)
	names_changed()
	return backgrounds
end

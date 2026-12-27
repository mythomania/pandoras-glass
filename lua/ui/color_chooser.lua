-- A ui.chooser for one color: the offered ones, any other one, and one from the screen.
--
--   color_chooser.new(options) -> Chooser. Options:
--     id, label: as of an action. get(): the color that is set, 0xAARRGGBB; 0: none; nil: none of the colors, but one of `others`. set(color): called with a color that was chosen
--     others(): choices before the colors, such as "None". pick(id): one of those was chosen
--     palette: the colors that are offered
--     ask(label, text, typing, got): asks for a text. typing(text): after each change; typing(nil): canceled. got(text): it's done
--     dialog(now, trying, got): the color dialog of the system, instead of ask. trying(color): what it shows at the moment, nil: canceled. nil: there is none
--     pick_color(got): as in everything.way; nil: not supported
--     tries(color): shows a color that isn't chosen yet; nil: what is set is shown again. nil: that isn't possible
--     say(text): tells the user something
local choosers = require("ui.chooser")
local looks = require("ui.looks")

local M = {}

--: Named = { label = String, color = Number }
--: Trying = Function({ Optional(Number) }, {})
--: Dialog = Function({ Number, Trying, Function({ Number }, {}) }, {})
--: Pick = Function({ Function({ Number }, {}) }, {})
--: Options = { id = String, label = String, get = Function({}, { Optional(Number) }), set = Function({ Number }, {}), others = Function({}, { List(choosers.Choice) }), pick = Function({ String }, {}), palette = List(Named),
--:   ask = Function({ String, String, Function({ Optional(String) }, {}), Function({ String }, {}) }, {}), dialog = Optional(Dialog), pick_color = Optional(Pick), tries = Optional(Trying), say = Function({ String }, {}) }

function M.new(o)
	--: is(o, Options)
	local function trying(color)
		--: is(color, Optional(Number))
		local tries = o.tries
		if tries then tries(color) end
	end
	--: is(trying, Trying)
	return { id = o.id, label = o.label, color = function() return o.get() or 0 end, says = function() return nil end, is_kept = function() return false end, groups = function()
		local all, now = o.others(), o.get()
		local is_known = now == nil or now == 0
		for _, one in ipairs(o.palette) do
			all[#all + 1] = { id = looks.hex(one.color), label = one.label, color = one.color, is_on = one.color == now }
			is_known = is_known or one.color == now
		end
		if now and not is_known then all[#all + 1] = { id = looks.hex(now), label = looks.hex(now), color = now, is_on = true } end
		local more = { { id = "other", label = "Other…", is_on = false } } --: is(more, List(choosers.Choice))
		if o.pick_color then more[2] = { id = "pick", label = "Pick from screen", is_on = false } end
		return { { label = "", is = "one", choices = all }, { label = "", is = "do", choices = more } }
	end, pick = function(picked)
		for _, one in ipairs(o.palette) do if looks.hex(one.color) == picked then return o.set(one.color) end end
		local pick_color, dialog, now = o.pick_color, o.dialog, o.get()
		if picked == "pick" and pick_color then return pick_color(o.set) end
		if picked ~= "other" then
			-- The one that is set already, which is listed if it isn't one of the palette.
			if looks.any_hex(picked) then return end
			return o.pick(picked)
		end
		local from = now and now ~= 0 and now or 0xffffffff
		if dialog then return dialog(from, trying, o.set) end
		o.ask(o.label .. ", such as #e5484d or #e5484d80", looks.hex(from), function(text) trying(text and looks.any_hex(text) or nil) end, function(text)
			local color = looks.any_hex(text)
			if color then return o.set(color) end
			trying(nil)
			o.say("“" .. text .. "” isn't a color.")
		end)
	end }
end
--: is_function(M.new, { Options }, { choosers.Chooser })

return M

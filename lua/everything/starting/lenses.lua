-- The lenses over windows, as tools and as what they're called in the search. Another lens (lens.lens) is another line in KINDS.
--
--   lenses({ sys, windows, person, settings, log }) -> tools, people
local fisheye, glass, gravity, magnifier = require("lens.kinds.fisheye").kind, require("lens.kinds.glass").kind, require("lens.kinds.gravity").kind, require("lens.kinds.magnifier").kind
local lenses = require("lens.lens")
local over_windows = require("lens.over_windows")

local KINDS = { magnifier, fisheye, glass, gravity }

return function(o)
	local sys, person, settings, tools, people = o.sys, o.person, o.settings, {}, {}
	for i, kind in ipairs(KINDS) do
		people[kind.id] = { label = kind.label, words = kind.words, is_here = true }
		tools[i] = over_windows({ windows = o.windows, stands = sys.stands, person = person, now_ms = sys.now_ms, wake = sys.wake, log = o.log, own = function()
			local own, set = { fonts = person.style(16).fonts, amount = nil }, settings.now().magnifier --: is(own, lenses.Own)
			if kind == magnifier then own.amount = { first = set.initial_magnification.value, least = kind.amount.least, most = set.max_magnification.value, step = set.magnification_step.value } end
			return own
		end }, kind)
	end
	return tools, people
end

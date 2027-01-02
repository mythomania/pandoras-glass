-- The types of what can be done to what lies behind a surface (backdrop.effects). docs/backdrop.md has the reasons.
--
-- Kind:
--   id, label
--   values: the numbers it takes. first: what holds if nothing is set; nil: it depends on the others
--   methods: the names of the ways to calculate it, the usual one first; nil: there is only one
--   reach(effect) -> how far around a point the result depends on the content (logical pixels); math.huge: on anything in the box
--   draw(on, content, box, effect, edge): draws what `content` shows in that box, changed. edge: the box of all of the content
--   lens: draws it instead of `draw`
--   css(effect) -> the same as a function of CSS's backdrop-filter; nil: there is none
local display = require("draw.display_list")
local lenses = require("lens.lens")

--: Value = { name = String, least = Number, most = Number, first = Optional(Number), is_whole = Boolean, about = String }
-- What somebody has set. values: those that they've set
--: Effect = { kind = String, method = Optional(String), values = Map(String, Number) }
--: Rect = { x = Number, y = Number, width = Number, height = Number }
local Kind = {} --: is_interface(Kind)
Kind.id = {} --: is_interface_field(Kind.id, String)
Kind.label = {} --: is_interface_field(Kind.label, String)
Kind.methods = {} --: is_interface_field(Kind.methods, Optional(List(String)))
Kind.values = {} --: is_interface_field(Kind.values, List(Value))
function Kind.reach(backdrop_effect)
	--: is(backdrop_effect, Effect)
	--: returns(Number)
end
Kind.lens = {} --: is_interface_field(Kind.lens, Optional(lenses.LensType))
Kind.draw = {} --: is_interface_field(Kind.draw, Optional(Function({ display.DisplayList, display.DisplayList, Rect, Effect, Rect }, {})))
Kind.css = {} --: is_interface_field(Kind.css, Optional(Function({ Effect }, { String })))
--: extends(Rect, display.LogicalRect)

return { Kind = Kind }

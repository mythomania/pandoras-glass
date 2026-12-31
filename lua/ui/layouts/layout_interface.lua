-- The interface of a look's layouts. All lengths are multiples of the user's text size, and x starts
-- at the side where reading starts, so layouts don't have to consider scaling or right-to-left text.
local M = {}

-- The width of a column. fixed: this size. The others get at least their longest word. The remaining space is distributed equally among the "fit"
-- columns until they have their preferred width, and the rest to the shares, in proportion.
--: Fixed = { discriminator = "fixed", size = Number }
--: Fit = { discriminator = "fit" }
--: Share = { discriminator = "share", flex_factor = Number }
--: Size = OneOf(Fixed, Fit, Share)

-- h: set if the height is fixed; the content then fills it, as in a page.
--: Room = { w = Number, h = Optional(Number) }
-- The children, by number. names: of their rules. widths(i) -> the minimum and the preferred width.
-- least(i): the minimum width set by its rule, or nil. As in CSS, the child can then be that narrow even if its content
-- needs more. Also returns its width without content. height(i, w). put(i, x, y, w, h): h: nil for its natural height at this width.
--: Kids = {
--:   count = Number, names = List(String), widths = Function({ Number }, { Number, Number }),
--:   least = Function({ Number }, { Optional(Number), Number }), height = Function({ Number, Number }, { Number }),
--:   put = Function({ Number, Number, Number, Number, Optional(Number) }, {}),
--: }
-- The minimum and maximum width of the container.
--: Limits = { least = Optional(Number), most = Optional(Number) }
-- place -> the total height. css: equivalent declarations for a page.
--: Arrangement = {
--:   widths = Function({ Kids, Limits }, { Number, Number }), place = Function({ Room, Kids }, { Number }),
--:   css = Function({}, { List(String) }),
--: }

-- Formats a number for a style sheet, with at most four digits after the point.
function M.number(x)
	--: is(x, Number)
	--: returns(String)
	return tostring(math.floor(x * 10000 + 0.5) / 10000)
end

function M.percent(x)
	--: is(x, Number)
	--: returns(String)
	return x == 0 and "0" or M.number(x * 100) .. "%"
end

-- Formats a length for a style sheet.
function M.rem(x)
	--: is(x, Number)
	--: returns(String)
	if x == 0 then return "0" end
	return (M.number(x):gsub("^(-?)0%.", "%1.")) .. "rem"
end

return M

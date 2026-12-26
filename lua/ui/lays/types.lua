-- What an arrangement of a look is handed, and what it gives. All lengths are in heights of the person's text, and x begins
-- where the person begins to read, so none of them has to know of scales or of texts from right to left.
local M = {}

-- How wide a column is. fixed: that much. The others get their longest word. What is left goes in equal parts to those
-- that fit, until they have what they'd like, and the rest to the shares, in proportion.
--: Fixed = { kind = "fixed", size = Number }
--: Fit = { kind = "fit" }
--: Share = { kind = "share", of = Number }
--: Size = OneOf(Fixed, Fit, Share)

-- h: if it has to be that high; what is inside makes use of it, as in a page.
--: Room = { w = Number, h = Optional(Number) }
-- What is arranged, by number. names: of their rules. widths(i) -> how narrow it can be, and how wide it would like to be.
-- least(i): the width that its rule says it can have, if it does; as in a page, it can then be made that narrow even if what
-- is in it needs more; and how wide it is with nothing in it. height(i, w). put(i, x, y, w, h): h: nil for as high as it is at that width.
--: Kids = { count = Number, names = List(String), widths = Function({ Number }, { Number, Number }), least = Function({ Number }, { Optional(Number), Number }), height = Function({ Number, Number }, { Number }), put = Function({ Number, Number, Number, Number, Optional(Number) }, {}) }
-- How wide what is around them can be.
--: Limits = { least = Optional(Number), most = Optional(Number) }
-- place -> how high all of it is. css: declarations that mean the same in a page; tests/page_test.lua compares both.
--: Arrangement = { widths = Function({ Kids, Limits }, { Number, Number }), place = Function({ Room, Kids }, { Number }), css = Function({}, { List(String) }) }

-- A number in a style sheet, with at most four digits after the point.
function M.number(x)
	--: is(x, Number)
	return tostring(math.floor(x * 10000 + 0.5) / 10000)
end
--: is_function(M.number, { Number }, { String })

function M.percent(x)
	--: is(x, Number)
	return x == 0 and "0" or M.number(x * 100) .. "%"
end
--: is_function(M.percent, { Number }, { String })

-- A length in a style sheet.
function M.rem(x)
	--: is(x, Number)
	if x == 0 then return "0" end
	return (M.number(x):gsub("^(-?)0%.", "%1.")) .. "rem"
end
--: is_function(M.rem, { Number }, { String })

return M

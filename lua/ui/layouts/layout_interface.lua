-- The interface of the layouts of style sheets. All lengths are multiples of the user's text size, and x starts at the side where reading
-- starts. So layouts don't have to handle scaling or right-to-left text.
local M = {}

-- The width of a column. "fixed": this size. The others are at least as wide as their longest word. The remaining space is distributed
-- equally among the "fit" columns until they have their preferred width. The rest is distributed among the "share" columns in proportion to
-- their flex factors.
--: FixedSize = { discriminator = "fixed", size_rem = Number }
--: ContentSize = { discriminator = "fit" }
--: FlexibleSize = { discriminator = "share", flex_factor = Number }
--: ColumnSize = OneOf(FixedSize, ContentSize, FlexibleSize)

-- height: set if the height is fixed. The content then fills it, as in a page.
--: AvailableSize = { width = Number, height = Optional(Number) }
-- Children are identified by their index.
-- style_names: the names of their rules. get_intrinsic_widths(index): returns the minimum and the preferred width.
-- get_min_and_empty_width(index): returns the minimum width from the style rule or nil, and the width without content. As in CSS, a child
-- with a minimum width can be that narrow even if its content needs more.
-- measure_height(index, width). place_child(index, x, y, width, height): height: nil for the height that the child needs at this width.
--: LayoutChildren = {
--:   count = Number, style_names = List(String), get_intrinsic_widths = Function({ Number }, { Number, Number }),
--:   get_min_and_empty_width = Function({ Number }, { Optional(Number), Number }), measure_height = Function({ Number, Number }, { Number }),
--:   place_child = Function({ Number, Number, Number, Number, Optional(Number) }, {}),
--: }
-- The minimum and maximum width of the container.
--: ContainerWidthLimits = { min_width = Optional(Number), max_width = Optional(Number) }
-- place_children: returns the total height. create_css_declarations: returns the equivalent CSS for pages.
--: Layout = {
--:   compute_intrinsic_widths = Function({ LayoutChildren, ContainerWidthLimits }, { Number, Number }), place_children = Function({ AvailableSize, LayoutChildren }, { Number }),
--:   create_css_declarations = Function({}, { List(String) }),
--: }

-- Formats a number for CSS with at most four decimal places.
function M.format_number(x)
	--: is(x, Number)
	--: returns(String)
	return tostring(math.floor(x * 10000 + 0.5) / 10000)
end

function M.format_percentage(x)
	--: is(x, Number)
	--: returns(String)
	return x == 0 and "0" or M.format_number(x * 100) .. "%"
end

-- Formats a length for CSS.
function M.format_rem(x)
	--: is(x, Number)
	--: returns(String)
	if x == 0 then return "0" end
	return (M.format_number(x):gsub("^(-?)0%.", "%1.")) .. "rem"
end

return M

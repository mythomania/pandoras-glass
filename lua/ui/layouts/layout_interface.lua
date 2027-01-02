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
local LayoutChildren = {} --: is_interface(LayoutChildren)
LayoutChildren.count = {} --: is_interface_field(LayoutChildren.count, Number)
LayoutChildren.style_names = {} --: is_interface_field(LayoutChildren.style_names, List(String))
function LayoutChildren.get_intrinsic_widths(index)
	--: is(index, Number)
	--: returns(Number, Number)
end
function LayoutChildren.get_min_and_empty_width(index)
	--: is(index, Number)
	--: returns(Optional(Number), Number)
end
function LayoutChildren.measure_height(index, width)
	--: is(index, Number); is(width, Number)
	--: returns(Number)
end
function LayoutChildren.place_child(index, x, y, width, height)
	--: is(index, Number); is(x, Number); is(y, Number); is(width, Number); is(height, Optional(Number))
	--: returns()
end
-- The minimum and maximum width of the container.
--: ContainerWidthLimits = { min_width = Optional(Number), max_width = Optional(Number) }
-- place_children: returns the total height. create_css_declarations: returns the equivalent CSS for pages.
local Layout = {} --: is_interface(Layout)
function Layout.compute_intrinsic_widths(children, width_limits)
	--: is(children, LayoutChildren); is(width_limits, ContainerWidthLimits)
	--: returns(Number, Number)
end
function Layout.place_children(available_size, children)
	--: is(available_size, AvailableSize); is(children, LayoutChildren)
	--: returns(Number)
end
function Layout.create_css_declarations()
	--: returns(List(String))
end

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

M.LayoutChildren = LayoutChildren
M.Layout = Layout

return M

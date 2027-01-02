-- Draws the visible part of a graph (graphs.graph), at any scale. Each node is drawn once, in the units of the graph, and that is scaled, so zooming doesn't lay out its texts again.
--
--   drawings.new(graph, { style, colors }) -> drawing. style(size) -> what text.layout needs for texts of that size. colors: ink, solid (behind letters), accent, halo (of letters on nothing, or nil)
--   drawing:showing(node or nil) -> for what ui.window_renderer calls `large`, with the links of this node highlighted
local boxes = require("draw.bounding_box_index")
local changes = require("object_store.change_tracking")
local controls = require("ui.control")
local display = require("draw.display_list")
local graphs = require("graphs.graph")
local highlights = require("ui.highlight")
local layouts = require("text.layout")

local M = {}

local abs, floor, max, min = math.abs, math.floor, math.max, math.min
local TITLE, PORT, VALUE, LINE = graphs.TITLE, graphs.PORT, graphs.VALUE, graphs.LINE

-- ComfyUI's colors for the types of its links, in its dark palette.
local TYPES = { CLIP = 0xffffd500, CLIP_VISION = 0xffa8dadc, CLIP_VISION_OUTPUT = 0xffad7452, CONDITIONING = 0xffffa931, CONTROL_NET = 0xff6ee7b7, GUIDER = 0xff66ffff, IMAGE = 0xff64b5f6, LATENT = 0xffff9cf9, MASK = 0xff81c784, MODEL = 0xffb39ddb, NOISE = 0xffb0b0b0,
	SAMPLER = 0xffecb4b4, SIGMAS = 0xffcdffcd, STYLE_MODEL = 0xffc2ffae, TAESD = 0xffdcc274, VAE = 0xffff6e6e } --: is(TYPES, Map(String, Number))
-- For other types, by their name.
local OTHERS = { 0xffe57373, 0xffffb74d, 0xffdce775, 0xff81c784, 0xff4db6ac, 0xff4fc3f7, 0xff7986cb, 0xffba68c8, 0xfff06292, 0xffa1887f } --: is(OTHERS, List(Number))

local TITLE_SIZE, SIZE = 14, 12
-- Logical pixels: smaller letters are left out, and so are the ports of nodes whose rows are lower than this.
local LEAST_LETTERS, LEAST_ROW = 3, 3
-- A link is a curve of so many straight pieces, each at least this long (logical pixels).
local PIECES, LEAST_PIECE = 24, 6
-- More of a text is never seen in a node.
local MOST_TEXT = 4000

--: Colors = { text_color = Number, opaque_background_color = Number, accent_color = Number, text_halo = Optional(display.Halo) }
--: Options = { style = Function({ Number }, { layouts.TextStyle }), colors = Colors }
--: is_data_type(Options)
--: Curve = { x0 = Number, y0 = Number, x1 = Number, y1 = Number, from_x = Number, from_y = Number, to_x = Number, to_y = Number, bend = Number, color = Number, link = graphs.Link }
--: extends(Curve, boxes.BoundingBox); extends(layouts.TextLayout, display.RecordableTextLayout)
-- By detail: 1: boxes, 2: with ports, 3: with texts.
--: Drawn = Map(Number, display.DisplayList)
--: Heights = { inputs = List(Number), outputs = List(Number) }

local function mixed(one, other, part)
	--: is(one, Number); is(other, Number); is(part, Number)
	--: returns(Number)
	local out = 0xff000000
	for _, unit in ipairs({ 2 ^ 16, 2 ^ 8, 1 }) do
		out = out + floor(floor(one / unit) % 256 * part + floor(other / unit) % 256 * (1 - part) + 0.5) * unit
	end
	return out
end

local function thin(color, part)
	--: is(color, Number); is(part, Number)
	--: returns(Number)
	return floor(255 * part + 0.5) * 2 ^ 24 + color % 2 ^ 24
end

local function color_of(type)
	--: is(type, Optional(String))
	--: returns(Optional(Number))
	if not type then return nil end
	local known = TYPES[type]
	if known then return known end
	local sum = 0
	for i = 1, #type do sum = (sum * 31 + (type:byte(i) or 0)) % 65521 end
	return OTHERS[sum % #OTHERS + 1]
end

-- Without control characters, and not longer than can be seen.
local function clean(text, is_wrapped)
	--: is(text, String); is(is_wrapped, Boolean)
	--: returns(String)
	local most = is_wrapped and MOST_TEXT or 300
	if #text > most then text = text:sub(1, most):gsub("[\192-\255]?[\128-\191]*$", "") end
	if is_wrapped then return (text:gsub("\r\n?", "\n"):gsub("[%z\1-\9\11-\31]", " ")) end
	return (text:gsub("[%z\1-\32]+", " "))
end

-- On one line, shortened with an ellipsis if it's wider than this.
local function laid(text, style, most)
	--: is(text, String); is(style, layouts.TextStyle); is(most, Number)
	--: returns(Optional(layouts.TextLayout))
	if most < 4 then return nil end
	text = clean(text, false)
	local layout = layouts.create_layout(text, style)
	if layout.width <= most then return layout end
	local at = layout:find_caret_position(max(0, most - style.size), 0)
	local short = layouts.create_layout(text:sub(1, at) .. "…", style)
	while short.width > most and at > 0 do
		at = layout:find_next_grapheme_offset(at, -1)
		short = layouts.create_layout(text:sub(1, at) .. "…", style)
	end
	return short
end

local Drawing = {}
Drawing.__index = Drawing

local function curve_of(self, link)
	--: is(self, Drawing); is(link, graphs.Link)
	--: returns(Curve)
	local from, to = link.source_node, link.target_node
	local a, b = self.heights[from], self.heights[to]
	local x0, y0 = from.x + from.w, from.y + (a and a.outputs[link.from_port] or TITLE / 2)
	local x1, y1 = to.x, to.y + (b and b.inputs[link.to_port] or TITLE / 2)
	local bend, colors = max(abs(x1 - x0) / 2, 40), self.o.colors
	local color = color_of(link.type) or mixed(colors.text_color, colors.opaque_background_color, 0.5)
	-- ComfyUI's colors are for a dark background.
	if highlights.compute_contrast(color, colors.opaque_background_color) < 2 then color = mixed(color, colors.text_color, 0.7) end
	return { x0 = min(x0, x1 - bend) - 2, y0 = min(y0, y1) - 2, x1 = max(x0 + bend, x1) + 2, y1 = max(y0, y1) + 2, from_x = x0, from_y = y0, to_x = x1, to_y = y1, bend = bend, color = color, link = link }
end

function M.new(graph, o)
	--: is(graph, graphs.Graph); is(o, Options)
	--: returns(Drawing)
	local around, heights = {}, {} --: is(around, List(boxes.BoundingBox)); is(heights, Map(graphs.Node, Heights))
	for i, node in ipairs(graph.nodes) do
		around[i] = { x0 = node.x, y0 = node.y, x1 = node.x + node.w, y1 = node.y + node.h }
		heights[node] = { inputs = graphs.heights(node, node.inputs), outputs = graphs.heights(node, node.outputs) }
	end
	local drawn = {} --: is(drawn, Map(graphs.Node, Drawn))
	local drawing = setmetatable({ graph = graph, o = o, nodes = boxes(around), curves = {}, tree = boxes({}), by_node = {}, heights = heights, drawn = drawn }, Drawing)
	local curves, by_node = drawing.curves, drawing.by_node
	local bounds = {} --: is(bounds, List(boxes.BoundingBox))
	for i, link in ipairs(graph.links) do
		local curve = curve_of(drawing, link)
		curves[i], bounds[i] = curve, curve
		for _, node in ipairs({ link.source_node, link.target_node }) do
			local all = by_node[node] or {}
			all[#all + 1], by_node[node] = curve, all
		end
	end
	drawing.tree = boxes(bounds)
	return drawing
end

local function draw_curve(list, curve, thick, scale)
	--: is(list, display.DisplayList); is(curve, Curve); is(thick, Number); is(scale, Number)
	--: returns()
	local long = (abs(curve.to_x - curve.from_x) + abs(curve.to_y - curve.from_y) + curve.bend) * scale
	local count, points = max(3, min(PIECES, floor(long / LEAST_PIECE))), {} --: is(points, List(Number))
	local ax, bx = curve.from_x + curve.bend, curve.to_x - curve.bend
	for i = 0, count do
		local t = i / count
		local u = 1 - t
		points[2 * i + 1] = u ^ 3 * curve.from_x + 3 * u * u * t * ax + 3 * u * t * t * bx + t ^ 3 * curve.to_x
		points[2 * i + 2] = (u ^ 3 + 3 * u * u * t) * curve.from_y + (3 * u * t * t + t ^ 3) * curve.to_y
	end
	-- Never thinner than a pixel.
	list:stroke(points, max(thick, 1 / scale), curve.color)
end

-- One node, from 0, 0 on.
local function node_list(self, node, detail)
	--: is(self, Drawing); is(node, graphs.Node); is(detail, Number)
	--: returns(display.DisplayList)
	local list, colors, w, h = display.new(), self.o.colors, node.w, node.h
	local ground, bar = node.ground or mixed(colors.text_color, colors.opaque_background_color, 0.05), node.color or mixed(colors.text_color, colors.opaque_background_color, 0.16)
	local function faded(color)
		--: is(color, Number)
		--: returns(Number)
		local tint = node.tint
		if tint then color = mixed(tint, color, 0.2) end
		return node.is_pale and mixed(color, colors.opaque_background_color, 0.5) or color
	end
	ground, bar = faded(ground), faded(bar)
	-- The file decides the colors of a node, so the letters go by them.
	local function ink_on(color)
		--: is(color, Number)
		--: returns(Number)
		return highlights.compute_contrast(0xffffffff, color) > highlights.compute_contrast(0xff000000, color) and 0xffffffff or 0xff000000
	end
	local ink, edge = faded(mixed(ink_on(ground), ground, 0.9)), mixed(colors.text_color, colors.opaque_background_color, 0.35)
	list:round_rect(0, 0, w, h, 8, ground, 1, edge)
	-- The lower corners of the title are straight, unless it's all there is.
	list:round_rect(1, 1, w - 2, TITLE - 2, 7, bar, nil, nil)
	if not node.is_collapsed then list:fill(1, TITLE / 2, w - 2, TITLE / 2, bar) end
	if detail >= 3 then
		local title = laid(node.title, self.o.style(TITLE_SIZE), w - 20)
		if title then list:text(title, 10, (TITLE - title.height) / 2, faded(mixed(ink_on(bar), bar, 0.95)), nil, nil) end
	end
	if detail < 2 then return list end
	local own, wide = self.heights[node] or { inputs = {}, outputs = {} }, #node.outputs > 0 and #node.inputs > 0 and w / 2 - 16 or w - 24
	local linked = {} --: is(linked, Set(String))
	for _, curve in ipairs(self.by_node[node] or {}) do
		if curve.link.source_node == node then linked["o" .. curve.link.from_port] = true end
		if curve.link.target_node == node then linked["i" .. curve.link.to_port] = true end
	end
	local rows = graphs.rows(node)
	for _, row in ipairs(rows) do list:round_rect(10, row.y, w - 20, row.h, 4, mixed(ink, ground, 0.08), nil, nil) end
	for side, ports in pairs({ i = node.inputs, o = node.outputs }) do
		for i, port in ipairs(ports) do
			local is_input = side == "i"
			local y, x, is_linked = (is_input and own.inputs or own.outputs)[i] or 0, is_input and 0 or w, linked[side .. i]
			-- Unlinked values can only be told by their row.
			if port.value and not is_linked or node.is_collapsed and not is_linked then continue end
			local color = faded(color_of(port.data_type) or mixed(colors.text_color, colors.opaque_background_color, 0.5))
			list:round_rect(x - 5, y - 5, 10, 10, 5, is_linked and color or ground, 2, color)
			if detail < 3 or node.is_collapsed or port.value then continue end
			local name = laid(port.name, self.o.style(SIZE), wide)
			if name then list:text(name, is_input and 10 or w - 10 - name.width, y - name.height / 2, ink, nil, nil) end
		end
	end
	if detail < 3 then return list end
	for _, row in ipairs(rows) do
		local value = node.values[row.value]
		if not value then break end
		local style, room = self.o.style(SIZE), w - 32
		if row.is_wrapped then
			if room < 8 then continue end
			local text = layouts.create_layout(clean(value.text, true), style)
			text:set_width(room, room)
			for _, line in ipairs(text.lines) do
				if line.top + LINE > row.h then break end
				list:text_line(text, line, 16 + line.x, row.y + 2 + line.top, ink, nil, nil, nil)
			end
			continue
		end
		local name = value.name and laid(value.name, style, room * 0.6)
		local text = laid(value.text, style, room - (name and name.width + 12 or 0))
		if name then list:text(name, 16, row.y + (row.h - name.height) / 2, mixed(ink, ground, 0.65), nil, nil) end
		if text then list:text(text, name and w - 16 - text.width or 16, row.y + (row.h - text.height) / 2, ink, nil, nil) end
	end
	return list
end

local function draw_group(self, list, group, has_text)
	--: is(self, Drawing); is(list, display.DisplayList); is(group, graphs.Group); is(has_text, Boolean)
	--: returns()
	local colors = self.o.colors
	local color = group.color or mixed(colors.text_color, colors.opaque_background_color, 0.5)
	list:round_rect(group.x, group.y, group.w, group.h, 4, thin(color, 0.2), 1, thin(color, 0.8))
	local title = has_text and laid(group.title, self.o.style(group.size), group.w - 16)
	if title then list:text(title, group.x + 8, group.y + 4, colors.text_color, nil, colors.text_halo) end
end

local function draw(self, list, active, seen, scale)
	--: is(self, Drawing); is(list, display.DisplayList); is(active, Optional(graphs.Node)); is(seen, controls.Box); is(scale, Number)
	--: returns()
	local x0, y0, x1, y1 = seen.x / scale, seen.y / scale, (seen.x + seen.width) / scale, (seen.y + seen.height) / scale
	local inner = display.new()
	for _, group in ipairs(self.graph.groups) do
		if group.x < x1 and group.x + group.w > x0 and group.y < y1 and group.y + group.h > y0 then draw_group(self, inner, group, group.size * scale >= LEAST_LETTERS) end
	end
	local at = 1 --: is(at, Optional(Number))
	while at do
		at = self.tree:find_next_candidate(at, x0, y0, x1, y1)
		local curve = at and self.curves[at]
		if not at or not curve then break end
		if not active or curve.link.source_node ~= active and curve.link.target_node ~= active then draw_curve(inner, curve, 2, scale) end
		at = at + 1
	end
	for _, curve in ipairs(active and self.by_node[active] or {}) do draw_curve(inner, curve, 5, scale) end
	local detail = SIZE * scale >= LEAST_LETTERS and 3 or PORT * scale >= LEAST_ROW and 2 or 1
	at = 1
	while at do
		-- The ports are half outside.
		at = self.nodes:find_next_candidate(at, x0 - 5, y0, x1 + 5, y1)
		local node = at and self.graph.nodes[at]
		if not at or not node then break end
		local drawn = self.drawn[node] or {}
		local own = drawn[detail] or node_list(self, node, detail)
		drawn[detail], self.drawn[node] = own, drawn
		inner:group(own, { translation_x = node.x, translation_y = node.y })
		at = at + 1
	end
	list:group(inner, { transform = { a = scale, b = 0, c = 0, d = scale, e = 0, f = 0 } })
end

local Shown = {}
Shown.__index = Shown

function Drawing:showing(active)
	--: is(active, Optional(graphs.Node))
	--: returns(Shown)
	return setmetatable({ changes = changes.create_change_log(), drawing = self, active = active }, Shown)
end

function Shown:draw(list, w, _, seen, _)
	--: is(list, display.DisplayList); is(w, Number); is(seen, controls.Box)
	--: returns()
	draw(self.drawing, list, self.active, seen, w / self.drawing.graph.w)
end

M.Drawing, M.Shown = Drawing, Shown

return M

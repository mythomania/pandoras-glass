-- The fonts of a page: for families, weight and slant as CSS has them, a list to lay text out with, and what there is to know of its first
-- one.
--
--   fonts.new(all, options) -> { of }. all: text.fonts. options.system: the system's fonts, as text.system_fonts has them, or nil.
--     options.generic: which families "serif", "sans-serif", "monospace", "cursive", "fantasy" and "system-ui" stand for here, best first.
--   options.last: the face of last resort fonts.of_lists(list_of) -> { of }: with the font lists that a program uses for its other text.
--     list_of(families) -> a list (text.fonts) for the first of these families that it has one for. Bold and italic are what that list has
--   for them of(families, weight, is_italic) -> Font
--   font.metrics(size) -> Metrics, in pixels
local describe = require("text.font_names")
local fonts = require("text.fonts")
local layouts = require("text.layout")

local M = {}

local floor = math.floor

--: local Face = fonts.Face
-- ascent and descent are whole pixels, as browsers have them. zero, space: how wide these are.
--: Metrics = { ascent = Number, descent = Number, gap = Number, x_height = Number, zero = Number, space = Number }
-- is_slanted, is_thickened: its first face has neither, and has to be drawn so.
--: Font = { id = Number, list = layouts.LayoutFonts, primary = Face, is_slanted = Boolean, is_thickened = Boolean, metrics = Function({ Number }, { Metrics }) }
--: Fonts = { of = Function({ List(String), Number, Boolean }, { Font }) }
--: extends(fonts.FontList, layouts.LayoutFonts)
--: Options = { system = Optional(fonts.SystemFonts), generic = Map(String, List(String)), last = Face }

local function round(value) return floor(value + 0.5) end

local function weight_distance(record, want)
	--: is(record, fonts.SystemFace); is(want, Number)
	--: returns(Number)
	for _, axis in ipairs(record.axes) do
		if axis.tag == "wght" and want >= axis.min and want <= axis.max then return 0 end
	end
	-- CSS Fonts 4, 5.2: which of those that there are is taken for one that there isn't.
	local own = record.weight
	if want >= 400 and want <= 500 then
		if own >= want and own <= 500 then return own - want end
		return own < want and 200 + want - own or 1000 + own - want
	end
	if want < 400 then return own <= want and want - own or 1000 + own - want end
	return own >= want and own - want or 1000 + want - own
end

-- What there is to know of a face, by the size.
local function metrics_of(primary)
	--: is(primary, Face)
	--: returns(Function({ Number }, { Metrics }))
	local made = {}
	--: is(made, Map(Number, Metrics))
	local function width_of(cp, size)
		--: is(cp, Number); is(size, Number)
		--: returns(Optional(Number))
		local glyph = primary.harfbuzz_font:find_glyph(cp)
		if not glyph then return nil end
		local wide = nil
		--: is(wide, Optional(Number))
		primary.harfbuzz_font:shape(string.char(cp), 0, 1, false, "Latn", nil, function(_, _, advance) wide = advance end)
		return wide and wide * size / primary.units_per_em or nil
	end
	return function(size)
		--: is(size, Number)
		local own = made[size]
		if own then return own end
		local scale = size / primary.units_per_em
		local x = primary.harfbuzz_font:find_glyph(0x78)
		local box = x and layouts.get_glyph_ink_box(primary, x) or nil
		own = { ascent = round(primary.ascender * scale), descent = round(-primary.descender * scale), gap = primary.line_gap * scale, x_height = box and box.y1 > 0 and box.y1 * scale or size / 2,
			zero = width_of(0x30, size) or size / 2, space = width_of(0x20, size) or size / 4 }
		--: is(own, Metrics)
		-- As Chromium does if letters can begin at parts of a pixel.
		if own.descent < -primary.descender * scale and own.ascent >= 1 then own.descent, own.ascent = own.descent + 1, own.ascent - 1 end
		made[size] = own
		return own
	end
end

function M.of_lists(list_of)
	--: is(list_of, Function({ List(String) }, { layouts.LayoutFonts }))
	--: returns(Fonts)
	local known, count = {}, 0 --: is(known, Map(layouts.LayoutFonts, Font))
	return { of = function(families, weight, is_italic)
		local list, is_bold = list_of(families), weight >= 600
		if is_bold or is_italic then list = list:get_emphasized_list(is_bold and (is_italic and "bold italic" or "bold") or "italic") end
		local font = known[list]
		if not font then
			count = count + 1
			font = { id = count, list = list, primary = list.primary, is_slanted = false, is_thickened = false, metrics = metrics_of(list.primary) }
			--: is(font, Font)
			known[list] = font
		end
		return font
	end }
end

function M.new(all, options)
	--: is(all, fonts.Fonts); is(options, Options)
	--: returns(Fonts)
	local known, faces, count = {}, {}, 0
	--: is(known, Map(String, Font)); is(faces, Map(String, List(fonts.SystemFace)))

	local function of_family(name)
		--: is(name, String)
		--: returns(List(fonts.SystemFace))
		local key = describe.get_family_key(name)
		local made = faces[key]
		if not made then
			local system = options.system
			made = system and system.get_database().faces_by_family_key[key] or {}
			faces[key] = made
		end
		return made
	end

	local function best(records, weight, is_italic)
		--: is(records, List(fonts.SystemFace)); is(weight, Number); is(is_italic, Boolean)
		--: returns(Optional(fonts.SystemFace))
		local found, lowest = nil, math.huge
		--: is(found, Optional(fonts.SystemFace))
		for _, record in ipairs(records) do
			local cost = math.abs(record.width - 100) * 100000 + (record.is_italic ~= is_italic and 10000 or 0) + weight_distance(record, weight)
			if cost < lowest then found, lowest = record, cost end
		end
		return found
	end

	local function make(families, weight, is_italic)
		--: is(families, List(String)); is(weight, Number); is(is_italic, Boolean)
		--: returns(Font)
		local list, seen = {}, {}
		--: is(list, List(Face)); is(seen, Set(Number))
		local is_slanted, is_thickened = is_italic, weight >= 600
		local function add(name)
			--: is(name, String)
			--: returns()
			local record = best(of_family(name), weight, is_italic)
			local face = record and all.load_system_face(record, weight) or nil
			if record and face and not seen[face.id] then
				if #list == 0 then
					local varies = false
					for _, axis in ipairs(record.axes) do varies = varies or axis.tag == "wght" and axis.max >= 600 end
					is_slanted, is_thickened = is_italic and not record.is_italic, weight >= 600 and record.weight < 600 and not varies
				end
				seen[face.id] = true
				list[#list + 1] = face
			end
		end
		for _, name in ipairs(families) do
			local generic = options.generic[name]
			if generic then for _, one in ipairs(generic) do add(one) end else add(name) end
		end
		for _, one in ipairs(options.generic.serif or {}) do add(one) end
		if #list == 0 then list[1] = options.last end
		local primary = list[1] or options.last
		count = count + 1
		return { id = count, list = all.create_font_list(list, { uses_system_fonts = true, last_resort_face = options.last, weight = weight }), primary = primary, is_slanted = is_slanted, is_thickened = is_thickened, metrics = metrics_of(primary) }
	end

	local function of(families, weight, is_italic)
		--: is(families, List(String)); is(weight, Number); is(is_italic, Boolean)
		--: returns(Font)
		local key = table.concat(families, "\0") .. "\0" .. weight .. (is_italic and "i" or "")
		local font = known[key]
		if not font then
			font = make(families, weight, is_italic)
			known[key] = font
		end
		return font
	end
	return { of = of }
end

return M

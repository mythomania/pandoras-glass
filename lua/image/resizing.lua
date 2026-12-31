-- Calculates the dimensions of a resized image from the requested ones, which are plain data (docs/converting.md, "Width and height").
-- image.resized_image does the resizing.
local json = require("web.json")

local M = {}

-- Integers in pixels. If both are the same, the side must have exactly this length.
--: SideLimits = { at_least = Optional(Number), at_most = Optional(Number) }
-- All fields are optional, and all that are set apply at the same time. The image changes as little as they allow, and keeps its
-- proportions if possible.
-- longer_side_limits, shorter_side_limits: Which side is longer depends on the original. For a square, both apply to both sides.
-- scale_percent: Of the original size. The limits apply after that.
-- when_misfit: What to do if the limits can't be met with the original proportions. "cut": Fill the area, and cut off the same amount on
-- both sides. "border": Show the whole image with white around it. "stretch": Change the proportions. nil: Not decided, so
-- create_resize_plan fails for such an image.
--: WantedDimensions = { width_limits = Optional(SideLimits), height_limits = Optional(SideLimits), longer_side_limits = Optional(SideLimits), shorter_side_limits = Optional(SideLimits), scale_percent = Optional(Number), when_misfit = Optional(String) }
-- scaled_width, scaled_height: The size to which the image is scaled.
-- result_width, result_height: The size of the result. Smaller where the image is cut, larger where it gets a border.
-- used_misfit: The when_misfit that was needed, or nil.
--: ResizePlan = { scaled_width = Number, scaled_height = Number, result_width = Number, result_height = Number, used_misfit = Optional(String) }

local floor, huge, max, min = math.floor, math.huge, math.max, math.min
-- MAX_PIXELS: The limit of image.image_reader.
-- MAX_SIDE_PX: The limit of JPEG. WebP has a lower one (16383), which its encoder reports.
local MAX_PIXELS, MAX_SIDE_PX = 2 ^ 28, 65535
local MISFITS = { cut = true, border = true, stretch = true } --: is(MISFITS, Set(String))
local SIDES = { "width", "height", "longer_side", "shorter_side" } --: is(SIDES, List(String))

local function clamp(value, minimum, maximum)
	--: is(value, Number); is(minimum, Number); is(maximum, Number)
	--: returns(Number)
	return max(minimum, min(maximum, value))
end
local function round_to_pixels(value) return max(1, floor(value + 0.5)) end

local function find_side_limits(wanted_dimensions, side)
	--: is(wanted_dimensions, WantedDimensions); is(side, String)
	--: returns(Optional(SideLimits))
	if side == "width" then return wanted_dimensions.width_limits elseif side == "height" then return wanted_dimensions.height_limits elseif side == "longer_side" then return wanted_dimensions.longer_side_limits end
	return wanted_dimensions.shorter_side_limits
end

-- create_resize_plan(wanted_dimensions, width, height): Returns the ResizePlan for an image of this size, or nil and an error message for
-- the user.
function M.create_resize_plan(wanted_dimensions, width, height)
	--: is(wanted_dimensions, WantedDimensions); is(width, Number); is(height, Number)
	--: returns(Optional(ResizePlan), Optional(String))
	-- The limits of both sides. No limit is 0 or `huge`.
	local min_width, max_width, min_height, max_height = 0, huge, 0, huge
	local function apply_limits(limits, is_width, is_height)
		--: is(limits, Optional(SideLimits)); is(is_width, Boolean); is(is_height, Boolean)
		--: returns()
		if not limits then return end
		local minimum, maximum = limits.at_least or 0, limits.at_most or huge
		if is_width then min_width, max_width = max(min_width, minimum), min(max_width, maximum) end
		if is_height then min_height, max_height = max(min_height, minimum), min(max_height, maximum) end
	end
	apply_limits(wanted_dimensions.width_limits, true, false)
	apply_limits(wanted_dimensions.height_limits, false, true)
	apply_limits(wanted_dimensions.longer_side_limits, width >= height, height >= width)
	apply_limits(wanted_dimensions.shorter_side_limits, width <= height, height <= width)
	if min_width > max_width or min_height > max_height then return nil, "The limits for its width and height contradict each other." end

	local wanted_scale = (wanted_dimensions.scale_percent or 100) / 100
	local min_scale, max_scale = max(min_width / width, min_height / height), min(max_width / width, max_height / height)
	local plan = nil --: is(plan, Optional(ResizePlan))
	-- Rounding changes the size by up to half a pixel anyway, so 800 x 600 fits an image of 4000 x 3001.
	local min_scale_before_rounding, max_scale_before_rounding = max((min_width - 0.5) / width, (min_height - 0.5) / height), min((max_width + 0.5) / width, (max_height + 0.5) / height)
	if min_scale_before_rounding <= max_scale_before_rounding then
		local scale = min_scale <= max_scale and clamp(wanted_scale, min_scale, max_scale) or clamp((min_scale + max_scale) / 2, min_scale_before_rounding, max_scale_before_rounding)
		local w, h = clamp(round_to_pixels(width * scale), min_width, max_width), clamp(round_to_pixels(height * scale), min_height, max_height)
		plan = { scaled_width = w, scaled_height = h, result_width = w, result_height = h, used_misfit = nil }
	else
		local misfit = wanted_dimensions.when_misfit
		if misfit == "cut" then
			local w, h = max(min_width, round_to_pixels(width * min_scale)), max(min_height, round_to_pixels(height * min_scale))
			plan = { scaled_width = w, scaled_height = h, result_width = min(w, max_width), result_height = min(h, max_height), used_misfit = misfit }
		elseif misfit == "border" then
			local w, h = min(max_width, round_to_pixels(width * max_scale)), min(max_height, round_to_pixels(height * max_scale))
			plan = { scaled_width = w, scaled_height = h, result_width = max(w, min_width), result_height = max(h, min_height), used_misfit = misfit }
		elseif misfit == "stretch" then
			local scale = clamp(wanted_scale, max_scale, min_scale)
			local w, h = clamp(round_to_pixels(width * scale), min_width, max_width), clamp(round_to_pixels(height * scale), min_height, max_height)
			plan = { scaled_width = w, scaled_height = h, result_width = w, result_height = h, used_misfit = misfit }
		end
	end
	if not plan then return nil, "It doesn't fit the width and height in its proportions." end
	local w, h = max(plan.scaled_width, plan.result_width), max(plan.scaled_height, plan.result_height)
	if w > MAX_SIDE_PX or h > MAX_SIDE_PX or w * h > MAX_PIXELS then return nil, "It would be too large: " .. w .. " × " .. h .. " pixels." end
	return plan, nil
end

-- changes_dimensions(plan, width, height): Returns whether the plan changes an image of this size.
function M.changes_dimensions(plan, width, height)
	--: is(plan, ResizePlan); is(width, Number); is(height, Number)
	--: returns(Boolean)
	return plan.result_width ~= width or plan.result_height ~= height or plan.scaled_width ~= width or plan.scaled_height ~= height
end

-- can_require_other_proportions(wanted_dimensions): Returns whether there can be images that don't meet the limits with their own
-- proportions.
function M.can_require_other_proportions(wanted_dimensions)
	--: is(wanted_dimensions, WantedDimensions)
	--: returns(Boolean)
	-- Limits of the same kind, such as several maximums, can always be met together.
	local has_minimum, has_maximum, count = false, false, 0
	for _, side in ipairs(SIDES) do
		local limits = find_side_limits(wanted_dimensions, side)
		if limits then count, has_minimum, has_maximum = count + 1, has_minimum or limits.at_least ~= nil, has_maximum or limits.at_most ~= nil end
	end
	return count > 1 and has_minimum and has_maximum
end

local function read_side_length(value)
	--: is(value, Optional(json.Json))
	--: returns(Optional(Number))
	return type(value) == "number" and value >= 1 and value <= MAX_SIDE_PX and floor(value) or nil
end

-- dimensions_from_json(value): Returns nil if the value isn't valid or requests nothing.
function M.dimensions_from_json(value)
	--: is(value, Optional(json.Json))
	--: returns(Optional(WantedDimensions))
	if type(value) ~= "table" or value.discriminator ~= "object" then return nil end
	local fields, has_any = value.fields, false
	local function read_limits(name)
		--: is(name, String)
		--: returns(Optional(SideLimits))
		local limits_json = fields[name]
		if type(limits_json) ~= "table" or limits_json.discriminator ~= "object" then return nil end
		local limits = { at_least = read_side_length(limits_json.fields.at_least), at_most = read_side_length(limits_json.fields.at_most) } --: is(limits, SideLimits)
		if not limits.at_least and not limits.at_most then return nil end
		has_any = true
		return limits
	end
	local percent, misfit = fields.percent, fields.misfit
	local wanted_dimensions = { width_limits = read_limits("width"), height_limits = read_limits("height"), longer_side_limits = read_limits("longer_side"), shorter_side_limits = read_limits("shorter_side"), scale_percent = nil, when_misfit = nil } --: is(wanted_dimensions, WantedDimensions)
	if type(misfit) == "string" and MISFITS[misfit] then wanted_dimensions.when_misfit = misfit end
	if type(percent) == "number" and percent > 0 and percent ~= 100 then wanted_dimensions.scale_percent, has_any = percent, true end
	return has_any and wanted_dimensions or nil
end

function M.json_from_dimensions(wanted_dimensions)
	--: is(wanted_dimensions, WantedDimensions)
	--: returns(json.Json)
	local fields = {} --: is(fields, Map(String, json.Json))
	if wanted_dimensions.scale_percent then fields.percent = wanted_dimensions.scale_percent end
	if wanted_dimensions.when_misfit then fields.misfit = wanted_dimensions.when_misfit end
	for _, side in ipairs(SIDES) do
		local limits = find_side_limits(wanted_dimensions, side)
		if limits then
			local limit_fields = {} --: is(limit_fields, Map(String, json.Json))
			if limits.at_least then limit_fields.at_least = limits.at_least end
			if limits.at_most then limit_fields.at_most = limits.at_most end
			fields[side] = { discriminator = "object", fields = limit_fields }
		end
	end
	return { discriminator = "object", fields = fields }
end

local SIDE_LABELS = { width = "width", height = "height", longer_side = "longer side", shorter_side = "shorter side" } --: is(SIDE_LABELS, Map(String, String))
local MISFIT_LABELS = { cut = "cut to fit", border = "white border", stretch = "stretched" } --: is(MISFIT_LABELS, Map(String, String))
-- label_from_dimensions(wanted_dimensions): Returns a text for people, such as "width at most 1600 px".
function M.label_from_dimensions(wanted_dimensions)
	--: is(wanted_dimensions, WantedDimensions)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	local percent, misfit = wanted_dimensions.scale_percent, wanted_dimensions.when_misfit
	if percent then parts[1] = percent .. "%" end
	for _, side in ipairs(SIDES) do
		local limits = find_side_limits(wanted_dimensions, side)
		if limits then
			local minimum, maximum = limits.at_least, limits.at_most
			local text = minimum == maximum and ("%d"):format(minimum or 0) or minimum and maximum and ("%d to %d"):format(minimum, maximum) or minimum and ("at least %d"):format(minimum) or ("at most %d"):format(maximum or 0)
			parts[#parts + 1] = (SIDE_LABELS[side] or "") .. " " .. text .. " px"
		end
	end
	if misfit and M.can_require_other_proportions(wanted_dimensions) then parts[#parts + 1] = MISFIT_LABELS[misfit] end
	return table.concat(parts, ", ")
end

return M
